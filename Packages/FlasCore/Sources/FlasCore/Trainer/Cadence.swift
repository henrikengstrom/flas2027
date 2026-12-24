/// Cadence from a Bluetooth Cycling Speed and Cadence sensor (0x2A5B), which sends a running
/// count of crank turns and the time of the last one.
public struct CrankCadence: Sendable {
    /// No new turn for this long: the legs have stopped.
    public static let stoppedAfter = 2.5
    /// Packets further apart than this aren't compared: the event clock wraps every 64 s.
    public static let longestGap = 4.0

    private var last: (revolutions: UInt16, time: UInt16)?
    private var rate: Double?
    private var lastTurnAt = 0.0
    private var lastPacketAt = 0.0

    public init() {}

    public mutating func update(_ bytes: [UInt8], at now: Double) {
        var cursor = ByteCursor(bytes)
        guard let flags = cursor.uint8() else { return }
        if flags & 1 != 0 { guard cursor.skip(6) else { return } }       // wheel data
        guard flags & 2 != 0, let revolutions = cursor.uint16(), let time = cursor.uint16() else { return }
        defer {
            last = (revolutions, time)
            lastPacketAt = now
        }
        guard let last, now - lastPacketAt <= Self.longestGap else { return }
        let turns = revolutions &- last.revolutions, ticks = time &- last.time
        guard turns > 0, ticks > 0 else { return }
        rate = Double(turns) * 60 * 1024 / Double(ticks)
        lastTurnAt = now
    }

    /// Nil until two turns have been timed. A sensor that goes quiet reads 0, as many stop
    /// sending when the crank stops; start afresh when the link drops.
    public func rpm(at now: Double) -> Double? {
        guard let rate else { return nil }
        return now - lastTurnAt >= Self.stoppedAfter ? 0 : rate
    }
}

/// Which cadence to believe: a sensor the rider paired, then the trainer's own data, then the
/// crank data some trainers send beside it.
public struct CadencePicker: Sendable {
    /// Some trainers send a cadence that is always 0. Believe the field once it has shown a turn.
    private var trainerIsLive = false

    public init() {}

    public mutating func pick(sensor: Double?, trainer: Double?, trainerCrank: Double?) -> Double? {
        if let trainer, trainer > 0 { trainerIsLive = true }
        return sensor ?? (trainerIsLive ? trainer : nil) ?? trainerCrank
    }
}

/// Says once per ride that the trainer sends power but no cadence, since the guards that
/// ease the load when the legs fail can't work without it.
public struct CadenceWatch: Sendable {
    public static let seconds = 15
    public static let minimumPower = 40.0

    private var missing = 0
    private var warned = false

    public init() {}

    /// Call once a second. True when the rider should be told.
    public mutating func update(power: Double?, cadence: Double?) -> Bool {
        guard !warned, cadence == nil, let power, power >= Self.minimumPower else {
            missing = 0
            return false
        }
        missing += 1
        warned = missing >= Self.seconds
        return warned
    }
}
