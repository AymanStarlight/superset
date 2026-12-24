//
//  PreviewData.swift
//  Superset
//
//  Realistic sample data: a Push day plan and one finished past session (so
//  "previous" values exist). Previews also get an active session. `seedIfEmpty`
//  gives a fresh install something to start; it's only
//  called in Debug builds. The file itself can't be Debug-only: Release builds
//  still compile every #Preview.
//

import Foundation
import SwiftData

@MainActor
enum PreviewData {
    static func makeContainer() -> ModelContainer {
        do {
            let container = try ModelContainer(
                for: Workout.self, Session.self, Exercise.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
            seed(container.mainContext)
            try StarterExercises.addMissing(to: container.mainContext)
            _ = Session.start(from: pushDay(in: container.mainContext), in: container.mainContext)
            return container
        } catch {
            fatalError("Preview container failed: \(error)")
        }
    }

    /// The session in progress (the one without an end date).
    static func activeSession(in context: ModelContext) -> Session {
        let descriptor = FetchDescriptor<Session>(predicate: #Predicate { $0.endedAt == nil })
        guard let session = try? context.fetch(descriptor).first else {
            fatalError("Preview data has no active session")
        }
        return session
    }

    /// Called at launch in Debug builds. Looks at the exercises, not the plans: after
    /// deleting every plan, the sample shouldn't come back.
    static func seedIfEmpty(_ context: ModelContext) {
        guard (try? context.fetchCount(FetchDescriptor<Exercise>())) == 0 else { return }
        seed(context)
    }

    private static func pushDay(in context: ModelContext) -> Workout {
        guard let workout = try? context.fetch(FetchDescriptor<Workout>()).first else {
            fatalError("Preview data has no plan")
        }
        return workout
    }

    private static func seed(_ context: ModelContext) {
        let bench = Exercise(name: "Bench press", muscleGroups: [.chest, .triceps])
        let press = Exercise(name: "Overhead press", muscleGroups: [.shoulders])
        let dips = Exercise(name: "Dips", muscleGroups: [.triceps, .chest])
        [bench, press, dips].forEach(context.insert)

        let pushDay = Workout(name: "Push day")
        context.insert(pushDay)
        // Overhead press and dips alternate as a superset (ADR 0004).
        let plan: [(Exercise, [SetKind], Int?)] = [
            (bench, [.warmup, .normal, .normal, .drop], nil),
            (press, [.normal, .normal, .normal], 1),
            (dips, [.normal, .normal, .normal], 1),
        ]
        for (order, item) in plan.enumerated() {
            let row = WorkoutExercise(order: order, exercise: item.0, supersetGroup: item.2, plannedSets: item.1)
            context.insert(row)
            row.workout = pushDay
        }

        let threeDaysAgo = Date.now.addingTimeInterval(-3 * 86_400)
        let past = Session.start(from: pushDay, in: context, at: threeDaysAgo)
        let pastValues: [[(Double, Int)]] = [
            [(20, 12), (60, 8), (60, 7), (45, 10)],
            [(40, 8), (40, 8), (40, 6)],
            [(0, 12), (0, 10), (0, 9)],
        ]
        for (exercise, values) in zip(past.orderedExercises, pastValues) {
            for (set, value) in zip(exercise.orderedSets, values) {
                set.weightKg = value.0
                set.reps = value.1
                set.setCompleted(true, at: threeDaysAgo)
            }
        }
        past.finish(at: threeDaysAgo.addingTimeInterval(3_600))
    }
}
