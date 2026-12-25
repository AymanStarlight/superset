//
//  RestRumble.swift
//  Superset
//
//  What the end of a rest feels like: a tap with every beep of `RestSound`, then a rumble.
//  iOS only allows that while the app is in front. Anywhere else, like locked in a pocket,
//  the phone's plain vibration takes over: one strength, one length, but it gets through.
//

import AudioToolbox
import CoreHaptics
import UIKit

enum RestRumble {
    private static var engine: CHHapticEngine?
    private static var player: (any CHHapticAdvancedPatternPlayer)?

    /// Whether it takes care of the end of the rest.
    static var isPlaying: Bool { player != nil }

    /// On the same clock as the sound: the taps come 3, 2 and 1 seconds before the end.
    static func pattern() throws -> CHHapticPattern {
        let taps = [0, 1, 2].flatMap { second in
            [
                // The hit, and a short hum as long as the beep. A hit alone is easy to miss.
                CHHapticEvent(eventType: .hapticTransient, strength: 1, sharpness: 0.7, at: second),
                CHHapticEvent(eventType: .hapticContinuous, strength: 0.7, sharpness: 0.5, at: second, for: 0.11),
            ]
        }
        // Deeper, longer and at full strength.
        let end = [
            CHHapticEvent(eventType: .hapticTransient, strength: 1, sharpness: 1, at: RestSound.lead),
            CHHapticEvent(eventType: .hapticContinuous, strength: 1, sharpness: 0.3, at: RestSound.lead, for: 0.6),
        ]
        return try CHHapticPattern(events: taps + end, parameters: [])
    }

    /// Waits for the last seconds of a rest and plays them. Cancelling it before the end also
    /// stops the taps.
    static func countDown(to end: Date) async {
        async let taps: Void = tap(until: end)
        await vibrate(until: end)
        await taps
    }

    /// Looks again at every beep where the app is, because the phone can be locked in the
    /// middle of it.
    private static func vibrate(until end: Date) async {
        for left in [3.0, 2, 1, 0] {
            let wait = end.timeIntervalSinceNow - left
            // Coming in late, it skips what has passed.
            guard wait > -0.1 else { continue }
            do {
                try await Task.sleep(for: .seconds(max(0, wait)), tolerance: .zero)
            } catch {
                // The end of the rest also cancels this. The last one should still come then.
                guard left == 0, end.timeIntervalSinceNow < 0.1 else { return }
            }
            guard UIApplication.shared.applicationState == .background else { continue }
            if left > 0 {
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            } else {
                // Two in a row, so the end feels different. The second has to wait for the
                // first: iOS ignores a vibration during another one.
                AudioServicesPlaySystemSoundWithCompletion(kSystemSoundID_Vibrate) { @Sendable in
                    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                }
            }
        }
    }

    private static func tap(until end: Date) async {
        let start = end.timeIntervalSinceNow - RestSound.lead - 0.5
        guard (try? await Task.sleep(for: .seconds(max(0, start)), tolerance: .zero)) != nil else { return }
        await play(until: end)
        do {
            try await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
        } catch {
            // The end of the rest also cancels this. The rumble should go on then.
            if end.timeIntervalSinceNow > 0.1 { stop() }
        }
    }

    private static func stop() {
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
        engine?.stop()
        engine = nil
    }

    private static func play(until end: Date) async {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        stop()
        // Without it the timer still works, so a failure isn't worth interrupting for.
        do {
            // A new one every time: iOS shuts an engine down whenever the app leaves the screen.
            let engine = try CHHapticEngine()
            engine.playsHapticsOnly = true
            try await engine.start()
            guard !Task.isCancelled, end.timeIntervalSinceNow > 0 else { return try await engine.stop() }

            let player = try engine.makeAdvancedPlayer(with: pattern())
            let wait = end.timeIntervalSinceNow - RestSound.lead
            // Coming in late, it skips the taps that have passed.
            if wait < 0 { try player.seek(toOffset: -wait) }
            try player.start(atTime: engine.currentTime + max(0, wait))
            self.engine = engine
            self.player = player

            Task {
                try? await Task.sleep(for: .seconds(end.timeIntervalSinceNow + 1))
                // Not if another one has started meanwhile.
                if self.engine === engine { stop() }
            }
        } catch {}
    }
}

private extension CHHapticEvent {
    convenience init(
        eventType: EventType, strength: Float, sharpness: Float, at time: TimeInterval, for duration: TimeInterval = 0
    ) {
        self.init(eventType: eventType, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: strength),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
        ], relativeTime: time, duration: duration)
    }
}
