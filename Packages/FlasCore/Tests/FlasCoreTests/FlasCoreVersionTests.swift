import XCTest
@testable import FlasCore

final class FlasCoreVersionTests: XCTestCase {
    func testVersionIsSet() {
        XCTAssertEqual(FlasCoreVersion.value, "0.1")
    }
}
