//
//  DotGlow.swift
//  Superset
//
//  A glow made of tiny squares. They breathe, and every six seconds a pulse of light
//  runs outward through them. Goes behind other things, anywhere.
//

import SwiftUI

struct DotGlow: View {
    /// Where the light comes from.
    var source = UnitPoint.center
    /// How far it gets, in points.
    var reach: CGFloat = 240
    /// While it's covered, so it doesn't use the battery for nothing.
    var isPaused = false

    @State private var start = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { proxy in
            // It moves slowly, so 30 frames a second is plenty.
            TimelineView(.animation(minimumInterval: 1 / 30, paused: isPaused || reduceMotion)) { context in
                Rectangle().colorEffect(ShaderLibrary.dotGlow(
                    .float2(source.x * proxy.size.width, source.y * proxy.size.height),
                    .float(reach),
                    .float(reduceMotion ? 0 : context.date.timeIntervalSince(start)),
                    .float(reduceMotion ? 0 : 1),
                    .float(displayScale),
                    .color(Theme.Colors.glow), .color(Theme.Colors.accent)
                ))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview("From the top") {
    DotGlow(source: .top, reach: 320)
        .ignoresSafeArea()
        .background(Theme.Colors.canvas)
}

#Preview("From the middle") {
    DotGlow()
        .ignoresSafeArea()
        .background(Theme.Colors.canvas)
}
