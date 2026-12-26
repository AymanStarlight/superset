//
//  Exercise.swift
//  Superset
//
//  A movement in the library (bench press, pull up…). Shared by plans and
//  history, so an exercise's history follows it everywhere (ADR 0002).
//

import Foundation
import SwiftData

nonisolated enum MuscleGroup: String, Codable, CaseIterable {
    case chest, back, shoulders, biceps, triceps, forearms, legs, glutes, core, fullBody, cardio

    var name: String {
        switch self {
        case .fullBody: "Full body"
        default: rawValue.capitalized
        }
    }
}

@Model
final class Exercise {
    var name: String
    var muscleGroups: [MuscleGroup]
    var isCustom: Bool
    /// Hidden from the library but kept for history (ADR 0002).
    var isArchived: Bool
    var notes: String
    var createdAt: Date

    /// Every time this exercise was performed. Deleting is blocked in app
    /// logic while this is non-empty — see `remove(from:)`.
    @Relationship(inverse: \SessionExercise.exercise)
    var sessionEntries: [SessionExercise] = []

    /// Plans that include this exercise. Removing the exercise removes it from plans.
    @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.exercise)
    var planEntries: [WorkoutExercise] = []

    init(
        name: String,
        muscleGroups: [MuscleGroup] = [],
        isCustom: Bool = false,
        notes: String = "",
        createdAt: Date = .now
    ) {
        self.name = name
        self.muscleGroups = muscleGroups
        self.isCustom = isCustom
        self.isArchived = false
        self.notes = notes
        self.createdAt = createdAt
    }

    var hasHistory: Bool { !sessionEntries.isEmpty }

    /// The most recent time this exercise was actually done (at least one
    /// completed set), from any session or plan. Powers the "Previous" column.
    func previousEntry(excluding session: Session? = nil) -> SessionExercise? {
        sessionEntries
            .filter { entry in
                guard let entrySession = entry.session else { return false }
                return entrySession !== session && entry.hasCompletedSets
            }
            .max { ($0.session?.startedAt ?? .distantPast) < ($1.session?.startedAt ?? .distantPast) }
    }

    enum RemovalResult: Equatable { case deleted, archived }

    /// ADR 0002: exercises with history are archived, never deleted.
    @discardableResult
    func remove(from context: ModelContext) -> RemovalResult {
        if hasHistory {
            isArchived = true
            return .archived
        }
        context.delete(self)
        return .deleted
    }
}
