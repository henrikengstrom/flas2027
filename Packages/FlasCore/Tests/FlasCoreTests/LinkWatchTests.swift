import XCTest
@testable import FlasCore

final class LinkWatchTests: XCTestCase {
    private func run(_ states: [Bool]) -> [(Int, LinkEvent)] {
        var watch = LinkWatch()
        return states.enumerated().compactMap { i, connected in watch.update(connected: connected).map { (i, $0) } }
    }

    func testSilentUntilTheTrainerHasBeenConnected() {
        XCTAssertTrue(run(Array(repeating: false, count: 10)).isEmpty)
    }

    func testLostAfterThreeSecondsAndBackOnce() {
        let got = run([true, true, false, false, false, false, false, true, true])
        XCTAssertEqual(got.map(\.0), [4, 7])
        XCTAssertEqual(got.map(\.1), [.lost, .back])
    }

    func testABriefBlipIsIgnored() {
        XCTAssertTrue(run([true, false, false, true, false, true]).isEmpty)
    }
}
