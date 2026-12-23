//
//  StarterExercises.swift
//  Superset
//
//  The exercises every new install starts with.
//

import Foundation
import SwiftData

enum StarterExercises {
    private static let wereAddedKey = "starterExercisesAdded"

    /// Adds the list on the first launch only. Checking for missing names on every
    /// launch would bring back exercises the user renamed or deleted.
    static func addOnFirstLaunch(to context: ModelContext, defaults: UserDefaults = .standard) throws {
        guard !defaults.bool(forKey: wereAddedKey) else { return }
        try addMissing(to: context)
        try context.save()
        defaults.set(true, forKey: wereAddedKey)
    }

    /// Skips names that already exist, so nothing is listed twice.
    static func addMissing(to context: ModelContext) throws {
        let existing = Set(try context.fetch(FetchDescriptor<Exercise>()).map { $0.name.lowercased() })
        for (name, muscleGroups) in all where !existing.contains(name.lowercased()) {
            context.insert(Exercise(name: name, muscleGroups: muscleGroups))
        }
    }

    static let all: [(name: String, muscleGroups: [MuscleGroup])] = [
        // Chest
        ("Bench press", [.chest, .triceps]),
        ("Incline bench press", [.chest, .shoulders]),
        ("Decline bench press", [.chest, .triceps]),
        ("Dumbbell bench press", [.chest, .triceps]),
        ("Chest press", [.chest, .triceps]),
        ("Chest fly", [.chest]),
        ("Cable crossover", [.chest]),
        ("Push-up", [.chest, .triceps]),
        // Back
        ("Pull-up", [.back, .biceps]),
        ("Chin-up", [.back, .biceps]),
        ("Lat pulldown", [.back, .biceps]),
        ("Barbell row", [.back, .biceps]),
        ("Dumbbell row", [.back, .biceps]),
        ("Seated cable row", [.back, .biceps]),
        ("Deadlift", [.back, .legs, .glutes]),
        ("Back extension", [.back, .glutes]),
        // Shoulders
        ("Overhead press", [.shoulders, .triceps]),
        ("Dumbbell shoulder press", [.shoulders, .triceps]),
        ("Arnold press", [.shoulders]),
        ("Lateral raise", [.shoulders]),
        ("Front raise", [.shoulders]),
        ("Face pull", [.shoulders, .back]),
        // Arms
        ("Barbell curl", [.biceps]),
        ("Dumbbell curl", [.biceps]),
        ("Hammer curl", [.biceps]),
        ("Preacher curl", [.biceps]),
        ("Dips", [.triceps, .chest]),
        ("Triceps pushdown", [.triceps]),
        ("Skull crusher", [.triceps]),
        ("Overhead triceps extension", [.triceps]),
        ("Close-grip bench press", [.triceps, .chest]),
        // Legs and glutes
        ("Squat", [.legs, .glutes]),
        ("Leg press", [.legs, .glutes]),
        ("Lunge", [.legs, .glutes]),
        ("Bulgarian split squat", [.legs, .glutes]),
        ("Romanian deadlift", [.legs, .glutes]),
        ("Leg extension", [.legs]),
        ("Leg curl", [.legs]),
        ("Calf raise", [.legs]),
        ("Hip thrust", [.glutes]),
        // Core
        ("Plank", [.core]),
        ("Crunch", [.core]),
        ("Hanging leg raise", [.core]),
    ]
}
