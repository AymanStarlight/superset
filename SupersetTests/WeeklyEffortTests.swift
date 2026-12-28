//
//  WeeklyEffortTests.swift
//  SupersetTests
//
//  The heights of the towers on a workout's card.
//

import Foundation
import Testing
@testable import Superset

struct WeeklyEffortTests {
    /// Pinned, so the tests don't depend on where they run. Weeks start on Monday.
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_GB")
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    /// December 2026, at noon. The 7th is a Monday. Day 0 is 30 November.
    private func dec(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    /// Four weeks up to Wednesday the 23rd.
    private func effort(_ sessions: [(Int, WeeklyEffort.Amount)]) -> WeeklyEffort {
        WeeklyEffort(sessions.map { (dec($0.0), $0.1) }, weeks: 4, now: dec(23), calendar: calendar)
    }

    private func lifted(_ weight: Double) -> WeeklyEffort.Amount { .init(weightKg: weight, reps: 30, sets: 3, weighted: 3) }

    @Test func nothingDoneIsFlat() {
        let effort = effort([])
        #expect(effort.weeks == [0, 0, 0, 0])
        #expect(effort.goal == 0)
    }

    @Test func aMissedWeekIsZeroAndTheGoalLooksPastIt() {
        let effort = effort([(1, lifted(900)), (8, lifted(1_000))])
        #expect(effort.weeks[2] == 0)
        #expect(effort.weeks[1] == 1)
        #expect(effort.goal == 1)
        #expect(effort.thisWeek == 0)
    }

    @Test func moreIsHigherAndSmallStepsShow() {
        let effort = effort([(1, lifted(950)), (8, lifted(1_000)), (15, lifted(1_050))])
        #expect(effort.weeks[0] < effort.weeks[1] - 0.05)
        #expect(effort.weeks[1] < effort.weeks[2] - 0.05)
    }

    @Test func twiceInAWeekAddsUp() {
        let effort = effort([(8, lifted(1_000)), (14, lifted(500)), (20, lifted(500))])
        #expect(effort.weeks[1] == effort.weeks[2])
    }

    @Test func halfwayThroughTheWeekStaysBelowTheGoal() {
        let effort = effort([(8, lifted(1_000)), (15, lifted(1_000)), (21, lifted(500))])
        #expect(effort.thisWeek > 0)
        #expect(effort.thisWeek < effort.goal)
        // A bad start doesn't lift the weeks before it.
        #expect(effort.weeks[1] == 1)
    }

    @Test func withoutWeightsItCountsReps() {
        let effort = effort([
            (8, .init(weightKg: 0, reps: 20, sets: 3)),
            (15, .init(weightKg: 20, reps: 40, sets: 3, weighted: 1)),
        ])
        #expect(effort.weeks[1] < effort.weeks[2])
        #expect(effort.weeks[1] > 0)
    }

    @Test func theWeekStartsOnMonday() {
        let effort = effort([(20, lifted(1_000)), (21, lifted(1_000))])
        #expect(effort.weeks == [0, 0, 1, 1])
    }

    @Test func sessionsFromBeforeAreLeftOut() {
        #expect(effort([(-3, lifted(9_000)), (8, lifted(1_000))]).weeks == [0, 1, 0, 0])
    }
}
