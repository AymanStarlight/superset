//
//  WorkoutExerciseList.swift
//  Superset
//
//  The exercises in a plan. Hold one to pick it up and drag it to a new place.
//

import SwiftData
import SwiftUI

struct WorkoutExerciseList: View {
    let workout: Workout
    /// The row showing its swipe buttons.
    @Binding var swipedRow: WorkoutExercise.ID?
    let onMore: (WorkoutExercise, CGRect) -> Void
    let onReplace: (WorkoutExercise) -> Void
    let onRemove: (WorkoutExercise) -> Void

    @State private var heights: [WorkoutExercise.ID: CGFloat] = [:]
    /// Where everything is during a drag, until the row has settled in its slot.
    @State private var drag: ReorderDrag<WorkoutExercise.ID>?
    /// The row that looks picked up. Fades a moment longer than `drag`.
    @State private var lifted: WorkoutExercise.ID?

    var body: some View {
        let exercises = workout.orderedExercises
        // The order on screen. Links follow it, so they show what a drop would give.
        let shown = inDropOrder(exercises)

        VStack(alignment: .leading, spacing: 0) {
            ForEach(exercises) { row in
                exerciseRow(row, in: shown)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[row.id] = $0 }
                    .modifier(RowPlacement(drag: drag, id: row.id))
                    .zIndex(layer(of: row, in: exercises))
                    .transition(SlideUpTransition())
            }
        }
        .background(alignment: .top) { slot }
        // A tap for every place it passes. Lighter than picking it up.
        .sensoryFeedback(.impact(weight: .medium), trigger: drag?.destination) { old, new in old != nil && new != nil }
    }

    private func inDropOrder(_ exercises: [WorkoutExercise]) -> [WorkoutExercise] {
        guard let drag else { return exercises }
        return drag.order.compactMap { id in exercises.first { $0.id == id } }
    }

    /// Above the next one, so the link's larger target wins over that row.
    private func layer(of row: WorkoutExercise, in exercises: [WorkoutExercise]) -> Double {
        let index = exercises.firstIndex { $0 === row } ?? 0
        return Double(lifted == row.id ? exercises.count + 1 : exercises.count - index)
    }

    private func exerciseRow(_ row: WorkoutExercise, in shown: [WorkoutExercise]) -> some View {
        let place = shown.firstIndex { $0 === row } ?? 0

        return WorkoutExerciseRow(
            title: name(of: row),
            subtitle: WorkoutDetailView.summary(of: row.plannedSets),
            linkAbove: link(after: place - 1, in: shown),
            linkBelow: link(after: place, in: shown),
            isLifted: lifted == row.id,
            isOpen: Binding { swipedRow == row.id } set: { isOpen in
                if isOpen { swipedRow = row.id } else if swipedRow == row.id { swipedRow = nil }
            },
            onSwipe: { if swipedRow != row.id { swipedRow = nil } },
            onLift: { follow($0, of: row) },
            onMoveUp: place > 0 ? { move(row, to: place - 1) } : nil,
            onMoveDown: place < shown.count - 1 ? { move(row, to: place + 1) } : nil,
            onMore: { onMore(row, $0) },
            onReplace: { onReplace(row) },
            onRemove: { onRemove(row) }
        )
    }

    /// Where the row will land.
    @ViewBuilder private var slot: some View {
        if let drag {
            RoundedRectangle(cornerRadius: Theme.Radius.control)
                .fill(Theme.Colors.inset)
                .frame(height: drag.height - 2 * Theme.Spacing.xxs)
                .padding(.horizontal, Theme.Spacing.xs - Theme.Spacing.screenMargin)
                .offset(y: drag.slotTop + Theme.Spacing.xxs)
                .animation(Theme.Motion.base, value: drag.slotTop)
                .transition(.identity)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Reordering

    private func follow(_ phase: LiftPhase, of row: WorkoutExercise) {
        switch phase {
        case .lifted:
            // The previous row may still be settling.
            guard drag == nil else { return }
            let ids = workout.orderedExercises.map(\.id)
            swipedRow = nil
            drag = ReorderDrag(id: row.id, ids: ids, heights: ids.compactMap { heights[$0] })
            lifted = drag?.id
            if lifted != nil { LiftHaptic.play() }
        case .moved(let distance):
            if drag?.id == row.id { drag?.translation = distance }
        case .dropped:
            if drag?.id == row.id { settle(row) }
        }
    }

    private func settle(_ row: WorkoutExercise) {
        withAnimation(Theme.Motion.base) {
            drag?.translation = drag?.settledTranslation ?? 0
        } completion: {
            guard let destination = drag?.destination else { return }
            // Everything already looks right. Swap the shifts for the real order
            // in one go, without animating.
            var instantly = Transaction()
            instantly.disablesAnimations = true
            withTransaction(instantly) {
                workout.move(row, to: destination)
                drag = nil
            }
            workout.modelContext?.saveNow()
            withAnimation(Theme.Motion.fast) { lifted = nil }
        }
    }

    private func move(_ row: WorkoutExercise, to index: Int) {
        withAnimation(Theme.Motion.base) { workout.move(row, to: index) }
        workout.modelContext?.saveNow()
    }

    // MARK: - Links

    private func name(of row: WorkoutExercise) -> String { row.exercise?.name ?? "Exercise" }

    /// nil at the ends of the list and on both sides of a picked-up row.
    private func link(after index: Int, in exercises: [WorkoutExercise]) -> NeighborLink? {
        guard index >= 0, index + 1 < exercises.count else { return nil }
        let pair = (exercises[index], exercises[index + 1])
        guard lifted == nil || (pair.0.id != lifted && pair.1.id != lifted) else { return nil }
        return NeighborLink(
            isLinked: exercises.isLinked(after: index),
            names: (name(of: pair.0), name(of: pair.1))
        ) {
            guard drag == nil else { return }
            exercises.toggleLink(after: index)
            workout.modelContext?.saveNow()
        }
    }
}

/// The dragged row follows the finger; the others slide out of its way.
private struct RowPlacement<ID: Hashable>: ViewModifier {
    let drag: ReorderDrag<ID>?
    let id: ID

    func body(content: Content) -> some View {
        let shift = drag?.shift(of: id) ?? 0
        let translation = drag?.id == id ? drag?.translation ?? 0 : 0
        content
            .offset(y: shift)
            .animation(Theme.Motion.base, value: shift)
            .offset(y: translation)
    }
}

#Preview {
    @Previewable @State var swipedRow: WorkoutExercise.ID?
    let container = PreviewData.makeContainer()
    let workout = try! container.mainContext.fetch(FetchDescriptor<Workout>()).first!

    ScrollView {
        WorkoutExerciseList(
            workout: workout, swipedRow: $swipedRow, onMore: { _, _ in }, onReplace: { _ in }, onRemove: { _ in }
        )
        .padding(Theme.Spacing.screenMargin)
    }
    .background(Theme.Colors.canvas)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
