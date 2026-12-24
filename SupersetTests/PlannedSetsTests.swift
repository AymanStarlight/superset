//
//  PlannedSetsTests.swift
//  SupersetTests
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct PlannedSetsTests {
    private let container: ModelContainer
    private let workout = Workout(name: "Push day")
    private let bench = Exercise(name: "Bench press")
    private let row: WorkoutExercise

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        context.insert(workout)
        context.insert(bench)
        workout.add([bench])
        row = workout.orderedExercises[0]
        row.sets = [SetKind.warmup, .normal, .drop].map { PlannedSet(kind: $0) }
        try context.save()
    }

    /// Does the workout once, lifting these weights for 8 reps.
    @discardableResult
    private func train(_ weights: [Double], daysAgo: Double) -> Session {
        let session = Session.start(from: workout, in: container.mainContext, at: .now.addingTimeInterval(-86_400 * daysAgo))
        for (set, weight) in zip(session.orderedExercises[0].orderedSets, weights) {
            set.weightKg = weight
            set.reps = 8
            set.setCompleted(true)
        }
        session.finish()
        return session
    }

    private var weights: [Double?] { row.startingSets().map(\.weightKg) }

    @Test func showsLastTimeUntilThereIsATarget() {
        train([20, 60, 45], daysAgo: 2)
        #expect(weights == [20, 60, 45])
        row.updateSet(row.sets[1].id) { $0.weightKg = 65 }
        #expect(weights == [20, 65, 45])
    }

    @Test func aTargetStartsTheSessionAndEndsWithIt() {
        train([20, 60, 45], daysAgo: 2)
        row.updateSet(row.sets[1].id) { $0.weightKg = 65 }
        let session = Session.start(from: workout, in: container.mainContext)
        #expect(session.orderedExercises[0].orderedSets.map(\.weightKg) == [20, 65, 45])

        let sets = session.orderedExercises[0].orderedSets
        sets[1].weightKg = 70
        sets.forEach { $0.setCompleted(true) }
        session.finish()
        #expect(row.sets.allSatisfy { $0.weightKg == nil })
        #expect(weights == [20, 70, 45])
    }

    @Test func aTargetSurvivesASessionWithoutTheExercise() {
        row.updateSet(row.sets[1].id) { $0.weightKg = 65 }
        Session.start(from: workout, in: container.mainContext).finish()
        #expect(row.sets[1].weightKg == 65)
    }

    @Test func replacingTheExerciseDropsTheTargets() {
        row.updateSet(row.sets[1].id) { $0.weightKg = 65 }
        let dips = Exercise(name: "Dips")
        container.mainContext.insert(dips)
        workout.replace(row, with: dips)
        #expect(weights == [nil, nil, nil])
    }

    @Test func changingTheKindKeepsTheNumbers() {
        row.sets = [PlannedSet(weightKg: 60, reps: 8), PlannedSet()]
        row.setKind(.warmup, of: row.sets[0].id)
        #expect(row.setKinds == [.warmup, .normal])
        #expect(weights[0] == 60)
    }

    @Test func rearrangingNeverChangesTheNumbers() {
        row.sets = [SetKind.warmup, .normal, .normal, .drop].map { PlannedSet(kind: $0) }
        train([20, 60, 65, 45], daysAgo: 2)
        let ids = row.sets.map(\.id)

        row.reorderSets([ids[0], ids[2], ids[3], ids[1]])
        #expect(weights == [20, 65, 45, 60])
        row.setKind(.warmup, of: ids[2])
        #expect(weights == [20, 65, 45, 60])
        #expect(row.setKinds == [.warmup, .warmup, .drop, .normal])
        row.removeSet(ids[2])
        #expect(weights == [20, 45, 60])
    }

    @Test func theFirstSetIsNeverADropSet() {
        row.removeSet(row.sets[0].id)
        row.removeSet(row.sets[0].id)
        #expect(row.setKinds == [.normal])
        row.setKind(.drop, of: row.sets[0].id)
        #expect(row.setKinds == [.normal])
    }

    @Test func aNewSetCopiesTheLastWorkingSet() {
        row.sets = [PlannedSet(weightKg: 60, reps: 8), PlannedSet(kind: .drop, weightKg: 40, reps: 10)]
        row.addSet()
        #expect(row.sets.last?.kind == .normal)
        #expect(weights == [60, 40, 60])
    }

    @Test func checkingOffASetStartsWithItDone() {
        let session = Session.start(
            from: workout, in: container.mainContext, done: Session.SetPlace(exercise: 0, set: 1)
        )
        #expect(session.orderedExercises[0].orderedSets.map(\.isCompleted) == [false, true, false])
        #expect(session.lastWorkedOn === session.orderedExercises[0])
    }

    @Test func aPlainStartOpensTheList() {
        #expect(Session.start(from: workout, in: container.mainContext).lastWorkedOn == nil)
    }

    @Test func sessionSetsFollowTheSameRules() {
        let entry = Session.start(from: workout, in: container.mainContext).orderedExercises[0]
        entry.removeSet(entry.orderedSets[0])
        entry.removeSet(entry.orderedSets[0])
        #expect(entry.orderedSets.map(\.kind) == [.normal])
        entry.addSet()
        #expect(entry.orderedSets.map(\.order) == [0, 1])
    }

    @Test func onlyTheFirstSetsCanBeWarmups() {
        let kinds: [SetKind] = [.warmup, .warmup, .normal, .normal]
        #expect(kinds.indices.map(kinds.canBeWarmup) == [true, true, true, false])
        #expect([SetKind.normal, .normal].canBeWarmup(at: 0))
        #expect(![SetKind.warmup, .drop, .normal].canBeWarmup(at: 2))
    }

    @Test func aWarmupBelowAWorkingSetBecomesOne() {
        row.sets = [SetKind.warmup, .warmup, .normal].map { PlannedSet(kind: $0) }
        train([20, 40, 60], daysAgo: 2)
        row.setKind(.normal, of: row.sets[0].id)
        #expect(row.setKinds == [.normal, .normal, .normal])
        #expect(weights == [20, 40, 60])
    }

    @Test func sessionWarmupsComeFirstToo() {
        let entry = Session.start(from: workout, in: container.mainContext).orderedExercises[0]
        entry.orderedSets[2].kind = .warmup
        entry.reorderSets(entry.orderedSets)
        #expect(entry.orderedSets.map(\.kind) == [.warmup, .normal, .normal])
    }

    @Test(arguments: [(2, -5000.0, [0, 2, 1]), (0, 5000.0, [0, 1, 2])])
    func dragsOnlyLandWhereAllowed(id: Int, distance: Double, expected: [Int]) throws {
        var drag = try #require(ReorderDrag(id: id, ids: [0, 1, 2], heights: [80, 80, 80]) { $0.first == 0 })
        drag.translation = distance
        #expect(drag.order == expected)
    }
}
