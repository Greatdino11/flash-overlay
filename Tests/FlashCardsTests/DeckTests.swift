import XCTest
@testable import FlashCards

final class DeckTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("flash-overlay-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: dir) }

    private func deck(_ text: String) throws -> Deck {
        let url = dir.appendingPathComponent("cards.txt")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return Deck(url: url)
    }

    func testReadsEverySeparatorAndSkipsTheRest() throws {
        let d = try deck("# a comment\n\nCell\tSmallest unit of life\nATP | Energy carrier\nDNA - Genetic code\nno separator here\nempty\t\n")
        XCTAssertEqual(d.cards, [Card(term: "Cell", def: "Smallest unit of life"),
                                 Card(term: "ATP", def: "Energy carrier"),
                                 Card(term: "DNA", def: "Genetic code")])
    }

    func testATabWinsOverADashInsideTheTerm() throws {
        XCTAssertEqual(try deck("Hardy - Weinberg\tNo evolution").cards, [Card(term: "Hardy - Weinberg", def: "No evolution")])
    }

    func testWindowsLineEndings() throws {
        XCTAssertEqual(try deck("a\t1\r\nb\t2\r\n").cards.map(\.def), ["1", "2"])
    }

    func testRightMovesUpAndAMissGoesBackToTheStart() throws {
        let d = try deck("a\t1\nb\t2")
        for want in [1, 2, 3, 4, 4] { d.mark(0, correct: true); XCTAssertEqual(d.box(of: 0), want) }
        XCTAssertEqual(d.masteredCount, 1)
        d.mark(0, correct: false)
        XCTAssertEqual(d.box(of: 0), 0)
        XCTAssertEqual(d.masteredCount, 0)
    }

    func testProgressSurvivesARestart() throws {
        let d = try deck("a\t1\nb\t2")
        d.mark(1, correct: true)
        XCTAssertEqual(Deck(url: d.url).box(of: 1), 1)
    }

    func testDamagedProgressDoesNotCrash() throws {
        let d = try deck("a\t1\nb\t2")
        try #"{"a": 99, "b": -3}"#.write(to: d.progressURL, atomically: true, encoding: .utf8)
        d.reload()
        XCTAssertEqual([d.box(of: 0), d.box(of: 1)], [4, 0])
        for _ in 0..<50 { XCTAssertNotNil(d.next()) }
        try "not json".write(to: d.progressURL, atomically: true, encoding: .utf8)
        XCTAssertEqual(Deck(url: d.url).box(of: 0), 0)
    }

    func testEmptyAndSingleCardDecks() throws {
        XCTAssertNil(try deck("").next())
        let one = try deck("a\t1")
        XCTAssertEqual([one.next(), one.next()], [0, 0])
    }

    func testNeverTheSameCardTwiceInARow() throws {
        let d = try deck("a\t1\nb\t2\nc\t3")
        var last = -1
        for _ in 0..<500 { let i = try XCTUnwrap(d.next()); XCTAssertNotEqual(i, last); last = i }
    }

    /// The promise in the README: a missed card comes back far more often than a mastered one.
    func testMissedCardsComeBackMoreOften() throws {
        let d = try deck((0..<20).map { "t\($0)\td\($0)" }.joined(separator: "\n"))
        for i in 10..<20 { for _ in 0..<4 { d.mark(i, correct: true) } }
        var missed = 0
        let draws = 6000
        for _ in 0..<draws { if try XCTUnwrap(d.next()) < 10 { missed += 1 } }
        XCTAssertGreaterThan(Double(missed) / Double(draws - missed), 10)   // 16 by the weights, less for never repeating
    }
}
