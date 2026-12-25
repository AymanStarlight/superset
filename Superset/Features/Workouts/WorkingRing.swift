//
//  WorkingRing.swift
//  Superset
//
//  Around the number on a workout's card while it's in progress: the same disc and thin
//  ring an exercise has, with the well-known spinner on the ring. A solid line draws the
//  circle, then its tail runs after it and erases it again. All of it slowly turns, so it
//  never stands still.
//

import SwiftUI

struct WorkingRing: View {
    /// While nobody can see it, it shouldn't cost any battery.
    let isPaused: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let lineWidth: CGFloat = 2
    /// Seconds to draw and erase the circle once.
    private let period = 3.2
    /// Seconds for the slow turn underneath.
    private let turn = 8.0
    /// How much of the circle the line covers. Never all of it: closed, it would look done.
    private let shortest = 0.03
    private let longest = 0.88

    var body: some View {
        ZStack {
            Circle().fill(Theme.Colors.surfaceRaised).padding(Theme.Spacing.xxs)
            Circle().strokeBorder(Theme.Colors.borderSubtle, lineWidth: lineWidth)
            spinner
        }
        .accessibilityHidden(true)
    }

    private var spinner: some View {
        TimelineView(.animation(paused: isPaused || reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let progress = (time / period).truncatingRemainder(dividingBy: 1)
            // The head goes round in the first half, the tail in the second.
            let head = eased(progress * 2)
            let tail = eased(progress * 2 - 1)
            let length = shortest + (longest - shortest) * (head - tail)
            let angle = tail + (time / turn).truncatingRemainder(dividingBy: 1)

            Circle()
                .inset(by: lineWidth / 2)
                .trim(from: 0, to: reduceMotion ? 0.75 : length)
                .stroke(Theme.Colors.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                // A circle is drawn from three o'clock; turned so it starts at the top.
                .rotationEffect(.degrees((reduceMotion ? 0 : angle * 360) - 90))
        }
    }

    /// From 0 to 1, slow at both ends. Stays at 0 before and at 1 after.
    private func eased(_ value: Double) -> Double {
        let x = min(max(value, 0), 1)
        return x * x * (3 - 2 * x)
    }
}

#Preview {
    WorkingRing(isPaused: false)
        .frame(width: 64, height: 64)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.surface)
}
