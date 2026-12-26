//
//  ExerciseInfoTests.swift
//  SupersetTests
//

import Foundation
import SwiftData
import Testing
import UIKit
@testable import Superset

@MainActor
struct ExerciseInfoTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        try StarterExercises.addMissing(to: context)
    }

    private func exercise(_ name: String) throws -> Exercise {
        try #require(try context.fetch(FetchDescriptor<Exercise>()).first { $0.name == name })
    }

    // MARK: - The library file

    @Test func everyEntryIsCompleteAndFindsItsExercises() throws {
        #expect(!ExerciseLibrary.all.isEmpty)
        for info in ExerciseLibrary.all {
            let exercise = try exercise(info.name)
            #expect(!info.muscles.isEmpty && !info.about.isEmpty && info.steps.count == 3 && !info.tags.isEmpty, "\(info.name)")
            #expect(exercise.variations.map(\.name) == info.variations, "\(info.name)")
            #expect(!info.variations.contains(info.name), "\(info.name)")
        }
    }

    @Test func everyPictureHasBothLayers() {
        for picture in ExerciseLibrary.all.compactMap(\.picture) {
            #expect(UIImage(named: "\(picture).lines") != nil, "\(picture)")
            #expect(UIImage(named: "\(picture).body") != nil, "\(picture)")
        }
    }

    @Test func someonesOwnExerciseDoesntGetOurTexts() {
        #expect(Exercise(name: "Squat", isCustom: true).info == nil)
    }

    @Test func archivedVariationsAreLeftOut() throws {
        try exercise("Overhead press").isArchived = true
        #expect(try exercise("Arnold press").variations.map(\.name) == ["Dumbbell shoulder press"])
    }

    @Test func tagsStartWithTheMusclesAndDontRepeat() throws {
        #expect(try exercise("Arnold press").tags == ["Shoulders", "Push", "Compound", "Upper body", "Dumbbell"])
        #expect(try exercise("Plank").tags == ["Core", "Bodyweight"])
    }

    // MARK: - Totals

    @Test func totalsCountCheckedSetsOfFinishedWorkouts() throws {
        let squat = try exercise("Squat")
        let workout = Workout(name: "Legs")
        context.insert(workout)
        workout.add([squat])

        #expect(squat.totals == ExerciseTotals())
        for isFinished in [true, true, false] {
            let session = Session.start(from: workout, in: context)
            let sets = session.orderedExercises[0].orderedSets
            for set in sets.prefix(2) {
                set.weightKg = 100
                set.reps = 5
                set.setCompleted(true)
            }
            sets[2].weightKg = 500
            sets[2].reps = 5
            if isFinished { session.endedAt = .now }
        }
        #expect(squat.totals == ExerciseTotals(timesLogged: 2, weightKg: 2_000, sets: 4, reps: 20))
    }

    @Test func totalWeightReadsWell() {
        #expect(SetFormatting.totalWeight(0, in: .kg) == "0 kg")
        #expect(SetFormatting.totalWeight(12_450.4, in: .kg) == "12,450 kg")
        #expect(SetFormatting.totalWeight(1_000, in: .lb) == "2,205 lb")
    }

    // MARK: - Names and pages

    @Test func namesSplitWhereTheyStartToMatch() {
        #expect(ExerciseChoiceRow.split("Seated arnold press", sharedWith: "Arnold press") == ("Seated", "arnold press"))
        #expect(ExerciseChoiceRow.split("Bench press", sharedWith: "Incline bench press") == ("", "Bench press"))
        #expect(ExerciseChoiceRow.split("Chin-up", sharedWith: "Pull-up") == ("Chin-up", ""))
    }

    @Test func aClosedPageStaysKnownWhileItSlidesOut() throws {
        let pages = InfoPages()
        let press = InfoPage(.info, try exercise("Arnold press"))
        let notes = InfoPage(.notes, press.exercise)
        pages.open(press)
        pages.open(notes)
        #expect(pages.top === notes)

        pages.goBack()
        #expect(pages.top === press)
        #expect(pages.pages == [press, notes])

        // Another page takes the place of the one that was leaving.
        let squat = InfoPage(.info, try exercise("Squat"))
        pages.open(squat)
        #expect(pages.pages == [press, squat])

        // Closing two at once: only the top one is seen leaving.
        pages.close(downTo: 0)
        #expect(pages.top == nil)
        #expect(pages.pages == [squat])
        pages.goBack()
        #expect(pages.openCount == 0)
    }
}
