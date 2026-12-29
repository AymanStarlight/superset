//
//  PocketGlow.swift
//  Superset
//
//  Light in small squares that comes up from the bottom, out of whatever lies in front.
//  It breathes slowly. The shader is in DotGlow.metal.
//

import SwiftUI

struct PocketGlow: View, Animatable {
    /// 0 is dim, 1 is as bright as it gets.
    var strength: Double = 0
    /// While it's covered, so it doesn't use the battery for nothing.
    var isPaused = false

    @State private var start = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    /// Makes `strength` go through every value in between, instead of jumping.
    var animatableData: Double {
        get { strength }
        set { strength = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            // It moves slowly, so 30 frames a second is plenty.
            TimelineView(.animation(minimumInterval: 1 / 30, paused: isPaused || reduceMotion)) { context in
                Rectangle().colorEffect(ShaderLibrary.pocketGlow(
                    .float2(proxy.size),
                    .float(reduceMotion ? 0 : context.date.timeIntervalSince(start)),
                    .float(strength),
                    .float(displayScale),
                    .color(Theme.Colors.glow), .color(Theme.Colors.accent)
                ))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview {
    VStack(spacing: Theme.Spacing.xxl) {
        ForEach([0, 0.5, 1], id: \.self) { PocketGlow(strength: $0).frame(width: 165, height: 66) }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
