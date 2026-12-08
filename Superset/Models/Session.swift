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

    func finish(at date: Date = .now) {
        endedAt = date
    }

    /// Starts a session from a plan: copies its structure, and pre-fills each
    /// set with the weight and reps from the last time that exercise was done.
    static func start(from workout: Workout, in context: ModelContext, at date: Date = .now) -> Session {
        let session = Session(title: workout.name, startedAt: date, workout: workout)
        context.insert(session)

        for planned in workout.orderedExercises {
            guard let exercise = planned.exercise else { continue }

            let entry = SessionExercise(order: planned.order, supersetGroup: planned.supersetGroup)
            context.insert(entry)
            entry.exercise = exercise
            entry.session = session

            let previousSets = exercise.previousEntry(excluding: session)?.orderedSets ?? []
            let matches = previousSets.matched(to: planned.plannedSets)
            for (index, kind) in planned.plannedSets.enumerated() {
                let previous = matches[index]
                let set = SetEntry(order: index, kind: kind, weightKg: previous?.weightKg, reps: previous?.reps)
                context.insert(set)
                set.sessionExercise = entry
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
