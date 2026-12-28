//
//  WorkoutsView.swift
//  Superset
//
//  Home screen: a grid of workout plans. Tapping one opens it on a panel, holding
//  one lets you drag it to another place or onto the trash. A workout in progress opens by
//  itself when the app starts (ADR 0009). Closed, its panel is a bar at the bottom (ADR 0015).
//

import SwiftData
import SwiftUI

struct WorkoutsView: View {
    /// Shared with whoever else opens a sheet over this page.
    let sheetOpenness: SheetOpenness
    /// Of a sheet on top of a workout.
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

    /// What's on the panel: the workout in progress, also while it's folded into the bar, or
    /// else the plan that's open.
    @State private var main: OpenWorkout?
    @State private var panel: DockPanelMotion
    /// Another plan, looked at during a workout. It goes over the bar.
    @State private var other: OpenWorkout?
    @State private var otherPanel: DockPanelMotion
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
    /// Set by the Finish button; acted on once the panel is gone.
    @State private var sessionToEnd: (session: Session, choice: FinishChoice)?
    @Environment(\.restSetting) private var rest
    /// The page the running workout is on. An id, because the exercise may be removed.
    @State private var lastPage: PersistentIdentifier?

    init(sheetOpenness: SheetOpenness, onSettings: @escaping () -> Void) {
        self.sheetOpenness = sheetOpenness
        self.onSettings = onSettings
        _panel = State(initialValue: DockPanelMotion(openness: sheetOpenness))
        _otherPanel = State(initialValue: DockPanelMotion(openness: sheetOpenness))
    }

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
        // VoiceOver shouldn't read what's behind an open workout.
        .accessibilityHidden(panel.place == .open || otherPanel.place == .open)
        .background {
            DotGlow(source: .top, reach: 320, isPaused: isCovered)
                .background(Theme.Colors.canvas)
                .ignoresSafeArea()
        }
        // Before the inset, so it's always above the bar.
        .overlay(alignment: .bottom) {
            TrashTarget(trash: trash)
                .padding(.bottom, Theme.Spacing.md)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if hasBar {
                Color.clear.frame(height: panel.barHeight + 2 * Theme.Spacing.xs)
            } else {
                UpToday(workouts: workouts, now: now)
            }
        }
        .recedes(behind: sheetOpenness, cover: coverOpenness)
        .endsRest(of: activeSessions.first, page: lastPage)
        .liveActivity(for: activeSessions.first.map { LiveWorkout($0, page: lastPage, countsDown: rest.countsDown) })
        .healthWorkout(since: activeSessions.first?.startedAt)
        // A tap on the Live Activity.
        .onOpenURL { if $0 == WorkoutActivity.url { reopen() } }
        .ignoresSafeArea(.keyboard)
        .overlay { workoutPanel(main, on: panel, onGone: { main = nil }).ignoresSafeArea() }
        .overlay { workoutPanel(other, on: otherPanel, onGone: { other = nil }).ignoresSafeArea() }
        .onChange(of: hasBar) { panel.setDocks(hasBar) }
        .freshSheet(isPresented: $isMakingWorkout) {
            NewWorkoutView().reportsOpenness(to: sheetOpenness)
        }
        .freshSheet(item: $configured, onDismiss: deleteIfConfirmed) { workout in
            WorkoutSettingsView(workout: workout) {
                workoutToDelete = workout
                configured = nil
            }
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
            guard main == nil, let session = activeSessions.first, let workout = session.workout else { return }
            main = OpenWorkout(workout: workout, page: session.current)
            panel.setDocks(true)
            panel.open()
        }
    }

    /// By a workout that's all the way open.
    private var isCovered: Bool {
        [panel, otherPanel].contains { $0.place == .open && $0.isAtRest }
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
        // First off the panel or the bar: showing a deleted workout crashes.
        if main?.workout === workout {
            panel.leave {
                main = nil
                delete(workout)
            }
        } else if other?.workout === workout {
            otherPanel.leave {
                other = nil
                delete(workout)
            }
        } else {
            delete(workout)
        }
    }

    private func delete(_ workout: Workout) {
        workoutToDelete = nil
        context.delete(workout)
        context.saveNow()
    }

    // MARK: - The panel

    /// The running workout has a bar to fold into. Not once it's ending: then it leaves.
    private var hasBar: Bool {
        guard sessionToEnd == nil, let running = activeSessions.first?.workout else { return false }
        return main?.workout === running
    }

    private func workoutPanel(
        _ open: OpenWorkout?, on panel: DockPanelMotion, onGone: @escaping () -> Void
    ) -> some View {
        let isMain = panel === self.panel
        return DockPanel(motion: panel, cover: coverOpenness, barLabel: "\(open?.workout.name ?? ""), in progress") {
            if let open {
                WorkoutDetailView(
                    workout: open.workout,
                    canStart: activeSessions.allSatisfy { $0.workout === open.workout },
                    page: open.page,
                    panel: panel,
                    settingsOpenness: coverOpenness,
                    onPageChange: { if isMain { lastPage = $0?.persistentModelID } },
                    onEnd: end,
                    onDelete: {
                        workoutToDelete = open.workout
                        deleteIfConfirmed()
                    }
                )
                // Another card tapped while the panel is closing. Without this it would keep
                // the state of the first workout, down to its name.
                .id(open.id)
            }
        } bar: {
            if isMain, let session = activeSessions.first {
                InProgressBar(workout: LiveWorkout(session, countsDown: rest.countsDown))
            }
        }
        .onChange(of: panel.isGone) { if panel.isGone { onGone() } }
    }

    /// Back to the running workout, from its Live Activity.
    private func reopen() {
        guard main != nil, sessionToEnd == nil else { return }
        if other != nil { otherPanel.close() }
        panel.open()
    }

    /// Not while the last session is still ending: it's about to be deleted.
    private func open(_ workout: Workout) {
        guard sessionToEnd == nil, workoutToDelete == nil else { return }
        if main?.workout === workout {
            panel.open()
        } else if hasBar {
            other = OpenWorkout(workout: workout)
            otherPanel.open()
        } else {
            main = OpenWorkout(workout: workout)
            panel.open()
        }
    }

    /// Ends the session only once it's out of sight, so the page doesn't change back to the
    /// plan, or show a deleted session, while it slides away.
    private func end(_ session: Session, _ choice: FinishChoice) {
        sessionToEnd = (session, choice)
        panel.leave {
            main = nil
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
            // Last, so the bar doesn't come back for a session that's about to end.
            sessionToEnd = nil
        }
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

/// What a panel shows, and the page it starts on.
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
