public enum GuardKind: String, Codable, Sendable, CaseIterable {
    case cadenceCollapse, lostHeartRate, runawayHeartRate, lostTrainer

    /// Short name for the header chip.
    public var title: String {
        switch self {
        case .cadenceCollapse: "SPIN UP"
        case .lostHeartRate: "NO PULSE"
        case .runawayHeartRate: "HR HIGH"
        case .lostTrainer: "NO TRAINER"
        }
    }

    /// One line for the screen.
    public var message: String {
        switch self {
        case .cadenceCollapse: "Cadence dropped: power eased 30 %"
        case .lostHeartRate: "Heart rate lost: power held"
        case .runawayHeartRate: "Above Zone 3: power cut 15 %"
        case .lostTrainer: "Trainer lost: reconnecting"
        }
    }
}

public struct GuardInput: Sendable {
    public var t: Double
    public var cadence: Double?
    public var heartRate: Double?
    public var trainerConnected: Bool
    public var zone3Ceiling: Int

    public init(t: Double, cadence: Double?, heartRate: Double?, trainerConnected: Bool, zone3Ceiling: Int) {
        self.t = t
        self.cadence = cadence
        self.heartRate = heartRate
        self.trainerConnected = trainerConnected
        self.zone3Ceiling = zone3Ceiling
    }
}

public enum GuardAction: Equatable, Sendable {
    case none
    /// Multiply the current target now.
    case scaleTarget(Double)
    /// Hold power where it is; the controller must not move it.
    case freeze
    /// Heart rate has been gone too long: switch to hold-power at the current watts.
    case fallBackToHoldPower
    /// Return to this target, gently.
    case rampBack(to: Double)
}

/// Safety rules that override the controller, all from the analysis.
public struct Guards: Sendable, Equatable {
    public static let cadenceFloor = 60.0
    public static let cadenceRecovered = 70.0
    public static let cadenceCollapseSeconds = 5.0
    public static let cadenceRecoverSeconds = 3.0
    public static let heartRateFreezeSeconds = 10.0
    public static let heartRateFallbackSeconds = 120.0
    public static let runawaySeconds = 20.0

    public private(set) var active: Set<GuardKind> = []

    private var lowCadenceSince: Double?
    private var goodCadenceSince: Double?
    private var targetBeforeCollapse: Double?
    private var heartRateMissingSince: Double?
    private var fellBack = false
    private var aboveCeilingSince: Double?
    private var runawayCutDone = false

    public init() {}

    public mutating func evaluate(
        _ input: GuardInput, currentTarget: Double
    ) -> (action: GuardAction, raised: [GuardKind], cleared: [GuardKind]) {
        var actions: [GuardAction] = []
        var raised: [GuardKind] = []
        var cleared: [GuardKind] = []
        let t = input.t

        // Trainer link.
        if !input.trainerConnected {
            if active.insert(.lostTrainer).inserted { raised.append(.lostTrainer) }
        } else if active.remove(.lostTrainer) != nil {
            cleared.append(.lostTrainer)
        }

        // Cadence collapse: in ERG, slowing the legs makes the trainer clamp harder.
        if let cadence = input.cadence, input.trainerConnected {
            if active.contains(.cadenceCollapse) {
                if cadence >= Self.cadenceRecovered {
                    goodCadenceSince = goodCadenceSince ?? t
                    if t - goodCadenceSince! >= Self.cadenceRecoverSeconds {
                        active.remove(.cadenceCollapse)
                        cleared.append(.cadenceCollapse)
                        actions.append(.rampBack(to: targetBeforeCollapse ?? currentTarget))
                        targetBeforeCollapse = nil
                        goodCadenceSince = nil
                        lowCadenceSince = nil
                    }
                } else {
                    goodCadenceSince = nil
                }
            } else if cadence < Self.cadenceFloor {
                lowCadenceSince = lowCadenceSince ?? t
                if t - lowCadenceSince! >= Self.cadenceCollapseSeconds {
                    active.insert(.cadenceCollapse)
                    raised.append(.cadenceCollapse)
                    targetBeforeCollapse = currentTarget
                    actions.append(.scaleTarget(0.7))
                }
            } else {
                lowCadenceSince = nil
            }
        }

        // Lost heart rate: freeze, then fall back to hold-power.
        if let hr = input.heartRate {
            heartRateMissingSince = nil
            fellBack = false
            if active.remove(.lostHeartRate) != nil { cleared.append(.lostHeartRate) }

            // Runaway: above the Zone 3 ceiling for 20 s cuts power once per episode.
            if hr > Double(input.zone3Ceiling) {
                aboveCeilingSince = aboveCeilingSince ?? t
                if !runawayCutDone, t - aboveCeilingSince! >= Self.runawaySeconds {
                    runawayCutDone = true
                    active.insert(.runawayHeartRate)
                    raised.append(.runawayHeartRate)
                    actions.append(.scaleTarget(0.85))
                }
            } else {
                aboveCeilingSince = nil
                runawayCutDone = false
                if active.remove(.runawayHeartRate) != nil { cleared.append(.runawayHeartRate) }
            }
        } else {
            heartRateMissingSince = heartRateMissingSince ?? t
            let gone = t - heartRateMissingSince!
            if gone > Self.heartRateFallbackSeconds, !fellBack {
                fellBack = true
                actions.append(.fallBackToHoldPower)
            } else if gone > Self.heartRateFreezeSeconds, !active.contains(.lostHeartRate) {
                active.insert(.lostHeartRate)
                raised.append(.lostHeartRate)
                actions.append(.freeze)
            }
        }

        return (Self.mostUrgent(actions), raised, cleared)
    }

    private static func mostUrgent(_ actions: [GuardAction]) -> GuardAction {
        func rank(_ action: GuardAction) -> Int {
            switch action {
            case .scaleTarget(let factor): factor < 0.8 ? 5 : 4
            case .fallBackToHoldPower: 3
            case .freeze: 2
            case .rampBack: 1
            case .none: 0
            }
        }
        return actions.max { rank($0) < rank($1) } ?? .none
    }
}

/// Hard limits on the ERG target, whatever the controller asks for.
public enum PowerLimits {
    public static func range(profile: RiderProfile, trainer: PowerRange?) -> ClosedRange<Double> {
        let lower = max(Double(trainer?.minimum ?? 0), 40)
        var upper = profile.ftp.map { 0.85 * Double($0) } ?? 3.0 * profile.massKg
        if let trainer, trainer.maximum > 0 { upper = min(upper, Double(trainer.maximum)) }
        return lower...max(upper.rounded(), lower)
    }
}
