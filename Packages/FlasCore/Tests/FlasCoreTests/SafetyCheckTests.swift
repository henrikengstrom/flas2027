import XCTest
@testable import FlasCore

final class SafetyCheckTests: XCTestCase {
    private func answers(heart: Bool = false, symptoms: Bool = false, medication: Bool = false,
                         cleared: Bool = false) -> SafetyAnswers {
        SafetyAnswers(heartCondition: heart, symptoms: symptoms, medication: medication,
                      cleared: cleared, answeredAt: Date(timeIntervalSince1970: 0))
    }

    func testNoAnswersYetAsks() {
        XCTAssertEqual(SafetyGate(nil), .ask)
    }

    func testAllNoGoes() {
        XCTAssertEqual(SafetyGate(answers()), .go)
    }

    func testHeartConditionAdvisesUntilCleared() {
        XCTAssertEqual(SafetyGate(answers(heart: true)), .advise)
        XCTAssertEqual(SafetyGate(answers(heart: true, cleared: true)), .go)
    }

    func testSymptomsAdviseUntilCleared() {
        XCTAssertEqual(SafetyGate(answers(symptoms: true)), .advise)
        XCTAssertEqual(SafetyGate(answers(symptoms: true, cleared: true)), .go)
    }

    func testMedicationAloneGoes() {
        XCTAssertEqual(SafetyGate(answers(medication: true)), .go)
    }

    func testAnswersRoundTripThroughJSON() throws {
        let original = answers(heart: true, medication: true, cleared: true)
        XCTAssertEqual(try JSONDecoder().decode(SafetyAnswers.self, from: JSONEncoder().encode(original)), original)
    }
}
