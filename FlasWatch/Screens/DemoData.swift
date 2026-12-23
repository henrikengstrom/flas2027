import Foundation
import SwiftUI
import FlasCore

/// Sample state matching the drawn screens (minute 38 of a 60-minute ride),
/// for previews and for `-FlasDemoScreen <name>` screenshots.
enum Demo {
    static let profile = RiderProfile.example
    static let zones = ZoneCalculator.table(for: profile, ceilingAdjustment: 0)

    /// The screen named by the launch argument, if any.
    static var requestedScreen: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-FlasDemoScreen"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    static func snapshot(drifting: Bool = false) -> SessionSnapshot {
        var snap = SessionSnapshot(duration: 3600, zones: zones)
        snap.phase = .hold
        snap.mode = .heartRate
        snap.targetHR = 133
        snap.inZoneSeconds = 2100
        snap.totalKcal = 441
        snap.activeKcal = 372
        snap.fatGrams = 21
        snap.carbGrams = 61
        snap.workKJ = 390
        snap.ratePerHour = 716
        snap.hourPace = 702
        snap.finishKcal = 695
        snap.finishBand = 40
        snap.cadence = 88
        snap.wattsPerBeat = 1.32
        snap.driftPercent = 2.1
        snap.zone2Power = 174
        if drifting {
            snap.elapsed = 43 * 60 + 5
            snap.heartRate = 141
            snap.zoneState = .above
            snap.bpmOutOfZone = 3
            snap.secondsOutOfZone = 40
            snap.targetWatts = 168
            snap.lastChange = -6
            snap.power = 168
            snap.power3s = 168
        } else {
            snap.elapsed = 38 * 60 + 12
            snap.heartRate = 133
            snap.zoneState = .inZone
            snap.targetWatts = 176
            snap.lastChange = 2
            snap.power = 176
            snap.power3s = 176
        }
        return snap
    }

    /// Total kcal at the end of each minute so far.
    static let burnHistory: [Double] = (0...38).map { minute in
        let m = Double(minute)
        return m < 9 ? m * 8.5 : 76.5 + (m - 9) * 12.6
    }

    /// The ramp at 9:40 in, or the warm-up with 3:12 left.
    static func rampSnapshot(_ phase: RampPhase) -> RampSnapshot {
        switch phase {
        case .warmUp:
            RampSnapshot(elapsed: 108, phase: .warmUp, targetWatts: 150, power: 149, cadence: 86, heartRate: 104,
                         maxHR: nil, peakWatts: nil, rampSeconds: nil, phaseSecondsLeft: 192,
                         lowCadenceSeconds: 0, phaseChanged: false)
        default:
            RampSnapshot(elapsed: 880, phase: .ramp, targetWatts: 295, power: 294, cadence: 63, heartRate: 171,
                         maxHR: 171, peakWatts: 295, rampSeconds: 580, phaseSecondsLeft: nil,
                         lowCadenceSeconds: 2, phaseChanged: false)
        }
    }

    static let rampResult = RampResult(
        date: .now, protocolVersion: RampProtocol.version, startWatts: 150, peakWatts: 302,
        wattsPerKg: 302.0 / 85, maxHR: 181, massKg: 85, age: 45, sex: .male, rampSeconds: 608,
        estimate: VO2MaxFormula.estimate(peakWatts: 302, massKg: 85, age: 45, sex: .male)
    )

    static let summary = SessionSummary(
        startDate: Date(timeIntervalSinceNow: -3600), elapsed: 3600,
        plan: SessionPlan(durationSeconds: 3600), totalKcal: 712, activeKcal: 618, band: 36,
        fatGrams: 32, carbGrams: 105, workKJ: 627, wahooKcal: 627, appleKcal: 570,
        inZoneSeconds: 2980, driftPercent: 3.1, zone2Power: 174, averageHoldHR: 133, recoveryBpm: 24,
        zoneMethod: .heartRateReserve, heartRateEstimatedSeconds: 0, talkTests: [true, true, false]
    )

    /// Twelve sessions of Zone 2 power, rising slowly.
    static let trend: [Double] = [158, 160, 159, 163, 162, 165, 166, 168, 167, 170, 172, 174]
}

/// A measurement editor with a sample value, for `-FlasDemoScreen weight` / `height`.
/// Units follow the settings, so `-AppleLocale en_US` shows the imperial side.
struct DemoMeasure: View {
    let title: String
    let measure: BodyMeasure
    @State var value: Double
    let range: ClosedRange<Double>
    @Bindable var profiles: ProfileStore

    var body: some View {
        MeasureEditor(title: title, measure: measure, value: $value, range: range, units: $profiles.settings.units)
    }
}

/// The FTP editor with a value set, for `-FlasDemoScreen ftp`.
struct DemoFTP: View {
    @State private var ftp: Double? = 243

    var body: some View {
        OptionalNumberEditor(label: "FTP", unit: "W", value: $ftp, range: 80...500, fallback: 220,
                             help: "From a power test. Flås never sets the trainer above 85 % of it.")
    }
}

/// Zone 2 set to 115–130, for `-FlasDemoScreen zone2`.
struct DemoZone2: View {
    @State private var floor: Int? = 115
    @State private var ceiling: Int? = 130

    var body: some View {
        ZoneAdjustView(base: Demo.profile, floor: $floor, ceiling: $ceiling)
    }
}

/// Where in Zone 2, with what each choice is for: `-FlasDemoScreen position`.
struct DemoPosition: View {
    @State private var position = ZonePosition.high

    var body: some View {
        OptionList(title: "Zone 2", options: ZonePosition.allCases.map { ($0, $0.label, $0.purpose) },
                   selection: $position, footer: ZonePosition.footer)
    }
}

extension Demo {
    // MARK: Intervals

    /// A real session ridden to `t`, with plausible readings.
    static func intervalSnapshot(_ workout: IntervalWorkout, level: Int = 1, at t: Int) -> IntervalSnapshot {
        var session = IntervalSession(workout: workout, level: level, anchor: Anchor(watts: 302, source: .ramp),
                                      startOffset: 2, easy: false, maxHR: 186, todaysFormEnabled: true)
        var snap: IntervalSnapshot?
        for second in 0...t {
            snap = session.tick(SecondInput(t: Double(second), power: workout == .rehit ? 612 : 247, cadence: 92,
                                            heartRate: 168, trainerConnected: true))
        }
        return snap!
    }

    static var intervalRecord: IntervalRecord {
        var session = IntervalSession(workout: .fourByFour, level: 3, anchor: Anchor(watts: 302, source: .ramp),
                                      startOffset: 2, easy: false, maxHR: 186, todaysFormEnabled: true)
        for second in 0...2400 {
            let lowInBoutFour = (1863...1867).contains(second)
            _ = session.tick(SecondInput(t: Double(second), power: 246, cadence: lowInBoutFour ? 52 : 90,
                                         heartRate: second > 700 ? 171 : 140, trainerConnected: true))
        }
        return session.record(date: .now, effort: 17)
    }
}
