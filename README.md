# flash-overlay

Flashcards that float above a full-screen game on a Mac, and read themselves aloud.

![A small see-through flashcard panel in the corner of a Minecraft river scene, showing a question and its answer](docs/overlay.jpg)

You keep playing. The panel shows a term, gives you a few seconds to think, then shows the answer and moves on. It never takes the keyboard from the game, so four shortcuts work without leaving it:

| Keys | What they do |
|---|---|
| **⌥Z** | Got it |
| **⌥X** | Missed it |
| **⌥C** | Show the answer, or go to the next card |
| **⌥P** | Pause |

Cards you miss come back more often. Cards you know come back less.

## Use it

You need macOS 12 or newer and Xcode's command line tools.

```bash
swift run flash-overlay decks/example.txt
```

Your own cards go in a text file: one per line, term, tab, definition. That's what Quizlet's export gives you. Add `--mute` if you don't want them read aloud. The gear button changes the timing and opacity, or swaps terms and definitions.

## How it works

- **Staying on top.** A full-screen game can cover the whole display, including ordinary floating windows. The panel sits one level above the one macOS uses for that, and moves itself back to the front every two seconds.
- **Shortcuts.** They use the older Carbon hotkey system. It works while a game has the keyboard and doesn't need Accessibility permission.
- **Choosing cards.** Each card sits in one of five boxes, and lower boxes are drawn more often. Your progress is saved next to your cards file.

## Tests

```bash
swift test
```

These cover the cards, the schedule, the voice and the panel's place above a game. Two of them are there because of bugs: pressing a key while a card was being read could freeze the panel, and the panel wasn't as far in front as it should have been. I check the shortcuts by using them.

## What came next

It worked, but I knew I'd zone out and start ignoring it. That led to [FlashCraft](https://github.com/Greatdino11/flashcraft), where the cards are part of the game.

I built this with Claude (Anthropic). I decided what it should do and tested it while playing. Claude wrote most of the code.

The picture shows the panel over a Minecraft screenshot, taken with [Metal Shaders](https://github.com/GaelQuinta/minecraft-metal-shaders). This project isn't affiliated with Mojang or Microsoft.
