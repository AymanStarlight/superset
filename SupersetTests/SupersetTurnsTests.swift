//
//  SupersetTurnsTests.swift
//  SupersetTests
//

import Foundation
import SwiftData
import Testing
@testable import Superset

/// A and B are a superset, C is on its own. Three sets each.
@MainActor
struct SupersetTurnsTests {
    private let container: ModelContainer
    private let session: Session
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private var a: SessionExercise { session.orderedExercises[0] }
    private var b: SessionExercise { session.orderedExercises[1] }
    private var c: SessionExercise { session.orderedExercises[2] }

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let workout = Workout(name: "Push day")
        container.mainContext.insert(workout)
        workout.add(["A", "B", "C"].map { Exercise(name: $0) })
        workout.orderedExercises.toggleLink(after: 0)
        session = Session.start(from: workout, in: container.mainContext, at: start)
    }

    private func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    private func check(_ entry: SessionExercise, _ set: Int, at seconds: TimeInterval) {
        entry.setCompleted(true, entry.orderedSets[set], at: after(seconds))
    }

    @Test func setsAlternateWithOneRestPerRound() {
        check(a, 0, at: 0)
        #expect(session.supersetTurn === b)
        #expect(session.restStartedAt == nil)
        check(b, 0, at: 10)
        #expect(session.supersetTurn === a)
        #expect(session.restStartedAt == after(10))
        #expect(RestAlert(session)?.next == "A")
        // Starting the next round early ends the rest.
        check(a, 1, at: 20)
        #expect(session.supersetTurn === b)
        #expect(session.restStartedAt == nil)
    }

    @Test func threeExercisesGoRoundInOrder() {
        session.orderedExercises.toggleLink(after: 1)
        check(a, 0, at: 0)
        #expect(session.supersetTurn === b)
        check(b, 0, at: 1)
        #expect(session.supersetTurn === c)
        #expect(session.restStartedAt == nil)
        check(c, 0, at: 2)
        #expect(session.supersetTurn === a)
        #expect(session.restStartedAt == after(2))
    }

    @Test func warmUpsStayAndRest() {
        a.orderedSets[0].kind = .warmup
        check(a, 0, at: 0)
        #expect(session.supersetTurn == nil)
        #expect(session.restStartedAt == start)
        check(a, 1, at: 1)
        #expect(session.supersetTurn === b)
    }

    @Test func theLongerExerciseFinishesOnItsOwn() {
        b.removeSet(b.orderedSets[2])
        for set in 0..<2 {
            check(a, set, at: Double(set * 10))
            check(b, set, at: Double(set * 10 + 5))
        }
        #expect(session.supersetTurn === a)
        a.addSet()
        check(a, 2, at: 30)
        #expect(session.supersetTurn == nil)
        #expect(session.current === a)
        #expect(session.restStartedAt == after(30))
    }

    @Test func afterTheSupersetTheNextExerciseIsUp() {
        for set in 0..<3 {
            check(a, set, at: Double(set * 10))
            check(b, set, at: Double(set * 10 + 5))
        }
        #expect(session.supersetTurn == nil)
        #expect(session.upNext(besides: b) === c)
        #expect(session.restStartedAt == after(25))
    }

    @Test func exercisesOnTheirOwnStay() {
        check(c, 0, at: 0)
        #expect(session.supersetTurn == nil)
        #expect(session.restStartedAt == start)
    }

    @Test func dropSetsGoAlongBeforeTheSwitch() {
        a.orderedSets[1].kind = .drop
        check(a, 0, at: 0)
        #expect(a.completedCount == 2)
        #expect(session.supersetTurn === b)
    }

    @Test func aSkippedWarmUpDoesNotCallYouBack() {
        a.orderedSets[0].kind = .warmup
        check(a, 1, at: 0)
        check(a, 2, at: 1)
        check(b, 0, at: 2)
        #expect(session.supersetTurn == nil)
    }
}
