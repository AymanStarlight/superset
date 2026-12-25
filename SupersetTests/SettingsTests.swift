//
//  SettingsTests.swift
//  SupersetTests
//
//  The unit, and which rest length counts where (ADR 0013).
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct WeightUnitTests {
    @Test func showsPoundsInHalves() {
        #expect(SetFormatting.weight(60, in: .lb) == "132.5 lb")
        #expect(SetFormatting.previous(SetEntry(order: 0, weightKg: 100, reps: 5), in: .lb) == "220.5 × 5")
    }

    /// Every number the wheel can stop at has to come back as it was picked.
    @Test func poundsSurviveBeingSavedAsKilograms() {
        for pounds in stride(from: -999, through: 999, by: 0.5) {
            #expect(WeightUnit.lb.value(fromKg: WeightUnit.lb.kg(from: pounds)) == pounds)
        }
    }

    @Test func theWheelTakesWholePounds() {
        let input = NumberInput(kind: .weight, value: 132.5, unit: .lb)
        #expect([-1, 0, 1, 2].map { input.value($0, stopsFrom: 132.5) } == [132, 132.5, 133, 134])
    }
}

@MainActor
struct AppSettingsTests {
    @Test func startsWithDefaultsAndRemembersChanges() throws {
        let name = "test-\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }

        let settings = AppSettings(store: store)
        #expect(settings.unit == .kg)
        #expect(settings.rest == RestSetting(isOn: true, seconds: 60, countsDown: true))
        #expect(settings.soundLevel == 10)
        settings.unit = .lb
        settings.soundLevel = 0
        settings.rest = RestSetting(isOn: false, seconds: 150, countsDown: false)

        let reopened = AppSettings(store: store)
        #expect(reopened.unit == .lb)
        #expect(reopened.soundLevel == 0)
        #expect(reopened.rest == RestSetting(isOn: false, seconds: 150, countsDown: false))
    }
}

@MainActor
struct RestLengthTests {
    private let container: ModelContainer
    private let workout = Workout(name: "Push day")
    private let session: Session
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private var rows: [SessionExercise] { session.orderedExercises }
    private var plan: [WorkoutExercise] { workout.orderedExercises }

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        container.mainContext.insert(workout)
        workout.add([Exercise(name: "A"), Exercise(name: "B")])
        session = Session.start(from: workout, in: container.mainContext, at: start)
    }

    private func check(_ row: SessionExercise, setting: RestSetting = RestSetting()) {
        row.setCompleted(true, row.orderedSets.first { !$0.isCompleted }!, at: start, rest: setting)
    }

    @Test func theExerciseGoesBeforeTheWorkoutAndTheWorkoutBeforeTheApp() {
        check(rows[0], setting: RestSetting(seconds: 90))
        #expect(session.restLength == 90)
        workout.restSeconds = 120
        check(rows[0])
        #expect(session.restLength == 120)
        rows[0].restSeconds = 180
        check(rows[0])
        #expect(session.restLength == 180)
        check(rows[1])
        #expect(session.restLength == 120)
    }

    @Test func offMeansNoRestUnlessThereIsAnOwnLength() {
        let off = RestSetting(isOn: false)
        check(rows[0], setting: off)
        #expect(session.restStartedAt == nil)
        rows[0].restSeconds = 30
        check(rows[0], setting: off)
        #expect(session.restElapsed(at: start.addingTimeInterval(29)) == 29)
    }

    /// Without this, the old rest would go on after a set that has none.
    @Test func aSetWithoutARestEndsTheOneBefore() {
        check(rows[0])
        check(rows[1], setting: RestSetting(isOn: false))
        #expect(session.restStartedAt == nil)
    }

    @Test func anAnswerCountsNowAndNextTime() {
        check(rows[0])
        session.chooseRest(150, for: rows[0])
        #expect(session.restEnd == start.addingTimeInterval(150))
        #expect(plan[0].restSeconds == 150)
        session.finish(at: start)

        let next = Session.start(from: workout, in: container.mainContext, at: start).orderedExercises
        #expect(next.map(\.restSeconds) == [150, nil])
        #expect(next.map(\.isRestChosen) == [true, false])
    }

    @Test func keepingTheDefaultIsAnAnswerToo() {
        check(rows[0])
        session.chooseRest(nil, for: rows[0])
        #expect(session.restLength == 60)
        #expect(plan[0].isRestChosen)
        #expect(plan[0].restSeconds == nil)
    }

    @Test func aLateAnswerLeavesAnotherExercisesRestAlone() {
        check(rows[0])
        rows[1].setCompleted(true, rows[1].orderedSets[0], at: start.addingTimeInterval(5))
        session.chooseRest(300, for: rows[0])
        #expect(session.restLength == 60)
    }

    @Test func anotherExerciseIsAskedAgain() {
        session.chooseRest(150, for: rows[0])
        session.replace(rows[0], with: Exercise(name: "C"))
        workout.replace(plan[0], with: Exercise(name: "C"))
        #expect(!rows[0].isRestChosen && rows[0].restSeconds == nil)
        #expect(!plan[0].isRestChosen && plan[0].restSeconds == nil)
    }

    @Test func updatingThePlanKeepsAnAddedExercisesLength() {
        session.add([Exercise(name: "C")])
        session.chooseRest(45, for: rows[2])
        session.updatePlan()
        #expect(plan[2].restSeconds == 45)
        #expect(plan[2].isRestChosen)
    }

    @Test(arguments: [(0.0, 60.0, 0.0), (0.9, 60, 0), (4.9999, 55, 5), (5.0001, 55, 5), (59.5, 1, 59)])
    func countsDownOrUp(elapsed: TimeInterval, down: TimeInterval, up: TimeInterval) {
        #expect(RestSetting.shownSeconds(elapsed: elapsed, of: 60, countsDown: true) == down)
        #expect(RestSetting.shownSeconds(elapsed: elapsed, of: 60, countsDown: false) == up)
    }
}
