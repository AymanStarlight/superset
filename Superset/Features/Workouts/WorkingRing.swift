//
//  WorkingRing.swift
//  Superset
//
//  The ring on a workout's card while it's in progress: a comet that keeps going round.
//  It surges and glides instead of turning evenly, and its tail grows as it speeds up.
//

import SwiftUI

struct WorkingRing: View {
    /// While nobody can see it, it shouldn't cost any battery.
    let isPaused: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let lineWidth: CGFloat = 4
    /// Seconds per round.
    private let period = 2.4

    var body: some View {
        TimelineView(.animation(paused: isPaused || reduceMotion)) { context in
            // Standing still, it's a half ring that starts at the top.
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate / period
            let phase = time.truncatingRemainder(dividingBy: 1) * 2 * .pi
            // The sine runs ahead of an even turn and falls back, once per round. Its
            // slope, the cosine, is the extra speed; the tail follows that.
            let head = Angle(radians: phase + 0.7 * sin(phase))
            let tail = reduceMotion ? 0.5 : 0.45 + 0.2 * cos(phase)

            ZStack {
                Circle()
                    .inset(by: lineWidth / 2)
                    .trim(from: 1 - tail, to: 1)
                    .stroke(
                        AngularGradient(
                            stops: [
                                .init(color: Theme.Colors.accent.opacity(0), location: 1 - tail),
                                .init(color: Theme.Colors.accent, location: 1 - tail * 0.35),
                            ],
                            center: .center
                        ),
                        lineWidth: lineWidth
                    )
                // Rounds off the head. A round line cap would also round the faded tail.
                Circle()
                    .fill(Theme.Colors.accent)
                    .frame(width: lineWidth, height: lineWidth)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            // Drawn from three o'clock; turned so it starts at the top.
            .rotationEffect(head - .degrees(90))
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    WorkingRing(isPaused: false)
        .frame(width: 64, height: 64)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.surface)
}
