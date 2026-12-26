//
//  ExerciseProgressPage.swift
//  Superset
//
//  How an exercise went over time: the best set of every day, on a chart.
//

import SwiftData
import SwiftUI

struct ExerciseProgressPage: View {
    let exercise: Exercise

    /// The last choices, for every exercise.
    @AppStorage("progress.metric") private var chosenMetric = ProgressMetric.heaviest
    @AppStorage("progress.range") private var range = ProgressRange.month
    @Environment(PopupMenuState.self) private var menus
    @Environment(\.weightUnit) private var unit
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let hasWeight = exercise.isLoggedWithWeight
        let metric = hasWeight ? chosenMetric : .mostReps
        let points = exercise.progress(metric)
        let now = Date.now
        let start = range.start(first: points.first?.date, now: now)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PageTitle(title: exercise.name, subtitle: subtitle(points, since: start))
                    .padding(.bottom, Theme.Spacing.xxxl)
                choices(metric, hasWeight: hasWeight)
                    .padding(.horizontal, Theme.Spacing.xs)
                    .padding(.bottom, Theme.Spacing.xl + Theme.Spacing.xxs)
                chart(points, metric, from: start, to: now)
                    // Its texts have a fixed place, so they stop growing before they'd overlap.
                    // Set from outside: the chart also measures its label column with it.
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xxxl)
        }
    }

    private func subtitle(_ points: [ProgressPoint], since start: Date) -> String {
        if points.isEmpty { return "No logs yet" }
        let count = points.count { $0.date >= start }
        let logs = count == 0 ? "No logs" : count == 1 ? "1 log" : "\(count) logs"
        return switch range {
        case .month: "\(logs) in the last month"
        case .threeMonths: "\(logs) in the last 3 months"
        case .year: "\(logs) in the last year"
        case .all: "\(logs) so far"
        }
    }

    private func choices(_ metric: ProgressMetric, hasWeight: Bool) -> some View {
        // Side by side, large texts would be cut off.
        let layout = textSize > .xLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: Theme.Spacing.sm))

        return layout {
            if hasWeight {
                DropdownPill(label: "Show", title: metric.name, actions: ProgressMetric.choices.map { choice in
                    MenuAction(title: choice.name, isOn: choice == metric) { chosenMetric = choice }
                }, menus: menus)
            } else {
                // Without weight there's nothing else to show.
                Text(metric.name)
                    .textStyle(.label)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            DropdownPill(label: "Period", title: range.name, actions: ProgressRange.allCases.map { choice in
                MenuAction(title: choice.name, isOn: choice == range) { range = choice }
            }, menus: menus)
        }
    }

    // MARK: - The chart

    private func chart(_ points: [ProgressPoint], _ metric: ProgressMetric, from start: Date, to now: Date) -> some View {
        let isReps = metric == .mostReps
        // One from before the start, so the line comes in from the side.
        let leadIn = points.last { $0.date < start }
        let shown = [leadIn].compactMap(\.self) + points.filter { $0.date >= start }
        let plotted = shown.map { point in
            ChartPoint(
                id: point.day, date: point.date, value: isReps ? point.value : unit.exactValue(fromKg: point.value)
            )
        }

        return LineChart(
            points: plotted,
            dates: start...now,
            lines: ProgressScale.lines(for: plotted.map(\.value), smallestStep: isReps ? 2 : 5),
            label: { "\(Int($0)) \(isReps ? "reps" : unit.rawValue)" },
            dateLabels: points.isEmpty ? [] : [
                shortDate(start, from: start, to: now), shortDate(start + now.timeIntervalSince(start) / 2, from: start, to: now), "Today",
            ]
        ) { plottedPoint in
            ProgressCard(metric: metric, value: plottedPoint.value, reps: points.first { $0.day == plottedPoint.id }?.reps, date: plottedPoint.date)
        }
    }

    /// "26 Sep", or "Sep 2025" when more than a year is on the chart.
    private func shortDate(_ date: Date, from start: Date, to now: Date) -> String {
        let isLong = now.timeIntervalSince(start) > 370 * 86_400
        return date.formatted(isLong ? .verbatim("\(month: .abbreviated) \(year: .defaultDigits)") : .verbatim("\(day: .defaultDigits) \(month: .abbreviated)"))
    }
}

private extension FormatStyle where Self == Date.VerbatimFormatStyle {
    /// The app is in English, whatever the phone's region is.
    static func verbatim(_ format: Date.FormatString) -> Date.VerbatimFormatStyle {
        Date.VerbatimFormatStyle(format: format, locale: Locale(identifier: "en_US_POSIX"), timeZone: .current, calendar: .current)
    }
}

/// What the touched dot says.
private struct ProgressCard: View {
    let metric: ProgressMetric
    let value: Double
    let reps: Int?
    let date: Date

    @Environment(\.weightUnit) private var unit

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                Text(number).textStyle(.title2)
                Text(metric == .mostReps ? (value == 1 ? "rep" : "reps") : unit.rawValue).textStyle(.body)
            }
            Text(explanation).textStyle(.caption)
            Text(date.formatted(.verbatim(
                "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits) · \(weekday: .wide) \(day: .defaultDigits) \(month: .wide)"
            )) + year)
                .textStyle(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .foregroundStyle(Theme.Colors.textPrimary)
    }

    /// An estimate gets one decimal. What was lifted is shown as it was logged.
    private var number: String {
        let decimals = metric == .oneRepMax ? 1 : 2
        return value.formatted(.number.precision(.fractionLength(0...decimals)).locale(Locale(identifier: "en_US_POSIX")))
    }

    private var explanation: String {
        switch metric {
        case .heaviest: reps.map { "Heaviest weight for \($0 == 1 ? "1 rep" : "\($0) reps")" } ?? "Heaviest weight"
        case .oneRepMax: "Theoretical max for 1 rep"
        case .mostReps: "Most reps in one set"
        }
    }

    private var year: String {
        Calendar.current.isDate(date, equalTo: .now, toGranularity: .year) ? "" : date.formatted(.verbatim(" \(year: .defaultDigits)"))
    }
}

// MARK: - Previews

private struct ProgressPreview: View {
    var count = 48
    var hasWeight = true
    @State private var menus = PopupMenuState()
    @Environment(\.modelContext) private var context
    @State private var exercise = Exercise(name: "Bench press")

    var body: some View {
        ExerciseProgressPage(exercise: exercise)
            .leavesRoomForTopBar()
            .background(Theme.Colors.canvas)
            .environment(menus)
            .popupMenu(Bindable(menus).menu)
            .onAppear {
                context.insert(exercise)
                PreviewData.logProgress(of: exercise, times: count, hasWeight: hasWeight, in: context)
            }
    }
}

#Preview("A year") {
    let choices = UserDefaults(suiteName: "preview")
    choices?.set(ProgressRange.all.rawValue, forKey: "progress.range")
    return ProgressPreview().modelContainer(PreviewData.makeContainer()).preferredColorScheme(.dark)
        .defaultAppStorage(choices ?? .standard)
}

#Preview("A few") {
    ProgressPreview(count: 9).modelContainer(PreviewData.makeContainer()).preferredColorScheme(.dark)
}

#Preview("Nothing yet") {
    ProgressPreview(count: 0).modelContainer(PreviewData.makeContainer()).preferredColorScheme(.dark)
}

#Preview("Only reps") {
    ProgressPreview(count: 1, hasWeight: false).modelContainer(PreviewData.makeContainer()).preferredColorScheme(.dark)
}
