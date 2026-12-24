//
//  WorkoutsView.swift
//  Superset
//
//  Home screen: a grid of workout plans. Tapping one opens its sheet. A workout in
//  progress opens by itself when the app starts (ADR 0009). While its sheet is closed,
//  a bar at the bottom brings it back.
//

import SwiftData
import SwiftUI

struct WorkoutsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Workout.createdAt) private var workouts: [Workout]

    /// The database knows whether a workout is in progress, so it survives the app
    /// being closed.
    @Query(filter: #Predicate<Session> { $0.endedAt == nil }, sort: \Session.startedAt)
    private var activeSessions: [Session]

    @State private var selected: OpenWorkout?
    /// Set by the sheet's Finish button; acted on once the sheet is gone.
    @State private var sessionToEnd: (session: Session, choice: FinishChoice)?
    @State private var sheetOpenness = SheetOpenness()
    /// Where the running workout's sheet was when it closed. An id, because the exercise
    /// may be removed.
    @State private var lastPage: PersistentIdentifier?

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
                            Button { open(workout) } label: { WorkoutCard(workout: workout, openness: sheetOpenness) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.top, Theme.Spacing.xl)
        }
        .background(Theme.Colors.canvas)
        .safeAreaInset(edge: .bottom, spacing: 0) { inProgressBar }
        .recedes(behind: sheetOpenness)
        .endsRest(of: activeSessions.first, page: lastPage)
        .liveActivity(for: activeSessions.first.map { LiveWorkout($0, page: lastPage) })
        .healthWorkout(since: activeSessions.first?.startedAt)
        // A tap on the Live Activity.
        .onOpenURL { if $0 == WorkoutActivity.url { reopen() } }
        .sheet(item: $selected, onDismiss: sheetClosed) { open in
            WorkoutDetailView(
                workout: open.workout,
                canStart: activeSessions.allSatisfy { $0.workout === open.workout },
                page: open.page,
                onPageChange: { lastPage = $0?.persistentModelID }
            ) { session, choice in
                sessionToEnd = (session, choice)
                selected = nil
            }
            .reportsOpenness(to: sheetOpenness)
        }
        .task {
            guard selected == nil, let session = activeSessions.first, let workout = session.workout else { return }
            selected = OpenWorkout(workout: workout, page: session.current)
        }
    }

    private var inProgressBar: some View {
        ZStack {
            // Gone as soon as the workout is ending, so it doesn't flash behind the sheet.
            if let session = activeSessions.first, sessionToEnd == nil {
                InProgressBar(workout: LiveWorkout(session), onOpen: reopen)
                    .padding(.horizontal, Theme.Spacing.screenMargin)
                    .padding(.vertical, Theme.Spacing.xs)
            }
        }
    }

    /// Back to the running workout, on the page where its sheet was closed.
    private func reopen() {
        guard selected == nil, sessionToEnd == nil,
              let session = activeSessions.first, let workout = session.workout else { return }
        let page = session.exercises.first { $0.persistentModelID == lastPage }
        selected = OpenWorkout(workout: workout, page: page)
    }

    /// Not while the last sheet is still closing: its session is about to end, and a new
    /// sheet would show it while it's being deleted.
    private func open(_ workout: Workout) {
        guard sessionToEnd == nil else { return }
        selected = OpenWorkout(workout: workout)
    }

    /// Ends the session only now, so the sheet doesn't change back to the plan, or show
    /// a deleted session, while it slides away.
    private func sheetClosed() {
        guard let (session, choice) = sessionToEnd else { return }
        // Last, so the bar doesn't come back for a session that's about to end.
        defer { sessionToEnd = nil }
        switch choice {
        case .log: session.finish()
        case .logAndUpdatePlan:
            session.updatePlan()
            session.finish()
        // Takes its exercises and sets along (ADR 0002).
        case .discard: context.delete(session)
        }
        context.saveNow()
    }
}

/// What the sheet shows. `page` travels with the workout: read from a separate
/// @State, the sheet could still see the old value.
private struct OpenWorkout: Identifiable {
    let workout: Workout
    var page: SessionExercise?
    var id: Workout.ID { workout.id }
}

private struct WorkoutCard: View {
    let workout: Workout
    let openness: SheetOpenness

    private var isInProgress: Bool { workout.sessions.contains(where: \.isActive) }

    private var finishedSessions: [Session] {
        workout.sessions.filter { !$0.isActive }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            CountRing(count: finishedSessions.count, isWorking: isInProgress, openness: openness)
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
        if isInProgress {
            Text("In progress")
                .foregroundStyle(Theme.Colors.textPrimary)
        } else if let last = finishedSessions.map(\.startedAt).max() {
            Text(last, format: .relative(presentation: .named))
        } else {
            Text("Not done yet")
        }
    }
}

/// How many times a workout was done, in a ring (the ring fills with a goal later).
private struct CountRing: View {
    let count: Int
    let isWorking: Bool
    let openness: SheetOpenness

    var body: some View {
        Text(count, format: .number)
            .textStyle(.title3)
            .monospacedDigit()
            .foregroundStyle(Theme.Colors.textPrimary)
            .frame(width: 64, height: 64)
            .overlay {
                Circle().strokeBorder(Theme.Colors.accentTrack, lineWidth: 4)
                if isWorking { WorkingRing(isPaused: openness.isFullyOpen) }
            }
            .accessibilityLabel(count == 1 ? "Done once" : "Done \(count) times")
    }
}

#Preview {
    WorkoutsView()
        .modelContainer(PreviewData.makeContainer())
        .preferredColorScheme(.dark)
}
