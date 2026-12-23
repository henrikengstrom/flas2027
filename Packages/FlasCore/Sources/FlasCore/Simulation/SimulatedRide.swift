import Foundation

/// Scripted disturbances for simulated rides. Times are seconds from the start; `to` is exclusive.
public enum ScriptedEvent: Sendable {
    case cadence(from: Double, to: Double, rpm: Double)
    case heartRateMissing(from: Double, to: Double)
    case trainerMissing(from: Double, to: Double)
    case heartRateOffset(from: Double, to: Double, bpm: Double)
}

/// Drives a `ZoneSession` with the heart model and a trainer that holds the
/// ERG target (one second late), so the whole program can run in a test.
public struct SimulatedRide: Sendable {
    public private(set) var session: ZoneSession
    private var heart: HeartModel
    private let script: [ScriptedEvent]
    private let plan: SessionPlan

    public init(plan: SessionPlan, profile: RiderProfile, heart: HeartModel, script: [ScriptedEvent],
                learned: LearnedValues = .init(), startDate: Date = Date(timeIntervalSince1970: 0)) {
        self.plan = plan
        self.heart = heart
        self.script = script
        self.session = ZoneSession(plan: plan, profile: profile, learned: learned, trainerRange: nil, startDate: startDate)
    }

    public mutating func run() -> (snapshots: [SessionSnapshot], summary: SessionSummary) {
        var snapshots: [SessionSnapshot] = []
        let seconds = Int(plan.durationSeconds)
        snapshots.reserveCapacity(seconds)
        var trainerWatts = 0.0
        for second in 0..<seconds {
            let t = Double(second)
            let input = input(at: t, trainerWatts: trainerWatts)
            let snap = session.tick(input)
            snapshots.append(snap)
            trainerWatts = Double(snap.targetWatts)
        }
        return (snapshots, session.end(at: plan.durationSeconds))
    }

    private mutating func input(at t: Double, trainerWatts: Double) -> SecondInput {
        var cadence = 88.0
        var hrMissing = false
        var trainerMissing = false
        var offset = 0.0
        for event in script {
            switch event {
            case .cadence(let from, let to, let rpm) where t >= from && t < to: cadence = rpm
            case .heartRateMissing(let from, let to) where t >= from && t < to: hrMissing = true
            case .trainerMissing(let from, let to) where t >= from && t < to: trainerMissing = true
            case .heartRateOffset(let from, let to, let bpm) where t >= from && t < to: offset = bpm
            default: break
            }
        }
        // In ERG the trainer holds watts whatever the cadence, down to a stall.
        let actualPower = cadence < 30 ? 0 : trainerWatts
        heart.offset = offset
        let hr = heart.step(power: actualPower)
        return SecondInput(
            t: t,
            power: trainerMissing ? nil : actualPower,
            cadence: trainerMissing ? nil : cadence,
            heartRate: hrMissing ? nil : hr,
            trainerConnected: !trainerMissing
        )
    }
}
