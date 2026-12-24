import Foundation

public struct Card: Equatable {
    public let term: String
    public let def: String
}

/// Flashcards read from a text file, with Leitner boxes: a right answer moves a card up a box,
/// a miss sends it back to box 0, and lower boxes are drawn more often.
public final class Deck {
    public static let topBox = 4
    public static let masteredBox = 3
    /// How often a card in each box is drawn, relative to the others.
    static let weights: [Double] = [8, 4, 2, 1, 0.5]

    public let url: URL
    public private(set) var cards: [Card] = []
    public private(set) var box: [String: Int] = [:]   // term -> box 0...4
    var lastIndex = -1

    public var progressURL: URL { url.deletingPathExtension().appendingPathExtension("progress.json") }

    public init(url: URL) { self.url = url; reload() }

    public func reload() {
        cards = Self.parse((try? String(contentsOf: url, encoding: .utf8)) ?? "")
        if let data = try? Data(contentsOf: progressURL),
           let saved = try? JSONDecoder().decode([String: Int].self, from: data) { box = saved }
        lastIndex = -1
    }

    /// One card per line. Quizlet exports a tab between term and definition; " | " and " - " work too.
    static func parse(_ text: String) -> [Card] {
        text.components(separatedBy: .newlines).compactMap { line in
            let l = line.trimmingCharacters(in: .whitespaces)
            if l.isEmpty || l.hasPrefix("#") { return nil }
            for sep in ["\t", " | ", " - "] {
                guard let r = l.range(of: sep) else { continue }
                let t = l[..<r.lowerBound].trimmingCharacters(in: .whitespaces)
                let d = l[r.upperBound...].trimmingCharacters(in: .whitespaces)
                if !t.isEmpty && !d.isEmpty { return Card(term: t, def: d) }
            }
            return nil
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(box) { try? data.write(to: progressURL, options: .atomic) }
    }

    public func box(of i: Int) -> Int { min(max(box[cards[i].term] ?? 0, 0), Self.topBox) }

    /// Picks a card at random, favoring low boxes, and never the same card twice in a row.
    public func next() -> Int? {
        guard !cards.isEmpty else { return nil }
        if cards.count == 1 { return 0 }
        let w = cards.indices.map { $0 == lastIndex ? 0 : Self.weights[box(of: $0)] }
        var r = Double.random(in: 0..<w.reduce(0, +))
        for (i, wi) in w.enumerated() where wi > 0 {
            r -= wi
            lastIndex = i
            if r < 0 { break }
        }
        return lastIndex
    }

    public func mark(_ i: Int, correct: Bool) {
        box[cards[i].term] = correct ? min(box(of: i) + 1, Self.topBox) : 0
        save()
    }

    public func resetProgress() { box = [:]; save() }

    public var masteredCount: Int { cards.indices.filter { box(of: $0) >= Self.masteredBox }.count }
}
