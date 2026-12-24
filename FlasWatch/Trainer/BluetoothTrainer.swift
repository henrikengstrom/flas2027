import CoreBluetooth
import Foundation
import Observation
import os
import FlasCore

private let log = Logger(subsystem: "app.flas.watch", category: "trainer")

/// Client for a smart trainer: the standard FTMS where the trainer has it, else
/// Tacx's FE-C over Bluetooth (NEO 2T and older).
///
/// The rider picks a trainer once; after that it is retrieved and connected.
/// FE-C has no handshake: commands are written and hold, with no answer.
///
/// FTMS flow: discover Indoor Bike Data, Supported Power Range and the Control
/// Point, subscribe, read the power range, then Request Control and Start.
/// Once control is granted any remembered target is re-sent. Control-point
/// commands go out one at a time (`ControlPointQueue`); Machine Status tells
/// us when the trainer resets or takes control back.
@MainActor
@Observable
final class BluetoothTrainer: NSObject, TrainerLink {
    private(set) var state: TrainerState = .idle
    private(set) var reading: TrainerReading?
    private(set) var powerRange: PowerRange?
    private(set) var targetWatts: Int?
    private(set) var deviceName: String?
    private(set) var sprintSupport: SprintSupport = .unknown
    private(set) var found: [FoundDevice] = []
    let cadenceSensor: CadenceSensor? = CadenceSensor()

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripheral: CBPeripheral?
    @ObservationIgnored private var controlPoint: CBCharacteristic?
    @ObservationIgnored private var wantsConnection = false
    @ObservationIgnored private var releasing = false
    @ObservationIgnored private var hasControl = false
    @ObservationIgnored private var controlRequested = false
    @ObservationIgnored private var queue = ControlPointQueue()
    /// The sprint load being held, when not in ERG; re-sent after a reconnect like the target watts.
    @ObservationIgnored private var sprintLoad: SprintLoad?
    @ObservationIgnored private var features: MachineFeatures?
    @ObservationIgnored private var resistanceRange: ResistanceRange?
    @ObservationIgnored private var hasRangeCharacteristic = false
    /// Sprint commands in a row the trainer didn't answer.
    @ObservationIgnored private var unansweredSprints = 0
    /// Control requests in a row without an answer, and targets in a row refused.
    @ObservationIgnored private var unansweredRequests = 0
    @ObservationIgnored private var refusedTargets = 0
    private static let maxTries = 3

    @ObservationIgnored private var link: TrainerProtocol?
    @ObservationIgnored private var fecWrite: CBCharacteristic?
    @ObservationIgnored private var fecWrittenAt = 0.0
    /// FE-C writes are never confirmed, so the load is repeated this often.
    private static let fecRepeatSeconds = 10.0

    @ObservationIgnored private var cadencePicker = CadencePicker()
    @ObservationIgnored private var trainerCadence: Double?
    @ObservationIgnored private var trainerCrank = CrankCadence()

    private static let rememberedKey = "trainer.id"
    private static let rememberedNameKey = "trainer.name"
    private static let serviceUUID = CBUUID(string: FTMSUUID.service)
    private static let bikeDataUUID = CBUUID(string: FTMSUUID.indoorBikeData)
    private static let rangeUUID = CBUUID(string: FTMSUUID.supportedPowerRange)
    private static let controlUUID = CBUUID(string: FTMSUUID.controlPoint)
    private static let statusUUID = CBUUID(string: FTMSUUID.machineStatus)
    private static let featureUUID = CBUUID(string: FTMSUUID.feature)
    private static let resistanceRangeUUID = CBUUID(string: FTMSUUID.resistanceRange)
    private static let fecUUID = CBUUID(string: FECUUID.service)
    private static let fecNotifyUUID = CBUUID(string: FECUUID.notify)
    private static let fecWriteUUID = CBUUID(string: FECUUID.write)
    private static let crankServiceUUID = CBUUID(string: SensorUUID.speedAndCadence)
    private static let crankUUID = CBUUID(string: SensorUUID.speedAndCadenceMeasurement)

    func start() {
        wantsConnection = true
        releasing = false
        cadenceSensor?.start()
        if central == nil {
            central = CBCentralManager(delegate: self, queue: .main)
        } else {
            connectOrScan()
        }
    }

    func setTargetPower(_ watts: Int) {
        let clamped = clampToRange(watts)
        targetWatts = clamped
        sprintLoad = nil
        guard hasControl else {
            requestControl()
            return
        }
        guard link != .fec else { return writeFEC() }
        send(.setTargetPower(clamped))
    }

    func setSprintLoad(_ load: SprintLoad) {
        sprintLoad = load
        targetWatts = nil
        unansweredSprints = 0
        guard hasControl else {
            requestControl()
            return
        }
        guard link != .fec else { return writeFEC() }
        if let command = loadCommand(for: load) { send(command) }
    }

    func releaseControl() {
        wantsConnection = false
        releasing = true
        targetWatts = nil
        sprintLoad = nil
        cadenceSensor?.stop()
        central?.stopScan()
        if link == .fec, hasControl { writeFEC() }
        if hasControl, let peripheral, let controlPoint {
            // Straight past the queue: nothing else matters once the ride is over.
            queue.reset()
            peripheral.writeValue(Data(ControlPointCommand.reset.bytes), for: controlPoint, type: .withResponse)
        }
        hasControl = false
        // Give the reset a moment to go out before dropping the link.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self, let central = self.central, let peripheral = self.peripheral else { return }
            central.cancelPeripheralConnection(peripheral)
        }
    }

    func forget() {
        UserDefaults.standard.removeObject(forKey: Self.rememberedKey)
        UserDefaults.standard.removeObject(forKey: Self.rememberedNameKey)
        // The next trainer must not start on this one's load.
        targetWatts = nil
        sprintLoad = nil
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        peripheral = nil
        deviceName = nil
        found = []
        clearTrainer()
        start()
    }

    func choose(_ id: UUID) {
        guard let central, let known = central.retrievePeripherals(withIdentifiers: [id]).first else { return }
        central.stopScan()
        if let peripheral, peripheral !== known { central.cancelPeripheralConnection(peripheral) }
        UserDefaults.standard.set(id.uuidString, forKey: Self.rememberedKey)
        UserDefaults.standard.set(found.first { $0.id == id }?.name, forKey: Self.rememberedNameKey)
        clearTrainer()
        connect(known)
    }

    // MARK: - Internals

    /// Nothing learned from one trainer may carry over to the next.
    private func clearTrainer() {
        hasControl = false
        controlRequested = false
        queue.reset()
        controlPoint = nil
        fecWrite = nil
        link = nil
        features = nil
        resistanceRange = nil
        hasRangeCharacteristic = false
        unansweredRequests = 0
        refusedTargets = 0
        powerRange = nil
        sprintSupport = .unknown
        reading = nil
        trainerCadence = nil
        cadencePicker = CadencePicker()
        trainerCrank = CrankCadence()
    }

    /// Writes the current load, or lets go when there is none.
    private func writeFEC() {
        guard let peripheral, let fecWrite else { return }
        let command: FECCommand = switch (sprintLoad, targetWatts) {
        case (.grade(let g)?, _): .setGrade(g)
        case (.fraction(let f)?, _): .setGrade(f * 16)
        case (nil, let watts?): .setTargetPower(watts)
        case (nil, nil): .release
        }
        fecWrittenAt = now
        let type: CBCharacteristicWriteType = fecWrite.properties.contains(.write) ? .withResponse : .withoutResponse
        peripheral.writeValue(Data(command.bytes), for: fecWrite, type: type)
    }

    /// A new power or cadence value from the trainer, whichever protocol it came by.
    private func update(power: Int?, cadence: Double?) {
        if let cadence { trainerCadence = cadence }
        reading = TrainerReading(
            power: power ?? reading?.power,
            cadence: cadencePicker.pick(sensor: cadenceSensor?.rpm, trainer: trainerCadence, trainerCrank: trainerCrank.rpm(at: now)),
            at: .now)
    }

    private func clampToRange(_ watts: Int) -> Int {
        guard let range = powerRange, range.maximum > range.minimum else { return max(watts, 0) }
        return min(max(watts, range.minimum), range.maximum)
    }

    /// A fraction on a simulation-only trainer becomes a grade, and the reverse, so a
    /// remembered load still works after the support changes.
    private func loadCommand(for load: SprintLoad) -> ControlPointCommand? {
        switch (sprintSupport, load) {
        case (.resistance(let range), .fraction(let f)): .setTargetResistance(range.level(at: f))
        case (.resistance(let range), .grade(let g)): .setTargetResistance(range.level(at: g / 16))
        case (.simulation, .grade(let g)): .setSimulation(gradePercent: g)
        case (.simulation, .fraction(let f)): .setSimulation(gradePercent: f * 16)
        default: nil
        }
    }

    private func updateSprintSupport() {
        guard let features else { return }
        switch SprintMode.choose(name: deviceName ?? "", features: features) {
        case .resistance:
            if let resistanceRange {
                sprintSupport = .resistance(resistanceRange)
            } else if !hasRangeCharacteristic {
                sprintSupport = features.simulation ? .simulation : .unsupported
            }   // else the range read is still on its way
        case .simulation: sprintSupport = .simulation
        case .unsupported: sprintSupport = .unsupported
        }
    }

    private func connectOrScan() {
        guard let central, central.state == .poweredOn, wantsConnection else { return }
        // Connected or shaking hands: starting over would only disturb it. After a failure, do.
        if peripheral?.state == .connected {
            if case .failed = state {} else { return }
        }
        if let idString = UserDefaults.standard.string(forKey: Self.rememberedKey),
           let id = UUID(uuidString: idString),
           let known = central.retrievePeripherals(withIdentifiers: [id]).first {
            connect(known)
            return
        }
        state = .scanning
        // Every advertisement, not just FTMS: some Tacx trainers don't announce their control service.
        central.scanForPeripherals(withServices: nil)
    }

    private func connect(_ peripheral: CBPeripheral) {
        self.peripheral = peripheral
        peripheral.delegate = self
        let name = UserDefaults.standard.string(forKey: Self.rememberedNameKey) ?? peripheral.name ?? "Trainer"
        deviceName = name
        state = .connecting(name)
        central?.connect(peripheral)
    }

    private func requestControl() {
        guard !controlRequested, controlPoint != nil, !releasing else { return }
        controlRequested = true
        send(.requestControl)
    }

    private var now: Double { Date.timeIntervalSinceReferenceDate }

    private func send(_ command: ControlPointCommand) {
        guard controlPoint != nil else { return }
        if let next = queue.enqueue(command, now: now) { write(next) }
    }

    private func write(_ command: ControlPointCommand) {
        guard let peripheral, let controlPoint else { return }
        peripheral.writeValue(Data(command.bytes), for: controlPoint, type: .withResponse)
        // If the trainer never answers, move on rather than stall every later command.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(ControlPointQueue.responseTimeout + 0.2))
            guard let self else { return }
            self.process(self.queue.timeout(now: self.now))
        }
    }

    private func process(_ step: ControlPointQueue.Step) {
        if let completed = step.completed { finished(completed, succeeded: step.succeeded, answered: step.answered) }
        if let next = step.next { write(next) }
    }

    private func finished(_ command: ControlPointCommand, succeeded: Bool, answered: Bool) {
        let name = deviceName ?? "Trainer"
        switch command {
        case .requestControl:
            controlRequested = false
            if succeeded {
                unansweredRequests = 0
                hasControl = true
                state = .controlling(name)
                send(.startOrResume)
                if let sprintLoad, let command = loadCommand(for: sprintLoad) {
                    send(command)
                } else if let targetWatts {
                    // The range may have been read since the target was set.
                    let clamped = clampToRange(targetWatts)
                    self.targetWatts = clamped
                    send(.setTargetPower(clamped))
                }
            } else if !answered, unansweredRequests < Self.maxTries {
                unansweredRequests += 1
                log.error("control request not answered; asking again")
                requestControl()
            } else {
                log.error("control refused")
                state = .failed("\(name) refused control. Close other trainer apps.")
            }
        case .setTargetPower(let watts):
            if succeeded {
                refusedTargets = 0
                if hasControl, case .failed = state { state = .controlling(name) }
                break
            }
            if answered { refusedTargets += 1 }
            if refusedTargets > Self.maxTries || (answered && features?.powerTarget == false) {
                log.error("target \(watts) W refused for good")
                state = .failed("\(name) can't hold watts.")
            } else {
                // Control can be lost silently (the trainer reset). Ask again; the
                // target is sent again once control is granted.
                log.error("target \(watts) W not applied; requesting control again")
                hasControl = false
                requestControl()
            }
        case .setTargetResistance(let level):
            // The resistance encoding is the one FTMS detail not confirmed on a KICKR:
            // if it is refused, sprint on a simulated hill instead.
            guard !succeeded else { break }
            // Silence isn't a refusal: try again before giving up on resistance.
            if !answered, unansweredSprints < Self.maxTries {
                unansweredSprints += 1
                log.error("resistance \(level) not answered")
                // The rider may have changed the load, or finished the sprint, meanwhile.
                if let sprintLoad, let latest = loadCommand(for: sprintLoad) { send(latest) }
                break
            }
            log.error("resistance \(level) refused")
            sprintSupport = features?.simulation == true ? .simulation : .unsupported
            if let sprintLoad, let command = loadCommand(for: sprintLoad) { send(command) }
        case .setSimulation(let grade):
            if !succeeded {
                log.error("simulation \(grade)% not applied; requesting control again")
                hasControl = false
                requestControl()
            }
        case .startOrResume:
            if !succeeded { log.error("start/resume refused") }
        case .reset:
            break
        }
    }

    private func handleStatus(_ status: MachineStatus) {
        switch status {
        case .controlLost, .reset:
            log.info("trainer status \(String(describing: status)); requesting control again")
            hasControl = false
            if wantsConnection {
                state = .connected(deviceName ?? "Trainer")
                requestControl()
            }
        case .stoppedOrPaused:
            if hasControl, wantsConnection { send(.startOrResume) }
        default:
            break
        }
    }

    private func handleDisconnect() {
        hasControl = false
        controlRequested = false
        queue.reset()
        controlPoint = nil
        fecWrite = nil
        trainerCrank = CrankCadence()
        let name = deviceName ?? "Trainer"
        if wantsConnection, !releasing, let peripheral {
            state = .reconnecting(name)
            central?.connect(peripheral)
        } else {
            state = .idle
        }
    }
}

extension BluetoothTrainer: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let newState = central.state
        switch newState {
        case .poweredOn: self.connectOrScan()
        case .poweredOff: self.state = .poweredOff
        case .unauthorized: self.state = .unauthorized
        default: break
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        guard let device = FoundDevice(peripheral, advertisementData, kind: .trainer) else { return }
        if let index = self.found.firstIndex(where: { $0.id == device.id }) {
            if device.name != "Trainer", self.found[index] != device { self.found[index] = device }
        } else {
            self.found.append(device)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard peripheral === self.peripheral else { return }
        if self.deviceName == "Trainer", let name = peripheral.name { self.deviceName = name }
        self.state = .connected(self.deviceName ?? "Trainer")
        peripheral.discoverServices([Self.serviceUUID, Self.fecUUID, Self.crankServiceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard peripheral === self.peripheral else { return }
        self.handleDisconnect()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard peripheral === self.peripheral else { return }    // forgotten, or replaced by another
        self.handleDisconnect()
    }
}

extension BluetoothTrainer: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        let services = peripheral.services ?? []
        self.link = TrainerProtocol.choose(services: services.map(\.uuid.uuidString))
        guard let link = self.link,
              let service = services.first(where: { $0.uuid == (link == .ftms ? Self.serviceUUID : Self.fecUUID) }) else {
            self.state = .failed("Flås can't control this trainer. Update its firmware in the maker's app.")
            return
        }
        log.info("trainer speaks \(link == .ftms ? "FTMS" : "FE-C")")
        if let crank = services.first(where: { $0.uuid == Self.crankServiceUUID }) {
            peripheral.discoverCharacteristics([Self.crankUUID], for: crank)
        }
        guard link == .ftms else {
            peripheral.discoverCharacteristics([Self.fecNotifyUUID, Self.fecWriteUUID], for: service)
            return
        }
        peripheral.discoverCharacteristics([Self.bikeDataUUID, Self.rangeUUID, Self.controlUUID, Self.statusUUID,
                                            Self.featureUUID, Self.resistanceRangeUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            switch characteristic.uuid {
            case Self.fecWriteUUID:
                self.fecWrite = characteristic
            case Self.bikeDataUUID, Self.statusUUID, Self.fecNotifyUUID, Self.crankUUID:
                peripheral.setNotifyValue(true, for: characteristic)
            case Self.rangeUUID, Self.featureUUID:
                peripheral.readValue(for: characteristic)
            case Self.resistanceRangeUUID:
                self.hasRangeCharacteristic = true
                peripheral.readValue(for: characteristic)
            case Self.controlUUID:
                self.controlPoint = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
            default:
                break
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        let isControl = characteristic.uuid == Self.controlUUID
        // Indications on the control point are on: we can ask for control.
        if isControl, error == nil { self.requestControl() }
        // FE-C: once its data flows, commands may be written.
        if characteristic.uuid == Self.fecNotifyUUID, error == nil, self.fecWrite != nil, !self.releasing {
            self.hasControl = true
            self.sprintSupport = .simulation
            self.state = .controlling(self.deviceName ?? "Trainer")
            if self.targetWatts != nil || self.sprintLoad != nil { self.writeFEC() }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == Self.controlUUID, let error else { return }
        log.error("control point write failed: \(error.localizedDescription)")
        self.process(self.queue.writeFailed())
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        let uuid = characteristic.uuid
        if uuid == Self.resistanceRangeUUID, error != nil || characteristic.value == nil {
            // Without the range there is no level to send: don't wait for it forever.
            self.hasRangeCharacteristic = false
            self.updateSprintSupport()
            return
        }
        guard let data = characteristic.value else { return }
        let bytes = [UInt8](data)
        switch uuid {
        case Self.bikeDataUUID:
            if let parsed = IndoorBikeData.parse(bytes) {
                // KICKR sends Indoor Bike Data split over several packets; the last value of each field is kept.
                self.update(power: parsed.powerWatts, cadence: parsed.cadenceRpm)
            }
        case Self.fecNotifyUUID:
            guard let parsed = FECTrainerData.parse(bytes) else { return }
            self.trainerCadence = nil       // every page carries it, so a missing value is news
            self.update(power: parsed.powerWatts, cadence: parsed.cadenceRpm.map(Double.init))
            let holdsLoad = self.targetWatts != nil || self.sprintLoad != nil
            if self.hasControl, holdsLoad, self.now - self.fecWrittenAt >= Self.fecRepeatSeconds { self.writeFEC() }
        case Self.crankUUID:
            self.trainerCrank.update(bytes, at: self.now)
        case Self.rangeUUID:
            self.powerRange = PowerRange.parse(bytes)
        case Self.featureUUID:
            self.features = MachineFeatures.parse(bytes)
            self.updateSprintSupport()
        case Self.resistanceRangeUUID:
            self.resistanceRange = ResistanceRange.parse(bytes)
            if self.resistanceRange == nil { self.hasRangeCharacteristic = false }
            self.updateSprintSupport()
        case Self.controlUUID:
            if let response = ControlPointResponse.parse(bytes) { self.process(self.queue.handle(response, now: self.now)) }
        case Self.statusUUID:
            if let status = MachineStatus.parse(bytes) { self.handleStatus(status) }
        default:
            break
        }
    }
}
