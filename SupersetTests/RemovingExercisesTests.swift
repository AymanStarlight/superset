//
//  RemovingExercisesTests.swift
//  SupersetTests
//

import SwiftData
import Testing
@testable import Superset

@MainActor
struct RemovingExercisesTests {
    private let container: ModelContainer
    private let workout = Workout(name: "Push day")
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context.insert(workout)
        workout.add(["A", "B", "C", "D"].map { name in
            let exercise = Exercise(name: name)
            context.insert(exercise)
            return exercise
        })
        try context.save()
    }

    private var names: [String?] { workout.orderedExercises.map { $0.exercise?.name } }
    private var groups: [Int?] { workout.orderedExercises.map(\.supersetGroup) }

    @Test func theRestCloseUpAndTheExerciseIsKept() throws {
        workout.remove(workout.orderedExercises[1])
        #expect(names == ["A", "C", "D"])
        #expect(workout.orderedExercises.map(\.order) == [0, 1, 2])

        try context.save()
        #expect(names == ["A", "C", "D"])
        #expect(try context.fetchCount(FetchDescriptor<WorkoutExercise>()) == 3)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 4)
    }

    @Test func theOuterTwoOfThreeStayLinked() {
        workout.orderedExercises.toggleLink(after: 0)
        workout.orderedExercises.toggleLink(after: 1)
        workout.remove(workout.orderedExercises[1])
        #expect(groups == [1, 1, nil])
    }

    @Test func halfAPairIsNoLongerASuperset() {
        workout.orderedExercises.toggleLink(after: 0)
        workout.orderedExercises.toggleLink(after: 2)
        workout.remove(workout.orderedExercises[0])
        #expect(groups == [nil, 1, 1])
    }

    @Test func removingBetweenTwoSupersetsKeepsThemApart() {
        workout.add([Exercise(name: "E")])
        workout.orderedExercises.toggleLink(after: 0)
        workout.orderedExercises.toggleLink(after: 3)
        workout.remove(workout.orderedExercises[2])
        #expect(groups == [1, 1, 2, 2])
    }
}
