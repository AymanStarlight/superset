//
//  WorkoutsView.swift
//  Superset
//
//  Home screen: a grid of workout plans. Tapping one opens its sheet, holding one lets
//  you drag it to another place or onto the trash. A workout in
//  progress opens by itself when the app starts (ADR 0009). While its sheet is closed,
//  a bar at the bottom brings it back.
//

import SwiftData
import SwiftUI

struct WorkoutsView: View {
    /// Shared with whoever else opens a sheet over this page.
    let sheetOpenness: SheetOpenness
    /// Of a sheet on top of the workout's sheet.
    @State private var coverOpenness = SheetOpenness()
    /// The settings are another feature, so the app's root opens them (ADR 0005).
    let onSettings: () -> Void

    @Environment(\.modelContext) private var context
    @Query private var allWorkouts: [Workout]
    /// Sorted here, not by the query: that one updates a moment later, and a card that was
    /// just dropped would jump back for a frame.
    private var workouts: [Workout] { allWorkouts.sorted(using: Workout.homeOrder) }

    /// The database knows whether a workout is in progress, so it survives the app
    /// being closed.
    @Query(filter: #Predicate<Session> { $0.endedAt == nil }, sort: \Session.startedAt)
    private var activeSessions: [Session]

    @State private var selected: OpenWorkout?
    @State private var isMakingWorkout = false
    /// Its settings are open.
    @State private var configured: Workout?
    @State private var trash = TrashDrop()
    /// Dropped on the trash; asks before anything happens.
    @State private var discarded: Workout?
    /// Confirmed. Carried out once every sheet that shows it is gone.
    @State private var workoutToDelete: Workout?
    /// Streaks and cooldowns count from here. Moves on when the app comes back or the day changes.
    @State private var now = Date.now
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Set by the sheet's Finish button; acted on once the sheet is gone.
    @State private var sessionToEnd: (session: Session, choice: FinishChoice)?
    @Environment(\.restSetting) private var rest
    /// Where the running workout's sheet was when it closed. An id, because the exercise
    /// may be removed.
    @State private var lastPage: PersistentIdentifier?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                HStack(spacing: Theme.Spacing.md) {
                    Text("Workouts")
                        .textStyle(.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    CircleIconButton(icon: .settings, label: "Settings", action: onSettings)
                    CircleIconButton(icon: .add, label: "New workout") { isMakingWorkout = true }
                }

                if workouts.isEmpty {
                    Text("No workouts yet. Tap + to make one.")
                        .textStyle(.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                } else {
                    grid
                }
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.top, Theme.Spacing.xl)
        }
        .background(Theme.Colors.canvas)
        // Before the inset, so it's always above the bar.
        .overlay(alignment: .bottom) {
            TrashTarget(trash: trash)
                .padding(.bottom, Theme.Spacing.md)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if activeSessions.isEmpty { UpToday(workouts: workouts, now: now) } else { inProgressBar }
        }
        .recedes(behind: sheetOpenness, cover: coverOpenness)
        .endsRest(of: activeSessions.first, page: lastPage)
        .liveActivity(for: activeSessions.first.map { LiveWorkout($0, page: lastPage, countsDown: rest.countsDown) })
        .healthWorkout(since: activeSessions.first?.startedAt)
        // A tap on the Live Activity.
        .onOpenURL { if $0 == WorkoutActivity.url { reopen() } }
        .sheet(item: $selected, onDismiss: sheetClosed) { open in
            WorkoutDetailView(
                workout: open.workout,
                canStart: activeSessions.allSatisfy { $0.workout === open.workout },
                page: open.page,
                settingsOpenness: coverOpenness,
                onPageChange: { lastPage = $0?.persistentModelID },
                onEnd: { session, choice in
                    sessionToEnd = (session, choice)
                    selected = nil
                },
                onDelete: {
                    workoutToDelete = open.workout
                    selected = nil
                }
            )
            // Tapping another card while the sheet is closing reuses that sheet. Without this
            // it would keep the state of the first workout, down to its name.
            .id(open.id)
            .reportsOpenness(to: sheetOpenness)
        }
        .sheet(isPresented: $isMakingWorkout) {
            NewWorkoutView().reportsOpenness(to: sheetOpenness)
        }
        .sheet(item: $configured, onDismiss: deleteIfConfirmed) { workout in
            WorkoutSettingsView(workout: workout) {
                workoutToDelete = workout
                configured = nil
            }
            .id(workout.id)
            .reportsOpenness(to: sheetOpenness)
        }
        .bottomSheet(item: $discarded, onDismiss: deleteIfConfirmed) { workout in
            DeleteWorkoutSheet(name: workout.name, isInProgress: workout.isInProgress) { deletes in
                workoutToDelete = deletes ? workout : nil
                discarded = nil
            }
        }
        .onChange(of: scenePhase) { if scenePhase == .active { now = .now } }
        .task {
            let newDays = NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map { _ in () }
            for await _ in newDays { now = .now }
        }
        .task {
            guard selected == nil, let session = activeSessions.first, let workout = session.workout else { return }
            selected = OpenWorkout(workout: workout, page: session.current)
        }
    }

    private var grid: some View {
        // Side by side, unless the text is so large that a name wouldn't fit.
        let isStacked = typeSize.isAccessibilitySize
        let workouts = workouts

        return ReorderableGrid(
            items: workouts, columns: isStacked ? 1 : 2, aspect: isStacked ? 1.8 : 1,
            onPickUp: trash.show,
            isOutside: trash.follow,
            onMove: setOrder,
            onDrop: { workout in
                trash.hide()
                if let workout { discarded = workout }
            }
        ) { workout, isLifted, onLift in
            WorkoutCard(
                content: WorkoutCardContent(workout, now: now), openness: sheetOpenness,
                isLifted: isLifted, scrollsNearEdge: { !trash.isOver }, onLift: onLift, onOpen: { open(workout) }, onSettings: { configured = workout }
            )
            // VoiceOver can't drag.
            .accessibilityActions {
                if let index = workouts.firstIndex(of: workout) {
                    if index > 0 { Button("Move earlier") { swap(index, index - 1) } }
                    if index < workouts.count - 1 { Button("Move later") { swap(index, index + 1) } }
                }
                Button("Delete") { discarded = workout }
            }
        }
    }

    private func setOrder(_ ids: [Workout.ID]) {
        let workouts = workouts
        Workout.setOrder(ids.compactMap { id in workouts.first { $0.id == id } })
        context.saveNow()
    }

    private func swap(_ index: Int, _ other: Int) {
        var ids = workouts.map(\.id)
        ids.swapAt(index, other)
        withAnimation(Theme.Motion.base) { setOrder(ids) }
    }

    /// Its sessions stay (ADR 0002).
    private func deleteIfConfirmed() {
        guard let workout = workoutToDelete else { return }
        workoutToDelete = nil
        context.delete(workout)
        context.saveNow()
    }

    private var inProgressBar: some View {
        ZStack {
            // Gone as soon as the workout is ending, so it doesn't flash behind the sheet.
            if let session = activeSessions.first, sessionToEnd == nil {
                InProgressBar(workout: LiveWorkout(session, countsDown: rest.countsDown), onOpen: reopen)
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
        deleteIfConfirmed()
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
        now = .now
    }
}

/// Which workouts it's time for. Nothing when there are none, so it's never a nag.
private struct UpToday: View {
    let workouts: [Workout]
    let now: Date

    var body: some View {
        let names = workouts.filter { $0.rhythm(now: now)?.isUp == true }.map { Text($0.name).fontWeight(.semibold) }
        Group {
            switch names.count {
            case 0: EmptyView()
            case 1: Text("\(names[0]) is up today")
            case 2: Text("\(names[0]) and \(names[1]) are up today")
            default: Text("\(names.count) workouts are up today")
            }
        }
        .textStyle(.caption)
        .foregroundStyle(Theme.Colors.textPrimary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.vertical, Theme.Spacing.md)
        .background(Theme.Colors.canvas)
    }
}

/// What the sheet shows. `page` travels with the workout: read from a separate
/// @State, the sheet could still see the old value.
private struct OpenWorkout: Identifiable {
    let workout: Workout
    var page: SessionExercise?
    var id: Workout.ID { workout.id }
}

#Preview {
    WorkoutsView(sheetOpenness: SheetOpenness()) {}
        .modelContainer(PreviewData.makeContainer())
        .preferredColorScheme(.dark)
}
