//
//  WorkoutCard.swift
//  Superset
//
//  A workout on the home screen: tap it to open it, hold it to move or delete it, pull its
//  bottom corner to change its size.
//

import SwiftData
import SwiftUI

/// What a card shows. A copy, because the card is still on screen while it fades out, and
/// by then its workout has been deleted.
struct WorkoutCardContent {
    let name: String
    let effort: WeeklyEffort
    /// For VoiceOver, which can't see the towers.
    let spoken: String
    let detail: String
    let isInProgress: Bool
    let size: CardSize
    /// The month each week ends in, where a new one begins.
    let months: [Int: String]

    init(_ workout: Workout, effort: WeeklyEffort, now: Date) {
        let finished = workout.sessions.filter { !$0.isActive }
        name = workout.name
        isInProgress = workout.isInProgress
        self.effort = effort
        size = workout.cardSize
        months = size == .large ? Self.months(weeks: effort.weeks.count, now: now) : [:]
        let rhythm = workout.rhythm(now: now)
        spoken = Self.spoken(rhythm, count: finished.count)
        detail = if isInProgress {
            "In progress"
        } else if let schedule = workout.schedule {
            // Only the large card has room for it. One time isn't in a row yet.
            if size == .large, let streak = rhythm?.streak, streak > 1 {
                "\(schedule.text()) · \(streak) in a row"
            } else {
                schedule.text()
            }
        } else if let last = finished.map(\.startedAt).max() {
            last.formatted(.relative(presentation: .named))
        } else {
            "Not done yet"
        }
    }

    private static func months(weeks: Int, now: Date, calendar: Calendar = .current) -> [Int: String] {
        let ends = (0..<weeks).compactMap { index -> Date? in
            let day = calendar.date(byAdding: .weekOfYear, value: index - weeks + 1, to: now) ?? now
            // The end is the first moment of the next week.
            return calendar.dateInterval(of: .weekOfYear, for: day)?.end.addingTimeInterval(-1)
        }
        var months: [Int: String] = [:]
        for (index, end) in ends.enumerated() {
            let isNew = index == 0 || !calendar.isDate(end, equalTo: ends[index - 1], toGranularity: .month)
            if isNew { months[index] = end.formatted(.dateTime.month(.abbreviated)) }
        }
        // The first month is often almost over, and its name would run into the next.
        if months[1] != nil || months[2] != nil { months[0] = nil }
        return months
    }

    private static func spoken(_ rhythm: Rhythm?, count: Int) -> String {
        guard let rhythm else { return count == 1 ? "Done once" : "Done \(count) times" }
        let next = rhythm.isUp ? "up now" : "next \(rhythm.nextTurn.formatted(.dateTime.weekday(.wide).day().month(.wide)))"
        return "Streak of \(rhythm.streak), \(next)"
    }
}

struct WorkoutCard: View {
    let content: WorkoutCardContent
    let openness: SheetOpenness
    let isLifted: Bool
    let scrollsNearEdge: () -> Bool
    let onLift: (LiftPhase) -> Void
    let onOpen: () -> Void
    let onSettings: () -> Void
    let onResize: (CardSize) -> Void

    /// Besides the square one, which is as high as it's wide. `text` is 1 at the normal text size.
    static func height(of size: CardSize, text: CGFloat) -> CGFloat {
        switch size {
        case .slim: max(76, 32 + 44 * text)
        case .square, .large: 168 + 62 * text
        }
    }

    var body: some View {
        // Not a `Group`: that would give every size a card of its own, and they'd fade into each
        // other. Now one card grows, and only what's on it changes.
        ZStack(alignment: .topLeading) {
            switch content.size {
            case .slim: slim.modifier(CardPage())
            case .square: square.modifier(CardPage())
            case .large: large.modifier(CardPage())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.Colors.surface)
        .homeCard(
            settingsTop: settingsTop, name: content.name, hint: "Opens the workout", isLifted: isLifted,
            scrollsNearEdge: scrollsNearEdge, onLift: onLift, onOpen: onOpen, onSettings: onSettings,
            size: content.size, onResize: onResize
        )
    }

    private var settingsTop: CGFloat {
        switch content.size {
        case .slim: (Self.height(of: .slim, text: 1) - Theme.Size.iconButton) / 2
        case .square: Theme.Spacing.xxs
        case .large: Theme.Spacing.sm
        }
    }

    private var square: some View {
        // No spacing around the spacer: on a 375 pt phone a name on two lines only just fits.
        VStack(alignment: .leading, spacing: 0) {
            skyline(.card)
            Spacer(minLength: 0)
            names(lines: 2)
        }
    }

    private var slim: some View {
        HStack(spacing: Theme.Spacing.sm) {
            names(lines: 1)
            Spacer(minLength: 0)
            skyline(.card)
        }
        .frame(maxHeight: .infinity)
        .padding(.vertical, -Theme.Spacing.xxs)
        .padding(.trailing, besideSettings)
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 0) {
            names(lines: 1).padding(.trailing, besideSettings)
            Spacer(minLength: 0)
            skyline(.large)
            MonthNames(months: content.months, weeks: content.effort.weeks.count)
                .padding(.top, Theme.Spacing.xs)
        }
    }

    private let besideSettings = Theme.Size.iconButton - Theme.Spacing.xxs

    private func skyline(_ size: Skyline.Size) -> some View {
        Skyline(
            weeks: content.effort.weeks, goal: content.effort.goal, size: size,
            isWorking: content.isInProgress, isPaused: openness.isFullyOpen
        )
        .accessibilityElement()
        .accessibilityLabel(content.spoken)
    }

    private func names(lines: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(content.name)
                .textStyle(.bodyStrong)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(lines)
            Text(content.detail)
                .textStyle(.caption)
                .foregroundStyle(content.isInProgress ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

/// What's on a card in one size. The old one is gone before the new one comes, because two
/// texts on top of each other can't be read.
private struct CardPage: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(Theme.Spacing.cardPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .transition(.asymmetric(
                insertion: .opacity.animation(Theme.Motion.fast.delay(0.1)),
                removal: .opacity.animation(.linear(duration: 0.08))
            ))
    }
}

/// Each under the week in which it begins.
private struct MonthNames: View {
    let months: [Int: String]
    let weeks: Int

    var body: some View {
        Text(" ")
            .frame(maxWidth: .infinity)
            .overlay {
                GeometryReader { proxy in
                    let slot = Skyline.Size.large.slot(for: weeks, in: proxy.size.width)
                    ForEach(months.sorted { $0.key < $1.key }, id: \.key) { week, name in
                        // The last week has no room on its right.
                        let isLast = week == weeks - 1
                        Text(name)
                            .fixedSize()
                            .frame(width: isLast ? proxy.size.width : nil, alignment: .trailing)
                            .offset(x: isLast ? 0 : CGFloat(week) * slot)
                    }
                }
            }
            .textStyle(.caption)
            .foregroundStyle(Theme.Colors.textTertiary)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityHidden(true)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let names = ["Back", "Push day", "Upper body and shoulders", "Four weeks to stronger shoulders", "Legs"]
    let sizes: [CardSize] = [.large, .square, .square, .slim, .slim]
    let workouts = zip(names, sizes).map { name, size in
        let workout = Workout(name: name)
        let _ = container.mainContext.insert(workout)
        let _ = workout.cardSize = size
        let _ = workout.schedule = .every(days: 7)
        return workout
    }
    let weeks: [[Double]] = [
        [0.3, 0.4, 0, 0.5, 0.45, 0.6, 0.6, 0.7, 0, 0.75, 0.8, 1, 0], [0.45, 0.6, 0.75, 1, 0],
        [0.5, 0, 0.7, 0.85, 1], [0.4, 0.9, 0, 0.6, 0.35], [0, 0, 0, 0, 0],
    ]

    ScrollView {
        ReorderableGrid(
            items: workouts, columns: 2, aspect: 1,
            span: { $0.cardSize == .square ? .cell : .row(height: WorkoutCard.height(of: $0.cardSize, text: 1)) }, onMove: { _ in }
        ) { workout, isLifted, onLift in
            let index = workouts.firstIndex { $0 === workout } ?? 0
            WorkoutCard(
                content: WorkoutCardContent(workout, effort: WeeklyEffort(preview: weeks[index]), now: .now),
                openness: SheetOpenness(), isLifted: isLifted, scrollsNearEdge: { false },
                onLift: onLift, onOpen: {}, onSettings: {}, onResize: { _ in }
            )
        }
        .padding(Theme.Spacing.screenMargin)
    }
    .background(Theme.Colors.canvas)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
