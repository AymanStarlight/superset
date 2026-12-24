//
//  TapHaptic.swift
//  Superset
//
//  Our strongest taps. A heavy impact is the strongest of iOS's standard haptics, but
//  dull. These differ in sharpness, and are at full strength unless asked otherwise.
//  Only taps: adding even a short rumble felt like the phone buzzing.
//

import CoreHaptics
import UIKit

@MainActor
enum TapHaptic: Float {
    // The sharpness: 0 is a dull thud, 1 a sharp click.
    /// A row is picked up.
    case lift = 0.5
    /// A pull is far enough.
    case snapIn = 0.7
    /// And no longer is.
    case snapOut = 0.1

    private static let engine: CHHapticEngine? = {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = try? CHHapticEngine() else { return nil }
        engine.playsHapticsOnly = true
        // Turns itself off when idle; `start` wakes it up again.
        engine.isAutoShutdownEnabled = true
        return engine
    }()

    /// Call when a press or drag starts, so the haptic isn't late.
    static func prepare() {
        engine?.start(completionHandler: nil)
    }

    /// `strength` goes from 0 to 1.
    func play(strength: Float = 1) {
        do {
            guard let engine = Self.engine else { return }
            let tap = CHHapticEvent(eventType: .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: strength),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: rawValue),
            ], relativeTime: 0)
            let pattern = try CHHapticPattern(events: [tap], parameters: [])
            try engine.start()
            try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        } catch {
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: CGFloat(strength))
        }
    }
}
