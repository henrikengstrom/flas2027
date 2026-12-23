/// Everything the screens show, once a second.
public struct SessionSnapshot: Equatable, Sendable {
    public var elapsed: Double = 0
    public var duration: Double
    public var phase: Phase = .warmUp
    public var mode: HoldMode = .heartRate

    public var heartRate: Double?
    public var targetHR: Int = 0
    public var zones: ZoneTable
    public var zoneState: ZoneState?
    public var secondsOutOfZone: Double = 0
    /// How far outside Zone 2, in beats (0 when inside).
    public var bpmOutOfZone: Int = 0

    public var targetWatts: Int = 0
    /// Change of the ERG target at the last change, in watts.
    public var lastChange: Int = 0
    public var power: Int?
    public var cadence: Double?
    /// Power averaged over the last 3 s.
    public var power3s: Int?

    public var totalKcal: Double = 0
    public var activeKcal: Double = 0
    public var fatGrams: Double = 0
    public var carbGrams: Double = 0
    public var workKJ: Double = 0

    public var ratePerHour: Double = 0
    public var hourPace: Double = 0
    public var finishKcal: Double = 0
    public var finishBand: Double = 0

    public var wattsPerBeat: Double?
    public var driftPercent: Double?
    /// Average hold power over the last 10 minutes.
    public var zone2Power: Double?

    public var activeGuards: Set<GuardKind> = []
    public var events: [SessionEvent] = []
    public var inZoneSeconds: Double = 0

    public init(duration: Double, zones: ZoneTable) {
        self.duration = duration
        self.zones = zones
    }
}
