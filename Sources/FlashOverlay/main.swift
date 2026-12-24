// Flashcards that float above a full-screen game.
//
//   flash-overlay [--mute] [cards.txt]
//
//   ⌥Z  got it      ⌥X  missed      ⌥C  reveal / next      ⌥P  pause / resume

import AppKit
import FlashCards

var args = Array(CommandLine.arguments.dropFirst())
let muted = args.contains("--mute")
args.removeAll { $0 == "--mute" }
if args.contains(where: { $0.hasPrefix("-") }) || args.count > 1 {
    print("usage: flash-overlay [--mute] [cards.txt]")
    exit(args == ["--help"] || args == ["-h"] ? 0 : 2)
}
let cards = URL(fileURLWithPath: args.first ?? "cards.txt")
if !args.isEmpty && !FileManager.default.fileExists(atPath: cards.path) {
    print("flash-overlay: no file at \(cards.path)")
    exit(1)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)   // no Dock icon, never takes the keyboard from the game
let overlay = Overlay(deck: Deck(url: cards), muted: muted)
registerHotkeys(overlay)
overlay.start()
app.run()
