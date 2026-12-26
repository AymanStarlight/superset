//
//  ExerciseProgressTests.swift
//  SupersetTests
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct ExerciseProgressTests {
    private let container: ModelContainer
    private let bench = Exercise(name: "Bench press")
    private let calendar = Calendar.current
    /// Noon, so a few hours more or less stay on the same day.
    private let noon: Date

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        container.mainContext.insert(bench)
        noon = calendar.startOfDay(for: .now).addingTimeInterval(12 * 3_600)
    }

    private func date(daysAgo: Int, hours: Double = 0) -> Date {
        calendar.date(byAdding: .day, value: -daysAgo, to: noon)!.addingTimeInterval(hours * 3_600)
    }

    @discardableResult
    private func log(_ sets: [(Double?, Int?)], at date: Date, kind: SetKind = .normal, isDone: Bool = true, isFinished: Bool = true) -> Session {
        let session = Session(title: "Push day", startedAt: date)
        container.mainContext.insert(session)
        let entry = SessionExercise(order: 0)
        container.mainContext.insert(entry)
        entry.exercise = bench
        entry.session = session
        for (index, value) in sets.enumerated() {
            let set = SetEntry(order: index, kind: kind, weightKg: value.0, reps: value.1)
            container.mainContext.insert(set)
            set.sessionExercise = entry
            if isDone { set.setCompleted(true, at: date.addingTimeInterval(Double(index) * 60)) }
        }
        if isFinished { session.endedAt = date.addingTimeInterval(3_600) }
        return session
    }

    @Test func everyDayHasItsBestSet() {
        log([(60, 8), (65, 5)], at: date(daysAgo: 0))
        log([(50, 8), (55, 5)], at: date(daysAgo: 3))
        // The second workout of that day.
        log([(57.5, 3)], at: date(daysAgo: 3, hours: 5))
        #expect(bench.progress(.heaviest).map(\.value) == [57.5, 65])
    }

    @Test func theSameWeightForMoreRepsWins() {
        log([(60, 6), (60, 9), (60, 9)], at: noon)
        let best = bench.progress(.heaviest)
        #expect(best.map(\.reps) == [9])
        #expect(best.first?.date == noon.addingTimeInterval(60))
    }

    @Test func aWorkoutPastMidnightIsOneDay() {
        let late = calendar.startOfDay(for: noon).addingTimeInterval(-30)
        log([(60, 8), (65, 8)], at: late)
        #expect(bench.progress(.heaviest).map(\.value) == [65])
    }

    @Test func onlyTickedWorkingSetsOfFinishedWorkoutsCount() {
        log([(100, 1)], at: date(daysAgo: 1), kind: .warmup)
        log([(100, 1)], at: date(daysAgo: 2), isDone: false)
        log([(100, 1)], at: date(daysAgo: 3), isFinished: false)
        #expect(bench.progress(.heaviest).isEmpty)
        #expect(bench.isLoggedWithWeight)
    }

    @Test func theEstimateSeesMoreReps() throws {
        log([(60, 8)], at: date(daysAgo: 7))
        log([(60, 11)], at: noon)
        #expect(bench.progress(.heaviest).map(\.value) == [60, 60])
        #expect(bench.progress(.oneRepMax).map(\.value) == [76, 82])
        #expect(ProgressMetric.oneRepMax(100, reps: 1) == 100)
    }

    @Test func exercisesWithoutWeightCountReps() {
        log([(0, 12), (nil, 15), (0, 9)], at: noon)
        #expect(!bench.isLoggedWithWeight)
        #expect(bench.progress(.heaviest).isEmpty)
        #expect(bench.progress(.mostReps).map(\.value) == [15])
        // From the first set with weight on.
        log([(5, 8)], at: date(daysAgo: 1))
        #expect(bench.isLoggedWithWeight)
    }

    @Test func rangesEndNow() {
        let first = date(daysAgo: 400)
        #expect(ProgressRange.all.start(first: first, now: noon) == first)
        #expect(ProgressRange.all.start(first: noon, now: noon) == noon.addingTimeInterval(-7 * 86_400))
        #expect(ProgressRange.all.start(first: nil, now: noon) == noon.addingTimeInterval(-7 * 86_400))
        #expect(ProgressRange.year.start(first: first, now: noon) == calendar.date(byAdding: .year, value: -1, to: noon))
    }

    @Test(arguments: [
        ([72, 99], [70, 80, 90, 100, 110]), ([60], [50, 55, 60, 65, 70]), ([2.5], [0, 5, 10, 15, 20]),
        ([60, 82.5], [50, 60, 70, 80, 90]), ([], [5]),
    ] as [([Double], [Double])])
    func linesAreRound(_ values: [Double], _ lines: [Double]) {
        #expect(ProgressScale.lines(for: values, smallestStep: 5) == lines)
    }

    @Test func everythingFitsBetweenTheLines() {
        for low in stride(from: 0.5, to: 400, by: 7.3) {
            for spread in stride(from: 0.0, to: 300, by: 11.7) {
                let lines = ProgressScale.lines(for: [low, low + spread], smallestStep: 5)
                #expect(lines.count == 5 && lines[0] >= 0 && lines[0] <= low && lines[4] >= low + spread)
            }
        }
    }
}
