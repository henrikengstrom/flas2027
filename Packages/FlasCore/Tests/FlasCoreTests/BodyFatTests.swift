import XCTest
@testable import FlasCore

final class BodyFatTests: XCTestCase {
    func testNavyMale() {
        let fat = BodyFat.navy(sex: .male, heightCm: 182, neckCm: 40, waistCm: 90, hipCm: nil)
        XCTAssertEqual(fat ?? 0, 18.13, accuracy: 0.01)
    }

    func testNavyFemaleNeedsHip() {
        XCTAssertNil(BodyFat.navy(sex: .female, heightCm: 168, neckCm: 34, waistCm: 80, hipCm: nil))
        let fat = BodyFat.navy(sex: .female, heightCm: 168, neckCm: 34, waistCm: 80, hipCm: 100)
        XCTAssertEqual(fat ?? 0, 30.94, accuracy: 0.01)
    }

    func testImpossibleMeasurementsGiveNil() {
        XCTAssertNil(BodyFat.navy(sex: .male, heightCm: 182, neckCm: 50, waistCm: 45, hipCm: nil))
    }
}
