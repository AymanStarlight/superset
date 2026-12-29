//
//  Skyline.swift
//  Superset
//
//  The last weeks as towers of small squares, like the ones behind the home screen. A week
//  without a workout is a flat spot. The last tower is this week: gray up to what's there
//  to beat, and it fills with light once the workout is done.
//

import SwiftUI

struct Skyline: View {
    /// From 0 to 1, oldest first. The last one is this week.
    let weeks: [Double]
    /// How high this week's gray tower is.
    let goal: Double
    var size = Size.card
    /// The workout is going on: light keeps running up this week's tower.
    var isWorking = false
    /// While nobody can see it, it shouldn't cost any battery.
    var isPaused = false

    struct Size {
        let rows: Int
        /// The side of a square, and the space to the next one.
        let square: CGFloat
        let gap: CGFloat
        /// Between two weeks.
        var street: CGFloat
        /// The streets get wider until the towers take the whole width.
        var fillsWidth = false

        static let card = Size(rows: 8, square: 4, gap: 2.5, street: 7)
        static let small = Size(rows: 4, square: 2.5, gap: 1.5, street: 4)
        static let large = Size(rows: 11, square: 5.5, gap: 3.5, street: 8, fillsWidth: true)
        /// Squares next to each other in a tower.
        static let across = 2

        var step: CGFloat { square + gap }
        var tower: CGFloat { CGFloat(Self.across) * step - gap }
        var height: CGFloat { CGFloat(rows) * step - gap }
        func width(of weeks: Int) -> CGFloat { CGFloat(weeks) * (tower + street) - street }

        /// From the start of one tower to the next.
        func slot(for weeks: Int, in width: CGFloat) -> CGFloat {
            fillsWidth && weeks > 1 ? (width - tower) / CGFloat(weeks - 1) : tower + street
        }
    }

    @State private var shown: Heights?
    @State private var filling: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // It moves slowly, so 30 frames a second is plenty.
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isWorking || isPaused || reduceMotion)) { context in
            Towers(
                heights: shown ?? Heights(values: weeks), goal: goal, size: size,
                wave: isWorking ? (reduceMotion ? 0.6 : context.date.timeIntervalSinceReferenceDate / 1.6) : nil
            )
        }
        .frame(width: size.fillsWidth ? nil : size.width(of: weeks.count), height: size.height)
        .onChange(of: weeks) { old, new in
            filling?.cancel()
            let isMore = old.count == new.count && (new.last ?? 0) > (old.last ?? 0)
            // A new week began, or something was deleted: nothing to celebrate.
            guard isMore, !reduceMotion else { return shown = nil }
            shown = Heights(values: old)
            filling = Task { await fill(from: old.last ?? 0, to: new) }
        }
    }

    /// Square by square, with a tap for every floor.
    private func fill(from start: Double, to new: [Double]) async {
        // The panel has just slid away. Give the eye a moment to find the card.
        try? await Task.sleep(for: .milliseconds(200))
        guard !Task.isCancelled else { return }
        let floors = max(1, Int(((new.last ?? 0) - start) * Double(size.rows)))
        let floor = 0.075
        withAnimation(.linear(duration: Double(floors) * floor)) { shown = Heights(values: new) }
        for index in 1...floors {
            try? await Task.sleep(for: .seconds(floor))
            guard !Task.isCancelled else { return }
            // Stronger on the way up.
            TapHaptic.snapIn.play(strength: 0.25 + 0.6 * Float(index) / Float(floors))
        }
    }
}

/// Every height at once, so SwiftUI can animate them together.
private nonisolated struct Heights: VectorArithmetic {
    var values: [Double] = []

    static var zero: Heights { Heights() }
    static func + (left: Heights, right: Heights) -> Heights { left.combined(with: right, +) }
    static func - (left: Heights, right: Heights) -> Heights { left.combined(with: right, -) }
    mutating func scale(by factor: Double) { values = values.map { $0 * factor } }
    var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }

    /// `zero` has no values, so a missing one counts as 0.
    private func combined(with other: Heights, _ operation: (Double, Double) -> Double) -> Heights {
        Heights(values: (0..<max(values.count, other.values.count)).map { index in
            operation(
                values.indices.contains(index) ? values[index] : 0,
                other.values.indices.contains(index) ? other.values[index] : 0
            )
        })
    }
}

private struct Towers: View, Animatable {
    var heights: Heights
    let goal: Double
    let size: Skyline.Size
    /// Where the light in this week's tower is. Only the part behind the comma counts.
    let wave: Double?

    var animatableData: Heights {
        get { heights }
        set { heights = newValue }
    }

    var body: some View {
        Canvas { context, area in
            let slot = size.slot(for: heights.values.count, in: area.width)
            for (index, height) in heights.values.enumerated() {
                let isThisWeek = index == heights.values.count - 1
                let x = CGFloat(index) * slot
                // Whole floors for the weeks before, single squares while this one fills.
                let lit = isThisWeek
                    ? Int((height * Double(size.rows * Skyline.Size.across)).rounded())
                    : floors(height) * Skyline.Size.across
                let total = max(lit, Skyline.Size.across, isThisWeek ? floors(wave == nil ? goal : max(goal, 0.5)) * Skyline.Size.across : 0)

                for square in 0..<total {
                    let row = square / Skyline.Size.across, column = square % Skyline.Size.across
                    let rect = CGRect(
                        x: x + CGFloat(column) * size.step, y: size.height - size.square - CGFloat(row) * size.step,
                        width: size.square, height: size.square
                    )
                    let color = if square < lit {
                        // Brightest at the top.
                        Theme.Colors.accent.opacity(brightness(row, of: (lit - 1) / Skyline.Size.across))
                    } else if isThisWeek, let wave {
                        Theme.Colors.accent.opacity(glow(row, of: total / Skyline.Size.across, wave: wave))
                    } else {
                        Theme.Colors.surfaceTop
                    }
                    context.fill(Path(rect), with: .color(color))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func floors(_ height: Double) -> Int {
        height > 0 ? max(1, Int((height * Double(size.rows)).rounded())) : 0
    }

    private func brightness(_ row: Int, of top: Int) -> Double {
        guard top > 0 else { return 1 }
        let share = Double(row) / Double(top)
        return 0.3 + 0.7 * share * share
    }

    /// Runs from the ground to a bit above the top, with a tail behind it.
    private func glow(_ row: Int, of rows: Int, wave: Double) -> Double {
        let front = (wave - wave.rounded(.down)) * Double(rows + 4)
        let behind = front - Double(row)
        return 0.2 + 0.8 * (behind < 0 ? 0 : exp(-behind / 1.6))
    }
}

#Preview {
    @Previewable @State var isDone = false
    let weeks = [0.45, 0.7, 0, 0.85, isDone ? 1 : 0]
    VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
        Skyline(weeks: weeks, goal: 0.85)
        Skyline(weeks: [0.45, 0.7, 0, 0.85, 0.4], goal: 0.85)
        Skyline(weeks: [0.45, 0.7, 0, 0.85, 0], goal: 0.85, isWorking: true)
        Skyline(weeks: [0, 0, 0, 0, 0], goal: 0)
        Skyline(weeks: [0.7, 0, 0.85, 0], goal: 0.85, size: .small)
        Skyline(weeks: [0.3, 0.4, 0, 0.5, 0.45, 0.6, 0.6, 0.7, 0, 0.75, 0.8, 1, 0], goal: 1, size: .large)
        Button("Finish") { isDone.toggle() }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.Colors.surface)
    .preferredColorScheme(.dark)
}
