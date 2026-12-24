//
//  Workout.swift
//  Superset
//
//  The plan: which exercises, their order, sets and superset groups. A set can
//  carry a target for the next session; what was lifted lives in history (ADR 0002).
//

import Foundation
import SwiftData

nonisolated enum SetKind: String, Codable, CaseIterable {
    case normal
    case warmup
    /// A lighter set done straight after the working set before it (ADR 0004).
    case drop
}

@Model
final class Workout {
    var name: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.workout)
    var exercises: [WorkoutExercise] = []

    /// Deleting a plan keeps its sessions; they just lose the link (ADR 0002).
    @Relationship(deleteRule: .nullify, inverse: \Session.workout)
    var sessions: [Session] = []

    init(name: String, createdAt: Date = .now) {
        self.name = name
        self.createdAt = createdAt
    }

    /// SwiftData to-many relationships are unordered, so order is stored explicitly.
    var orderedExercises: [WorkoutExercise] {
        exercises.sorted { $0.order < $1.order }
    }

    /// Adds exercises to the end of the plan, with three normal sets each.
    func add(_ newExercises: [Exercise]) {
        let next = (exercises.map(\.order).max() ?? -1) + 1
        for (offset, exercise) in newExercises.enumerated() {
            let row = WorkoutExercise(order: next + offset, exercise: exercise, plannedSets: [.normal, .normal, .normal])
            modelContext?.insert(row)
            row.workout = self
        }
    }

    /// Makes the plan hold exactly these exercises. Ones it already has keep their
    /// place, sets and superset; new ones go at the end.
    func setExercises(_ chosen: [Exercise]) {
        for row in orderedExercises {
            if let exercise = row.exercise, !chosen.contains(exercise) { remove(row) }
        }
        let current = exercises.compactMap(\.exercise)
        add(chosen.filter { !current.contains($0) })
    }

    /// Swaps the exercise in a row. Its place, planned sets and superset stay, but
    /// target numbers don't: they were meant for the other exercise.
    func replace(_ row: WorkoutExercise, with exercise: Exercise) {
        guard row.exercise !== exercise else { return }
        row.exercise = exercise
        row.clearTargets()
    }

    /// Moves an exercise to another place. It stays in its superset if it lands next to
    /// it, and joins another one when dropped between two of its exercises.
    func move(_ row: WorkoutExercise, to index: Int) {
        var rows = orderedExercises
        guard let from = rows.firstIndex(where: { $0 === row }), from != index, rows.indices.contains(index) else { return }
        rows.remove(at: from)
        if rows.isLinked(after: index - 1) { row.supersetGroup = rows[index].supersetGroup }
        rows.insert(row, at: index)

        for (index, row) in rows.enumerated() { row.order = index }
        rows.tidyGroups()
    }

    /// Takes an exercise out of the plan. The exercise itself and its history stay.
    /// Its neighbours stay linked only if all three were one superset.
    func remove(_ row: WorkoutExercise) {
        // Deleting alone would leave it in `exercises` until the next save.
        exercises.removeAll { $0 === row }
        modelContext?.delete(row)

        let remaining = orderedExercises
        for (index, row) in remaining.enumerated() { row.order = index }
        remaining.tidyGroups()
    }
}

@Model
final class WorkoutExercise {
    var order: Int
    var exercise: Exercise?
    var workout: Workout?
    /// Rows sharing a group number are alternated as a superset (ADR 0004).
    var supersetGroup: Int?
    var sets: [PlannedSet] = []
    /// How sets were saved before they could have targets. Emptied by `upgradeOldSets`.
    @Attribute(originalName: "plannedSets") private var oldSets: [SetKind] = []

    init(order: Int, exercise: Exercise, supersetGroup: Int? = nil, plannedSets: [SetKind]) {
        self.order = order
        self.exercise = exercise
        self.supersetGroup = supersetGroup
        self.sets = plannedSets.map { PlannedSet(kind: $0) }
    }

    /// Runs at every launch, but only does something the first time after the update.
    static func upgradeOldSets(in context: ModelContext) throws {
        for row in try context.fetch(FetchDescriptor<WorkoutExercise>()) where !row.oldSets.isEmpty {
            if row.sets.isEmpty { row.sets = row.oldSets.map { PlannedSet(kind: $0) } }
            row.oldSets = []
        }
        try context.save()
    }
}
