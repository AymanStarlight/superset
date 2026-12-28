//
//  WorkoutFolderTests.swift
//  SupersetTests
//

import Foundation
import SwiftData
import Testing
@testable import Superset

/// Push, Pull, Legs and Arms on the home screen, in that order.
@MainActor
struct WorkoutFolderTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private let push, pull, legs, arms: Workout

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let workouts = ["Push", "Pull", "Legs", "Arms"].map { Workout(name: $0) }
        for workout in workouts { container.mainContext.insert(workout) }
        Workout.setOrder(workouts)
        (push, pull, legs, arms) = (workouts[0], workouts[1], workouts[2], workouts[3])
    }

    private var home: [String] {
        HomeItem.all(in: context).map { $0.workout?.name ?? "[\($0.folder?.name ?? "")]" }
    }

    @Test func aFolderComesInThePlaceOfTheFirstWorkout() {
        let folder = WorkoutFolder.make(named: "Main", with: [legs, push], in: context)
        #expect(home == ["Pull", "[Main]", "Arms"])
        #expect(folder.orderedWorkouts.map(\.name) == ["Legs", "Push"])
        folder.add(arms)
        #expect(home == ["Pull", "[Main]"])
        #expect(folder.orderedWorkouts.map(\.name) == ["Legs", "Push", "Arms"])
    }

    @Test func aWorkoutTakenOutComesAfterItsFolder() {
        let folder = WorkoutFolder.make(named: "Main", with: [push, pull], in: context)
        folder.takeOut(push, in: context)
        #expect(home == ["[Main]", "Push", "Legs", "Arms"])
        // An empty folder stays: it was made on purpose.
        folder.takeOut(pull, in: context)
        #expect(home == ["[Main]", "Pull", "Push", "Legs", "Arms"])
        #expect(folder.workouts.isEmpty)
    }

    @Test func deletingAFolderKeepsItsWorkoutsInPlace() throws {
        let folder = WorkoutFolder.make(named: "Main", with: [pull, legs], in: context)
        try context.save()
        folder.delete(from: context)
        try context.save()
        #expect(home == ["Push", "Pull", "Legs", "Arms"])
        #expect(try context.fetchCount(FetchDescriptor<WorkoutFolder>()) == 0)
    }

    @Test func aNewWorkoutGoesInFrontOfWhereItWasMade() {
        let folder = WorkoutFolder.make(named: "Main", with: [push, pull], in: context)
        let draft = WorkoutDraft()
        draft.kind = .back
        draft.save(to: folder, in: context)
        #expect(folder.orderedWorkouts.map(\.name) == ["Back", "Push", "Pull"])
        draft.save(in: context)
        #expect(home == ["Back", "[Main]", "Legs", "Arms"])
    }

    @Test func foldersAndWorkoutsShareOneOrder() {
        WorkoutFolder.make(named: "Main", with: [push, pull], in: context)
        HomeItem.setOrder(HomeItem.all(in: context).reversed())
        #expect(home == ["Arms", "Legs", "[Main]"])
    }
}
