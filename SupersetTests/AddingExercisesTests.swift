//
//  AddingExercisesTests.swift
//  SupersetTests
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct AddingExercisesTests {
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

    @Test func addedExercisesGoLastInTheOrderPicked() {
        let workout = Workout(name: "Push day")
        context.insert(workout)
        workout.add([exercise("Squat")])
        workout.add([exercise("Plank"), exercise("Dips")])

        #expect(workout.orderedExercises.map { $0.exercise?.name } == ["Squat", "Plank", "Dips"])
        #expect(workout.orderedExercises.allSatisfy { $0.setKinds == [.normal, .normal, .normal] })
        #expect(workout.orderedExercises.allSatisfy { $0.supersetGroup == nil })
    }

    @Test func starterExercisesSkipNamesThatExist() throws {
        _ = exercise("bench press")
        try StarterExercises.addMissing(to: context)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == StarterExercises.all.count)
    }

    @Test func starterExercisesAreOnlyAddedOnce() throws {
        let suite = "AddingExercisesTests-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        try StarterExercises.addOnFirstLaunch(to: context, defaults: defaults)
        let plank = try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.name == "Plank" })
        context.delete(plank)
        try StarterExercises.addOnFirstLaunch(to: context, defaults: defaults)

        #expect(try context.fetch(FetchDescriptor<Exercise>()).contains { $0.name == "Plank" } == false)
    }

    @Test func starterExerciseNamesAreUnique() {
        let names = StarterExercises.all.map { $0.name.lowercased() }
        #expect(Set(names).count == names.count)
    }

    @Test func filteringKeepsEveryExerciseForTheMuscle() {
        let row = Exercise(name: "Row", muscleGroups: [.back, .biceps])
        let curl = Exercise(name: "Curl", muscleGroups: [.biceps])
        let plank = Exercise(name: "Plank", muscleGroups: [.core])
        let all = [row, curl, plank]

        #expect(ExerciseChooser.exercises(all, for: [.biceps]) == [row, curl])
        #expect(ExerciseChooser.exercises(all, for: [.back]) == [row])
        #expect(ExerciseChooser.exercises(all, for: []) == all)
        #expect(ExerciseChooser.exercises(all, for: [.back, .core]).count == 2)
        // Only muscles that lead somewhere, A–Z.
        #expect(ExerciseChooser.muscles(in: all) == [.back, .biceps, .core])
    }

    @Test func sectionsAreAlphabetical() {
        let sections = ExerciseChooser.sections(of: ["Squat", "Bench press", "élévation", "Barbell row", "21s"].map(exercise))
        #expect(sections.map(\.letter) == ["#", "B", "E", "S"])
        #expect(sections[1].exercises.map(\.name) == ["Barbell row", "Bench press"])
    }
}
