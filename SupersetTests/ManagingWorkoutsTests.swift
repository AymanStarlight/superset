//
//  ManagingWorkoutsTests.swift
//  SupersetTests
//
//  Changing, moving and deleting workouts after they were made.
//

import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct ManagingWorkoutsTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func add(_ name: String, daysAgo: Double = 0) -> Workout {
        let workout = Workout(name: name, createdAt: .now.addingTimeInterval(-daysAgo * 86_400))
        context.insert(workout)
        return workout
    }

    private var names: [String] { get throws { try context.fetch(FetchDescriptor(sortBy: Workout.homeOrder)).map(\.name) } }

    // MARK: - Order

    @Test func oldWorkoutsKeepNewestFirstAndNewOnesGoInFront() throws {
        let push = add("Push", daysAgo: 2), pull = add("Pull", daysAgo: 1)
        #expect(try names == ["Pull", "Push"])

        Workout.setOrder([push, pull])
        #expect(try names == ["Push", "Pull"])

        let draft = WorkoutDraft()
        draft.kind = .legs
        draft.save(in: context)
        #expect(try names == ["Legs", "Push", "Pull"])
    }

    private func drag(_ id: String, by translation: CGSize, columns: Int = 2) -> GridDrag<String>? {
        // Cells of 100 by 100.
        let cells = GridCells(columns: columns, gap: 10, aspect: 1, width: columns == 2 ? 210 : 100)
        var drag = GridDrag(id: id, ids: ["a", "b", "c", "d", "e"], cells: cells)
        drag?.translation = translation
        return drag
    }

    @Test func aCardLandsInTheNearestPlaceAndOthersMakeRoom() throws {
        // Down and to the right, onto d.
        let drag = try #require(drag("a", by: CGSize(width: 90, height: 100)))
        #expect(drag.order == ["b", "c", "d", "a", "e"])
        #expect(drag.settledTranslation == CGSize(width: 110, height: 110))
        // One place back is to the left, or to the end of the row above.
        #expect(drag.shift(of: "b") == CGSize(width: -110, height: 0))
        #expect(drag.shift(of: "c") == CGSize(width: 110, height: -110))
        #expect(drag.shift(of: "e") == .zero)
    }

    @Test func aCardStaysInTheGridAndNothingMovesOverTheTrash() throws {
        #expect(try #require(drag("b", by: CGSize(width: 900, height: 900))).order == ["a", "c", "d", "e", "b"])
        #expect(try #require(drag("c", by: CGSize(width: 0, height: -120), columns: 1)).order == ["a", "c", "b", "d", "e"])

        var overTrash = try #require(drag("a", by: CGSize(width: 90, height: 100)))
        overTrash.isOutside = true
        #expect(overTrash.order == ["a", "b", "c", "d", "e"])
        #expect(overTrash.shift(of: "b") == .zero)
        #expect(overTrash.settledTranslation == .zero)
    }

    // MARK: - Settings

    @Test(arguments: [Schedule.weekdays([2, 5]), .every(days: 9), nil])
    func editingStartsWithWhatIsThere(schedule: Schedule?) {
        let workout = add("Arms")
        workout.targets = [.biceps, .triceps]
        workout.schedule = schedule

        let draft = WorkoutDraft(editing: workout)
        #expect(draft.name == "Arms")
        draft.update(workout)
        #expect(workout.targets == [.biceps, .triceps])
        #expect(workout.schedule == schedule)
    }

    @Test func editingChangesMusclesAndSchedule() {
        let workout = add("Arms")
        workout.schedule = .every(days: 3)

        let draft = WorkoutDraft(editing: workout)
        draft.muscles = [.core, .chest]
        draft.scheduleKind = .weekdays
        draft.update(workout)
        #expect(workout.targets == [.chest, .core])
        // No weekday picked takes the schedule away.
        #expect(workout.schedule == nil)
        #expect(workout.name == "Arms")
    }

    @Test func renamingLeavesHistoryAlone() {
        let workout = add("Push")
        let past = Session.start(from: workout, in: context)
        past.finish()
        let running = Session.start(from: workout, in: context)

        workout.rename(to: "Push day")
        #expect(workout.name == "Push day")
        #expect(past.title == "Push")
        #expect(running.title == "Push day")
    }

    @Test func muscleSummaryStaysShort() {
        #expect([MuscleGroup]().summary == "All muscles")
        #expect([MuscleGroup.chest, .shoulders, .triceps].summary == "Chest, Shoulders, Triceps")
        #expect([MuscleGroup.chest, .back, .shoulders, .biceps, .triceps].summary == "Chest, Back and 3 more")
    }

    // MARK: - Deleting

    @Test func deletingKeepsWhatWasLogged() throws {
        let bench = Exercise(name: "Bench press")
        context.insert(bench)
        let workout = add("Push")
        workout.add([bench])
        let session = Session.start(from: workout, in: context)
        session.orderedExercises[0].orderedSets[0].setCompleted(true)
        session.finish()
        try context.save()

        context.delete(workout)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutExercise>()) == 0)
        #expect(session.title == "Push")
        #expect(session.workout == nil)
        #expect(bench.previousEntry()?.completedCount == 1)
    }

    @Test func theSampleDoesNotComeBackAfterDeletingEverything() throws {
        PreviewData.seedIfEmpty(context)
        for workout in try context.fetch(FetchDescriptor<Workout>()) { context.delete(workout) }
        try context.save()
        PreviewData.seedIfEmpty(context)
        #expect(try context.fetchCount(FetchDescriptor<Workout>()) == 0)
    }
}
