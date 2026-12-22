import Foundation

/// The whole Zone 2 program as a pure state machine: one `tick` per second of
/// sensor data in, one snapshot out. Warm-up that measures, a hold that steers
/// the ERG target, a cool-down that records recovery. No clocks, no I/O.
public struct ZoneSession: Sendable {
    public let plan: SessionPlan
    public let profile: RiderProfile
    public let zones: ZoneTable
    public let startDate: Date

    private let learned: LearnedValues
    private let model: EnergyModel
    private let limits: ClosedRange<Double>
    private let warmUp: WarmUpPlan
    private let config = ControllerConfig()

    private var ledger: EnergyLedger
    private var guards = Guards()
    private var controller: HRController?
    private var holdPower: HoldPower?
    private var mode: HoldMode
    private var target: Double
    private var targetHR: Int
    private var reportedTarget: Int?
    private var lastChange = 0
    private var phase: Phase?
    private var lastT: Double = -1

    // Ramp back after a cadence collapse.
    private var rampTo: Double?
    private var rampPerSecond = 0.0

    // Warm-up measurement.
    private var stepEnds: [(watts: Double, heartRate: Double)] = []
    private var todaysSlope: Double?
    private var talkTests: [Int: Bool] = [:]

    // Rolling windows and hold history.
    private var recentHR: [(t: Double, hr: Double)] = []
    private var recentPower: [Double] = []
    private var holdPowers: [Double] = []
    private var holdHRs: [Double] = []
    private var holdMinuteSums: [Double] = []
    private var holdMinuteCounts: [Int] = []
    private var kcalPerMinute: [Double] = []
    private var lastControlT: Double = -.infinity

    // Zone tracking.
    private var inZoneSeconds = 0.0
    private var outOfZoneSince: Double?
    private var announcedOut = false

    // Cool-down.
    private var coolDownStartTarget: Double?
    private var coolDownStartHR: Double?
    private var recoveryBpm: Double?

    public private(set) var trace: [TraceRecord] = []
    private var lastSnapshot: SessionSnapshot

    public init(plan: SessionPlan, profile: RiderProfile, learned: LearnedValues, trainerRange: PowerRange?, startDate: Date) {
        self.plan = plan
        self.profile = profile
        self.learned = learned
        self.startDate = startDate
        self.zones = ZoneCalculator.table(for: profile, ceilingAdjustment: learned.zone2CeilingAdjustment)
        self.model = EnergyModel(profile: profile)
        self.ledger = EnergyLedger(model: model)
        self.limits = PowerLimits.range(profile: profile, trainer: trainerRange)
        self.warmUp = WarmUpPlan(startWatts: WarmUpPlan.startWatts(profile: profile, lastSessionStart: learned.lastWarmUpStart))
        self.mode = profile.onHRMedication && plan.mode == .heartRate ? .power(nil) : plan.mode
        self.target = warmUp.startWatts
        self.targetHR = zones.target(position: plan.position.fraction)
        self.lastSnapshot = SessionSnapshot(duration: plan.durationSeconds, zones: zones)
    }

    // MARK: - Rider input

    /// Crown or ± buttons: ±1 bpm in heart-rate mode, ±5 W in hold-watts mode.
    public mutating func nudge(steps: Int) {
        switch mode {
        case .heartRate:
            targetHR += steps
            controller?.targetHR = Double(targetHR)
        case .power(let watts):
            let next = clamp((holdPower?.watts ?? watts ?? target) + 5 * Double(steps))
            holdPower?.watts = next
            mode = .power(next)
        }
    }

    public mutating func setMode(_ newMode: HoldMode) {
        switch newMode {
        case .heartRate:
            mode = .heartRate
            holdPower = nil
            if phase == .hold { startController(slope: todaysSlope ?? learned.lastSlope ?? 0.33) }
        case .power(let watts):
            controller = nil
            guard phase == .hold else {
                // Before the hold, the hold starts from the rider's watts or the prefill,
                // not from whichever warm-up step is running now.
                mode = .power(watts.map(clamp))
                return
            }
            let w = clamp(watts ?? target)
            mode = .power(w)
            holdPower = HoldPower(watts: w)
        }
    }

    public mutating func recordTalkTest(step: Int, passed: Bool) {
        talkTests[step] = passed
    }

    // MARK: - The tick

    public mutating func tick(_ input: SecondInput) -> SessionSnapshot {
        let t = input.t
        var events: [SessionEvent] = []
        let hr = input.heartRate
        let power = input.trainerConnected ? input.power : nil

        // Rolling heart rate (30 s) and power (30 s).
        if let hr { recentHR.append((t, hr)) }
        let windowStart = t - config.averagingWindow
        recentHR.removeAll { $0.t <= windowStart }
        recentPower.append(power ?? 0)
        if recentPower.count > 30 { recentPower.removeFirst(recentPower.count - 30) }
        let averageHR = recentHR.isEmpty ? nil : recentHR.map(\.hr).reduce(0, +) / Double(recentHR.count)

        // Phase changes.
        let newPhase = plan.phase(at: t)
        if newPhase != phase {
            let previous = phase
            phase = newPhase
            events.append(.phaseChanged(newPhase))
            enter(newPhase, from: previous, t: t, heartRate: hr)
        }

        // Warm-up measurement: talk test 30 s before each step ends, HR at each step end.
        if newPhase == .warmUp {
            for step in 0..<warmUp.steps {
                let end = warmUp.stepSeconds * Double(step + 1)
                if crossed(end - 30, now: t) { events.append(.talkTestDue(step: step)) }
                if crossed(end - 1, now: t), let averageHR {
                    stepEnds.append((warmUp.watts(at: end - 1), averageHR))
                }
            }
        }

        // Guards override everything else.
        let verdict = guards.evaluate(
            GuardInput(t: t, cadence: input.cadence, heartRate: hr, trainerConnected: input.trainerConnected,
                       zone3Ceiling: zones.range(zone: 3).upperBound),
            currentTarget: target
        )
        events += verdict.raised.map { .guardRaised($0) }
        events += verdict.cleared.map { .guardCleared($0) }
        apply(verdict.action)

        // Steer.
        switch newPhase {
        case .warmUp:
            let base = warmUp.watts(at: t)
            target = guards.active.contains(.cadenceCollapse) ? base * 0.7 : base
        case .hold:
            steerHold(t: t, heartRate: hr, averageHR: averageHR)
        case .coolDown:
            let start = coolDownStartTarget ?? target
            let progress = min(max((t - plan.holdEnd) / SessionPlan.coolDownSeconds, 0), 1)
            target = start + (warmUp.startWatts - start) * progress
            if recoveryBpm == nil, t >= plan.holdEnd + 60, let startHR = coolDownStartHR, let hr {
                recoveryBpm = startHR - hr
            }
        case .finished:
            break
        }
        target = clamp(target)

        let roundedTarget = Int(target.rounded())
        if let reportedTarget, roundedTarget != reportedTarget {
            lastChange = roundedTarget - reportedTarget
            events.append(.powerChanged(lastChange))
        }
        reportedTarget = roundedTarget

        // Energy.
        let rer = FuelMix.rer(heartRate: hr, zones: zones)
        ledger.add(power: power, heartRate: hr, rer: rer)
        let minuteIndex = Int(t / 60)
        while kcalPerMinute.count <= minuteIndex { kcalPerMinute.append(0) }
        kcalPerMinute[minuteIndex] += ledger.lastRate / 60

        // Zone.
        var zoneState: ZoneState?
        var outBy = 0
        if let hr {
            let state = zones.state(for: hr)
            zoneState = state
            if state == .inZone { inZoneSeconds += 1 }
            let beats = Int(hr.rounded())
            outBy = state == .above ? beats - zones.zone2.upperBound : state == .below ? zones.zone2.lowerBound - beats : 0
            if newPhase == .hold {
                if state == .inZone {
                    if announcedOut { events.append(.backInZone) }
                    outOfZoneSince = nil
                    announcedOut = false
                } else {
                    outOfZoneSince = outOfZoneSince ?? t
                    if !announcedOut, t - outOfZoneSince! >= 10 {
                        announcedOut = true
                        events.append(.leftZone(state))
                    }
                }
            }
        }

        // Hold history for drift, sag and the Zone 2 power trend.
        if newPhase == .hold, let power, power > 0, let hr {
            holdPowers.append(power)
            holdHRs.append(hr)
            let holdMinute = Int((t - plan.holdStart) / 60)
            while holdMinuteSums.count <= holdMinute {
                holdMinuteSums.append(0)
                holdMinuteCounts.append(0)
            }
            holdMinuteSums[holdMinute] += power
            holdMinuteCounts[holdMinute] += 1
        }

        // Trace.
        var flags: UInt8 = 0
        if input.trainerConnected { flags |= 1 }
        if hr != nil { flags |= 2 }
        if !guards.active.isEmpty { flags |= 4 }
        trace.append(TraceRecord(
            t: UInt32(max(t, 0)), power: Int16(clamping: Int((power ?? 0).rounded())),
            cadence: UInt8(clamping: Int((input.cadence ?? 0).rounded())), heartRate: UInt8(clamping: Int((hr ?? 0).rounded())),
            target: Int16(clamping: roundedTarget), phase: newPhase.rawByte, flags: flags
        ))
        lastT = t

        var snap = SessionSnapshot(duration: plan.durationSeconds, zones: zones)
        snap.elapsed = t
        snap.phase = newPhase
        snap.mode = effectiveMode
        snap.heartRate = hr
        snap.targetHR = targetHR
        snap.zoneState = zoneState
        snap.secondsOutOfZone = outOfZoneSince.map { t - $0 } ?? 0
        snap.bpmOutOfZone = outBy
        snap.targetWatts = roundedTarget
        snap.lastChange = lastChange
        snap.power = power.map { Int($0.rounded()) }
        snap.cadence = input.cadence
        let last3 = recentPower.suffix(3)
        snap.power3s = power == nil ? nil : Int((last3.reduce(0, +) / Double(max(last3.count, 1))).rounded())
        snap.totalKcal = ledger.totalKcal
        snap.activeKcal = ledger.activeKcal
        snap.fatGrams = ledger.fatGrams
        snap.carbGrams = ledger.carbGrams
        snap.workKJ = ledger.workKJ
        project(into: &snap, t: t, rer: rer)
        if let averageHR, averageHR > 0, !recentPower.isEmpty {
            let meanPower = recentPower.reduce(0, +) / Double(recentPower.count)
            snap.wattsPerBeat = meanPower > 0 ? meanPower / averageHR : nil
        }
        snap.driftPercent = DriftCheck.decouplingPercent(power: holdPowers, heartRate: holdHRs)
        snap.zone2Power = recentHoldPower(minutes: 10)
        snap.activeGuards = guards.active
        snap.events = events
        snap.inZoneSeconds = inZoneSeconds
        lastSnapshot = snap
        return snap
    }

    // MARK: - Ending

    public mutating func end(at t: Double) -> SessionSummary {
        phase = .finished
        let holdAverage = holdPowers.isEmpty ? nil : holdPowers.reduce(0, +) / Double(holdPowers.count)
        let holdHR = holdHRs.isEmpty ? nil : holdHRs.reduce(0, +) / Double(holdHRs.count)
        return SessionSummary(
            startDate: startDate, elapsed: t, plan: plan,
            totalKcal: ledger.totalKcal, activeKcal: ledger.activeKcal,
            band: model.band(totalKcal: ledger.totalKcal, estimatedKcal: ledger.estimatedKcal),
            fatGrams: ledger.fatGrams, carbGrams: ledger.carbGrams,
            workKJ: ledger.workKJ, wahooKcal: ledger.wahooKcal,
            inZoneSeconds: inZoneSeconds,
            driftPercent: DriftCheck.decouplingPercent(power: holdPowers, heartRate: holdHRs),
            zone2Power: holdAverage, averageHoldHR: holdHR, recoveryBpm: recoveryBpm,
            zoneMethod: zones.method, heartRateEstimatedSeconds: ledger.heartRateEstimatedSeconds,
            talkTests: talkTests.keys.sorted().compactMap { talkTests[$0] }
        )
    }

    /// What this session teaches the next one.
    public func updatedLearnedValues() -> LearnedValues {
        var next = learned
        next.lastWarmUpStart = warmUp.startWatts
        if let todaysSlope { next.lastSlope = todaysSlope }
        if let recent = recentHoldPower(minutes: 10) { next.lastHoldPower = recent }
        if let sag = currentSag()?.sag { next.lastSag = sag }
        let passed = talkTests.filter(\.value).keys.map { warmUp.watts(at: warmUp.stepSeconds * Double($0)) }
        if let best = passed.max() { next.talkTestPassedWatts = best }
        // Drift check (zone method 3): only after a steady heart-rate hold of 45 minutes or more.
        if !effectiveMode.isPower, Double(holdPowers.count) >= 2700,
           let drift = DriftCheck.decouplingPercent(power: holdPowers, heartRate: holdHRs) {
            next.zone2CeilingAdjustment = DriftCheck.applying(
                nudge: DriftCheck.ceilingNudge(decoupling: drift), to: learned.zone2CeilingAdjustment
            )
        }
        return next
    }

    // MARK: - Internals

    private var effectiveMode: HoldMode {
        if case .power = mode { return .power(holdPower?.watts ?? prefillHoldWatts()) }
        return mode
    }

    private func clamp(_ watts: Double) -> Double {
        min(max(watts, limits.lowerBound), limits.upperBound)
    }

    private func crossed(_ mark: Double, now t: Double) -> Bool {
        lastT < mark && t >= mark
    }

    private func prefillHoldWatts() -> Double {
        clamp(learned.lastHoldPower ?? learned.talkTestPassedWatts ?? warmUp.finalStepWatts)
    }

    private mutating func enter(_ newPhase: Phase, from previous: Phase?, t: Double, heartRate: Double?) {
        rampTo = nil
        switch newPhase {
        case .hold:
            todaysSlope = WarmUpAnalysis.slope(stepEnds: stepEnds)
            if case .power(let watts) = mode {
                let w = clamp(watts ?? prefillHoldWatts())
                holdPower = HoldPower(watts: w)
                mode = .power(w)
                target = w
            } else {
                let slope = todaysSlope ?? learned.lastSlope ?? 0.33
                if let last = stepEnds.last {
                    target = WarmUpAnalysis.firstHoldWatts(lastStep: last, targetHR: Double(targetHR), slope: slope)
                } else if let lastHold = learned.lastHoldPower {
                    target = lastHold
                } else {
                    target = warmUp.finalStepWatts
                }
                target = clamp(target)
                startController(slope: slope)
            }
            lastControlT = t
        case .coolDown:
            coolDownStartTarget = target
            coolDownStartHR = heartRate ?? recentHR.last?.hr
            controller = nil
        default:
            break
        }
    }

    private mutating func startController(slope: Double) {
        controller = HRController(targetHR: Double(targetHR), slopeBpmPerWatt: slope, config: config)
    }

    private mutating func apply(_ action: GuardAction) {
        switch action {
        case .none, .freeze:
            break
        case .scaleTarget(let factor):
            target *= factor
            if var hold = holdPower {
                hold.watts = clamp(hold.watts * factor)
                holdPower = hold
            }
            rampTo = nil
            controller?.reset()
        case .fallBackToHoldPower:
            if !mode.isPower {
                if phase == .hold {
                    mode = .power(target)
                    holdPower = HoldPower(watts: clamp(target))
                } else {
                    mode = .power(nil)    // the hold will start from the prefill
                }
                controller = nil
            }
        case .rampBack(let to):
            // Warm-up and cool-down recompute their target every second; only the hold ramps.
            guard phase == .hold else { rampTo = nil; return }
            rampTo = to
            rampPerSecond = min(max(abs(to - target) / 30, 0.5), config.maxStepWatts)
        }
    }

    private mutating func steerHold(t: Double, heartRate: Double?, averageHR: Double?) {
        if let rampTo {
            let step = min(rampPerSecond, abs(rampTo - target))
            target += rampTo > target ? step : -step
            if abs(rampTo - target) < 0.01 {
                self.rampTo = nil
                controller?.reset()
                lastControlT = t
            }
            if var hold = holdPower { hold.watts = target; holdPower = hold }
            return
        }
        if guards.active.contains(.cadenceCollapse) { return }

        if var hold = holdPower {
            target = hold.evaluate(t: t, heartRate: heartRate, zone2Ceiling: zones.zone2.upperBound)
            holdPower = hold
            return
        }

        guard var controller, !guards.active.contains(.lostHeartRate), let averageHR else { return }
        if t - lastControlT >= config.loopInterval {
            lastControlT = t
            target = controller.decide(averageHR: averageHR, currentTarget: target)
            self.controller = controller
        }
    }

    private func recentHoldPower(minutes: Int) -> Double? {
        let window = holdPowers.suffix(minutes * 60)
        guard !window.isEmpty else { return nil }
        return window.reduce(0, +) / Double(window.count)
    }

    /// Sag (W per minute, positive when falling) and residual σ from the last
    /// ten complete minutes of the hold; nil before ten minutes exist.
    private func currentSag() -> (sag: Double, sigma: Double)? {
        let complete = max(holdMinuteSums.count - 1, 0)
        guard complete >= 10 else { return nil }
        let points: [(x: Double, y: Double)] = ((complete - 10)..<complete).compactMap { i in
            holdMinuteCounts[i] > 0 ? (Double(i), holdMinuteSums[i] / Double(holdMinuteCounts[i])) : nil
        }
        guard let slope = TheilSen.slope(points) else { return nil }
        return (-slope, TheilSen.residualSigma(points, slope: slope))
    }

    private func project(into snap: inout SessionSnapshot, t: Double, rer: Double) {
        let phaseNow = snap.phase
        let pedalled = recentPower.filter { $0 > 0 }
        snap.ratePerHour = pedalled.isEmpty
            ? ledger.lastRate * 60
            : Projection.ratePerHour(powers30s: pedalled, model: model, rer: rer)

        let fit = currentSag()
        let sag = fit?.sag ?? learned.lastSag ?? 0
        let sigma = fit?.sigma ?? 10
        let holdRER = FuelMix.rer(heartRate: Double(targetHR), zones: zones)

        // Power the hold runs at now, or is expected to start at.
        let holdPowerNow: Double = switch phaseNow {
        case .hold: target
        case .warmUp: holdPower?.watts ?? learned.lastHoldPower ?? (warmUp.finalStepWatts + 30)
        default: target
        }

        var holdMinutesLeft = 0.0
        var knownMinutes: [Double] = []
        switch phaseNow {
        case .warmUp:
            holdMinutesLeft = plan.holdSeconds / 60
            var minute = (t / 60).rounded(.up) * 60
            while minute < plan.holdStart {
                knownMinutes.append(warmUp.watts(at: minute))
                minute += 60
            }
        case .hold:
            holdMinutesLeft = (plan.holdEnd - t) / 60
        default:
            break
        }
        let holdEndPower = Projection.projectedPower(now: holdPowerNow, sagPerMinute: sag, minutesAhead: holdMinutesLeft)
        let coolStart = phaseNow == .coolDown ? (coolDownStartTarget ?? target) : holdEndPower
        let coolFrom = phaseNow == .coolDown ? max(t, plan.holdEnd) : plan.holdEnd
        // Whole cool-down minutes still to come (a final partial minute is left out).
        var minute = coolFrom
        while minute + 60 <= plan.durationSeconds + 0.5, phaseNow != .finished {
            let progress = (minute + 30 - plan.holdEnd) / SessionPlan.coolDownSeconds
            knownMinutes.append(coolStart + (warmUp.startWatts - coolStart) * min(max(progress, 0), 1))
            minute += 60
        }

        let finish = Projection.finish(
            burned: ledger.totalKcal, powerNow: holdPowerNow, sagPerMinute: sag, residualSigmaWatts: sigma,
            holdMinutesLeft: holdMinutesLeft, coolDownPowers: knownMinutes, model: model, rer: holdRER,
            bandFraction: model.modelBandFraction
        )
        snap.finishKcal = finish.kcal
        snap.finishBand = finish.band

        let completed = Array(kcalPerMinute.dropLast())
        let partial = kcalPerMinute.last ?? 0
        let elapsedInMinute = t.truncatingRemainder(dividingBy: 60) + 1
        let currentRate = ledger.lastRate
        snap.hourPace = Projection.hourPace(kcalPerMinuteSoFar: completed + [partial + currentRate * (60 - elapsedInMinute) / 60]) { ahead in
            let w = Projection.projectedPower(now: phaseNow == .hold ? target : holdPowerNow, sagPerMinute: sag, minutesAhead: ahead)
            return model.totalKcalPerMinute(power: max(w, 0), rer: holdRER)
        }
    }
}
