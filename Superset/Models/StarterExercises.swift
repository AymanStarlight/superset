//
//  StarterExercises.swift
//  Superset
//
//  Puts the exercises that come with the app in someone's list. The list itself is
//  ExerciseLibrary.json.
//

import Foundation
import SwiftData

enum StarterExercises {
    /// Which version of the list this install has.
    private static let versionKey = "starterExercisesVersion"
    /// What installs with version 1 have instead.
    private static let firstVersionKey = "starterExercisesAdded"

    /// Adds what's new since the last time. Checking every exercise on every launch
    /// would bring back the ones someone renamed or deleted.
    static func addNew(to context: ModelContext, defaults: UserDefaults = .standard) throws {
        let current = defaults.bool(forKey: firstVersionKey) ? max(1, defaults.integer(forKey: versionKey)) : defaults.integer(forKey: versionKey)
        guard let latest = ExerciseLibrary.all.map(\.version).max(), current < latest else { return }
        try updateMuscles(in: context)
        try addMissing(to: context, after: current)
        try context.save()
        defaults.set(latest, forKey: versionKey)
    }

    /// The database has a copy of the muscles, so a correction has to reach it. Nobody
    /// can change them in the app, so there's nothing of theirs to overwrite.
    private static func updateMuscles(in context: ModelContext) throws {
        for exercise in try context.fetch(FetchDescriptor<Exercise>()) {
            if let info = exercise.info, info.muscles != exercise.muscleGroups { exercise.muscleGroups = info.muscles }
        }
    }

    /// Skips names that already exist, so nothing is listed twice.
    static func addMissing(to context: ModelContext, after version: Int = 0) throws {
        let existing = Set(try context.fetch(FetchDescriptor<Exercise>()).map { $0.name.lowercased() })
        for info in ExerciseLibrary.all where info.version > version && !existing.contains(info.name.lowercased()) {
            context.insert(Exercise(name: info.name, muscleGroups: info.muscles))
        }
    }
}
