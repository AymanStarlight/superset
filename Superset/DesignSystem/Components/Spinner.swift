//
//  Spinner.swift
//  Superset
//
//  Shows that something is going on. A solid line draws a circle, then its tail runs after
//  it and erases it again. All of it slowly turns, so it never stands still.
//

import SwiftUI

struct Spinner: View {
    var lineWidth: CGFloat = 2
    /// Seconds to draw and erase the circle once.
    var period = 3.2
    /// When it began, for one that has to start with an empty circle.
    var start = Date(timeIntervalSinceReferenceDate: 0)
    /// While nobody can see it, it shouldn't cost any battery.
    var isPaused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Seconds for the slow turn underneath.
    private let turn = 8.0
    /// How much of the circle the line covers. Never all of it: closed, it would look done.
    private let shortest = 0.03
    private let longest = 0.88

    var body: some View {
        TimelineView(.animation(paused: isPaused || reduceMotion)) { context in
            let time = max(0, context.date.timeIntervalSince(start))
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
        .accessibilityHidden(true)
    }

    /// From 0 to 1, slow at both ends. Stays at 0 before and at 1 after.
    private func eased(_ value: Double) -> Double {
        let x = min(max(value, 0), 1)
        return x * x * (3 - 2 * x)
    }
}

#Preview {
    Spinner()
        .frame(width: 64, height: 64)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.surface)
}
