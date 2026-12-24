//
//  PlanChangesTests.swift
//  SupersetTests
//
//  When finishing asks to update the plan, and what that does.
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct PlanChangesTests {
    private let container: ModelContainer
    private let workout = Workout(name: "Push day")
    private let session: Session
    private let dips = Exercise(name: "Dips")
    private var entries: [SessionExercise] { session.orderedExercises }
    private var plan: [WorkoutExercise] { workout.orderedExercises }

    /// A plan of A, B and C, where B and C are a superset, and a session of it.
    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        context.insert(workout)
        context.insert(dips)
        workout.add(["A", "B", "C"].map { Exercise(name: $0) })
        workout.orderedExercises.toggleLink(after: 1)
        workout.orderedExercises[1].sets[2].weightKg = 50
        session = Session.start(from: workout, in: context)
        try context.save()
    }

    /// After updating, the plan matches the session and there's nothing left to ask.
    private func update() throws {
        session.updatePlan()
        try container.mainContext.save()
        #expect(session.planChanges.isEmpty)
        #expect(plan.map(\.exercise?.name) == entries.map(\.exercise?.name))
        #expect(plan.map(\.setKinds) == entries.map { $0.orderedSets.map(\.kind) })
        #expect(plan.map(\.supersetGroup) == entries.map(\.supersetGroup))
        #expect(plan.map(\.order) == Array(plan.indices))
    }

    @Test func numbersAndSkippedSetsAreNotChanges() {
        entries[0].orderedSets[0].weightKg = 100
        entries[0].setCompleted(true, entries[0].orderedSets[0])
        #expect(session.planChanges.isEmpty)
    }

    @Test func addingAndRemoving() throws {
        session.setExercises([entries[1], entries[2]].compactMap(\.exercise) + [dips])
        #expect(session.planChanges == [.added("Dips"), .removed("A")])
        try update()
    }

    @Test func replacing() throws {
        session.replace(entries[0], with: dips)
        #expect(session.planChanges == [.added("Dips"), .removed("A")])
        try update()
        #expect(plan[0].exercise === dips)
    }

    @Test func undoneChangesDontCount() {
        let original = entries[0].exercise!
        session.replace(entries[0], with: dips)
        session.replace(entries[0], with: original)
        entries[0].addSet()
        entries[0].removeSet(entries[0].orderedSets[3])
        #expect(session.planChanges.isEmpty)
    }

    @Test func setsAddedRemovedAndRetyped() throws {
        entries[0].addSet()
        entries[1].removeSet(entries[1].orderedSets[0])
        entries[2].orderedSets[0].kind = .warmup
        #expect(session.planChanges == [.setCount(1, of: "A"), .setCount(-1, of: "B"), .setTypes(of: "C")])
        try update()
    }

    @Test func reordering() throws {
        session.move(entries[0], to: 2)
        #expect(session.planChanges == [.order])
        try update()
    }

    @Test func supersets() throws {
        entries.toggleLink(after: 1)
        #expect(session.planChanges == [.supersets])
        try update()
    }

    /// Linking dips with A makes B and C group 2 instead of 1.
    @Test func newGroupNumbersAreNotAChange() throws {
        session.add([dips])
        session.move(entries[3], to: 0)
        entries.toggleLink(after: 0)
        #expect(entries.map(\.supersetGroup) == [1, 1, 2, 2])
        #expect(session.planChanges == [.added("Dips")])
        try update()
    }

    @Test func skippedExercisesKeepTheirTargets() throws {
        entries[1].addSet()
        session.move(entries[1], to: 0)
        try update()
        session.finish()
        #expect(plan[0].exercise?.name == "B")
        #expect(plan[0].sets.map(\.weightKg) == [nil, nil, 50, nil])
    }

    @Test func withoutAPlanOrExercisesThereIsNothingToAsk() {
        for entry in entries { session.remove(entry) }
        #expect(session.planChanges.isEmpty)
        session.workout = nil
        session.add([dips])
        #expect(session.planChanges.isEmpty)
    }

    @Test func summaryShortensLongLists() {
        #expect([PlanChange.setCount(1, of: "A"), .setCount(-2, of: "B")].summary == "1 more set of A · 2 fewer sets of B")
        #expect([PlanChange.added("A"), .added("B"), .removed("C"), .order, .supersets].summary
            == "Added A · Added B · Removed C · 2 more changes")
    }
}
