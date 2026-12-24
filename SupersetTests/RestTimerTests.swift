//
//  RestTimerTests.swift
//  SupersetTests
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct RestTimerTests {
    private let container: ModelContainer
    private let workout = Workout(name: "Push day")
    private let session: Session
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private var rows: [SessionExercise] { session.orderedExercises }

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        container.mainContext.insert(workout)
        workout.add([Exercise(name: "A"), Exercise(name: "B")])
        session = Session.start(from: workout, in: container.mainContext, at: start)
    }

    private func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test func checkingOffASetStartsAMinute() {
        #expect(session.restElapsed(at: start) == nil)
        rows[0].setCompleted(true, rows[0].orderedSets[0], at: start)
        #expect(session.restElapsed(at: after(5)) == 5)
        #expect(session.restElapsed(at: after(60)) == nil)
    }

    @Test func theNextSetStartsItOver() {
        rows[0].setCompleted(true, rows[0].orderedSets[0], at: start)
        session.toggleRestPause(at: after(10))
        rows[0].setCompleted(true, rows[0].orderedSets[1], at: after(30))
        #expect(!session.isRestPaused)
        #expect(session.restElapsed(at: after(35)) == 5)
    }

    @Test func aPauseDoesNotCount() {
        session.startRest(at: start)
        session.toggleRestPause(at: after(10))
        #expect(session.restElapsed(at: after(500)) == 10)
        session.toggleRestPause(at: after(500))
        #expect(session.restElapsed(at: after(505)) == 15)
    }

    @Test func uncheckingTakesBackOnlyItsOwnRest() {
        rows[0].setCompleted(true, rows[0].orderedSets[0], at: start)
        rows[0].setCompleted(true, rows[0].orderedSets[1], at: after(20))
        rows[0].setCompleted(false, rows[0].orderedSets[0], at: after(25))
        #expect(session.restElapsed(at: after(25)) == 5)
        rows[0].setCompleted(false, rows[0].orderedSets[1], at: after(26))
        #expect(session.restElapsed(at: after(26)) == nil)
    }

    @Test func theLastSetOfTheWorkoutHasNoRest() {
        for row in rows {
            for set in row.orderedSets { row.setCompleted(true, set, at: start) }
        }
        #expect(session.restStartedAt == nil)
    }

    @Test func startingFromASetStartsItsRest() {
        let place = Session.SetPlace(exercise: 0, set: 0)
        let started = Session.start(from: workout, in: container.mainContext, at: start, done: place)
        #expect(started.restElapsed(at: after(1)) == 1)
    }

    // MARK: - Alert

    @Test func theAlertFollowsTheRest() {
        #expect(RestAlert(session) == nil)
        session.startRest(at: start)
        #expect(RestAlert(session)?.end == after(60))
        session.toggleRestPause(at: after(10))
        #expect(RestAlert(session) == nil)
        session.toggleRestPause(at: after(100))
        #expect(RestAlert(session)?.end == after(150))
        session.finish(at: after(110))
        #expect(RestAlert(session) == nil)
    }

    @Test func theAlertNamesTheExerciseToGoOnWith() {
        rows[1].setCompleted(true, rows[1].orderedSets[0], at: start)
        #expect(RestAlert(session)?.next == "B")
        for set in rows[1].orderedSets { rows[1].setCompleted(true, set, at: after(1)) }
        #expect(RestAlert(session)?.next == "A")
    }
}
