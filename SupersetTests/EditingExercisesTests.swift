//
//  EditingExercisesTests.swift
//  SupersetTests
//
//  "Add exercises" opens with the workout's exercises ticked: ticking adds,
//  unticking removes, and nothing happens until Done.
//

import SwiftData
import Testing
@testable import Superset

@MainActor
struct EditingExercisesTests {
    private let container: ModelContainer
    private let workout: Workout
    private var context: ModelContext { container.mainContext }

    /// A workout with A, B and C, where B and C are a superset.
    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        workout = Workout(name: "Push day")
        container.mainContext.insert(workout)
        workout.add(["A", "B", "C"].map { Exercise(name: $0) })
        workout.orderedExercises[1].sets = [.warmup, .normal].map { PlannedSet(kind: $0) }
        workout.orderedExercises.toggleLink(after: 1)
    }

    private var chosen: [Exercise] { workout.orderedExercises.compactMap(\.exercise) }
    private var names: [String] { chosen.map(\.name) }

    @Test func theWorkoutsExercisesStartTicked() {
        let selection = ExerciseSelection()
        selection.start(with: chosen)
        #expect(selection.exercises == chosen)
    }

    @Test func untickingRemovesAndTickingAdds() throws {
        let selection = ExerciseSelection()
        selection.start(with: chosen)
        selection.pick(chosen[0])
        selection.pick(Exercise(name: "D"))
        workout.setExercises(selection.beforeLeaving)
        #expect(names == ["A", "B", "C", "D"], "new ones are in at once, unticked ones leave with the page")

        workout.setExercises(selection.exercises)
        try context.save()

        #expect(names == ["B", "C", "D"])
        #expect(workout.orderedExercises[0].setKinds == [.warmup, .normal])
        #expect(workout.orderedExercises.map(\.supersetGroup) == [1, 1, nil])
        #expect(try context.fetchCount(FetchDescriptor<WorkoutExercise>()) == 3)
    }

    @Test func untickingAndTickingAgainKeepsItAsItWas() {
        let selection = ExerciseSelection()
        selection.start(with: chosen)
        let b = chosen[1]
        for _ in 1...2 {
            selection.pick(b)
            workout.setExercises(selection.beforeLeaving)
        }
        workout.setExercises(selection.exercises)

        #expect(names == ["A", "B", "C"])
        #expect(workout.orderedExercises[1].setKinds == [.warmup, .normal])
        #expect(workout.orderedExercises.map(\.supersetGroup) == [nil, 1, 1])
    }

    @Test func everythingCanBeUnticked() {
        let selection = ExerciseSelection()
        selection.start(with: chosen)
        chosen.forEach(selection.pick)
        workout.setExercises(selection.exercises)
        #expect(workout.exercises.isEmpty)
    }

    @Test func aNewOneUntickedAgainIsGoneAtOnce() {
        let selection = ExerciseSelection()
        selection.start(with: chosen)
        let d = Exercise(name: "D")
        selection.pick(d)
        workout.setExercises(selection.beforeLeaving)
        selection.pick(d)
        workout.setExercises(selection.beforeLeaving)
        #expect(names == ["A", "B", "C"])
    }

    @Test func whatWasTakenOutDoesntComeBackWithTheNextTick() {
        let selection = ExerciseSelection()
        selection.start(with: chosen)
        selection.pick(chosen[0])
        workout.setExercises(selection.exercises)
        selection.settle()
        selection.pick(Exercise(name: "D"))
        workout.setExercises(selection.beforeLeaving)
        #expect(names == ["B", "C", "D"])
    }
}
