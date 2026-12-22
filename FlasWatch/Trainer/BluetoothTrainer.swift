import CoreBluetooth
import Foundation
import Observation
import FlasCore

/// FTMS client for a smart trainer (written for the KICKR BIKE SHIFT).
///
/// Flow: scan for service 0x1826 (or retrieve the remembered peripheral),
/// connect, discover Indoor Bike Data, Supported Power Range and the Control
/// Point, subscribe, read the power range, then Request Control and Start.
/// Once control is granted any remembered target is re-sent.
@MainActor
@Observable
final class BluetoothTrainer: NSObject, TrainerLink {
    private(set) var state: TrainerState = .idle
    private(set) var reading: TrainerReading?
    private(set) var powerRange: PowerRange?
    private(set) var targetWatts: Int?
    private(set) var deviceName: String?

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripheral: CBPeripheral?
    @ObservationIgnored private var controlPoint: CBCharacteristic?
    @ObservationIgnored private var wantsConnection = false
    @ObservationIgnored private var releasing = false
    @ObservationIgnored private var hasControl = false

    private static let rememberedKey = "trainer.id"
    private static let serviceUUID = CBUUID(string: FTMSUUID.service)
    private static let bikeDataUUID = CBUUID(string: FTMSUUID.indoorBikeData)
    private static let rangeUUID = CBUUID(string: FTMSUUID.supportedPowerRange)
    private static let controlUUID = CBUUID(string: FTMSUUID.controlPoint)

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
        guard hasControl else {
            requestControl()
            return
        }
        write(.setTargetPower(clamped))
    }

    func releaseControl() {
        wantsConnection = false
        releasing = true
        targetWatts = nil
        if hasControl {
            write(.reset)
        }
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
        write(.requestControl)
    }

    private func write(_ command: ControlPointCommand) {
        guard let peripheral, let controlPoint else { return }
        peripheral.writeValue(Data(command.bytes), for: controlPoint, type: .withResponse)
    }

    private func handleControlResponse(_ response: ControlPointResponse) {
        let name = deviceName ?? "Trainer"
        switch response.requestOpCode {
        case ControlPointCommand.requestControl.opCode:
            if response.isSuccess {
                hasControl = true
                state = .controlling(name)
                write(.startOrResume)
                if let targetWatts { write(.setTargetPower(targetWatts)) }
            } else {
                state = .failed("\(name) refused control. Close the Wahoo app.")
            }
        case ControlPointCommand.setTargetPower(0).opCode:
            if !response.isSuccess {
                // Control can be lost silently (the trainer reset). Ask again.
                hasControl = false
                requestControl()
            }
        default:
            break
        }
    }

    private func handleDisconnect() {
        hasControl = false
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
        peripheral.discoverCharacteristics([Self.bikeDataUUID, Self.rangeUUID, Self.controlUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            switch characteristic.uuid {
            case Self.bikeDataUUID:
                peripheral.setNotifyValue(true, for: characteristic)
            case Self.rangeUUID:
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
        case Self.controlUUID:
            if let response = ControlPointResponse.parse(bytes) { self.handleControlResponse(response) }
        default:
            break
        }
    }
}
