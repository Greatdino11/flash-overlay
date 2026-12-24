import XCTest
import FlashCards
@testable import FlashOverlay

final class PanelTests: XCTestCase {
    /// Turning on isFloatingPanel after setting the level used to drop the panel to an ordinary floating window.
    func testPanelSitsAboveAGameThatCapturesTheScreen() {
        let deck = Deck(url: FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).txt"))
        let overlay = Overlay(deck: deck, muted: true)
        defer { overlay.panel.close() }
        XCTAssertGreaterThan(overlay.panel.level.rawValue, Int(CGShieldingWindowLevel()))
        XCTAssertFalse(overlay.panel.canBecomeMain)
    }
}
