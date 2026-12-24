import AVFoundation
import XCTest
@testable import FlashOverlay

/// These use the Mac's real voice at volume 0, because the bug they guard against was in its timing.
final class VoiceTests: XCTestCase {
    private let long = "a first card that takes long enough to read that it can be interrupted"

    private func voice() throws -> Voice {
        try XCTSkipIf(AVSpeechSynthesisVoice.speechVoices().isEmpty, "no voices installed")
        let v = Voice()
        v.volume = 0
        return v
    }

    func testCallsBackOnceWhenItFinishes() throws {
        let v = try voice(), done = expectation(description: "read")
        v.say("card") { done.fulfill() }
        wait(for: [done], timeout: 20)
    }

    /// Skipping a card while it was being read used to leave the overlay stuck on the next one.
    func testSkippingMidCardStillMovesOn() throws {
        let v = try voice(), second = expectation(description: "second card read")
        v.say(long) { XCTFail("the skipped card must not move things on") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { v.say("next") { second.fulfill() } }
        wait(for: [second], timeout: 20)
    }

    /// Muting mid-card used to stop the cards too.
    func testMutingMidCardMovesOn() throws {
        let v = try voice(), moved = expectation(description: "moved on")
        v.say(long) { moved.fulfill() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { v.isOn = false }
        wait(for: [moved], timeout: 3)
    }

    func testMutedCallsBackStraightAway() {
        let v = Voice()
        v.isOn = false
        var called = false
        v.say("card") { called = true }
        XCTAssertTrue(called)
    }

    func testStopNeverCallsBack() throws {
        let v = try voice(), never = expectation(description: "called back")
        never.isInverted = true
        v.say("card") { never.fulfill() }
        v.stop()
        wait(for: [never], timeout: 2.5)
    }
}
