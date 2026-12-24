import Foundation

/// The ramp test, version 1. Storer's formula holds only on its own ramp
/// (15 W/min), so none of this is the rider's to change.
public enum RampProtocol {
    public static let version = 1
    public static let warmUpSeconds = 300.0
    public static let coolDownSeconds = 300.0
    public static let wattsPerMinute = 15.0
    /// One watt every four seconds: 15 W a minute, without steps the legs feel.
    public static let secondsPerWatt = 60.0 / wattsPerMinute
    /// Below this cadence for `lowCadenceSeconds` in a row, the rider is done.
    public static let lowCadence = 60.0
    public static let lowCadenceSeconds = 5
    /// Good cadence this many seconds in a row before a target counts toward the
    /// peak: after a trainer dropout ERG needs a moment to apply the risen load.
    public static let goodCadenceSeconds = 3
    /// Without cadence, a target counts when the measured power is at least this share of it.
    public static let heldPowerShare = 0.9
    /// Without cadence, this many seconds in a row under `gonePowerShare` of the target ends the ramp.
    public static let gonePowerSeconds = 15
    public static let gonePowerShare = 0.75
    /// Seconds of measured power averaged for a peak without cadence.
    public static let powerWindow = 5
    /// Heart rate keeps rising for a while after the effort: count it this long into the cool-down.
    public static let heartRateSecondsAfterRamp = 120.0
    /// A ramp ridden for less than this measures nothing.
    public static let minimumRampSeconds = 60.0
    public static let minimumStartWatts = 50
    /// Start this far under the expected peak: about ten minutes of ramp.
    public static let rampSpanWatts = 150.0

    /// Where the ramp starts: the last peak, else FTP / 0.75, else a body-mass guess,
    /// less 150 W, rounded down to 10 W, never under 50 W.
    public static func startWatts(lastPeak: Int?, ftp: Int?, massKg: Double, sex: Sex) -> Int {
        let expected = lastPeak.map(Double.init)
            ?? ftp.map { Double($0) / 0.75 }
            ?? massKg * (sex == .male ? 2.5 : 2.0)
        let start = Int(((expected - rampSpanWatts) / 10).rounded(.down)) * 10
        return max(start, minimumStartWatts)
    }
}

public enum RampPhase: String, Codable, Sendable {
    case warmUp, ramp, coolDown, finished
}

/// Each second of a ramp test, for the screen and the trainer.
public struct RampSnapshot: Equatable, Sendable {
    public var elapsed: Double
    public var phase: RampPhase
    public var targetWatts: Int
    public var power: Int?
    public var cadence: Double?
    public var heartRate: Double?
    public var maxHR: Double?
    /// The highest target held with good cadence so far.
    public var peakWatts: Int?
    /// Seconds into the ramp; nil before it.
    public var rampSeconds: Double?
    /// Seconds left in the warm-up or cool-down; nil in the ramp, which has no set end.
    public var phaseSecondsLeft: Double?
    /// Seconds in a row under 60 rpm in the ramp.
    public var lowCadenceSeconds: Int
    /// Set on the second the phase changed.
    public var phaseChanged: Bool

    public init(elapsed: Double, phase: RampPhase, targetWatts: Int, power: Int?, cadence: Double?,
                heartRate: Double?, maxHR: Double?, peakWatts: Int?, rampSeconds: Double?,
                phaseSecondsLeft: Double?, lowCadenceSeconds: Int, phaseChanged: Bool) {
        self.elapsed = elapsed
        self.phase = phase
        self.targetWatts = targetWatts
        self.power = power
        self.cadence = cadence
        self.heartRate = heartRate
        self.maxHR = maxHR
        self.peakWatts = peakWatts
        self.rampSeconds = rampSeconds
        self.phaseSecondsLeft = phaseSecondsLeft
        self.lowCadenceSeconds = lowCadenceSeconds
        self.phaseChanged = phaseChanged
    }
}

/// What a finished test leaves behind.
public struct RampResult: Codable, Equatable, Sendable {
    public var date: Date
    public var protocolVersion: Int
    public var startWatts: Int
    public var peakWatts: Int
    public var wattsPerKg: Double
    public var maxHR: Int?
    public var massKg: Double
    public var age: Int
    public var sex: Sex
    public var rampSeconds: Double
    public var estimate: VO2MaxEstimate

    public init(date: Date, protocolVersion: Int, startWatts: Int, peakWatts: Int, wattsPerKg: Double, maxHR: Int?,
                massKg: Double, age: Int, sex: Sex, rampSeconds: Double, estimate: VO2MaxEstimate) {
        self.date = date
        self.protocolVersion = protocolVersion
        self.startWatts = startWatts
        self.peakWatts = peakWatts
        self.wattsPerKg = wattsPerKg
        self.maxHR = maxHR
        self.massKg = massKg
        self.age = age
        self.sex = sex
        self.rampSeconds = rampSeconds
        self.estimate = estimate
    }
}

/// A 15 W/min ramp to exhaustion, ticked once a second.
public struct RampTest: Sendable {
    public let startWatts: Int
    /// The rider as of now: the engine may refresh the weight during the warm-up.
    public var profile: RiderProfile
    public private(set) var phase: RampPhase = .warmUp
    /// The ramp target at the last second the rider still turned 60 rpm or more.
    public private(set) var peakWatts: Int?
    public private(set) var maxHR: Double?

    private var rampStart: Double?
    private var coolDownStart: Double?
    private var lowSeconds = 0
    private var goodSeconds = 0
    /// Without cadence: the last few seconds of power, and seconds far below the target.
    private var recentPower: [Double] = []
    private var goneSeconds = 0
    /// When the peak was last credited.
    private var lastGoodSecond: Double?

    public init(startWatts: Int, profile: RiderProfile) {
        self.startWatts = startWatts
        self.profile = profile
    }

    public func target(at t: Double) -> Int {
        guard phase == .ramp, let rampStart else { return startWatts }
        return startWatts + Int(((t - rampStart) / RampProtocol.secondsPerWatt).rounded(.down))
    }

    public mutating func tick(_ input: SecondInput) -> RampSnapshot {
        let t = input.t
        let before = phase
        if phase == .warmUp, t >= RampProtocol.warmUpSeconds {
            phase = .ramp
            rampStart = RampProtocol.warmUpSeconds
        }
        var target = target(at: t)

        if phase == .ramp, let cadence = input.cadence {
            if cadence >= RampProtocol.lowCadence {
                goodSeconds += 1
                lowSeconds = 0
                if goodSeconds >= RampProtocol.goodCadenceSeconds {
                    peakWatts = target
                    lastGoodSecond = t
                }
            } else {
                goodSeconds = 0
                lowSeconds += 1
                if lowSeconds >= RampProtocol.lowCadenceSeconds {
                    beginCoolDown(at: t)
                    target = startWatts
                }
            }
        } else if phase == .ramp, let power = input.power {
            // No cadence from this trainer: the watts stand in for it.
            lowSeconds = 0
            recentPower = (recentPower + [power]).suffix(RampProtocol.powerWindow)
            goodSeconds = power >= Double(target) * RampProtocol.heldPowerShare ? goodSeconds + 1 : 0
            goneSeconds = power < Double(target) * RampProtocol.gonePowerShare ? goneSeconds + 1 : 0
            if goodSeconds >= RampProtocol.goodCadenceSeconds {
                // Never more than the rider made: the target climbs on past them.
                let made = recentPower.reduce(0, +) / Double(recentPower.count)
                peakWatts = max(peakWatts ?? 0, min(target, Int(made.rounded())))
                lastGoodSecond = t
            }
            if goneSeconds >= RampProtocol.gonePowerSeconds {
                beginCoolDown(at: t)
                target = startWatts
            }
        } else if phase == .ramp {
            goodSeconds = 0     // no reading: the trainer dropped out
        }

        if let bpm = input.heartRate, countsHeartRate(at: t) {
            maxHR = max(maxHR ?? 0, bpm)
        }

        if phase == .coolDown, let coolDownStart, t - coolDownStart >= RampProtocol.coolDownSeconds {
            phase = .finished
        }

        return RampSnapshot(
            elapsed: t, phase: phase, targetWatts: target, power: input.power.map { Int($0.rounded()) },
            cadence: input.cadence, heartRate: input.heartRate, maxHR: maxHR, peakWatts: peakWatts,
            rampSeconds: rampStart.map { (coolDownStart ?? t) - $0 },
            phaseSecondsLeft: secondsLeft(at: t), lowCadenceSeconds: lowSeconds,
            phaseChanged: phase != before
        )
    }

    /// The rider tapped Stop: the ramp ends (cool-down follows); in the warm-up
    /// or cool-down the test is over.
    public mutating func stop(at t: Double) {
        switch phase {
        case .ramp: beginCoolDown(at: t)
        case .warmUp, .coolDown: phase = .finished
        case .finished: break
        }
    }

    /// Nil when the ramp never ran long enough to measure anything.
    public func result(date: Date) -> RampResult? {
        guard let peakWatts, let rampStart, let coolDownStart, let lastGoodSecond,
              lastGoodSecond - rampStart >= RampProtocol.minimumRampSeconds else { return nil }
        let peak = Double(peakWatts)
        return RampResult(
            date: date, protocolVersion: RampProtocol.version, startWatts: startWatts, peakWatts: peakWatts,
            wattsPerKg: peak / profile.massKg, maxHR: maxHR.map { Int($0.rounded()) },
            massKg: profile.massKg, age: profile.age, sex: profile.sex,
            rampSeconds: coolDownStart - rampStart,
            estimate: VO2MaxFormula.estimate(peakWatts: peak, massKg: profile.massKg, age: profile.age, sex: profile.sex)
        )
    }

    private mutating func beginCoolDown(at t: Double) {
        phase = .coolDown
        coolDownStart = t
        lowSeconds = 0
    }

    private func countsHeartRate(at t: Double) -> Bool {
        switch phase {
        case .ramp: true
        case .coolDown: coolDownStart.map { t - $0 < RampProtocol.heartRateSecondsAfterRamp } ?? false
        case .warmUp, .finished: false
        }
    }

    private func secondsLeft(at t: Double) -> Double? {
        switch phase {
        case .warmUp: RampProtocol.warmUpSeconds - t
        case .coolDown: coolDownStart.map { RampProtocol.coolDownSeconds - (t - $0) }
        case .ramp, .finished: nil
        }
    }
}
