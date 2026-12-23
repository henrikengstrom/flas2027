import CoreBluetooth
import Foundation
import Observation
import os
import FlasCore

private let log = Logger(subsystem: "app.flas.watch", category: "trainer")

/// FTMS client for a smart trainer (written for the KICKR BIKE SHIFT).
///
/// Flow: scan for service 0x1826 (or retrieve the remembered peripheral),
/// connect, discover Indoor Bike Data, Supported Power Range and the Control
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

    private static let rememberedKey = "trainer.id"
    private static let serviceUUID = CBUUID(string: FTMSUUID.service)
    private static let bikeDataUUID = CBUUID(string: FTMSUUID.indoorBikeData)
    private static let rangeUUID = CBUUID(string: FTMSUUID.supportedPowerRange)
    private static let controlUUID = CBUUID(string: FTMSUUID.controlPoint)
    private static let statusUUID = CBUUID(string: FTMSUUID.machineStatus)
    private static let featureUUID = CBUUID(string: FTMSUUID.feature)
    private static let resistanceRangeUUID = CBUUID(string: FTMSUUID.resistanceRange)

    func start() {
        wantsConnection = true
        releasing = false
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
        send(.setTargetPower(clamped))
    }

    func setSprintLoad(_ load: SprintLoad) {
        sprintLoad = load
        targetWatts = nil
        guard hasControl else {
            requestControl()
            return
        }
        if let command = loadCommand(for: load) { send(command) }
    }

    func releaseControl() {
        wantsConnection = false
        releasing = true
        targetWatts = nil
        sprintLoad = nil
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
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        peripheral = nil
        deviceName = nil
        hasControl = false
        start()
    }

    // MARK: - Internals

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
        if features.resistanceTarget, let resistanceRange {
            sprintSupport = .resistance(resistanceRange)
        } else if features.resistanceTarget, hasRangeCharacteristic {
            return  // the range read is still on its way
        } else {
            sprintSupport = features.simulation ? .simulation : .unsupported
        }
    }

    private func connectOrScan() {
        guard let central, central.state == .poweredOn, wantsConnection else { return }
        if let idString = UserDefaults.standard.string(forKey: Self.rememberedKey),
           let id = UUID(uuidString: idString),
           let known = central.retrievePeripherals(withIdentifiers: [id]).first {
            connect(known)
            return
        }
        state = .scanning
        central.scanForPeripherals(withServices: [Self.serviceUUID])
    }

    private func connect(_ peripheral: CBPeripheral) {
        self.peripheral = peripheral
        peripheral.delegate = self
        let name = peripheral.name ?? "Trainer"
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
        if let completed = step.completed { finished(completed, succeeded: step.succeeded) }
        if let next = step.next { write(next) }
    }

    private func finished(_ command: ControlPointCommand, succeeded: Bool) {
        let name = deviceName ?? "Trainer"
        switch command {
        case .requestControl:
            controlRequested = false
            if succeeded {
                hasControl = true
                state = .controlling(name)
                send(.startOrResume)
                if let sprintLoad, let command = loadCommand(for: sprintLoad) {
                    send(command)
                } else if let targetWatts {
                    send(.setTargetPower(targetWatts))
                }
            } else {
                log.error("control refused")
                state = .failed("\(name) refused control. Close the Wahoo app.")
            }
        case .setTargetPower(let watts):
            if !succeeded {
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
        central.stopScan()
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: Self.rememberedKey)
        self.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        self.state = .connected(peripheral.name ?? "Trainer")
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        self.handleDisconnect()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        self.handleDisconnect()
    }
}

extension BluetoothTrainer: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == Self.serviceUUID }) else {
            self.state = .failed("This trainer has no FTMS service.")
            return
        }
        peripheral.discoverCharacteristics([Self.bikeDataUUID, Self.rangeUUID, Self.controlUUID, Self.statusUUID,
                                            Self.featureUUID, Self.resistanceRangeUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            switch characteristic.uuid {
            case Self.bikeDataUUID, Self.statusUUID:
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
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == Self.controlUUID, let error else { return }
        log.error("control point write failed: \(error.localizedDescription)")
        self.process(self.queue.writeFailed())
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        let bytes = [UInt8](data)
        let uuid = characteristic.uuid
        switch uuid {
        case Self.bikeDataUUID:
            if let parsed = IndoorBikeData.parse(bytes) {
                var next = self.reading ?? TrainerReading(power: nil, cadence: nil, at: .now)
                // KICKR sends Indoor Bike Data split over several packets; keep the last value of each field.
                if let power = parsed.powerWatts { next.power = power }
                if let cadence = parsed.cadenceRpm { next.cadence = cadence }
                next.at = .now
                self.reading = next
            }
        case Self.rangeUUID:
            self.powerRange = PowerRange.parse(bytes)
        case Self.featureUUID:
            self.features = MachineFeatures.parse(bytes)
            self.updateSprintSupport()
        case Self.resistanceRangeUUID:
            self.resistanceRange = ResistanceRange.parse(bytes)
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
