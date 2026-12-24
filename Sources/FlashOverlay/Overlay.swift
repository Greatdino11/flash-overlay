import AppKit
import FlashCards

/// The floating panel: asks a card, waits, shows the answer, moves on.
final class Overlay: NSObject {
    enum Phase { case question, answer }

    let deck: Deck
    let panel: NSPanel
    let termLabel = NSTextField(wrappingLabelWithString: "")
    let defLabel = NSTextField(wrappingLabelWithString: "")
    let statusLabel = NSTextField(labelWithString: "")
    let voice = Voice()

    var current: Int?
    var phase = Phase.question
    var timer: Timer?
    var paused = false
    /// What was last recorded for this card, so a repeated key press doesn't count twice.
    var marked: Bool?
    var thinkSeconds: Double = 6
    var lingerSeconds: Double = 4
    var reverse = false     // show definition first, answer with term
    var pauseButton: NSButton!
    var speechButton: NSButton!

    init(deck: Deck, muted: Bool) {
        self.deck = deck
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 170),
                        styleMask: [.nonactivatingPanel, .borderless, .resizable],
                        backing: .buffered, defer: false)
        super.init()
        voice.isOn = !muted
        buildPanel()
    }

    func buildPanel() {
        // Fullscreen games (GLFW/LWJGL, e.g. Minecraft via Prism) can capture the display, which hides
        // everything below the "shielding" level. Sit just above it so we stay visible.
        // isFloatingPanel comes first: turning it on resets the level.
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.minSize = NSSize(width: 240, height: 120)

        let bg = NSVisualEffectView()
        bg.material = .hudWindow
        bg.blendingMode = .behindWindow
        bg.state = .active
        bg.wantsLayer = true
        bg.layer?.cornerRadius = 14
        bg.layer?.masksToBounds = true
        panel.contentView = bg

        termLabel.font = .systemFont(ofSize: 19, weight: .semibold)
        termLabel.textColor = .white
        defLabel.font = .systemFont(ofSize: 15)
        defLabel.textColor = NSColor(calibratedRed: 0.55, green: 0.95, blue: 0.6, alpha: 1)
        statusLabel.font = .monospacedSystemFont(ofSize: 10, weight: .regular)
        statusLabel.textColor = .secondaryLabelColor

        func btn(_ title: String, _ tip: String, _ sel: Selector) -> NSButton {
            let img = NSImage(systemSymbolName: title, accessibilityDescription: tip)!
            let b = NSButton(image: img, target: self, action: sel)
            b.bezelStyle = .rounded
            b.controlSize = .small
            b.toolTip = tip
            return b
        }
        pauseButton = btn("pause.fill", "Pause / resume (⌥P)", #selector(togglePause))
        speechButton = btn("speaker.wave.2.fill", "Read cards aloud on/off", #selector(toggleSpeech))
        let buttons = NSStackView(views: [
            btn("checkmark", "Got it (⌥Z)", #selector(gotIt)),
            btn("xmark", "Missed (⌥X)", #selector(missed)),
            btn("forward.end.fill", "Reveal / next (⌥C)", #selector(advance)),
            pauseButton, speechButton,
            btn("gearshape", "Settings", #selector(showMenu(_:))),
        ])
        showSpeechState()
        buttons.spacing = 4

        let stack = NSStackView(views: [termLabel, defLabel, NSView(), statusLabel, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 12, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        bg.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: bg.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: bg.trailingAnchor),
            stack.topAnchor.constraint(equalTo: bg.topAnchor),
            stack.bottomAnchor.constraint(equalTo: bg.bottomAnchor),
            termLabel.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32),
            defLabel.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32),
        ])

        if let s = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: s.maxX - 380, y: s.maxY - 190))
        }
        panel.alphaValue = 0.92
        panel.orderFrontRegardless()
        // Keep re-pinning in case the game re-asserts itself on top.
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.panel.orderFrontRegardless()
        }
    }

    // MARK: flow

    var prompt: String { guard let i = current else { return "" }; return reverse ? deck.cards[i].def : deck.cards[i].term }
    var answer: String { guard let i = current else { return "" }; return reverse ? deck.cards[i].term : deck.cards[i].def }

    func start() { showNext() }

    func showNext() {
        timer?.invalidate()
        voice.stop()
        guard let i = deck.next() else {
            termLabel.stringValue = "No cards found"
            defLabel.stringValue = "Put a Quizlet export in:\n\(deck.url.path)"
            updateStatus(); return
        }
        current = i
        phase = .question
        marked = nil
        termLabel.stringValue = prompt
        defLabel.stringValue = "…"
        updateStatus()
        say(prompt) { [weak self] in self?.schedule(self?.thinkSeconds ?? 6) { self?.reveal() } }
    }

    func reveal() {
        timer?.invalidate()
        voice.stop()
        phase = .answer
        defLabel.stringValue = answer
        say(answer) { [weak self] in self?.schedule(self?.lingerSeconds ?? 4) { self?.showNext() } }
    }

    func schedule(_ secs: Double, _ f: @escaping () -> Void) {
        timer?.invalidate()
        guard !paused else { return }
        timer = Timer.scheduledTimer(withTimeInterval: secs, repeats: false) { _ in f() }
    }

    func say(_ text: String, then: @escaping () -> Void) {
        paused ? then() : voice.say(text, then: then)
    }

    func updateStatus() {
        let n = deck.cards.count
        var box = "new"
        if let i = current { box = "box \(deck.box(of: i))/\(Deck.topBox)" }
        statusLabel.stringValue = "\(deck.masteredCount)/\(n) mastered · \(box)\(paused ? " · PAUSED" : "")"
    }

    // MARK: actions

    @objc func gotIt() {
        guard let i = current, marked != true else { return }
        marked = true
        deck.mark(i, correct: true)
        flash(.systemGreen)
        if phase == .question { showNext() } else { updateStatus(); schedule(1) { [weak self] in self?.showNext() } }
    }

    @objc func missed() {
        guard let i = current, marked != false else { return }
        marked = false
        deck.mark(i, correct: false)
        flash(.systemRed)
        updateStatus()
        if phase == .question { reveal() } else { schedule(lingerSeconds) { [weak self] in self?.showNext() } }
    }

    @objc func advance() { phase == .question ? reveal() : showNext() }

    @objc func togglePause() {
        paused.toggle()
        pauseButton.image = NSImage(systemSymbolName: paused ? "play.fill" : "pause.fill", accessibilityDescription: nil)
        if paused { timer?.invalidate(); voice.stop() }
        else { phase == .question ? schedule(thinkSeconds) { [weak self] in self?.reveal() }
                                  : schedule(1) { [weak self] in self?.showNext() } }
        updateStatus()
    }

    @objc func toggleSpeech() {
        voice.isOn.toggle()
        showSpeechState()
    }

    func showSpeechState() {
        speechButton.image = NSImage(systemSymbolName: voice.isOn ? "speaker.wave.2.fill" : "speaker.slash.fill", accessibilityDescription: nil)
    }

    func flash(_ c: NSColor) {
        guard let v = panel.contentView else { return }
        v.layer?.borderWidth = 3
        v.layer?.borderColor = c.cgColor
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { v.layer?.borderWidth = 0 }
    }

    // MARK: settings menu

    @objc func showMenu(_ sender: NSButton) {
        let m = NSMenu()
        let think = NSMenuItem(title: "Think time", action: nil, keyEquivalent: ""); let tm = NSMenu()
        for s in [3.0, 6, 10, 15, 25] { tm.addItem(item("\(Int(s))s", #selector(setThink(_:)), s, on: s == thinkSeconds)) }
        think.submenu = tm; m.addItem(think)
        let ling = NSMenuItem(title: "Answer shown for", action: nil, keyEquivalent: ""); let lm = NSMenu()
        for s in [2.0, 4, 8, 12] { lm.addItem(item("\(Int(s))s", #selector(setLinger(_:)), s, on: s == lingerSeconds)) }
        ling.submenu = lm; m.addItem(ling)
        let op = NSMenuItem(title: "Opacity", action: nil, keyEquivalent: ""); let om = NSMenu()
        for a in [0.5, 0.7, 0.92, 1.0] { om.addItem(item("\(Int(a * 100))%", #selector(setOpacity(_:)), a, on: abs(a - panel.alphaValue) < 0.01)) }
        op.submenu = om; m.addItem(op)
        m.addItem(item("Reverse (definition → term)", #selector(toggleReverse), 0, on: reverse))
        m.addItem(.separator())
        m.addItem(item("Open cards file", #selector(openCards), 0))
        m.addItem(item("Reload cards", #selector(reloadCards), 0))
        m.addItem(item("Reset progress", #selector(resetProgress), 0))
        m.addItem(.separator())
        m.addItem(item("Quit", #selector(quit), 0))
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    func item(_ t: String, _ sel: Selector, _ v: Double, on: Bool = false) -> NSMenuItem {
        let i = NSMenuItem(title: t, action: sel, keyEquivalent: "")
        i.target = self; i.representedObject = v; i.state = on ? .on : .off
        return i
    }
    @objc func setThink(_ s: NSMenuItem) { thinkSeconds = s.representedObject as! Double }
    @objc func setLinger(_ s: NSMenuItem) { lingerSeconds = s.representedObject as! Double }
    @objc func setOpacity(_ s: NSMenuItem) { panel.alphaValue = s.representedObject as! Double }
    @objc func toggleReverse() { reverse.toggle(); showNext() }
    @objc func openCards() { NSWorkspace.shared.open(deck.url) }
    @objc func reloadCards() { deck.reload(); showNext() }
    @objc func resetProgress() { deck.resetProgress(); updateStatus() }
    @objc func quit() { NSApp.terminate(nil) }
}
