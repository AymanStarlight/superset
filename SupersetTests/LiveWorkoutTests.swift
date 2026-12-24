//
//  LiveWorkoutTests.swift
//  SupersetTests
//
//  What the bar on the home screen and the Live Activity say about a workout.
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct LiveWorkoutTests {
    private let container: ModelContainer
    private let session: Session
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private var rows: [SessionExercise] { session.orderedExercises }

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let workout = Workout(name: "Push day")
        container.mainContext.insert(workout)
        workout.add([Exercise(name: "A"), Exercise(name: "B")])
        session = Session.start(from: workout, in: container.mainContext, at: start)
    }

    private func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    private func finish(_ row: SessionExercise, at date: Date) {
        for set in row.orderedSets { row.setCompleted(true, set, at: date) }
    }

    @Test func aNewWorkoutHasNothingDoneAndNoRest() {
        let live = LiveWorkout(session, at: start)
        #expect(live.activity == WorkoutActivity(title: "Push day", startedAt: start))
        #expect(live.state == .init(doneExercises: 0, exercises: 2, rest: nil))
    }

    @Test func countsFinishedExercises() {
        finish(rows[0], at: start)
        let live = LiveWorkout(session, at: start)
        #expect(live.state.doneExercises == 1)
        #expect(live.state.progress == 0.5)
    }

    @Test func countsTheSetsOfTheOpenExercise() throws {
        try container.mainContext.save()
        rows[1].setCompleted(true, rows[1].orderedSets[0], at: start)
        let live = LiveWorkout(session, page: rows[1].persistentModelID, at: start)
        #expect(live.state.open == .init(name: "B", doneSets: 1, sets: rows[1].sets.count))
        #expect(live.state.done == 1)
        #expect(live.state.total == rows[1].sets.count)
    }

    @Test func aRemovedPageFallsBackToExercises() throws {
        try container.mainContext.save()
        let page = rows[1].persistentModelID
        session.remove(rows[1])
        let live = LiveWorkout(session, page: page, at: start)
        #expect(live.state.open == nil)
        #expect(live.state.total == 1)
    }

    @Test func aRestNamesTheExerciseToGoOnWith() {
        rows[0].setCompleted(true, rows[0].orderedSets[0], at: start)
        #expect(LiveWorkout(session, at: start).state.rest?.next == "A")
        finish(rows[0], at: start)
        #expect(LiveWorkout(session, at: start).state.rest?.next == "B")
    }

    @Test func theRestIsLeftOutOnceItsTimeIsUp() throws {
        rows[0].setCompleted(true, rows[0].orderedSets[0], at: start)
        let rest = try #require(LiveWorkout(session, at: after(59)).state.rest)
        #expect(rest.end == after(60))
        #expect(rest.elapsed(at: after(59)) == 59)
        #expect(rest.elapsed(at: after(60)) == nil)
        #expect(LiveWorkout(session, at: after(60)).state.rest == nil)
    }

    @Test func aPausedRestStandsStill() throws {
        rows[0].setCompleted(true, rows[0].orderedSets[0], at: start)
        session.toggleRestPause(at: after(20))
        let rest = try #require(LiveWorkout(session, at: after(500)).state.rest)
        #expect(rest.isPaused)
        #expect(rest.elapsed(at: after(500)) == 20)
    }

    /// The Live Activity gets the data as JSON; it's found again by comparing it.
    @Test func survivesTheTripToTheWidget() throws {
        let activity = WorkoutActivity(title: "Push day", startedAt: .now)
        let copy = try JSONDecoder().decode(WorkoutActivity.self, from: JSONEncoder().encode(activity))
        #expect(copy == activity)
    }
}
