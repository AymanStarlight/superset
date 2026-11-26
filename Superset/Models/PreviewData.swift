//
//  PreviewData.swift
//  Superset
//
//  Realistic sample data for #Previews: a Push day plan, one finished past
//  session (so "previous" values exist) and an active session started from
//  the plan. Debug builds only.
//

#if DEBUG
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

    private static func seed(_ context: ModelContext) {
        let bench = Exercise(name: "Bench press", muscleGroups: [.chest, .triceps])
        let press = Exercise(name: "Overhead press", muscleGroups: [.shoulders])
        let dips = Exercise(name: "Dips", muscleGroups: [.triceps, .chest])
        [bench, press, dips].forEach(context.insert)

        let pushDay = Workout(name: "Push day")
        context.insert(pushDay)
        let plan: [(Exercise, [SetKind])] = [
            (bench, [.warmup, .normal, .normal, .drop]),
            (press, [.normal, .normal, .normal]),
            (dips, [.normal, .normal, .normal]),
        ]
        for (order, item) in plan.enumerated() {
            let row = WorkoutExercise(order: order, exercise: item.0, plannedSets: item.1)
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

        _ = Session.start(from: pushDay, in: context)
    }
}
#endif
