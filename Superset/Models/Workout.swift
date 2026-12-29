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
    /// Its place on the home screen or in its folder, lowest first (`WorkoutOrder.swift`).
    var order: Int = 0
    /// nil on the home screen itself.
    var folder: WorkoutFolder?
    /// About the whole workout. The value here is for plans from before there were notes.
    var notes: String = ""
    /// The muscles it's for. Adding exercises starts with these. Empty means all.
    var targets: [MuscleGroup] = []
    /// Use `targetKinds`. Empty for workouts from before it was kept, and custom ones.
    var savedKinds: [WorkoutKind] = []
    /// Use `schedule`. At most one of these is set.
    var scheduledWeekdays: [Int] = []
    var scheduledInterval: Int?

    /// Use `cardSize`. nil for workouts from before there were sizes.
    var savedCardSize: String?

    /// The rest between sets in this workout. nil goes along with the app's settings.
    var restSeconds: Int?

    @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.workout)
    var exercises: [WorkoutExercise] = []

    /// Deleting a plan keeps its sessions; they just lose the link (ADR 0002).
    @Relationship(deleteRule: .nullify, inverse: \Session.workout)
    var sessions: [Session] = []

    init(name: String, createdAt: Date = .now) {
        self.name = name
        self.createdAt = createdAt
    }

    var isInProgress: Bool { sessions.contains(where: \.isActive) }

    /// The one in progress gets the new name too. Finished ones keep theirs (ADR 0002).
    func rename(to newName: String) {
        name = newName
        for session in sessions where session.isActive { session.title = newName }
    }

    /// Adds exercises to the end of the plan, with three normal sets each.
    func add(_ newExercises: [Exercise]) {
        let next = nextOrder
        for (offset, exercise) in newExercises.enumerated() {
            let row = WorkoutExercise(order: next + offset, exercise: exercise, plannedSets: [.normal, .normal, .normal])
            modelContext?.insert(row)
            row.workout = self
        }
    }

    /// Swaps the exercise in a row. Its place, planned sets and superset stay, but
    /// target numbers don't: they were meant for the other exercise.
    func replace(_ row: WorkoutExercise, with exercise: Exercise) {
        guard row.exercise !== exercise else { return }
        row.exercise = exercise
        row.clearTargets()
        row.forgetRest()
    }
}

@Model
final class WorkoutExercise {
    var order: Int
    var exercise: Exercise?
    var workout: Workout?
    /// Rows sharing a group number are alternated as a superset (ADR 0004).
    var supersetGroup: Int?
    /// See `ExerciseRow`.
    var restSeconds: Int?
    var isRestChosen: Bool = false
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
