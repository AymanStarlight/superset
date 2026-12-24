//
//  PlannedExercisePage.swift
//  Superset
//
//  The sets of one exercise in a plan. Checking one off asks to start the workout.
//

import SwiftData
import SwiftUI

/// Asking to start the workout from a pushed page. The sheet around it asks.
@Observable
final class StartRequest {
    var isAsking = false
    var isConfirmed = false
    /// The set that was checked off.
    var set: Session.SetPlace?
}

/// Only holds objects, on purpose: see `AddExercisesPage`.
struct PlannedExercisePage: View {
    let row: WorkoutExercise
    let position: PagePosition
    let menus: PopupMenuState
    let start: StartRequest

    var body: some View {
        SetsPage(title: row.exercise?.name ?? "Exercise", sets: items, menus: menus, perform: perform) {}
            .leavesRoomForTopBar()
            .containerBackground(Theme.Colors.canvas, for: .navigation)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .reportsPosition(to: position)
    }

    private var items: [SetItem<PlannedSet.ID>] {
        row.startingSets().map { SetItem(id: $0.id, kind: $0.kind, weightKg: $0.weightKg, reps: $0.reps) }
    }

    private func perform(_ action: SetAction<PlannedSet.ID>) {
        switch action {
        case .check(let id):
            guard let index = row.sets.firstIndex(where: { $0.id == id }) else { return }
            start.set = Session.SetPlace(exercise: row.order, set: index)
            start.isAsking = true
        case .setKind(let id, let kind): row.setKind(kind, of: id)
        case .setWeight(let id, let weight): row.updateSet(id) { $0.weightKg = weight }
        case .setReps(let id, let reps): row.updateSet(id) { $0.reps = reps }
        case .delete(let id): row.removeSet(id)
        case .reorder(let ids): row.reorderSets(ids)
        case .add: row.addSet()
        case .finishEditing: break
        }
        // While the picker is open the numbers change many times a second.
        switch action {
        case .check, .setWeight, .setReps: break
        default: row.modelContext?.saveNow()
        }
    }
}

struct StartWorkoutSheet: View {
    /// True to start, false to cancel.
    let onChoose: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("Start workout?")
                    .textStyle(.title1)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Checking off a set starts the clock on this workout. You can still discard it later.")
                    .textStyle(.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            VStack(spacing: Theme.Spacing.sm) {
                Button("Cancel") { onChoose(false) }
                    .buttonStyle(ActionButtonStyle(prominence: .outline))
                Button("Start workout") { onChoose(true) }
                    .buttonStyle(ActionButtonStyle(prominence: .primary))
            }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let row = (try? container.mainContext.fetch(FetchDescriptor<Workout>()))!.first!.orderedExercises[0]
    PlannedExercisePage(row: row, position: PagePosition(), menus: PopupMenuState(), start: StartRequest())
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
