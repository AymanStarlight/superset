//
//  SupersetLinkingTests.swift
//  SupersetTests
//
//  The superset button between two exercises (ADR 0004).
//

import Testing
@testable import Superset

@MainActor
struct SupersetLinkingTests {
    private func rows(_ groups: [Int?]) -> [SessionExercise] {
        groups.enumerated().map { SessionExercise(order: $0.offset, supersetGroup: $0.element) }
    }

    @Test(arguments: [
        // before, link tapped, after
        ([nil, nil, nil], 0, [1, 1, nil]),        // link two separate exercises
        ([1, 1, nil], 0, [nil, nil, nil]),        // tap again to undo
        ([1, 1, nil], 1, [1, 1, 1]),              // extend a superset
        ([1, 1, 1, 1], 1, [1, 1, 2, 2]),          // split one in the middle
        ([1, 1, 1], 0, [nil, 1, 1]),              // drop the first exercise out
        ([1, 1, 2, 2], 1, [1, 1, 1, 1]),          // join two supersets
    ] as [([Int?], Int, [Int?])])
    func togglingALink(before: [Int?], index: Int, after: [Int?]) {
        let exercises = rows(before)
        exercises.toggleLink(after: index)
        #expect(exercises.map(\.supersetGroup) == after)
    }

    @Test func neighbouringSupersetsAreNotLinked() {
        let exercises = rows([1, 1, 2, 2])
        #expect(exercises.indices.map { exercises.isLinked(after: $0) } == [true, false, true, false])
    }

    @Test func theLastExerciseHasNothingToLinkTo() {
        let exercises = rows([nil, nil])
        exercises.toggleLink(after: 1)
        #expect(exercises.map(\.supersetGroup) == [nil, nil])
    }
}
