import Foundation

/// The rider's answers to the questions asked before anything maximal.
/// Flås advises; it never locks a rider out.
public struct SafetyAnswers: Codable, Equatable, Sendable {
    /// Known heart, metabolic or kidney disease.
    public var heartCondition: Bool
    /// Chest pain, fainting or unusual breathlessness on exertion.
    public var symptoms: Bool
    /// Medication that lowers heart rate (beta-blockers and the like).
    public var medication: Bool
    /// The rider confirmed a doctor has cleared them for hard exercise.
    public var cleared: Bool
    public var answeredAt: Date

    public init(heartCondition: Bool, symptoms: Bool, medication: Bool, cleared: Bool, answeredAt: Date) {
        self.heartCondition = heartCondition
        self.symptoms = symptoms
        self.medication = medication
        self.cleared = cleared
        self.answeredAt = answeredAt
    }

    /// A yes that calls for a doctor's word first.
    public var needsClearance: Bool { heartCondition || symptoms }
}

/// What to show before a hard session.
public enum SafetyGate: Equatable, Sendable {
    /// Not asked yet: show the questions.
    case ask
    /// A yes without clearance: explain, and let the rider confirm or go back.
    case advise
    case go

    public init(_ answers: SafetyAnswers?) {
        guard let answers else { self = .ask; return }
        self = answers.needsClearance && !answers.cleared ? .advise : .go
    }
}
