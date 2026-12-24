//
//  WorkoutExerciseList.swift
//  Superset
//
//  The exercises in a plan or a session. Hold one to pick it up and drag it to a new place.
//

import SwiftData
import SwiftUI

struct WorkoutExerciseList<Container: ExerciseContainer>: View {
    typealias Row = Container.Row

    let container: Container
    let subtitle: (Row) -> String
    /// How much of an exercise is done, from 0 to 1.
    var progress: (Row) -> Double = { _ in 0 }
    /// The row showing its swipe buttons.
    @Binding var swipedRow: Row.ID?
    let onOpen: (Row) -> Void
    let onMore: (Row, CGRect) -> Void
    let onReplace: (Row) -> Void
    let onRemove: (Row) -> Void

    var body: some View {
        ReorderableList(items: container.orderedExercises, onPickUp: { swipedRow = nil }, onMove: finishMove) { row, context in
            exerciseRow(row, in: context)
        }
    }

    private func exerciseRow(_ row: Row, in context: ReorderContext<Row>) -> some View {
        // Links follow the order on screen, so they show what a drop would give.
        let place = context.shown.firstIndex { $0 === row } ?? 0

        return WorkoutExerciseRow(
            title: name(of: row),
            subtitle: subtitle(row),
            progress: progress(row),
            linkAbove: link(after: place - 1, in: context),
            linkBelow: link(after: place, in: context),
            isLifted: context.lifted == row.id,
            isOpen: Binding { swipedRow == row.id } set: { isOpen in
                if isOpen { swipedRow = row.id } else if swipedRow == row.id { swipedRow = nil }
            },
            onSwipe: { if swipedRow != row.id { swipedRow = nil } },
            onLift: context.onLift,
            onMoveUp: place > 0 ? { move(row, to: place - 1) } : nil,
            onMoveDown: place < context.shown.count - 1 ? { move(row, to: place + 1) } : nil,
            onOpen: { onOpen(row) },
            onMore: { onMore(row, $0) },
            onReplace: { onReplace(row) },
            onRemove: { onRemove(row) }
        )
    }

    private func finishMove(_ id: Row.ID, order: [Row.ID]) {
        guard let row = container.exercises.first(where: { $0.id == id }), let index = order.firstIndex(of: id) else { return }
        container.move(row, to: index)
        container.modelContext?.saveNow()
    }

    private func move(_ row: Row, to index: Int) {
        withAnimation(Theme.Motion.base) { container.move(row, to: index) }
        container.modelContext?.saveNow()
    }

    // MARK: - Links

    private func name(of row: Row) -> String { row.exercise?.name ?? "Exercise" }

    /// nil at the ends of the list and on both sides of a picked-up row.
    private func link(after index: Int, in context: ReorderContext<Row>) -> NeighborLink? {
        let exercises = context.shown
        guard index >= 0, index + 1 < exercises.count else { return nil }
        let pair = (exercises[index], exercises[index + 1])
        guard context.lifted == nil || (pair.0.id != context.lifted && pair.1.id != context.lifted) else { return nil }
        return NeighborLink(
            isLinked: exercises.isLinked(after: index),
            names: (name(of: pair.0), name(of: pair.1))
        ) {
            guard !context.isDragging else { return }
            exercises.toggleLink(after: index)
            container.modelContext?.saveNow()
        }
    }
}

#Preview {
    @Previewable @State var swipedRow: WorkoutExercise.ID?
    let data = PreviewData.makeContainer()
    let workout = try! data.mainContext.fetch(FetchDescriptor<Workout>()).first!

    ScrollView {
        WorkoutExerciseList(
            container: workout, subtitle: { "\($0.sets.count) sets" }, swipedRow: $swipedRow,
            onOpen: { _ in }, onMore: { _, _ in }, onReplace: { _ in }, onRemove: { _ in }
        )
        .padding(Theme.Spacing.screenMargin)
    }
    .background(Theme.Colors.canvas)
    .modelContainer(data)
    .preferredColorScheme(.dark)
}
