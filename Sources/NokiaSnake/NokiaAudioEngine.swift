import AVFoundation
import Foundation

/// Real-time monophonic square-wave piezo synthesizer mimicking the classic Nokia 3310 buzzer.
///
/// Synthesizes PCM audio buffers on demand with `AVAudioEngine` so the app needs zero bundled
/// `.wav` or `.mp3` assets and degrades gracefully if no audio output device is available.
@MainActor
final class NokiaAudioEngine {
    /// A single monophonic note or silence inside a synthesized buzzer sequence.
    struct Tone {
        /// Pitch in Hertz (`0` produces silence / a rest).
        let frequency: Double
        /// Note length in seconds.
        let duration: Double
        /// Linear output amplitude in `0.0...1.0`.
        let gain: Float

        init(_ frequency: Double, duration: Double, gain: Float = 0.16) {
            self.frequency = frequency
            self.duration = duration
            self.gain = gain
        }
    }

    /// Global mute switch mirrored from user preferences.
    var isEnabled: Bool = true

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private var isEngineStarted = false

    /// Configures a 44.1 kHz mono `AVAudioEngine` graph without starting the hardware until needed.
    init() {
        self.format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        engine.attach(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.85
    }

    /// Lazily starts the underlying `AVAudioEngine`, returning `false` if audio output is unavailable.
    private func ensureStarted() -> Bool {
        if isEngineStarted && engine.isRunning {
            return true
        }
        do {
            try engine.start()
            isEngineStarted = true
            return true
        } catch {
            return false
        }
    }

    /// Crisp ascending 2-tone chime played when starting a new game.
    func playStart() {
        playSequence([
            Tone(880, duration: 0.055, gain: 0.14),
            Tone(0, duration: 0.015),
            Tone(1174.66, duration: 0.085, gain: 0.16)
        ])
    }

    /// Short upward chirp played upon eating a regular food pellet.
    func playEat() {
        playSequence([
            Tone(1318.51, duration: 0.038, gain: 0.15),
            Tone(1760.00, duration: 0.048, gain: 0.16)
        ])
    }

    /// Quick double-beep alerting the player that a timed bonus critter has appeared.
    func playBonusSpawn() {
        playSequence([
            Tone(987.77, duration: 0.04, gain: 0.12),
            Tone(0, duration: 0.02),
            Tone(1479.98, duration: 0.05, gain: 0.13)
        ])
    }

    /// Four-note ascending E-major arpeggio played when capturing a bonus critter.
    func playEatBonus() {
        playSequence([
            Tone(1318.51, duration: 0.045, gain: 0.16),
            Tone(1661.22, duration: 0.045, gain: 0.16),
            Tone(1975.53, duration: 0.045, gain: 0.16),
            Tone(2637.02, duration: 0.095, gain: 0.18)
        ])
    }

    /// Classic descending three-note buzz played on wall or self-collision.
    func playGameOver() {
        playSequence([
            Tone(659.25, duration: 0.09, gain: 0.18),
            Tone(0, duration: 0.025),
            Tone(523.25, duration: 0.09, gain: 0.18),
            Tone(0, duration: 0.025),
            Tone(392.00, duration: 0.18, gain: 0.18)
        ])
    }

    /// Celebratory monophonic ringtone-inspired fanfare played when setting a new high score.
    func playNewHighScore() {
        playSequence([
            Tone(1318.51, duration: 0.07, gain: 0.16),
            Tone(1174.66, duration: 0.07, gain: 0.15),
            Tone(739.99, duration: 0.12, gain: 0.16),
            Tone(830.61, duration: 0.12, gain: 0.16),
            Tone(1108.73, duration: 0.07, gain: 0.16),
            Tone(987.77, duration: 0.07, gain: 0.15),
            Tone(587.33, duration: 0.12, gain: 0.16),
            Tone(659.25, duration: 0.12, gain: 0.16),
            Tone(987.77, duration: 0.07, gain: 0.16),
            Tone(880.00, duration: 0.07, gain: 0.15),
            Tone(554.37, duration: 0.12, gain: 0.16),
            Tone(659.25, duration: 0.12, gain: 0.16),
            Tone(880.00, duration: 0.24, gain: 0.18)
        ])
    }

    /// Subtle 14 ms tactile piezo blip for menu navigation and keypad taps.
    func playKeyClick() {
        playSequence([
            Tone(1950.0, duration: 0.014, gain: 0.05)
        ], interruptCurrent: false)
    }

    /// Synthesizes and schedules `tones` onto the `AVAudioPlayerNode`.
    ///
    /// - Parameters:
    ///   - tones: Ordered sequence of notes and rests.
    ///   - interruptCurrent: When `true`, cancels any currently playing sound so gameplay cues stay snappy.
    private func playSequence(_ tones: [Tone], interruptCurrent: Bool = true) {
        guard isEnabled else { return }
        guard ensureStarted() else { return }
        guard let buffer = synthesizeBuffer(tones: tones) else { return }

        if interruptCurrent && playerNode.isPlaying {
            playerNode.stop()
        }
        playerNode.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !playerNode.isPlaying {
            playerNode.play()
        }
    }

    /// Renders a sequence of ``Tone`` values into a single mono floating-point PCM buffer.
    ///
    /// Uses an 82% square / 18% sine blend with a 3 ms linear attack/release envelope to reproduce
    /// piezo speaker harmonics without introducing harsh DC click artifacts.
    private func synthesizeBuffer(tones: [Tone]) -> AVAudioPCMBuffer? {
        let sampleRate = format.sampleRate
        let totalFrames = tones.reduce(0) { $0 + Int($1.duration * sampleRate) }
        guard totalFrames > 0 else { return nil }

        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: AVAudioFrameCount(totalFrames)
        ) else {
            return nil
        }
        buffer.frameLength = AVAudioFrameCount(totalFrames)
        guard let channel = buffer.floatChannelData?[0] else { return nil }

        var offset = 0
        for tone in tones {
            let count = Int(tone.duration * sampleRate)
            // Short fade-in/out prevents audible pops at note boundaries.
            let fadeSamples = min(Int(0.003 * sampleRate), count / 3)
            for i in 0..<count {
                if tone.frequency <= 0 {
                    channel[offset + i] = 0
                } else {
                    let t = Double(i) / sampleRate
                    let phase = sin(2.0 * .pi * tone.frequency * t)
                    let square: Float = phase >= 0 ? 1.0 : -1.0
                    let piezo = square * 0.82 + Float(phase) * 0.18

                    var env: Float = 1.0
                    if i < fadeSamples {
                        env = Float(i) / Float(max(fadeSamples, 1))
                    } else if i > count - fadeSamples {
                        env = Float(count - i) / Float(max(fadeSamples, 1))
                    }
                    channel[offset + i] = piezo * tone.gain * env
                }
            }
            offset += count
        }

        return buffer
    }
}
