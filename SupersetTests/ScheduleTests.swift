//
//  ScheduleTests.swift
//  SupersetTests
//
//  When a workout is up, the cooldown and the streak. And what the new-workout steps save.
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct ScheduleTests {
    /// Pinned, so the tests don't depend on where they run. Weeks start on Monday.
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_GB")
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    /// December 2026, at noon. The 7th is a Monday.
    private func dec(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func rhythm(_ schedule: Schedule, done days: [Int], today: Int, created: Int = 1) -> Rhythm {
        Rhythm(schedule, done: days.map { dec($0) }, created: dec(created), now: dec(today), calendar: calendar)
    }

    // MARK: - Every few days

    @Test(arguments: [(8, 1), (10, 1), (12, 1), (13, 0)])
    func lateIsFineButSkippingATurnIsNot(today: Int, streak: Int) {
        // Done on the 7th, so up on the 10th and again on the 13th.
        #expect(rhythm(.every(days: 3), done: [7], today: today).streak == streak)
    }

    @Test func streakCountsBackToTheFirstSkippedTurn() {
        // From the 1st to the 7th is two turns, so that one broke it.
        #expect(rhythm(.every(days: 3), done: [1, 7, 10, 14], today: 15).streak == 3)
    }

    @Test func twiceOnOneDayCountsOnce() {
        let done = [dec(7, hour: 8), dec(7, hour: 20), dec(8)]
        #expect(Rhythm(.every(days: 1), done: done, created: dec(1), now: dec(8), calendar: calendar).streak == 2)
    }

    @Test func cooldownRunsOutOnTheNextTurn() {
        let schedule = Schedule.every(days: 3)
        #expect(rhythm(schedule, done: [7], today: 7).cooldown == 1)
        let halfway = rhythm(schedule, done: [7], today: 9)
        #expect(halfway.cooldown > 0 && halfway.cooldown < 0.5)
        #expect(!halfway.isUp)
        let ready = rhythm(schedule, done: [7], today: 10)
        #expect(ready.cooldown == 0)
        #expect(ready.isUp)
    }

    // MARK: - Weekdays

    @Test func weekdaysCountTurnsNotDays() {
        // Mondays and Thursdays: 7, 10, 14, 17.
        let schedule = Schedule.weekdays([2, 5])
        #expect(schedule.turn(after: dec(7), in: calendar) == calendar.startOfDay(for: dec(10)))
        #expect(rhythm(schedule, done: [7, 10, 14], today: 15).streak == 3)
        // A day late for Thursday.
        #expect(rhythm(schedule, done: [7, 11], today: 11).streak == 2)
        // Skipped Thursday.
        #expect(rhythm(schedule, done: [7, 14], today: 14).streak == 1)
    }

    @Test func aNewWorkoutWaitsForItsFirstTurn() {
        #expect(rhythm(.every(days: 3), done: [], today: 8, created: 8).isUp)
        #expect(rhythm(.weekdays([3]), done: [], today: 8, created: 8).isUp)
        #expect(!rhythm(.weekdays([4]), done: [], today: 8, created: 8).isUp)
        #expect(rhythm(.weekdays([4]), done: [], today: 8, created: 8).streak == 0)
    }

    // MARK: - Text

    @Test(arguments: [
        (Schedule.every(days: 1), "Every day"), (.every(days: 3), "Every 3 days"),
        (.every(days: 7), "Once a week"), (.every(days: 14), "Every 2 weeks"),
        (.every(days: 84), "Every 12 weeks"), (.every(days: 90), "Every 90 days"),
        (.weekdays([2]), "Mondays"), (.weekdays([1, 2, 4]), "Mon, Wed, Sun"),
        (.weekdays([1, 7]), "Weekends"), (.weekdays([2, 3, 4, 5, 6]), "Weekdays"),
        (.weekdays([1, 2, 4, 6]), "4 days a week"), (.weekdays([1, 2, 3, 4, 5, 6, 7]), "Every day"),
    ])
    func text(schedule: Schedule, expected: String) {
        #expect(schedule.text(in: calendar) == expected)
    }

    @Test(arguments: [
        (Schedule.every(days: 2), "every 2 days"), (.every(days: 7), "once a week"), (.every(days: 14), "every 2 weeks"),
        (.weekdays([2]), "on Mondays"), (.weekdays([2, 4]), "on Mon, Wed"), (.weekdays([1, 7]), "on weekends"),
        (.weekdays([2, 3, 4, 5, 6]), "on weekdays"), (.weekdays([1, 2, 4, 6]), "4 days a week"),
    ])
    func phrase(schedule: Schedule, expected: String) {
        #expect(schedule.phrase(in: calendar) == expected)
    }

    // MARK: - The new workout

    @Test func theTypeSuggestsANameUntilItsChanged() {
        let draft = WorkoutDraft()
        draft.kind = .chest
        #expect(draft.name == "Chest")
        draft.kind = .legs
        #expect(draft.name == "Legs")
        draft.name = "Leg day"
        draft.kind = .chest
        #expect(draft.name == "Leg day")
    }

    @Test func aCustomWorkoutIsNamedAfterItsMuscles() {
        let draft = WorkoutDraft()
        #expect(draft.name == "")
        draft.muscles = [.triceps, .chest]
        #expect(draft.name == "Chest & Triceps")
        draft.muscles.insert(.core)
        #expect(draft.name == "Chest, Triceps & Core")
        draft.muscles.insert(.back)
        #expect(draft.name == "")
    }

    @Test func onlyCustomAsksForMuscles() {
        let draft = WorkoutDraft()
        for _ in 1...5 { draft.goOn() }
        #expect(draft.path == [.muscles, .name, .schedule])
        #expect(draft.progress == 1)
        draft.path = []
        draft.kind = .push
        #expect(draft.progress == 1.0 / 3)
        for _ in 1...5 { draft.goOn() }
        #expect(draft.path == [.name, .schedule])
    }

    @Test func savingKeepsTargetsAndSchedule() throws {
        let container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let draft = WorkoutDraft()
        draft.kind = .pull
        draft.name = " Pull day "
        #expect(draft.save(in: container.mainContext).schedule == nil)

        draft.weekdays = [5, 2]
        let workout = draft.save(in: container.mainContext)
        #expect(workout.name == "Pull day")
        #expect(workout.targets == [.back, .biceps])
        #expect(workout.schedule == .weekdays([2, 5]))

        draft.scheduleKind = .interval
        #expect(draft.save(in: container.mainContext).schedule == .every(days: 3))
    }
}
