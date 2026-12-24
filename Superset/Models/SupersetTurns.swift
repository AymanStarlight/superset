//
//  SupersetTurns.swift
//  Superset
//
//  Whose turn it is in a superset: one set here, one set there, then a rest
//  (ADR 0004).
//

import Foundation

extension Session {
    /// The set ticked last.
    private var lastChecked: SetEntry? {
        exercises.flatMap(\.sets)
            .filter(\.isCompleted)
            .max { ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast) }
    }

    /// Where the user was: the exercise of the set ticked last.
    var lastWorkedOn: SessionExercise? { lastChecked?.sessionExercise }

    /// The linked exercise that has its turn now. nil outside a superset, or when the
    /// user stays on the same exercise.
    var supersetTurn: SessionExercise? { lastChecked.flatMap(linkedExercise(after:)) }

    /// The exercise to go on with: the one whose turn it is, or else the one the user was on.
    var current: SessionExercise? { supersetTurn ?? lastWorkedOn }

    /// Goes round the superset, starting after the exercise of `set`, and skips
    /// exercises that have no sets left. Warm-ups don't take turns.
    func linkedExercise(after set: SetEntry) -> SessionExercise? {
        guard set.kind != .warmup, let entry = set.sessionExercise, let group = entry.supersetGroup else { return nil }
        let members = orderedExercises.filter { $0.supersetGroup == group }
        guard let index = members.firstIndex(where: { $0 === entry }) else { return nil }
        let round = members[(index + 1)...] + members[..<index]
        return round.first(where: \.hasWorkingSetsLeft)
    }
}

private extension SessionExercise {
    /// A warm-up that was skipped is no reason to go back.
    var hasWorkingSetsLeft: Bool { sets.contains { $0.kind != .warmup && !$0.isCompleted } }
}
