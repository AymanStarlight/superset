//
//  WorkoutCard.swift
//  Superset
//
//  A workout on the home screen: tap it to open it, hold it to move or delete it.
//

import SwiftUI

/// What a card shows. A copy, because the card is still on screen while it fades out, and
/// by then its workout has been deleted.
struct WorkoutCardContent {
    let name: String
    let count: Int
    let rhythm: Rhythm?
    let detail: String
    let isInProgress: Bool

    init(_ workout: Workout, now: Date) {
        let finished = workout.sessions.filter { !$0.isActive }
        name = workout.name
        isInProgress = workout.isInProgress
        rhythm = workout.rhythm(now: now)
        count = rhythm?.streak ?? finished.count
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
            CountRing(
                count: content.count, rhythm: content.rhythm,
                isWorking: content.isInProgress, openness: openness
            )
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
            // Its icon ends up in line with the ring.
            settingsTop: Theme.Spacing.lg, name: content.name, hint: "Opens the workout",
            isLifted: isLifted, scrollsNearEdge: scrollsNearEdge, onLift: onLift, onOpen: onOpen, onSettings: onSettings
        )
    }
}

/// With a schedule: the streak, in a ring that's full after a workout and runs out until
/// it's time again. Without one: how many times it was done.
private struct CountRing: View {
    let count: Int
    let rhythm: Rhythm?
    let isWorking: Bool
    let openness: SheetOpenness

    var body: some View {
        Text(count, format: .number)
            .textStyle(.title3)
            .monospacedDigit()
            .foregroundStyle(Theme.Colors.textPrimary)
            .frame(width: 64, height: 64)
            // Behind the number, because the one in progress has a disc.
            .background {
                if isWorking {
                    WorkingRing(isPaused: openness.isFullyOpen)
                } else {
                    Circle().strokeBorder(Theme.Colors.accentTrack, lineWidth: 4)
                    if let rhythm, rhythm.cooldown > 0 {
                        // Empties clockwise from the top.
                        Circle()
                            .inset(by: 2)
                            .trim(from: 1 - rhythm.cooldown, to: 1)
                            .stroke(Theme.Colors.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                }
            }
            .accessibilityLabel(spoken)
    }
}

extension CountRing {
    private var spoken: String {
        guard let rhythm else { return count == 1 ? "Done once" : "Done \(count) times" }
        let next = rhythm.isUp ? "up now" : "next \(rhythm.nextTurn.formatted(.dateTime.weekday(.wide).day().month(.wide)))"
        return "Streak of \(count), \(next)"
    }
}
