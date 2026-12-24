//
//  ReplacingExercisesTests.swift
//  SupersetTests
//

import SwiftData
import Testing
@testable import Superset

@MainActor
struct ReplacingExercisesTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func exercise(_ name: String) -> Exercise {
        let exercise = Exercise(name: name)
        context.insert(exercise)
        return exercise
    }

    @Test func theNewExerciseKeepsThePlaceSetsAndSuperset() throws {
        let workout = Workout(name: "Push day")
        context.insert(workout)
        workout.add(["A", "B", "C"].map(exercise))
        let row = workout.orderedExercises[1]
        row.sets = [.warmup, .normal, .drop].map { PlannedSet(kind: $0) }
        workout.orderedExercises.toggleLink(after: 1)

        workout.replace(row, with: exercise("New"))
        try context.save()

        #expect(workout.orderedExercises.map { $0.exercise?.name } == ["A", "New", "C"])
        #expect(workout.orderedExercises[1].setKinds == [.warmup, .normal, .drop])
        #expect(workout.orderedExercises.map(\.supersetGroup) == [nil, 1, 1])
        // The old exercise stays in the library, but no longer belongs to the plan.
        let old = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.name == "B" })
        #expect(old.planEntries.isEmpty)
    }

    @Test func onlyOneReplacementCanBePicked() {
        let selection = ExerciseSelection()
        let (old, a, b) = (exercise("Old"), exercise("A"), exercise("B"))
        selection.start(with: [old, a], replacing: old)
        #expect(selection.exercises == [old], "the current one starts selected")
        [a, b, b].forEach(selection.pick)
        #expect(selection.exercises == [b])
        selection.pick(old)
        #expect(selection.exercises == [old])
    }
}
