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
    /// The rest going on (`RestTimer.swift`). nil when there is none.
    var restStartedAt: Date?
    var restPausedAt: Date?
    /// In seconds. Fixed when the rest starts, so changing a setting doesn't disturb it.
    var restLength: TimeInterval = 60
    /// The plan this came from. `nil` for ad-hoc sessions or if the plan was deleted.
    var workout: Workout?

    @Relationship(deleteRule: .cascade, inverse: \SessionExercise.session)
    var exercises: [SessionExercise] = []

    init(title: String, startedAt: Date = .now, workout: Workout? = nil) {
        self.title = title
        self.startedAt = startedAt
        self.workout = workout
    }

    var isActive: Bool { endedAt == nil }

    /// Whether any set was ticked. A session without one isn't worth keeping.
    var hasCompletedSets: Bool {
        exercises.contains { $0.hasCompletedSets }
    }

    /// The plan's targets were for this session. From now on "last time" takes over.
    func finish(at date: Date = .now) {
        endedAt = date
        stopRest()
        for entry in exercises where entry.hasCompletedSets {
            for row in workout?.exercises ?? [] where row.exercise === entry.exercise { row.clearTargets() }
        }
    }

    /// The first unfinished exercise that isn't the one on screen. In a superset, the
    /// one whose turn it is comes first.
    func upNext(besides open: SessionExercise? = nil) -> SessionExercise? {
        if let turn = supersetTurn, turn !== open { return turn }
        return orderedExercises.first { $0 !== open && !$0.isDone }
    }

    /// Adds exercises for this session only; the plan stays as it is (ADR 0002).
    func add(_ newExercises: [Exercise]) {
        let next = nextOrder
        for (offset, exercise) in newExercises.enumerated() {
            let entry = SessionExercise(order: next + offset)
            modelContext?.insert(entry)
            entry.exercise = exercise
            entry.session = self
            let kinds: [SetKind] = [.normal, .normal, .normal]
            for (index, previous) in entry.previousSets.matched(to: kinds).enumerated() {
                let set = SetEntry(order: index, kind: kinds[index], weightKg: previous?.weightKg, reps: previous?.reps)
                modelContext?.insert(set)
                set.sessionExercise = entry
            }
        }
    }

    /// The sets start over with the new exercise's own numbers. Ones already checked
    /// off were done with the old exercise, so they can't count for this one.
    func replace(_ row: SessionExercise, with exercise: Exercise) {
        guard row.exercise !== exercise else { return }
        row.exercise = exercise
        row.forgetRest()
        let sets = row.orderedSets
        for (set, previous) in zip(sets, row.previousSets.matched(to: sets.map(\.kind))) {
            set.weightKg = previous?.weightKg
            set.reps = previous?.reps
            set.setCompleted(false)
        }
    }

    /// A set by its position in the plan.
    struct SetPlace: Equatable {
        let exercise: Int
        let set: Int
    }

    /// Starts a session from a plan: copies its structure, and pre-fills each set
    /// with its target or the numbers from last time. `done` is ticked right away.
    static func start(
        from workout: Workout, in context: ModelContext, at date: Date = .now, done: SetPlace? = nil,
        rest: RestSetting = RestSetting()
    ) -> Session {
        let session = Session(title: workout.name, startedAt: date, workout: workout)
        context.insert(session)
        var doneSet: SetEntry?

        for planned in workout.orderedExercises {
            guard let exercise = planned.exercise else { continue }

            let entry = SessionExercise(order: planned.order, supersetGroup: planned.supersetGroup)
            context.insert(entry)
            entry.exercise = exercise
            entry.session = session
            entry.restSeconds = planned.restSeconds
            entry.isRestChosen = planned.isRestChosen

            for (index, start) in planned.startingSets(excluding: session).enumerated() {
                let set = SetEntry(order: index, kind: start.kind, weightKg: start.weightKg, reps: start.reps)
                context.insert(set)
                set.sessionExercise = entry
            }
            if let done, planned.order == done.exercise, let set = entry.sets.first(where: { $0.order == done.set }) {
                doneSet = set
            }
        }
        // Once every exercise is there: the rest depends on what's left to do.
        if let doneSet { doneSet.sessionExercise?.setCompleted(true, doneSet, at: date, rest: rest) }
        return session
    }
}

@Model
final class SessionExercise {
    var order: Int
    var exercise: Exercise?
    var session: Session?
    var supersetGroup: Int?
    /// See `ExerciseRow`.
    var restSeconds: Int?
    var isRestChosen: Bool = false
    /// From when notes were saved with a session. Emptied by `upgradeOldNotes`.
    @Attribute(originalName: "notes") var oldNotes: String = ""

    @Relationship(deleteRule: .cascade, inverse: \SetEntry.sessionExercise)
    var sets: [SetEntry] = []

    init(order: Int, supersetGroup: Int? = nil) {
        self.order = order
        self.supersetGroup = supersetGroup
    }

    var orderedSets: [SetEntry] {
        sets.sorted { $0.order < $1.order }
    }

    var hasCompletedSets: Bool {
        sets.contains { $0.isCompleted }
    }

    var completedCount: Int { sets.count { $0.isCompleted } }

    /// How much of it is done, from 0 to 1.
    var progress: Double { sets.isEmpty ? 0 : Double(completedCount) / Double(sets.count) }

    /// Every set ticked (and there is at least one).
    var isComplete: Bool {
        !sets.isEmpty && sets.allSatisfy(\.isCompleted)
    }

    /// Drop sets included, warm-ups not.
    var hasWorkingSetsLeft: Bool { sets.contains { $0.kind != .warmup && !$0.isCompleted } }

    /// Nothing left to come back for: a warm-up skipped before the working sets doesn't
    /// count. An exercise with only warm-ups needs all of them.
    var isDone: Bool {
        isComplete || (sets.contains { $0.kind != .warmup } && !hasWorkingSetsLeft)
    }

    /// Ticks or unticks a set. Its drop sets go along, because they're done without a
    /// break. A drop set on its own changes only itself (ADR 0004). Starts the rest.
    func setCompleted(_ completed: Bool, _ set: SetEntry, at date: Date = .now, rest: RestSetting = RestSetting()) {
        let following = orderedSets.drop { $0 !== set }.dropFirst()
        let drops = set.kind == .drop ? [] : Array(following.prefix { $0.kind == .drop })
        let latest = session?.exercises.flatMap(\.sets).compactMap(\.completedAt).max()
        let wasLatest = set.completedAt != nil && set.completedAt == latest
        for set in [set] + drops where set.isCompleted != completed { set.setCompleted(completed, at: date) }
        session?.updateRest(after: completed, set, wasLatest: wasLatest, at: date, setting: rest)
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
