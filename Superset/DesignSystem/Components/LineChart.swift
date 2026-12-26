//
//  LineChart.swift
//  Superset
//
//  A line through dots, in a card. Touch it and slide to read a dot. It knows nothing about
//  exercises: it gets points, lines and texts.
//

import Charts
import SwiftUI

struct ChartPoint: Identifiable, Equatable {
    let id: Date
    let date: Date
    let value: Double
}

struct LineChart<Card: View>: View {
    /// Oldest first. Ones from before `dates` are only there to lead the line in.
    let points: [ChartPoint]
    let dates: ClosedRange<Date>
    /// From the bottom up, evenly apart.
    let lines: [Double]
    let label: (Double) -> String
    /// Below the chart: the start, the middle and the end.
    let dateLabels: [String]
    /// What to show for the touched dot.
    @ViewBuilder let card: (ChartPoint) -> Card

    @State private var selected: ChartPoint.ID?
    @State private var width: CGFloat = 0
    @State private var hiding: Task<Void, Never>?
    @ScaledMetric(relativeTo: .caption2) private var labelWidth: CGFloat = 48

    private static var inset: CGFloat { Theme.Spacing.md }
    private static var top: CGFloat { Theme.Spacing.xxxl + Theme.Spacing.xs }

    private var plotWidth: CGFloat { max(0, width - 2 * Self.inset - labelWidth) }
    private var visible: [ChartPoint] { points.filter { dates.contains($0.date) } }
    /// Room for thick lines and large dots.
    private var isRoomy: Bool { visible.count <= 24 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.chart)
        let point = visible.first { $0.id == selected }

        VStack(spacing: Theme.Spacing.xl) {
            chart(selected: point)
                .padding(.trailing, labelWidth)
                .background { grid }
            dateRow
                .padding(.trailing, labelWidth)
        }
        .padding(.horizontal, Self.inset)
        .padding(.top, Self.top)
        .padding(.bottom, Theme.Spacing.xs)
        .frame(height: Theme.Size.chart)
        .background(Theme.Colors.surface)
        .clipShape(shape)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .overlay { TouchSurface(onTouch: touch, onEnd: letGo).accessibilityHidden(true) }
        .overlay(alignment: .topLeading) {
            if let point { floatingCard(point) }
        }
        .sensoryFeedback(.selection, trigger: selected) { _, new in new != nil }
        // Another range or metric has other dots.
        .onChange(of: points) { selected = nil }
    }

    // MARK: - Drawing

    private func chart(selected point: ChartPoint?) -> some View {
        let color = point == nil ? Theme.Colors.accent : Theme.Colors.borderStrong

        return Chart {
            if let point {
                RuleMark(x: .value("Date", point.date))
                    .foregroundStyle(Theme.Colors.borderStrong)
                    .lineStyle(StrokeStyle(lineWidth: Theme.Size.border))
                    .accessibilityHidden(true)
            }
            ForEach(points) { point in
                LineMark(x: .value("Date", point.date), y: .value("Value", point.value))
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: isRoomy ? 2 : 1, lineCap: .round, lineJoin: .round))
                    .accessibilityHidden(true)
            }
            ForEach(points) { point in
                PointMark(x: .value("Date", point.date), y: .value("Value", point.value))
                    .foregroundStyle(color)
                    .symbolSize(Self.area(diameter: isRoomy ? 8 : 6))
                    .accessibilityLabel(point.date.formatted(date: .long, time: .omitted))
                    .accessibilityValue(label(point.value))
            }
            if let point {
                PointMark(x: .value("Date", point.date), y: .value("Value", point.value))
                    .foregroundStyle(Theme.Colors.accent)
                    .symbolSize(Self.area(diameter: 12))
                    .accessibilityHidden(true)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartXScale(domain: dates)
        .chartYScale(domain: domain)
        // Under a finger the dot is simply there. Animated, it lags behind and the line flashes.
        .transaction { $0.animation = nil }
    }

    /// Swift Charts sizes dots by their area.
    private static func area(diameter: CGFloat) -> CGFloat { .pi * diameter * diameter / 4 }

    /// Around a single line there's as much room above it as below.
    private var domain: ClosedRange<Double> {
        guard let first = lines.first, let last = lines.last, first < last else {
            return 0...((lines.first ?? 1) * 2)
        }
        return first...last
    }

    private var grid: some View {
        GeometryReader { space in
            ForEach(lines, id: \.self) { line in
                let share = (line - domain.lowerBound) / (domain.upperBound - domain.lowerBound)
                HStack(spacing: 0) {
                    Theme.Colors.separator.frame(height: Theme.Size.border)
                    Text(label(line))
                        .textStyle(.index)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: labelWidth, alignment: .trailing)
                }
                .position(x: space.size.width / 2, y: space.size.height * (1 - share))
            }
        }
        .accessibilityHidden(true)
    }

    private var dateRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(dateLabels.enumerated()), id: \.offset) { index, text in
                if index > 0 { Spacer(minLength: 0) }
                Text(text)
            }
        }
        .textStyle(.index)
        .lineLimit(1)
        .foregroundStyle(Theme.Colors.textSecondary)
        // Holds its place while there's nothing to say.
        .frame(minHeight: Theme.Spacing.md)
        .accessibilityHidden(true)
    }

    private func floatingCard(_ point: ChartPoint) -> some View {
        let size = Theme.Size.menuWidth
        let left = Self.inset + x(of: point) - size / 2
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.menu)

        return card(point)
            // The card slides to the next dot; its texts change at once and travel along.
            .transaction { $0.animation = nil }
            .geometryGroup()
            .padding(Theme.Spacing.md)
            .frame(width: size, alignment: .leading)
            .background(Theme.Colors.surfaceRaised, in: shape)
            .overlay { shape.strokeBorder(Theme.Colors.separator, lineWidth: Theme.Size.border) }
            .shadow(color: Theme.Colors.canvas.opacity(0.6), radius: Theme.Spacing.xl, y: Theme.Spacing.xs)
            // Hangs by its bottom, above the finger and the top line, so it never covers a dot.
            .frame(height: 0, alignment: .bottom)
            .offset(
                x: min(max(left, Self.inset), Self.inset + plotWidth - size),
                y: Self.top - Theme.Spacing.sm
            )
            .allowsHitTesting(false)
            .transition(.opacity)
    }

    // MARK: - Touching

    private func x(of point: ChartPoint) -> CGFloat {
        let length = dates.upperBound.timeIntervalSince(dates.lowerBound)
        return plotWidth * point.date.timeIntervalSince(dates.lowerBound) / length
    }

    private func touch(at finger: CGPoint) {
        hiding?.cancel()
        let nearest = visible.min { abs(x(of: $0) + Self.inset - finger.x) < abs(x(of: $1) + Self.inset - finger.x) }
        guard nearest?.id != selected else { return }
        withAnimation(Theme.Motion.fast) { selected = nearest?.id }
    }

    /// A tap leaves the card up long enough to read.
    private func letGo(wasTap: Bool) {
        hiding = Task {
            if wasTap { try? await Task.sleep(for: .seconds(2)) }
            guard !Task.isCancelled else { return }
            withAnimation(Theme.Motion.base) { selected = nil }
        }
    }
}
