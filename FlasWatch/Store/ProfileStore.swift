import Foundation
import Observation
import FlasCore

enum CalorieMode: String, Codable, CaseIterable {
    /// Apple's energy stays in the rings; Flås's figure is shown beside it.
    case shadow
    /// Flås writes its own energy samples; the rings carry its number.
    case takeover
}

struct AppSettings: Codable, Equatable {
    var durationMinutes = 60
    var holdWatts = false
    var position: ZonePosition = .high
    var calorieMode: CalorieMode = .shadow
    var autoCycleScreens = false
    /// Nil until the rider picks one: follow the watch's region. Optional so
    /// settings saved before units existed still decode.
    var unitChoice: UnitSystem? = nil
    /// Nil until the rider turns it on: Flås's cycling VO2 max stays out of Health by default.
    var saveVO2MaxChoice: Bool? = nil
    /// Answers to the questions asked before the first ramp test or hard session.
    var safety: SafetyAnswers? = nil

    /// Units for body measurements; setting it is the rider's choice from then on.
    var units: UnitSystem {
        get { unitChoice ?? UnitSystem(locale: .current) }
        set { unitChoice = newValue }
    }

    var saveVO2MaxToHealth: Bool {
        get { saveVO2MaxChoice ?? false }
        set { saveVO2MaxChoice = newValue }
    }
}

/// Profile, settings and what past sessions taught, kept as JSON in UserDefaults.
@MainActor
@Observable
final class ProfileStore {
    private enum Key {
        static let profile = "profile"
        static let settings = "settings"
        static let learned = "learned"
        static let firstRunDone = "firstRunDone"
        static let rampResults = "rampResults"
        static let intervalRecords = "intervalRecords"
        static let intervalProgress = "intervalProgress"
    }

    @ObservationIgnored private let defaults: UserDefaults

    var profile: RiderProfile? {
        didSet {
            // A Zone 2 the rider just set stands as set: drop what drift had learned.
            if oldValue?.zone2Floor != profile?.zone2Floor || oldValue?.zone2Ceiling != profile?.zone2Ceiling {
                learned.zone2CeilingAdjustment = 0
            }
            save()
        }
    }
    var settings: AppSettings { didSet { save() } }
    var learned: LearnedValues { didSet { save() } }
    var firstRunDone: Bool { didSet { save() } }
    /// Every ramp test, oldest first.
    var rampResults: [RampResult] { didSet { save() } }
    /// Every interval session, oldest first.
    var intervalRecords: [IntervalRecord] { didSet { save() } }
    /// Each workout's offset and level, keyed by `IntervalWorkout.rawValue`.
    var intervalProgress: [String: IntervalProgress] { didSet { save() } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        profile = Self.decode(RiderProfile.self, defaults.data(forKey: Key.profile))
        settings = Self.decode(AppSettings.self, defaults.data(forKey: Key.settings)) ?? AppSettings()
        learned = Self.decode(LearnedValues.self, defaults.data(forKey: Key.learned)) ?? LearnedValues()
        firstRunDone = defaults.bool(forKey: Key.firstRunDone)
        rampResults = Self.decode([RampResult].self, defaults.data(forKey: Key.rampResults)) ?? []
        intervalRecords = Self.decode([IntervalRecord].self, defaults.data(forKey: Key.intervalRecords)) ?? []
        intervalProgress = Self.decode([String: IntervalProgress].self, defaults.data(forKey: Key.intervalProgress)) ?? [:]
    }

    /// Zones from the profile plus the learned ceiling adjustment.
    var zones: ZoneTable? {
        profile.map { ZoneCalculator.table(for: $0, ceilingAdjustment: learned.zone2CeilingAdjustment) }
    }

    var plan: SessionPlan {
        SessionPlan(
            durationSeconds: Double(settings.durationMinutes * 60),
            mode: settings.holdWatts ? .power(nil) : .heartRate,
            position: settings.position
        )
    }

    /// Where the next ramp starts: the last test's peak, else FTP, else body mass.
    var rampStartWatts: Int? {
        guard let profile else { return nil }
        return RampProtocol.startWatts(lastPeak: rampResults.last?.peakWatts, ftp: profile.ftp,
                                       massKg: profile.massKg, sex: profile.sex)
    }

    /// P15 for interval targets: the last ramp peak, else FTP / 0.70, else body mass.
    var intervalAnchor: Anchor? {
        guard let profile else { return nil }
        return IntervalAnchor.resolve(lastPeak: rampResults.last?.peakWatts, ftp: profile.ftp,
                                      massKg: profile.massKg, sex: profile.sex)
    }

    /// A workout's progress, started for a new rider and reset to a new anchor.
    func progress(for workout: IntervalWorkout) -> IntervalProgress? {
        guard let anchor = intervalAnchor else { return nil }
        let stored = intervalProgress[workout.rawValue] ?? .initial(workout, anchorSource: anchor.source)
        return stored.rebased(to: anchor)
    }

    /// The last session of a workout, or of any workout.
    func lastInterval(_ workout: IntervalWorkout? = nil) -> IntervalRecord? {
        intervalRecords.last { workout == nil || $0.workout == workout }
    }

    /// Saves the answers; the medication answer is the profile's too.
    func saveSafety(_ answers: SafetyAnswers) {
        settings.safety = answers
        if profile?.onHRMedication != answers.medication { profile?.onHRMedication = answers.medication }
    }

    func save() {
        let encoder = JSONEncoder()
        defaults.set(profile.flatMap { try? encoder.encode($0) }, forKey: Key.profile)
        defaults.set(try? encoder.encode(settings), forKey: Key.settings)
        defaults.set(try? encoder.encode(learned), forKey: Key.learned)
        defaults.set(firstRunDone, forKey: Key.firstRunDone)
        defaults.set(try? encoder.encode(rampResults), forKey: Key.rampResults)
        defaults.set(try? encoder.encode(intervalRecords), forKey: Key.intervalRecords)
        defaults.set(try? encoder.encode(intervalProgress), forKey: Key.intervalProgress)
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ data: Data?) -> T? {
        data.flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
}
