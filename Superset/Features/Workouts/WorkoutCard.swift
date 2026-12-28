//
//  WorkoutCard.swift
//  Superset
//
//  A workout on the home screen: tap it to open it, hold it to move or delete it.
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

    /// How many weeks a card has room for.
    static let weeks = 5

    init(_ workout: Workout, effort: WeeklyEffort, now: Date) {
        let finished = workout.sessions.filter { !$0.isActive }
        name = workout.name
        isInProgress = workout.isInProgress
        self.effort = effort
        spoken = Self.spoken(workout.rhythm(now: now), count: finished.count)
        detail = if isInProgress {
            "In progress"
        } else if let schedule = workout.schedule {
            schedule.text()
        } else if let last = finished.map(\.startedAt).max() {
            last.formatted(.relative(presentation: .named))
        } else {
            "Not done yet"
        }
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

    var body: some View {
        // No spacing around the spacer: on a 375 pt phone a name on two lines only just fits.
        VStack(alignment: .leading, spacing: 0) {
            Skyline(
                weeks: content.effort.weeks, goal: content.effort.goal,
                isWorking: content.isInProgress, isPaused: openness.isFullyOpen
            )
            .accessibilityElement()
            .accessibilityLabel(content.spoken)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(content.name)
                    .textStyle(.bodyStrong)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(2)
                Text(content.detail)
                    .textStyle(.caption)
                    .foregroundStyle(content.isInProgress ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(Theme.Spacing.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Theme.Colors.surface)
        .homeCard(
            settingsTop: Theme.Spacing.xxs, name: content.name, hint: "Opens the workout",
            isLifted: isLifted, scrollsNearEdge: scrollsNearEdge, onLift: onLift, onOpen: onOpen, onSettings: onSettings
        )
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let workouts = ["Push day", "Upper body and shoulders", "Legs", "Core"].map { name in
        let workout = Workout(name: name)
        let _ = container.mainContext.insert(workout)
        return workout
    }
    let weeks: [[Double]] = [[0.45, 0.6, 0.75, 1, 0], [0.5, 0, 0.7, 0.85, 1], [0, 0, 0, 0, 0], [0.4, 0.9, 0, 0.6, 0.35]]

    LazyVGrid(columns: Array(repeating: GridItem(spacing: Theme.Spacing.gridGap), count: 2), spacing: Theme.Spacing.gridGap) {
        ForEach(0..<4, id: \.self) { index in
            WorkoutCard(
                content: WorkoutCardContent(workouts[index], effort: WeeklyEffort(preview: weeks[index]), now: .now),
                openness: SheetOpenness(), isLifted: false, scrollsNearEdge: { false },
                onLift: { _ in }, onOpen: {}, onSettings: {}
            )
            .aspectRatio(1, contentMode: .fit)
        }
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
