//
//  Session.swift
//  Superset
//
//  One performance of a workout: what actually happened, with the numbers.
//  Append-only history that plan edits can never change (ADR 0002).
//

import Foundation
import SwiftData

@Model
final class Session {
    /// Snapshot of the plan's name at start, so renaming a plan doesn't rewrite history.
    var title: String
    var startedAt: Date
    var endedAt: Date?
    /// The plan this came from. `nil` for ad-hoc sessions or if the plan was deleted.
    var workout: Workout?

    @Relationship(deleteRule: .cascade, inverse: \SessionExercise.session)
    var exercises: [SessionExercise] = []

    init(title: String, startedAt: Date = .now, workout: Workout? = nil) {
        self.title = title
        self.startedAt = startedAt
        self.workout = workout
    }

    var orderedExercises: [SessionExercise] {
        exercises.sorted { $0.order < $1.order }
    }

    var isActive: Bool { endedAt == nil }

    /// Whether any set was ticked. A session without one isn't worth keeping.
    var hasCompletedSets: Bool {
        exercises.contains { $0.hasCompletedSets }
    }

    /// The plan's targets were for this session. From now on "last time" takes over.
    func finish(at date: Date = .now) {
        endedAt = date
        for entry in exercises where entry.hasCompletedSets {
            for row in workout?.exercises ?? [] where row.exercise === entry.exercise { row.clearTargets() }
        }
    }

    /// Where the user was: the exercise of the set ticked last.
    var lastWorkedOn: SessionExercise? {
        exercises.flatMap(\.sets)
            .max { ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast) }
            .flatMap { $0.isCompleted ? $0.sessionExercise : nil }
    }

    /// A set by its position in the plan.
    struct SetPlace {
        let exercise: Int
        let set: Int
    }

    /// Starts a session from a plan: copies its structure, and pre-fills each set
    /// with its target or the numbers from last time. `done` is ticked right away.
    static func start(
        from workout: Workout, in context: ModelContext, at date: Date = .now, done: SetPlace? = nil
    ) -> Session {
        let session = Session(title: workout.name, startedAt: date, workout: workout)
        context.insert(session)

        for planned in workout.orderedExercises {
            guard let exercise = planned.exercise else { continue }

            let entry = SessionExercise(order: planned.order, supersetGroup: planned.supersetGroup)
            context.insert(entry)
            entry.exercise = exercise
            entry.session = session

            for (index, start) in planned.startingSets(excluding: session).enumerated() {
                let set = SetEntry(order: index, kind: start.kind, weightKg: start.weightKg, reps: start.reps)
                context.insert(set)
                set.sessionExercise = entry
                if planned.order == done?.exercise, index == done?.set { set.setCompleted(true, at: date) }
            }
        }
        return session
    }
}

@Model
final class SessionExercise {
    var order: Int
    var exercise: Exercise?
    var session: Session?
    var supersetGroup: Int?
    var notes: String

    @Relationship(deleteRule: .cascade, inverse: \SetEntry.sessionExercise)
    var sets: [SetEntry] = []

    init(order: Int, supersetGroup: Int? = nil, notes: String = "") {
        self.order = order
        self.supersetGroup = supersetGroup
        self.notes = notes
    }

    var orderedSets: [SetEntry] {
        sets.sorted { $0.order < $1.order }
    }

    var hasCompletedSets: Bool {
        sets.contains { $0.isCompleted }
    }

    /// Every set ticked (and there is at least one).
    var isComplete: Bool {
        !sets.isEmpty && sets.allSatisfy(\.isCompleted)
    }

    /// Sets from the last time this exercise was done, in order. Pair them with
    /// today's using `matched(to:)`.
    var previousSets: [SetEntry] {
        exercise?.previousEntry(excluding: session)?.orderedSets ?? []
    }

    /// A new working set copies last session's matching working set, or else
    /// today's last working set, or else today's last set of any kind.
    func addSet() {
        let ordered = orderedSets
        // `.last` of an array of optionals is a double optional; `?? nil` flattens it.
        let fromLastTime = previousSets.matched(to: ordered.map(\.kind) + [.normal]).last ?? nil
        let template = fromLastTime ?? ordered.last { $0.kind == .normal } ?? ordered.last
        let set = SetEntry(order: ordered.count, kind: .normal, weightKg: template?.weightKg, reps: template?.reps)
        modelContext?.insert(set)
        set.sessionExercise = self
    }

    func removeSet(_ set: SetEntry) {
        sets.removeAll { $0 === set }
        modelContext?.delete(set)
        reorderSets(orderedSets)
    }

    /// Also corrects types that aren't possible in their new place (`SetOrder`).
    func reorderSets(_ ordered: [SetEntry]) {
        for (index, kind) in ordered.map(\.kind).corrected.enumerated() {
            ordered[index].order = index
            ordered[index].kind = kind
        }
    }
}

@Model
final class SetEntry {
    var order: Int
    var kind: SetKind
    /// Stored in kilograms; converted for display based on the user's unit setting.
    var weightKg: Double?
    var reps: Int?
    var isCompleted: Bool
    var completedAt: Date?
    var sessionExercise: SessionExercise?

    init(order: Int, kind: SetKind = .normal, weightKg: Double? = nil, reps: Int? = nil) {
        self.order = order
        self.kind = kind
        self.weightKg = weightKg
        self.reps = reps
        self.isCompleted = false
    }

    func setCompleted(_ completed: Bool, at date: Date = .now) {
        isCompleted = completed
        completedAt = completed ? date : nil
    }
}
