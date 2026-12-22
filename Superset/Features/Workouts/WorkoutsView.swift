//
//  WorkoutsView.swift
//  Superset
//
//  Home screen: a grid of workout plans. Tapping one opens its detail sheet.
//

import SwiftData
import SwiftUI

struct WorkoutsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Workout.createdAt) private var workouts: [Workout]

    @State private var selected: Workout?
    /// Set by the detail sheet's Start button; acted on once the sheet is gone.
    @State private var workoutToStart: Workout?
    @State private var sheetOpenness = SheetOpenness()

    private let columns = [
        GridItem(.flexible(), spacing: Theme.Spacing.gridGap),
        GridItem(.flexible(), spacing: Theme.Spacing.gridGap),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                Text("Workouts")
                    .textStyle(.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                if workouts.isEmpty {
                    Text("No workouts yet.")
                        .textStyle(.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                } else {
                    LazyVGrid(columns: columns, spacing: Theme.Spacing.gridGap) {
                        ForEach(workouts) { workout in
                            Button { selected = workout } label: { WorkoutCard(workout: workout) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.top, Theme.Spacing.xl)
        }
        .background(Theme.Colors.canvas)
        .recedes(behind: sheetOpenness)
        .sheet(item: $selected, onDismiss: startPendingWorkout) { workout in
            WorkoutDetailView(workout: workout) {
                workoutToStart = workout
                selected = nil
            }
            .reportsOpenness(to: sheetOpenness)
        }
    }

    /// SwiftUI can't show the session's full-screen cover while this sheet is
    /// still up, so the session starts only after the sheet has closed (ADR 0007).
    private func startPendingWorkout() {
        guard let workout = workoutToStart else { return }
        workoutToStart = nil
        _ = Session.start(from: workout, in: context)
        // Autosave runs on its own schedule; a crash right after Start would
        // otherwise lose the session. Starting a workout is worth saving now.
        do {
            try context.save()
        } catch {
            assertionFailure("Saving the new session failed: \(error)")
        }
    }
}

private struct WorkoutCard: View {
    let workout: Workout

    private var finishedSessions: [Session] {
        workout.sessions.filter { !$0.isActive }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            CountRing(count: finishedSessions.count)
            Spacer(minLength: Theme.Spacing.md)
            Text(workout.name)
                .textStyle(.title3)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(2)
            lastDone
                .textStyle(.body)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
        }
        .padding(Theme.Spacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .aspectRatio(1, contentMode: .fit)
        .background(Theme.Colors.surface, in: .rect(cornerRadius: Theme.Radius.card))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card)
                .strokeBorder(Theme.Colors.borderSubtle, lineWidth: Theme.Size.border)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the workout")
    }

    @ViewBuilder private var lastDone: some View {
        if let last = finishedSessions.map(\.startedAt).max() {
            Text(last, format: .relative(presentation: .named))
        } else {
            Text("Not done yet")
        }
    }
}

/// How many times a workout was done, in a ring (the ring fills with a goal later).
private struct CountRing: View {
    let count: Int

    var body: some View {
        Text(count, format: .number)
            .textStyle(.title3)
            .monospacedDigit()
            .foregroundStyle(Theme.Colors.textPrimary)
            .frame(width: 64, height: 64)
            .overlay {
                Circle().strokeBorder(Theme.Colors.accentTrack, lineWidth: 4)
            }
            .accessibilityLabel(count == 1 ? "Done once" : "Done \(count) times")
    }
}

#Preview {
    WorkoutsView()
        .modelContainer(PreviewData.makeContainer())
        .preferredColorScheme(.dark)
}
