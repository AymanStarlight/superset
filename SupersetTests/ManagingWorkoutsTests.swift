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
        if let hover = drag?.hover(canCombine: { _ in false }) { drag?.follow(hover) }
        return drag
    }

    @Test func aCardGoesOntoAnotherOneOrPushesItAside() throws {
        let cells = GridCells(columns: 2, gap: 10, aspect: 1, width: 210)
        var drag = try #require(GridDrag(id: "b", ids: ["a", "b", "c"], cells: cells))
        func hover(_ x: CGFloat, _ y: CGFloat = 0, onto allowed: Bool = true) -> GridDrag<String>.Hover {
            drag.translation = CGSize(width: x, height: y)
            return drag.hover { _ in allowed }
        }
        // From b to a is 110 to the left.
        #expect(hover(-40) == .place(1))
        #expect(hover(-60) == .onto("a", place: 0))
        #expect(hover(-110) == .onto("a", place: 0))
        #expect(hover(-130) == .place(0))
        #expect(hover(-110, onto: false) == .place(0))
        // The empty spot next to c.
        #expect(hover(0, 110) == .place(2))

        // Lying on it, nothing makes room. Past it, a does.
        drag.follow(hover(-110))
        #expect(drag.target == "a")
        #expect(drag.order == ["a", "b", "c"])
        #expect(drag.targetTranslation == CGSize(width: -110, height: 0))
        drag.follow(hover(-130))
        #expect(drag.target == nil)
        #expect(drag.order == ["b", "a", "c"])
        // Now a is where b was, so going back lies on it again.
        #expect(hover(0) == .onto("a", place: 1))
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

    // MARK: - Cards of different sizes

    /// Cells of 100 by 100; L takes a row of 150, S one of 50.
    private func mixedDrag(_ id: String, in ids: [String], by translation: CGSize) -> GridDrag<String>? {
        var drag = GridDrag(
            id: id, ids: ids, spans: ["L": .row(height: 150), "S": .row(height: 50)],
            cells: GridCells(columns: 2, gap: 10, aspect: 1, width: 210)
        )
        drag?.translation = translation
        // Twice: once the others made room, it has to stay there.
        for _ in 0..<2 { if let hover = drag?.hover(canCombine: { _ in false }) { drag?.follow(hover) } }
        return drag
    }

    @Test func aWideCardGetsARowOfItsOwn() {
        let frames = GridCells(columns: 2, gap: 10, aspect: 1, width: 210)
            .frames(for: [.cell, .row(height: 50), .cell, .cell, .row(height: 150)])
        #expect(frames.map(\.minY) == [0, 110, 170, 170, 280])
        #expect(frames.map(\.minX) == [0, 0, 0, 110, 0])
        #expect(frames[1].width == 210)
    }

    @Test func wideCardsAndSquaresTradePlaces() throws {
        #expect(try #require(mixedDrag("L", in: ["a", "b", "L"], by: CGSize(width: 0, height: -100))).order == ["L", "a", "b"])
        let up = try #require(mixedDrag("a", in: ["L", "a", "b"], by: CGSize(width: 0, height: -150)))
        #expect(up.order == ["a", "L", "b"])
        #expect(up.shift(of: "L") == CGSize(width: 0, height: 110))
        #expect(try #require(mixedDrag("S", in: ["L", "S"], by: CGSize(width: 0, height: -140))).order == ["S", "L"])
    }

    @Test func aSquareFitsIntoTheSpotNextToAnotherOne() throws {
        // From below the wide card to the empty spot next to a.
        let drag = try #require(mixedDrag("b", in: ["a", "L", "b"], by: CGSize(width: 110, height: -270)))
        #expect(drag.order == ["a", "b", "L"])
        #expect(drag.settledTranslation == CGSize(width: 110, height: -270))
    }

    @Test(arguments: [
        (CardSize.square, [PullDirection.right: CardSize.slim, .down: .large]),
        (.slim, [.left: .square, .down: .large]),
        (.large, [.up: .slim, .left: .square]),
    ])
    func aCardGoesWhereItsCornerIsPulled(size: CardSize, results: [PullDirection: CardSize]) {
        for direction in PullDirection.allCases { #expect(size.pulled(direction) == results[direction]) }
    }

    /// Pulls in small steps, like a finger. The sizes the card goes through.
    private func pull(_ start: CardSize, along corners: [CGPoint], screenIsSlow: Bool = false) -> [CardSize] {
        var steps = PullSteps()
        var sizes: [CardSize] = []
        var from = CGPoint.zero
        for corner in corners {
            for part in 1...40 {
                let share = CGFloat(part) / 40
                let finger = CGPoint(x: from.x + (corner.x - from.x) * share, y: from.y + (corner.y - from.y) * share)
                // A slow screen still thinks the card has its first size.
                let size = screenIsSlow ? start : sizes.last ?? start
                if let step = steps.move(to: finger, canPull: { size.pulled($0) != nil }), let new = size.pulled(step) { sizes.append(new) }
            }
            from = corner
        }
        return sizes
    }

    @Test func aLongPullClicksOnce() {
        #expect(pull(.square, along: [CGPoint(x: 0, y: 600)]) == [.large])
        #expect(pull(.square, along: [CGPoint(x: 0, y: 600)], screenIsSlow: true) == [.large])
        // Drifting to the left on the way down, and up on the way to the left.
        #expect(pull(.slim, along: [CGPoint(x: -200, y: 600)]) == [.large])
        #expect(pull(.large, along: [CGPoint(x: -300, y: -120)]) == [.square])
        // Halfway between two directions it may use both, but never goes back and forth.
        #expect(pull(.slim, along: [CGPoint(x: -400, y: 390)]).count <= 2)
        #expect(pull(.slim, along: [CGPoint(x: -390, y: 400)]).count <= 2)
    }

    @Test func onePullCanTurnACornerAndComeBack() {
        #expect(pull(.slim, along: [CGPoint(x: 0, y: 90), CGPoint(x: -90, y: 90)]) == [.large, .square])
        #expect(pull(.square, along: [CGPoint(x: 300, y: 0), CGPoint(x: 200, y: 0)]) == [.slim, .square])
        #expect(pull(.square, along: [CGPoint(x: 40, y: 0)]).isEmpty)
    }

    @Test func aCardStartsOutSquare() {
        #expect(add("Arms").cardSize == .square)
    }

    // MARK: - Settings

    @Test(arguments: [Schedule.weekdays([2, 5]), .every(days: 9), nil])
    func editingStartsWithWhatIsThere(schedule: Schedule?) {
        let workout = add("Arms")
        workout.targets = [.biceps, .triceps]
        workout.schedule = schedule

        let draft = WorkoutDraft(editing: workout)
        #expect(draft.targetKinds == [.biceps, .triceps])
        for part in [WorkoutEdit.Part.schedule, .targets, .rest] {
            WorkoutEdit(part: part, draft: draft).save(to: workout)
        }
        #expect(workout.targets == [.biceps, .triceps])
        #expect(workout.schedule == schedule)
    }

    @Test func eachPageOnlySavesItsOwnPart() {
        let workout = add("Arms")
        workout.schedule = .every(days: 3)

        let draft = WorkoutDraft(editing: workout)
        draft.targetKinds = [.push, .glutes]
        draft.scheduleKind = .weekdays
        WorkoutEdit(part: .targets, draft: draft).save(to: workout)
        #expect(workout.targets == [.chest, .shoulders, .triceps, .glutes])
        #expect(workout.targetKinds == [.push, .glutes])
        #expect(workout.schedule == .every(days: 3))

        // No weekday picked takes the schedule away.
        WorkoutEdit(part: .schedule, draft: draft).save(to: workout)
        #expect(workout.schedule == nil)
    }

    /// Workouts from before types were kept only have muscles.
    @Test func musclesTurnIntoTypes() {
        #expect(WorkoutKind.matching([]) == [])
        #expect(WorkoutKind.matching([.triceps, .chest, .shoulders]) == [.push])
        #expect(WorkoutKind.matching([.forearms]) == [.forearms])
        #expect(WorkoutKind.matching([.chest, .glutes]) == [.glutes, .chest])
        #expect([WorkoutKind.fullBody, .chest].muscles == [])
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

    @Test func targetTextsStayShort() {
        #expect([WorkoutKind]().summary == "All muscles")
        #expect([WorkoutKind.chest, .shoulders, .triceps].summary == "Chest, Shoulders, Triceps")
        #expect([WorkoutKind.push, .pull, .back, .chest, .core].summary == "Push, Pull and 3 more")
        #expect([WorkoutKind]().phrase == "all muscles")
        #expect([WorkoutKind.chest, .glutes].phrase == "chest and glutes")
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
