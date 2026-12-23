//
//  ReorderingExercisesTests.swift
//  SupersetTests
//

import CoreGraphics
import SwiftData
import Testing
@testable import Superset

@MainActor
struct ReorderingExercisesTests {
    private let container: ModelContainer
    private let workout = Workout(name: "Push day")

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        container.mainContext.insert(workout)
        workout.add(["A", "B", "C", "D"].map { name in
            let exercise = Exercise(name: name)
            container.mainContext.insert(exercise)
            return exercise
        })
        try container.mainContext.save()
    }

    private var rows: [WorkoutExercise] { workout.orderedExercises }
    private var names: [String?] { rows.map { $0.exercise?.name } }
    private var groups: [Int?] { rows.map(\.supersetGroup) }

    @Test(arguments: [
        (0, 2, ["B", "C", "A", "D"]),
        (3, 0, ["D", "A", "B", "C"]),
        (1, 3, ["A", "C", "D", "B"]),
        (2, 2, ["A", "B", "C", "D"]),
    ])
    func movesToTheNewPlace(from: Int, to: Int, expected: [String]) {
        workout.move(rows[from], to: to)
        #expect(names == expected)
        #expect(rows.map(\.order) == [0, 1, 2, 3])
    }

    @Test func swappingAPairKeepsItASuperset() {
        rows.toggleLink(after: 0)
        workout.move(rows[0], to: 1)
        #expect(names == ["B", "A", "C", "D"])
        #expect(groups == [1, 1, nil, nil])
    }

    @Test func movingAwayLeavesTheSuperset() {
        rows.toggleLink(after: 0)
        workout.move(rows[0], to: 3)
        #expect(groups == [nil, nil, nil, nil])
    }

    @Test func droppingInsideASupersetJoinsIt() {
        rows.toggleLink(after: 0)
        workout.move(rows[3], to: 1)
        #expect(names == ["A", "D", "B", "C"])
        #expect(groups == [1, 1, 1, nil])
    }

    @Test func droppingNextToASupersetDoesNotJoinIt() {
        rows.toggleLink(after: 0)
        workout.move(rows[3], to: 2)
        #expect(groups == [1, 1, nil, nil])
    }

    // MARK: - The drag itself

    private func drag(_ id: Int, by distance: CGFloat) throws -> ReorderDrag<Int> {
        // Row 1 is taller, as when a long name wraps.
        var drag = try #require(ReorderDrag(id: id, ids: [0, 1, 2], heights: [80, 120, 80]))
        drag.translation = distance
        return drag
    }

    @Test func aSmallDragStaysInPlace() throws {
        let drag = try drag(0, by: 50)
        #expect(drag.destination == 0)
        #expect(drag.settledTranslation == 0)
    }

    @Test func rowsMoveAsideByTheDraggedHeight() throws {
        let drag = try drag(0, by: 70)
        #expect(drag.order == [1, 0, 2])
        #expect(drag.shift(of: 1) == -80)
        #expect(drag.shift(of: 2) == 0)
        #expect(drag.slotTop == 120)
    }

    @Test func draggingFarStopsAtTheEnds() throws {
        #expect(try drag(0, by: 5000).order == [1, 2, 0])
        #expect(try drag(2, by: -5000).order == [2, 0, 1])
        #expect(try drag(2, by: -5000).settledTranslation == -200)
    }
}
