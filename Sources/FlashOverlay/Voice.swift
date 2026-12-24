import AVFoundation

/// Reads text aloud, then calls back. Exactly one callback is ever waiting. Main thread only.
final class Voice: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    private let synth = AVSpeechSynthesizer()
    private var speaking: AVSpeechUtterance?
    private var then: (() -> Void)?
    var volume: Float = 0.9

    var isOn = true {
        didSet {
            guard !isOn, let waiting = then else { return }
            // Muted halfway through a card: carry on as if it had been read.
            stop()
            waiting()
        }
    }

    override init() {
        super.init()
        synth.delegate = self
    }

    func say(_ text: String, then: @escaping () -> Void) {
        stop()
        guard isOn else { then(); return }
        // Quizlet cards mark a gap with a run of underscores.
        let u = AVSpeechUtterance(string: text.replacingOccurrences(of: "_{2,}", with: " blank ", options: .regularExpression))
        u.rate = 0.5
        u.volume = volume
        speaking = u
        self.then = then
        synth.speak(u)
    }

    func stop() {
        speaking = nil
        then = nil
        synth.stopSpeaking(at: .immediate)
    }

    // A stopped utterance still reports back, sometimes after the next one has begun. Only the current
    // one may move the cards on; listening to the old one used to leave the overlay stuck on a card.
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        DispatchQueue.main.async { [self] in
            guard u === speaking else { return }
            let next = then
            speaking = nil
            then = nil
            next?()
        }
    }
}
