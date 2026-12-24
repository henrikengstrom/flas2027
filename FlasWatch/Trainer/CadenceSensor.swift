import CoreBluetooth
import Foundation
import Observation
import FlasCore

/// An optional cadence sensor on the crank, for trainers that don't send cadence.
/// Silent until the rider has picked one in Settings.
@MainActor
@Observable
final class CadenceSensor: NSObject {
    private(set) var found: [FoundDevice] = []
    /// The picked sensor's name, connected or not.
    private(set) var name: String?
    private(set) var isConnected = false

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripheral: CBPeripheral?
    @ObservationIgnored private var meter = CrankCadence()
    @ObservationIgnored private var wantsConnection = false
    @ObservationIgnored private var isPicking = false

    private static let idKey = "cadence.id"
    private static let nameKey = "cadence.name"
    private static let serviceUUID = CBUUID(string: SensorUUID.speedAndCadence)
    private static let measurementUUID = CBUUID(string: SensorUUID.speedAndCadenceMeasurement)

    override init() {
        super.init()
        name = UserDefaults.standard.string(forKey: Self.nameKey)
    }

    var rpm: Double? { isConnected ? meter.rpm(at: Date.timeIntervalSinceReferenceDate) : nil }

    /// Connects to the picked sensor, if there is one.
    func start() {
        guard rememberedID != nil else { return }
        wantsConnection = true
        run()
    }

    func stop() {
        wantsConnection = false
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
    }

    func startPicking() {
        isPicking = true
        found = []
        run()
    }

    func stopPicking() {
        isPicking = false
        central?.stopScan()
    }

    func choose(_ id: UUID) {
        guard let device = found.first(where: { $0.id == id }) else { return }
        UserDefaults.standard.set(id.uuidString, forKey: Self.idKey)
        UserDefaults.standard.set(device.name, forKey: Self.nameKey)
        name = device.name
        stopPicking()
        start()
    }

    func forget() {
        stop()
        peripheral = nil
        isConnected = false
        name = nil
        UserDefaults.standard.removeObject(forKey: Self.idKey)
        UserDefaults.standard.removeObject(forKey: Self.nameKey)
    }

    private var rememberedID: UUID? { UserDefaults.standard.string(forKey: Self.idKey).flatMap(UUID.init) }

    private func run() {
        guard let central else {
            central = CBCentralManager(delegate: self, queue: .main)
            return
        }
        guard central.state == .poweredOn else { return }
        if isPicking { central.scanForPeripherals(withServices: [Self.serviceUUID]) }
        if wantsConnection, !isConnected, let id = rememberedID,
           let known = central.retrievePeripherals(withIdentifiers: [id]).first {
            peripheral = known
            known.delegate = self
            central.connect(known)
        }
    }
}

extension CadenceSensor: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state != .poweredOn { isConnected = false }
        run()
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard let device = FoundDevice(peripheral, advertisementData, kind: .cadence),
              !found.contains(where: { $0.id == device.id }) else { return }
        found.append(device)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard peripheral === self.peripheral else { return }
        isConnected = true
        meter = CrankCadence()
        peripheral.discoverServices([Self.serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard peripheral === self.peripheral, wantsConnection else { return }
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard peripheral === self.peripheral else { return }
        isConnected = false
        // Sensors sleep when the legs stop; a pending connect picks it up when it wakes.
        if wantsConnection { central.connect(peripheral) }
    }
}

extension CadenceSensor: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] where service.uuid == Self.serviceUUID {
            peripheral.discoverCharacteristics([Self.measurementUUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] where characteristic.uuid == Self.measurementUUID {
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        meter.update([UInt8](data), at: Date.timeIntervalSinceReferenceDate)
    }
}

extension FoundDevice {
    /// Nil when the advertisement isn't the kind of device looked for.
    init?(_ peripheral: CBPeripheral, _ advertisement: [String: Any], kind: SensorKind) {
        let services = (advertisement[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []).map(\.uuidString)
        let serviceData = advertisement[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data]
        let machine = serviceData?[CBUUID(string: FTMSUUID.service)].map { [UInt8]($0) }
        let name = advertisement[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
        guard SensorKind.classify(services: services, fitnessMachineData: machine, name: name) == kind else { return nil }
        self.init(id: peripheral.identifier, name: name ?? (kind == .trainer ? "Trainer" : "Cadence sensor"))
    }
}
