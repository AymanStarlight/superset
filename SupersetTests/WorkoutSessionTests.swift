//
//  WorkoutSessionTests.swift
//  SupersetTests
//
//  Verifies the data rules from ADR 0002 and ADR 0004.
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct WorkoutSessionTests {
    let container: ModelContainer
    let context: ModelContext

    /// Each test gets a fresh in-memory database, so tests can't affect each other.
    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = container.mainContext
    }

    // MARK: - Helpers

    private func makePushDay() -> (Workout, bench: Exercise, dips: Exercise) {
        let bench = Exercise(name: "Bench press", muscleGroups: [.chest])
        let dips = Exercise(name: "Dips", muscleGroups: [.triceps])
        let workout = Workout(name: "Push day")
        context.insert(bench)
        context.insert(dips)
        context.insert(workout)

        let benchRow = WorkoutExercise(order: 0, exercise: bench, supersetGroup: 1, plannedSets: [.warmup, .normal, .drop])
        let dipsRow = WorkoutExercise(order: 1, exercise: dips, supersetGroup: 1, plannedSets: [.normal, .normal])
        context.insert(benchRow)
        context.insert(dipsRow)
        benchRow.workout = workout
        dipsRow.workout = workout
        return (workout, bench, dips)
    }

    /// Logs one completed set of `exercise` in a new ad-hoc session.
    private func logSet(_ exercise: Exercise, weightKg: Double, reps: Int, on date: Date, completed: Bool = true) {
        let session = Session(title: "Ad hoc", startedAt: date)
        let entry = SessionExercise(order: 0)
        let set = SetEntry(order: 0, weightKg: weightKg, reps: reps)
        context.insert(session)
        context.insert(entry)
        context.insert(set)
        entry.session = session
        entry.exercise = exercise
        set.sessionExercise = entry
        set.setCompleted(completed, at: date)
    }

    private func day(_ offset: Int) -> Date {
        Date(timeIntervalSinceReferenceDate: 0).addingTimeInterval(Double(offset) * 86_400)
    }

    // MARK: - Starting a session

    @Test func startCopiesPlanStructure() {
        let (workout, bench, dips) = makePushDay()

        let session = Session.start(from: workout, in: context, at: day(1))

        #expect(session.title == "Push day")
        #expect(session.workout === workout)
        let exercises = session.orderedExercises
        #expect(exercises.map(\.exercise) == [bench, dips])
        #expect(exercises.map(\.supersetGroup) == [1, 1])
        #expect(exercises[0].orderedSets.map(\.kind) == [.warmup, .normal, .drop])
        #expect(exercises[1].orderedSets.count == 2)
    }

    @Test func editingSessionDoesNotChangePlan() {
        let (workout, _, _) = makePushDay()
        let session = Session.start(from: workout, in: context)

        let extraSet = SetEntry(order: 3, kind: .drop)
        context.insert(extraSet)
        extraSet.sessionExercise = session.orderedExercises[0]

        #expect(session.orderedExercises[0].sets.count == 4)
        #expect(workout.orderedExercises[0].plannedSets.count == 3)
    }

    @Test func renamingPlanKeepsSessionTitle() {
        let (workout, _, _) = makePushDay()
        let session = Session.start(from: workout, in: context)

        workout.name = "Chest day"

        #expect(session.title == "Push day")
    }

    // MARK: - Previous sets

    @Test func previousEntryIsMostRecentFromAnySession() {
        let (_, bench, _) = makePushDay()
        logSet(bench, weightKg: 60, reps: 8, on: day(1))
        logSet(bench, weightKg: 65, reps: 6, on: day(3))
        logSet(bench, weightKg: 62.5, reps: 8, on: day(2))

        let previous = bench.previousEntry()

        #expect(previous?.orderedSets.first?.weightKg == 65)
    }

    @Test func previousEntryIgnoresSessionsWithoutCompletedSets() {
        let (_, bench, _) = makePushDay()
        logSet(bench, weightKg: 60, reps: 8, on: day(1))
        logSet(bench, weightKg: 100, reps: 1, on: day(2), completed: false)

        #expect(bench.previousEntry()?.orderedSets.first?.weightKg == 60)
    }

    @Test func startPrefillsFromPreviousByKind() {
        let (workout, bench, dips) = makePushDay()
        // Last time: one working set only. The plan is [warm-up, working, drop].
        logSet(bench, weightKg: 40, reps: 10, on: day(1))

        let session = Session.start(from: workout, in: context, at: day(2))

        let benchSets = session.orderedExercises[0].orderedSets
        #expect(benchSets[0].weightKg == nil, "no previous warm-up to copy")
        #expect(benchSets[1].weightKg == 40)
        #expect(benchSets[1].reps == 10)
        #expect(benchSets[2].weightKg == nil, "no previous drop set to copy")
        #expect(session.orderedExercises[1].orderedSets.allSatisfy { $0.weightKg == nil })
        #expect(dips.previousEntry() == nil)
    }

    @Test func matchingSurvivesDeletedSets() {
        // Last session: warm-up 20, working 60 and 60, drop 45.
        func set(_ kind: SetKind, _ kg: Double) -> SetEntry { SetEntry(order: 0, kind: kind, weightKg: kg, reps: 8) }
        let previous = [set(.warmup, 20), set(.normal, 60), set(.normal, 62.5), set(.drop, 45)]

        // Today the 2nd working set was deleted, so the drop set moved up to position 3.
        let matches = previous.matched(to: [.warmup, .normal, .drop, .drop])

        #expect(matches.map { $0?.weightKg } == [20, 60, 45, nil])
    }

    @Test func sessionKnowsWhetherAnySetWasLogged() {
        let (workout, _, _) = makePushDay()
        let session = Session.start(from: workout, in: context, at: day(1))
        #expect(!session.hasCompletedSets)

        session.orderedExercises[1].orderedSets[0].setCompleted(true)

        #expect(session.hasCompletedSets)
    }

    // MARK: - Deleting

    @Test func deletingPlanKeepsItsSessions() throws {
        let (workout, _, _) = makePushDay()
        let session = Session.start(from: workout, in: context)
        try context.save()

        context.delete(workout)
        try context.save()

        let sessions = try context.fetch(FetchDescriptor<Session>())
        #expect(sessions.count == 1)
        #expect(session.workout == nil)
    }

    @Test func deletingSessionDeletesItsSets() throws {
        let (workout, _, _) = makePushDay()
        let session = Session.start(from: workout, in: context)
        try context.save()

        context.delete(session)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<SessionExercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SetEntry>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 1)
    }

    @Test func exerciseWithHistoryIsArchivedNotDeleted() throws {
        let (_, bench, dips) = makePushDay()
        logSet(bench, weightKg: 60, reps: 8, on: day(1))
        try context.save()

        #expect(bench.remove(from: context) == .archived)
        #expect(bench.isArchived)
        #expect(dips.remove(from: context) == .deleted)
        try context.save()

        let names = try context.fetch(FetchDescriptor<Exercise>()).map(\.name)
        #expect(names == ["Bench press"])
        #expect(try context.fetchCount(FetchDescriptor<WorkoutExercise>()) == 1)
    }
}
