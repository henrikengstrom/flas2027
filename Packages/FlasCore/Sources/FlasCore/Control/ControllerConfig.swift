/// Loop timing and limits from the analysis. Slow by design: heart rate takes
/// 30–60 s to answer a change in power.
public struct ControllerConfig: Sendable, Equatable {
    public var loopInterval: Double = 15
    public var averagingWindow: Double = 30
    public var deadBand: Double = 1
    public var maxStepWatts: Double = 3
    public var maxWattsPerMinute: Double = 12

    public init() {}
}
