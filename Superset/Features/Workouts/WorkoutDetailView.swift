//
//  WorkoutDetailView.swift
//  Superset
//
//  A plan's exercises and the Start button. Presented as a sheet.
//

import SwiftData
import SwiftUI

struct WorkoutDetailView: View {
    let workout: Workout
    /// Starting is the caller's job: it has to wait for this sheet to close (ADR 0007).
    let onStart: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isChoosingExercises = false
    @State private var selection = ExerciseSelection()
    @State private var chooserPosition = PagePosition()
    @State private var menu: PopupMenu?
    /// The row showing its swipe buttons.
    @State private var swipedRow: WorkoutExercise.ID?

    var body: some View {
        // The stack is inside the sheet's chrome, so the grabber stays put while
        // the chooser slides in.
        NavigationStack { content }
            .overlay(alignment: .top) {
                WorkoutTopBar(
                    chooser: chooserPosition,
                    isChoosing: isChoosingExercises,
                    canStart: !workout.exercises.isEmpty,
                    canFinish: !selection.exercises.isEmpty,
                    onArrow: { if isChoosingExercises { isChoosingExercises = false } else { dismiss() } },
                    onStart: onStart,
                    onDone: addSelection
                )
            }
            .stackedSheet()
            .popupMenu($menu)
            .sensoryFeedback(trigger: workout.exercises.count) { old, new in
                new < old ? .impact(weight: .medium) : nil
            }
            // Pulling down while choosing would close the workout and lose the ticks.
            .interactiveDismissDisabled(isChoosingExercises)
    }

    private func addSelection() {
        workout.add(selection.exercises)
        workout.modelContext?.saveNow()
        isChoosingExercises = false
    }

    private func openMenu(for row: WorkoutExercise, from source: CGRect) {
        withAnimation(Theme.Motion.base) {
            menu = PopupMenu(source: source, groups: [
                [MenuAction(icon: .remove, title: "Remove") { remove(row) }],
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
            AddExercisesPage(workout: workout, selection: selection, position: chooserPosition)
        }
    }

    private var exerciseList: some View {
        let exercises = workout.orderedExercises

        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(exercises.enumerated()), id: \.element.id) { index, row in
                WorkoutExerciseRow(
                    title: name(of: row),
                    subtitle: Self.summary(of: row.plannedSets),
                    linkAbove: link(after: index - 1, in: exercises),
                    linkBelow: link(after: index, in: exercises),
                    isOpen: Binding { swipedRow == row.id } set: { isOpen in
                        if isOpen { swipedRow = row.id } else if swipedRow == row.id { swipedRow = nil }
                    },
                    onSwipe: { if swipedRow != row.id { swipedRow = nil } },
                    onMore: { openMenu(for: row, from: $0) },
                    // Replacing comes next; for now it only closes the row.
                    onReplace: { swipedRow = nil },
                    onRemove: { remove(row) }
                )
                // Above the next one, so the link's larger target wins over that row.
                .zIndex(Double(exercises.count - index))
                .transition(SlideUpTransition())
            }
            addExercisesRow
                // The height of a superset link, so every row is evenly spaced.
                .padding(.top, exercises.isEmpty ? 0 : Theme.Spacing.lg)
        }
    }

    private func name(of row: WorkoutExercise) -> String { row.exercise?.name ?? "Exercise" }

    private func link(after index: Int, in exercises: [WorkoutExercise]) -> NeighborLink? {
        guard index >= 0, index + 1 < exercises.count else { return nil }
        return NeighborLink(
            isLinked: exercises.isLinked(after: index),
            names: (name(of: exercises[index]), name(of: exercises[index + 1]))
        ) {
            exercises.toggleLink(after: index)
            workout.modelContext?.saveNow()
        }
    }

    private var addExercisesRow: some View {
        Button {
            // Cleared here, not on Done, so the ticks don't vanish while it slides out.
            selection.exercises = []
            isChoosingExercises = true
        } label: {
            ListRow(title: "Add exercises") {
                RowBadge(icon: .add)
            } trailing: {
                RowArrow()
            }
        }
        .buttonStyle(.plain)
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
    let workout: Workout
    let selection: ExerciseSelection
    let position: PagePosition

    var body: some View {
        ExerciseChooser(alreadyAdded: workout.exercises.compactMap(\.exercise), selection: selection)
            .reportsPosition(to: position)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let workout = try! container.mainContext.fetch(FetchDescriptor<Workout>()).first!

    Color.clear
        .sheet(isPresented: .constant(true)) {
            WorkoutDetailView(workout: workout) {}
        }
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
