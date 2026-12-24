//
//  ExerciseLogView.swift
//  Superset
//
//  Logging one exercise during a session: its sets, and notes.
//

import SwiftData
import SwiftUI

struct ExerciseLogView: View {
    @Bindable var entry: SessionExercise
    let menus: PopupMenuState

    var body: some View {
        SetsPage(title: entry.exercise?.name ?? "Exercise", sets: items, menus: menus, perform: perform) {
            Theme.Colors.borderSubtle
                .frame(height: Theme.Size.border)
                .padding(.horizontal, -Theme.Spacing.screenMargin)
            notes
        }
    }

    private var notes: some View {
        TextField(
            "Notes",
            text: $entry.notes,
            prompt: Text("Add a note…").foregroundStyle(Theme.Colors.textTertiary),
            axis: .vertical
        )
        .textStyle(.body)
        .foregroundStyle(Theme.Colors.textPrimary)
        .lineLimit(3...)
    }

    /// Each set next to the matching one from last time (ADR 0002).
    private var items: [SetItem<SetEntry.ID>] {
        let sets = entry.orderedSets
        return zip(sets, entry.previousSets.matched(to: sets.map(\.kind))).map { set, previous in
            SetItem(
                id: set.id, kind: set.kind, isCompleted: set.isCompleted,
                weightKg: set.weightKg, reps: set.reps, previous: SetFormatting.previous(previous)
            )
        }
    }

    private func perform(_ action: SetAction<SetEntry.ID>) {
        switch action {
        case .check(let id): set(id)?.setCompleted(set(id)?.isCompleted == false)
        case .setKind(let id, let kind):
            set(id)?.kind = kind
            entry.reorderSets(entry.orderedSets)
        case .setWeight(let id, let weight): set(id)?.weightKg = weight
        case .setReps(let id, let reps): set(id)?.reps = reps
        case .delete(let id): if let set = set(id) { entry.removeSet(set) }
        case .reorder(let ids): entry.reorderSets(ids.compactMap(set))
        case .add: entry.addSet()
        case .finishEditing: break
        }
        // While the picker is open the numbers change many times a second.
        switch action {
        case .setWeight, .setReps: break
        default: entry.modelContext?.saveNow()
        }
    }

    private func set(_ id: SetEntry.ID) -> SetEntry? { entry.sets.first { $0.id == id } }
}

#Preview {
    let container = PreviewData.makeContainer()
    let session = PreviewData.activeSession(in: container.mainContext)

    ExerciseLogView(entry: session.orderedExercises[0], menus: PopupMenuState())
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
