/// 16-bit service UUIDs besides `FTMSUUID`.
public enum SensorUUID {
    public static let speedAndCadence = "1816"
    public static let speedAndCadenceMeasurement = "2A5B"
}

/// What a Bluetooth advertisement offers Flås. Nil: nothing it can use.
public enum SensorKind: Equatable, Sendable {
    case trainer
    case cadence

    /// `fitnessMachineData` is the FTMS service data: a flags byte, then the machine type as UINT16.
    public static func classify(services: [String], fitnessMachineData: [UInt8]?, name: String?) -> SensorKind? {
        let services = Set(services.map { $0.uppercased() })
        if let data = fitnessMachineData, data.count >= 3 {
            let type = UInt16(data[1]) | UInt16(data[2]) << 8
            // Treadmills and rowers share the service. Bit 5 is Indoor Bike.
            if type != 0, type & (1 << 5) == 0 { return nil }
        }
        if services.contains(FTMSUUID.service) || services.contains(FECUUID.service) { return .trainer }
        // Older Tacx trainers may advertise only their power service.
        if let name, name.lowercased().hasPrefix("tacx") { return .trainer }
        return services.contains(SensorUUID.speedAndCadence) ? .cadence : nil
    }
}

/// How to steer a connected trainer, from the services it has.
public enum TrainerProtocol: Equatable, Sendable {
    case ftms
    case fec

    public static func choose(services: [String]) -> TrainerProtocol? {
        let services = Set(services.map { $0.uppercased() })
        if services.contains(FTMSUUID.service) { return .ftms }
        return services.contains(FECUUID.service) ? .fec : nil
    }
}

/// The load an all-out sprint runs on.
public enum SprintMode: Equatable, Sendable {
    case resistance
    case simulation
    case unsupported

    /// A resistance level means something different on every trainer; a grade is the same hill
    /// on all of them. So only the KICKR BIKE, which the default level was chosen for, prefers
    /// resistance.
    public static func choose(name: String, features: MachineFeatures) -> SprintMode {
        let prefersResistance = name.uppercased().hasPrefix("KICKR BIKE")
        if features.resistanceTarget, prefersResistance || !features.simulation { return .resistance }
        return features.simulation ? .simulation : .unsupported
    }
}
