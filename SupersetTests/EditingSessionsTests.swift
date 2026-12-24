//
//  EditingSessionsTests.swift
//  SupersetTests
//
//  Changing the exercises of a workout in progress changes the session only.
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct EditingSessionsTests {
    private let container: ModelContainer
    private let workout: Workout
    private let session: Session
    private let dips = Exercise(name: "Dips")
    private var context: ModelContext { container.mainContext }
    private var names: [String?] { session.orderedExercises.map(\.exercise?.name) }

    /// A session of A, B and C. Dips were done before: 10 kg × 5, then 8 kg × 6.
    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let earlier = Workout(name: "Earlier")
        context.insert(earlier)
        context.insert(dips)
        earlier.add([dips])
        let past = Session.start(from: earlier, in: context, at: .now.addingTimeInterval(-86_400))
        for (set, values) in zip(past.orderedExercises[0].orderedSets, [(10.0, 5), (8.0, 6)]) {
            set.weightKg = values.0
            set.reps = values.1
            set.setCompleted(true)
        }
        past.finish()

        workout = Workout(name: "Push day")
        context.insert(workout)
        workout.add(["A", "B", "C"].map { Exercise(name: $0) })
        session = Session.start(from: workout, in: context)
    }

    @Test func addedExercisesStartWithLastTimesNumbers() {
        session.setExercises(session.orderedExercises.compactMap(\.exercise) + [dips])
        #expect(names == ["A", "B", "C", "Dips"])
        let sets = session.orderedExercises[3].orderedSets
        #expect(sets.map(\.weightKg) == [10, 8, nil])
        #expect(sets.map(\.reps) == [5, 6, nil])
        #expect(workout.exercises.count == 3)
    }

    @Test func replacingStartsTheSetsOver() {
        let row = session.orderedExercises[1]
        row.orderedSets[0].setCompleted(true)
        session.replace(row, with: dips)
        #expect(names == ["A", "Dips", "C"])
        #expect(row.completedCount == 0)
        #expect(row.orderedSets.map(\.weightKg) == [10, 8, nil])
        #expect(workout.orderedExercises[1].exercise?.name == "B")
    }

    @Test func movingAndRemovingLeaveThePlanAlone() {
        session.move(session.orderedExercises[0], to: 2)
        #expect(names == ["B", "C", "A"])
        session.remove(session.orderedExercises[1])
        #expect(names == ["B", "A"])
        #expect(session.orderedExercises.map(\.order) == [0, 1])
        #expect(workout.orderedExercises.map(\.exercise?.name) == ["A", "B", "C"])
    }

    @Test func upNextSkipsTheOpenAndTheFinished() {
        let rows = session.orderedExercises
        #expect(session.upNext() === rows[0])
        #expect(session.upNext(besides: rows[0]) === rows[1])
        rows[0].sets.forEach { $0.setCompleted(true) }
        #expect(session.upNext() === rows[1])
        session.exercises.flatMap(\.sets).forEach { $0.setCompleted(true) }
        #expect(session.upNext() == nil)
    }

    @Test func skippedWarmUpsDontKeepAnExerciseOpen() {
        let rows = session.orderedExercises
        rows[0].orderedSets[0].kind = .warmup
        #expect(!rows[0].isDone)
        rows[0].orderedSets.dropFirst().forEach { $0.setCompleted(true) }
        #expect(rows[0].isDone)
        #expect(session.upNext() === rows[1])

        // Only warm-ups: there's nothing else to do, so they count.
        rows[1].sets.forEach { $0.kind = .warmup }
        #expect(!rows[1].isDone)
        #expect(session.upNext() === rows[1])
    }

    @Test func neighboursFollowTheOrder() {
        let rows = session.orderedExercises
        #expect(session.neighbours(of: rows[0]).above == nil)
        #expect(session.neighbours(of: rows[0]).below === rows[1])
        #expect(session.neighbours(of: rows[1]).above === rows[0])
        #expect(session.neighbours(of: rows[rows.count - 1]).below == nil)
        #expect(rows[0].isAbove(rows[1]))
        #expect(!rows[1].isAbove(rows[0]))
    }

    @Test func progressText() {
        let row = session.orderedExercises[0]
        #expect(row.progressText == nil)
        row.orderedSets[0].setCompleted(true)
        #expect(row.progressText == "1 of 3 sets done")
        row.sets.forEach { $0.setCompleted(true) }
        #expect(row.progressText == "All sets done")
    }

    // MARK: - Checking off drop sets

    /// Working set, two drops, working set, drop.
    private func rowWithDrops() -> SessionExercise {
        let row = session.orderedExercises[0]
        row.addSet()
        row.addSet()
        for (set, kind) in zip(row.orderedSets, [SetKind.normal, .drop, .drop, .normal, .drop]) { set.kind = kind }
        return row
    }

    @Test func checkingASetTakesItsDropSetsAlong() {
        let row = rowWithDrops()
        row.setCompleted(true, row.orderedSets[0])
        #expect(row.orderedSets.map(\.isCompleted) == [true, true, true, false, false])
        row.setCompleted(false, row.orderedSets[0])
        #expect(row.completedCount == 0)
    }

    @Test func aDropSetIsCheckedOnItsOwn() {
        let row = rowWithDrops()
        row.setCompleted(true, row.orderedSets[1])
        #expect(row.orderedSets.map(\.isCompleted) == [false, true, false, false, false])
    }

    @Test func startingFromASetChecksItsDropSets() {
        let planned = workout.orderedExercises[0]
        planned.setKind(.drop, of: planned.sets[1].id)
        let started = Session.start(from: workout, in: context, done: Session.SetPlace(exercise: 0, set: 0))
        #expect(started.orderedExercises[0].orderedSets.map(\.isCompleted) == [true, true, false])
        #expect(started.orderedExercises[1].completedCount == 0)
    }
}
