import XCTest
@testable import FlasCore

final class ControlPointQueueTests: XCTestCase {
    private func ok(_ op: UInt8) -> ControlPointResponse { ControlPointResponse(requestOpCode: op, result: 0x01) }

    func testWritesOneCommandAtATime() {
        var queue = ControlPointQueue()
        XCTAssertEqual(queue.enqueue(.requestControl, now: 0), .requestControl)
        XCTAssertNil(queue.enqueue(.startOrResume, now: 0))
        XCTAssertNil(queue.enqueue(.setTargetPower(150), now: 0))

        let first = queue.handle(ok(0x00), now: 0.1)
        XCTAssertEqual(first.completed, .requestControl)
        XCTAssertTrue(first.succeeded)
        XCTAssertEqual(first.next, .startOrResume)

        let second = queue.handle(ok(0x07), now: 0.2)
        XCTAssertEqual(second.next, .setTargetPower(150))
        let third = queue.handle(ok(0x05), now: 0.3)
        XCTAssertEqual(third.completed, .setTargetPower(150))
        XCTAssertNil(third.next)
        XCTAssertTrue(queue.isIdle)
    }

    func testQueuedTargetsCoalesceToTheLatest() {
        var queue = ControlPointQueue()
        _ = queue.enqueue(.setTargetPower(150), now: 0)
        XCTAssertNil(queue.enqueue(.setTargetPower(151), now: 0))
        XCTAssertNil(queue.enqueue(.setTargetPower(152), now: 0))
        let step = queue.handle(ok(0x05), now: 0.1)
        XCTAssertEqual(step.next, .setTargetPower(152))
        XCTAssertNil(queue.handle(ok(0x05), now: 0.2).next)
    }

    func testAnyQueuedTargetIsReplacedByTheLatest() {
        var queue = ControlPointQueue()
        _ = queue.enqueue(.setTargetPower(150), now: 0)
        XCTAssertNil(queue.enqueue(.setSimulation(gradePercent: 8), now: 0))
        XCTAssertNil(queue.enqueue(.setSimulation(gradePercent: 9), now: 0))
        XCTAssertEqual(queue.handle(ok(0x05), now: 0.1).next, .setSimulation(gradePercent: 9))
        XCTAssertNil(queue.enqueue(.setTargetResistance(40), now: 0.2))
        XCTAssertNil(queue.enqueue(.setTargetPower(120), now: 0.2))
        XCTAssertEqual(queue.handle(ok(0x11), now: 0.3).next, .setTargetPower(120))
        XCTAssertNil(queue.handle(ok(0x05), now: 0.4).next)
    }

    func testFailureIsReported() {
        var queue = ControlPointQueue()
        _ = queue.enqueue(.requestControl, now: 0)
        let step = queue.handle(ControlPointResponse(requestOpCode: 0x00, result: 0x05), now: 0.1)
        XCTAssertEqual(step.completed, .requestControl)
        XCTAssertFalse(step.succeeded)
    }

    func testResponseForAnotherCommandIsIgnored() {
        var queue = ControlPointQueue()
        _ = queue.enqueue(.setTargetPower(150), now: 0)
        let step = queue.handle(ok(0x07), now: 0.1)
        XCTAssertNil(step.completed)
        XCTAssertNil(step.next)
        XCTAssertFalse(queue.isIdle)
    }

    func testWriteErrorAndTimeoutMoveOn() {
        var queue = ControlPointQueue()
        _ = queue.enqueue(.startOrResume, now: 0)
        _ = queue.enqueue(.setTargetPower(150), now: 0)
        let failed = queue.writeFailed()
        XCTAssertEqual(failed.completed, .startOrResume)
        XCTAssertFalse(failed.succeeded)
        XCTAssertEqual(failed.next, .setTargetPower(150))

        XCTAssertNil(queue.timeout(now: 1).completed)       // not yet
        let timedOut = queue.timeout(now: 0 + ControlPointQueue.responseTimeout + 0.1)
        XCTAssertEqual(timedOut.completed, .setTargetPower(150))
        XCTAssertFalse(timedOut.succeeded)
        XCTAssertTrue(queue.isIdle)
    }

    /// Silence isn't a refusal: only an answer may rule a command out.
    func testTellsARefusalFromSilence() {
        var queue = ControlPointQueue()
        _ = queue.enqueue(.setTargetResistance(40), now: 0)
        XCTAssertFalse(queue.timeout(now: 5).answered)
        _ = queue.enqueue(.setTargetResistance(40), now: 6)
        XCTAssertTrue(queue.handle(ControlPointResponse(requestOpCode: 0x04, result: 0x03), now: 6.1).answered)
    }

    func testResetClearsEverything() {
        var queue = ControlPointQueue()
        _ = queue.enqueue(.requestControl, now: 0)
        _ = queue.enqueue(.setTargetPower(150), now: 0)
        queue.reset()
        XCTAssertTrue(queue.isIdle)
        XCTAssertEqual(queue.enqueue(.setTargetPower(160), now: 5), .setTargetPower(160))
    }

    func testMachineStatus() {
        XCTAssertEqual(MachineStatus.parse([0x01]), .reset)
        XCTAssertEqual(MachineStatus.parse([0xFF]), .controlLost)
        XCTAssertEqual(MachineStatus.parse([0x08, 0x96, 0x00]), .targetPowerChanged(150))
        XCTAssertEqual(MachineStatus.parse([0x02, 0x01]), .stoppedOrPaused)
        XCTAssertEqual(MachineStatus.parse([0x04]), .startedOrResumed)
        XCTAssertEqual(MachineStatus.parse([0x12]), .other(0x12))
        XCTAssertNil(MachineStatus.parse([]))
    }
}
