//
//  ExercisePage.swift
//  Superset
//
//  The sets of one exercise. It opens on the plan's sets and, once the workout
//  starts, carries on with the session's: same page, same scroll position.
//  Checking a set off in the plan starts the workout.
//

import SwiftData
import SwiftUI

/// The exercise that's open. An object, so the page can switch to the session's copy
/// of it, or to the next exercise, without being pushed again.
@Observable
final class OpenExercise {
    private(set) var planned: WorkoutExercise?
    private(set) var logged: SessionExercise?
    /// Changes with every exercise, so the next one slides in as a new page.
    private(set) var step = 0

    init(planned: WorkoutExercise) { self.planned = planned }
    init(logged: SessionExercise) { self.logged = logged }

    /// The workout started: the same exercise, now with results.
    func startLogging(_ entry: SessionExercise?) {
        guard let entry else { return }
        logged = entry
        planned = nil
    }

    func show(_ entry: SessionExercise) {
        startLogging(entry)
        step += 1
    }
}

nonisolated extension OpenExercise: Hashable {
    static func == (a: OpenExercise, b: OpenExercise) -> Bool { a === b }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

/// How a pushed page starts the workout. The sheet around it does the starting.
@Observable
final class StartRequest {
    /// The set that was checked off in the plan.
    var set: Session.SetPlace?
}

/// Only holds objects, on purpose: see `AddExercisesPage`.
struct ExercisePage: View {
    let open: OpenExercise
    let position: PagePosition
    let menus: PopupMenuState
    let start: StartRequest

    var body: some View {
        ZStack {
            Group {
                if let entry = open.logged {
                    page(entry.exercise, subtitle: entry.progressText, items: items(of: entry)) { perform($0, on: entry) }
                } else if let row = open.planned {
                    page(row.exercise, subtitle: nil, items: items(of: row)) { perform($0, on: row) }
                }
            }
            .id(open.step)
            // From below, where the bar's arrow points.
            .transition(.push(from: .bottom))
        }
        .clipped()
        .leavesRoomForTopBar()
        .leavesRoomForSessionBar()
        .containerBackground(Theme.Colors.canvas, for: .navigation)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .reportsPosition(to: position)
    }

    private func page(
        _ exercise: Exercise?, subtitle: String?, items: [SetItem<SetID>], perform: @escaping (SetAction<SetID>) -> Void
    ) -> some View {
        SetsPage(
            title: exercise?.name ?? "Exercise", subtitle: subtitle ?? "Check off each set once it's done",
            sets: items, menus: menus, perform: perform
        ) {
            if let entry = open.logged { ExerciseNotes(entry: entry) }
        }
    }

    // MARK: - Plan

    private func items(of row: WorkoutExercise) -> [SetItem<SetID>] {
        row.startingSets().map { SetItem(id: .planned($0.id), kind: $0.kind, weightKg: $0.weightKg, reps: $0.reps) }
    }

    private func perform(_ action: SetAction<SetID>, on row: WorkoutExercise) {
        switch action {
        case .check(let id):
            guard let index = row.sets.firstIndex(where: { $0.id == id.planned }) else { return }
            start.set = Session.SetPlace(exercise: row.order, set: index)
        case .setKind(let id, let kind): if let id = id.planned { row.setKind(kind, of: id) }
        case .setWeight(let id, let weight): if let id = id.planned { row.updateSet(id) { $0.weightKg = weight } }
        case .setReps(let id, let reps): if let id = id.planned { row.updateSet(id) { $0.reps = reps } }
        case .delete(let id): if let id = id.planned { row.removeSet(id) }
        case .reorder(let ids): row.reorderSets(ids.compactMap(\.planned))
        case .add: row.addSet()
        case .finishEditing: break
        }
        save(row.modelContext, after: action)
    }

    // MARK: - Session

    /// Each set next to the matching one from last time (ADR 0002).
    private func items(of entry: SessionExercise) -> [SetItem<SetID>] {
        let sets = entry.orderedSets
        return zip(sets, entry.previousSets.matched(to: sets.map(\.kind))).map { set, previous in
            SetItem(
                id: .logged(set.id), kind: set.kind, isCompleted: set.isCompleted,
                weightKg: set.weightKg, reps: set.reps, previous: SetFormatting.previous(previous)
            )
        }
    }

    private func perform(_ action: SetAction<SetID>, on entry: SessionExercise) {
        func set(_ id: SetID) -> SetEntry? { entry.sets.first { .logged($0.id) == id } }

        switch action {
        case .check(let id): if let set = set(id) { entry.setCompleted(!set.isCompleted, set) }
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
        save(entry.modelContext, after: action)
    }

    private func save(_ context: ModelContext?, after action: SetAction<SetID>) {
        switch action {
        // While the picker is open the numbers change many times a second.
        case .setWeight, .setReps: break
        default: context?.saveNow()
        }
    }
}

/// One type for both, so starting the workout doesn't replace the page.
private nonisolated enum SetID: Hashable, Sendable {
    case planned(PlannedSet.ID)
    case logged(PersistentIdentifier)

    var planned: PlannedSet.ID? {
        if case .planned(let id) = self { id } else { nil }
    }
}

extension SessionExercise {
    /// nil until a set is checked off.
    var progressText: String? {
        guard completedCount > 0 else { return nil }
        return isComplete ? "All sets done" : "\(completedCount) of \(sets.count) sets done"
    }
}

private struct ExerciseNotes: View {
    @Bindable var entry: SessionExercise

    var body: some View {
        Theme.Colors.borderSubtle
            .frame(height: Theme.Size.border)
            .padding(.horizontal, -Theme.Spacing.screenMargin)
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
}

#Preview("In progress") {
    let container = PreviewData.makeContainer()
    let session = PreviewData.activeSession(in: container.mainContext)
    ExercisePage(
        open: OpenExercise(logged: session.orderedExercises[0]),
        position: PagePosition(), menus: PopupMenuState(), start: StartRequest()
    )
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
