//
//  ExerciseContainer.swift
//  Superset
//
//  What a plan and a session have in common: a list of exercises you can add to,
//  reorder, swap and take from. The rules are written once, here.
//

import Foundation
import SwiftData

/// One exercise in a plan or a session.
nonisolated protocol ExerciseRow: PersistentModel, SupersetMember where ID == PersistentIdentifier {
    var order: Int { get set }
    var exercise: Exercise? { get set }
    /// The rest between its sets. nil goes along with the workout or the app.
    var restSeconds: Int? { get set }
    /// The question whether it gets a rest of its own was answered.
    var isRestChosen: Bool { get set }
}

nonisolated protocol ExerciseContainer: PersistentModel {
    associatedtype Row: ExerciseRow
    var exercises: [Row] { get set }

    /// Adds exercises to the end, with three normal sets each.
    func add(_ newExercises: [Exercise])
    /// Swaps the exercise in a row. Its place, sets and superset stay.
    func replace(_ row: Row, with exercise: Exercise)
}

nonisolated extension ExerciseRow {
    /// Whether it comes earlier in the workout than `other`.
    func isAbove(_ other: Self?) -> Bool { other.map { order < $0.order } ?? false }

    /// For when another exercise takes its place: that one hasn't been asked about.
    func forgetRest() {
        restSeconds = nil
        isRestChosen = false
    }
}

extension WorkoutExercise: ExerciseRow {}
extension SessionExercise: ExerciseRow {}
extension Workout: ExerciseContainer {}
extension Session: ExerciseContainer {}

nonisolated extension ExerciseContainer {
    /// SwiftData to-many relationships are unordered, so order is stored explicitly.
    var orderedExercises: [Row] {
        exercises.sorted { $0.order < $1.order }
    }

    /// The exercises just before and after a row.
    func neighbours(of row: Row) -> (above: Row?, below: Row?) {
        let rows = orderedExercises
        guard let index = rows.firstIndex(where: { $0 === row }) else { return (nil, nil) }
        return (index > 0 ? rows[index - 1] : nil, index < rows.count - 1 ? rows[index + 1] : nil)
    }

    var nextOrder: Int { (exercises.map(\.order).max() ?? -1) + 1 }

    /// Makes it hold exactly these exercises. Ones it already has keep their
    /// place, sets and superset; new ones go at the end.
    func setExercises(_ chosen: [Exercise]) {
        for row in orderedExercises {
            if let exercise = row.exercise, !chosen.contains(exercise) { remove(row) }
        }
        let current = exercises.compactMap(\.exercise)
        add(chosen.filter { !current.contains($0) })
    }

    /// Moves an exercise to another place. It stays in its superset if it lands next to
    /// it, and joins another one when dropped between two of its exercises.
    func move(_ row: Row, to index: Int) {
        var rows = orderedExercises
        guard let from = rows.firstIndex(where: { $0 === row }), from != index, rows.indices.contains(index) else { return }
        rows.remove(at: from)
        if rows.isLinked(after: index - 1) { row.supersetGroup = rows[index].supersetGroup }
        rows.insert(row, at: index)

        for (index, row) in rows.enumerated() { row.order = index }
        rows.tidyGroups()
    }

    /// Takes an exercise out. The exercise itself and its history stay.
    /// Its neighbours stay linked only if all three were one superset.
    func remove(_ row: Row) {
        // Deleting alone would leave it in `exercises` until the next save.
        exercises.removeAll { $0 === row }
        modelContext?.delete(row)

        let remaining = orderedExercises
        for (index, row) in remaining.enumerated() { row.order = index }
        remaining.tidyGroups()
    }
}
