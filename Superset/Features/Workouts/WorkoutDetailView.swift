//
//  WorkoutDetailView.swift
//  Superset
//
//  A plan's exercises and the Start button. Presented as a sheet. Tapping an
//  exercise pushes a page with its sets.
//

import SwiftData
import SwiftUI

struct WorkoutDetailView: View {
    let workout: Workout
    /// Starting is the caller's job: it has to wait for this sheet to close (ADR 0007).
    /// A set that was checked off to start is passed along.
    let onStart: (Session.SetPlace?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isChoosingExercises = false
    @State private var selection = ExerciseSelection()
    /// The row the chooser is finding a replacement for. nil when adding.
    @State private var rowToReplace: WorkoutExercise?
    @State private var openExercise: WorkoutExercise?
    /// Shared by the pushed pages: only one is ever open.
    @State private var pagePosition = PagePosition()
    @State private var barHasDone = false
    @State private var menus = PopupMenuState()
    @State private var start = StartRequest()
    /// The row showing its swipe buttons.
    @State private var swipedRow: WorkoutExercise.ID?

    var body: some View {
        // The stack is inside the sheet's chrome, so the grabber stays put while
        // the chooser slides in.
        NavigationStack { content }
            .overlay(alignment: .top) {
                WorkoutTopBar(
                    page: pagePosition,
                    isPagePushed: isChoosingExercises || openExercise != nil,
                    hasDone: barHasDone,
                    canStart: !workout.exercises.isEmpty,
                    canFinish: selection.canFinish,
                    onArrow: goBack,
                    onStart: { onStart(nil) },
                    onDone: useSelection
                )
            }
            .stackedSheet()
            .popupMenu($menus.menu)
            .bottomSheet(isPresented: $start.isAsking, onDismiss: startIfConfirmed) {
                StartWorkoutSheet {
                    start.isConfirmed = $0
                    start.isAsking = false
                }
            }
            .sensoryFeedback(trigger: workout.exercises.count) { old, new in
                new < old ? .impact(weight: .medium) : nil
            }
            // Pulling down while choosing would close the workout and lose the ticks.
            .interactiveDismissDisabled(isChoosingExercises)
    }

    private func goBack() {
        if isChoosingExercises {
            isChoosingExercises = false
        } else if openExercise != nil {
            openExercise = nil
        } else {
            dismiss()
        }
    }

    private func open(_ row: WorkoutExercise) {
        barHasDone = false
        openExercise = row
    }

    private func startIfConfirmed() {
        if start.isConfirmed { onStart(start.set) }
        start.isConfirmed = false
    }

    /// Opens the chooser: to add and remove exercises, or to replace the one in `row`.
    private func choose(replacing row: WorkoutExercise? = nil) {
        // Set here, not on Done, so nothing changes while the page slides out.
        selection.start(with: workout.orderedExercises.compactMap(\.exercise), replacing: row?.exercise)
        rowToReplace = row
        swipedRow = nil
        barHasDone = true
        isChoosingExercises = true
    }

    private func useSelection() {
        if let rowToReplace {
            guard let exercise = selection.exercises.first else { return }
            workout.replace(rowToReplace, with: exercise)
        } else {
            workout.setExercises(selection.exercises)
        }
        workout.modelContext?.saveNow()
        isChoosingExercises = false
    }

    private func openMenu(for row: WorkoutExercise, from source: CGRect) {
        withAnimation(Theme.Motion.base) {
            menus.menu = PopupMenu(source: source, actions: [
                MenuAction(icon: .replace, title: "Replace") { choose(replacing: row) },
                MenuAction(icon: .remove, title: "Remove") { remove(row) },
            ])
        }
    }

    private func remove(_ row: WorkoutExercise) {
        withAnimation(Theme.Motion.slow) { workout.remove(row) }
        workout.modelContext?.saveNow()
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
                header
                exerciseList
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xxl)
        }
        // Touching anything else closes an open row.
        .onScrollPhaseChange { _, phase in if phase == .interacting { swipedRow = nil } }
        .simultaneousGesture(TapGesture().onEnded { swipedRow = nil })
        .leavesRoomForTopBar()
        .containerBackground(Theme.Colors.canvas, for: .navigation)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .allowsSwipeBack()
        .navigationDestination(isPresented: $isChoosingExercises) {
            AddExercisesPage(selection: selection, position: pagePosition)
        }
        .navigationDestination(item: $openExercise) { row in
            PlannedExercisePage(row: row, position: pagePosition, menus: menus, start: start)
        }
    }

    private var exerciseList: some View {
        // Every row includes the half links around it, "Add exercises" too, so
        // its background is the same height everywhere. Here we take back the extra.
        let halfLink = Theme.Spacing.lg / 2

        return VStack(alignment: .leading, spacing: 0) {
            WorkoutExerciseList(
                workout: workout,
                swipedRow: $swipedRow,
                onOpen: open,
                onMore: openMenu,
                onReplace: { choose(replacing: $0) },
                onRemove: remove
            )
            // A picked-up row passes over "Add exercises".
            .zIndex(1)
            addExercisesRow(halfLink: halfLink)
        }
        .padding(.vertical, -halfLink)
    }

    private func addExercisesRow(halfLink: CGFloat) -> some View {
        Button {
            choose()
        } label: {
            ListRow(title: "Add exercises") {
                RowBadge(icon: .add)
            } trailing: {
                RowArrow()
            }
            .padding(.vertical, halfLink)
            .contentShape(.rect)
        }
        .buttonStyle(RowButtonStyle())
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(workout.name)
                .textStyle(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(workout.exercises.isEmpty
                 ? "Set up this workout by adding some exercises to it"
                 : exerciseCount)
                .textStyle(.caption)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
    }

    private var exerciseCount: String {
        workout.exercises.count == 1 ? "1 exercise" : "\(workout.exercises.count) exercises"
    }

    /// "1 warm-up · 2 sets · 1 drop"
    static func summary(of kinds: [SetKind]) -> String {
        let parts: [(SetKind, String, String)] = [
            (.warmup, "warm-up", "warm-ups"),
            (.normal, "set", "sets"),
            (.drop, "drop", "drops"),
        ]
        return parts.compactMap { kind, one, many in
            let count = kinds.count { $0 == kind }
            guard count > 0 else { return nil }
            return "\(count) \(count == 1 ? one : many)"
        }
        .joined(separator: " · ")
    }
}

/// The chooser, wired to a workout. A view of its own on purpose: SwiftUI rebuilds
/// a navigation destination on every update, and a chooser made right there gets a
/// new array and closure each time. That counts as a change and triggers the next
/// update, which froze the app. This only holds the same three objects, so it stays equal.
private struct AddExercisesPage: View {
    let selection: ExerciseSelection
    let position: PagePosition

    var body: some View {
        ExerciseChooser(selection: selection)
            .reportsPosition(to: position)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let workout = try! container.mainContext.fetch(FetchDescriptor<Workout>()).first!

    Color.clear
        .sheet(isPresented: .constant(true)) {
            WorkoutDetailView(workout: workout) { _ in }
        }
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
