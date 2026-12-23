//
//  LiftHaptic.swift
//  Superset
//
//  The tap when a row is picked up. A heavy impact is the strongest of iOS's
//  standard haptics, but dull. This one is at full strength and crisper. Only a
//  tap: adding even a short rumble felt like the phone buzzing.
//

import CoreHaptics
import UIKit

@MainActor
enum LiftHaptic {
    /// 0 is a dull thud, 1 a sharp click.
    private static let sharpness: Float = 0.5

    private static let engine: CHHapticEngine? = {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = try? CHHapticEngine() else { return nil }
        engine.playsHapticsOnly = true
        // Turns itself off when idle; `start` wakes it up again.
        engine.isAutoShutdownEnabled = true
        return engine
    }()

    /// Call when a press starts, so the haptic isn't late.
    static func prepare() {
        engine?.start(completionHandler: nil)
    }

    static func play() {
        do {
            guard let engine else { return }
            let tap = CHHapticEvent(eventType: .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
            ], relativeTime: 0)
            let pattern = try CHHapticPattern(events: [tap], parameters: [])
            try engine.start()
            try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        } catch {
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        }
    }
}
