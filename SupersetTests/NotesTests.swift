//
//  NotesTests.swift
//  SupersetTests
//

import Foundation
import SwiftData
import Testing
@testable import Superset

@MainActor
struct NotesTests {
    private let container: ModelContainer
    private let exercise = Exercise(name: "A")
    private let workout = Workout(name: "Push day")
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Workout.self, Session.self, Exercise.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context.insert(workout)
        workout.add([exercise])
    }

    /// A finished session, `day` days in, with a note the way it used to be saved.
    @discardableResult
    private func session(day: Double, oldNote: String = "") -> SessionExercise {
        let session = Session.start(from: workout, in: context, at: Date(timeIntervalSinceReferenceDate: day * 86_400))
        session.finish()
        session.exercises[0].oldNotes = oldNote
        return session.exercises[0]
    }

    @Test func notesAreThereAgainNextTime() {
        workout.notes = "Short rests"
        session(day: 1).exercise?.notes = "Seat 4"
        let next = session(day: 2)
        #expect(next.exercise?.notes == "Seat 4")
        #expect(next.session?.workout?.notes == "Short rests")
    }

    @Test func oldNotesMoveToTheExercise() throws {
        let entries = [session(day: 1, oldNote: "Elbows in"), session(day: 2, oldNote: "Seat 4\n"), session(day: 3, oldNote: "Elbows in")]
        try Exercise.upgradeOldNotes(in: context)
        #expect(exercise.notes == "Elbows in\nSeat 4")
        #expect(entries.map(\.oldNotes) == ["", "", ""])
    }

    @Test func upgradingAgainChangesNothing() throws {
        session(day: 1, oldNote: "Seat 4")
        try Exercise.upgradeOldNotes(in: context)
        exercise.notes = "Seat 5"
        try Exercise.upgradeOldNotes(in: context)
        #expect(exercise.notes == "Seat 5")
    }
}
