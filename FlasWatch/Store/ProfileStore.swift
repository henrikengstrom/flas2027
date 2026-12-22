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

    /// Units for body measurements; setting it is the rider's choice from then on.
    var units: UnitSystem {
        get { unitChoice ?? UnitSystem(locale: .current) }
        set { unitChoice = newValue }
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

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        profile = Self.decode(RiderProfile.self, defaults.data(forKey: Key.profile))
        settings = Self.decode(AppSettings.self, defaults.data(forKey: Key.settings)) ?? AppSettings()
        learned = Self.decode(LearnedValues.self, defaults.data(forKey: Key.learned)) ?? LearnedValues()
        firstRunDone = defaults.bool(forKey: Key.firstRunDone)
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

    func save() {
        let encoder = JSONEncoder()
        defaults.set(profile.flatMap { try? encoder.encode($0) }, forKey: Key.profile)
        defaults.set(try? encoder.encode(settings), forKey: Key.settings)
        defaults.set(try? encoder.encode(learned), forKey: Key.learned)
        defaults.set(firstRunDone, forKey: Key.firstRunDone)
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ data: Data?) -> T? {
        data.flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
}
