import Foundation

/// First-order heart response to power, with cardiac drift. The analysis's
/// simulation model: 35 s time constant, 0.33 bpm per watt, 0.13 bpm per
/// minute of drift while pedalling.
public struct HeartModel: Sendable {
    public var restingOnBike: Double
    public var bpmPerWatt: Double
    public var tauSeconds: Double
    public var driftBpmPerMinute: Double
    public var noiseAmplitude: Double
    /// Extra bpm added on top of the model, for scripted disturbances (heat, a runaway).
    public var offset: Double = 0

    public private(set) var heartRate: Double
    private var state: Double
    private var pedallingMinutes: Double = 0
    private var rng: SplitMix64

    public init(
        restingOnBike: Double = 75, bpmPerWatt: Double = 0.33, tauSeconds: Double = 35,
        driftBpmPerMinute: Double = 0.13, noiseAmplitude: Double = 1, seed: UInt64 = 1
    ) {
        self.restingOnBike = restingOnBike
        self.bpmPerWatt = bpmPerWatt
        self.tauSeconds = tauSeconds
        self.driftBpmPerMinute = driftBpmPerMinute
        self.noiseAmplitude = noiseAmplitude
        self.state = restingOnBike
        self.heartRate = restingOnBike
        self.rng = SplitMix64(seed: seed)
    }

    /// Advance by `seconds` at `power` and return the heart rate a sensor would read.
    @discardableResult
    public mutating func step(power: Double, seconds: Double = 1) -> Double {
        if power > 0 { pedallingMinutes += seconds / 60 }
        let steady = restingOnBike + bpmPerWatt * max(power, 0) + driftBpmPerMinute * pedallingMinutes + offset
        state += (steady - state) * (1 - exp(-seconds / tauSeconds))
        let noise = noiseAmplitude > 0 ? (rng.nextUnit() * 2 - 1) * noiseAmplitude : 0
        heartRate = state + noise
        return heartRate
    }
}

/// Small deterministic generator so simulations repeat exactly.
struct SplitMix64: Sendable {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in [0, 1).
    mutating func nextUnit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }
}
