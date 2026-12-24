//
//  WorkoutKind.swift
//  Superset
//
//  What a new workout can be for. Only a starting point: it suggests a name and which
//  exercises to show first. The workout itself just keeps the muscles.
//

import Foundation

enum WorkoutKind: CaseIterable {
    case custom, push, pull, fullBody, upperBody, legs, glutes, back, chest, shoulders, biceps, triceps, core, cardio

    var name: String {
        switch self {
        case .custom: "Custom"
        case .push: "Push"
        case .pull: "Pull"
        case .fullBody: "Full body"
        case .upperBody: "Upper body"
        case .legs: "Legs"
        case .glutes: "Glutes"
        case .back: "Back"
        case .chest: "Chest"
        case .shoulders: "Shoulders"
        case .biceps: "Biceps"
        case .triceps: "Triceps"
        case .core: "Core"
        case .cardio: "Cardio"
        }
    }

    /// Fits on one line of the narrowest phone.
    /// Placeholder: the reference app's wording. Write our own before shipping.
    var summary: String {
        switch self {
        case .custom: "Pick any combination of targets you want"
        case .push: "Pushing weight away from the body"
        case .pull: "Pulling weight toward the body"
        case .fullBody: "Exercises for all major muscles"
        case .upperBody: "Exercises for muscles in upper body"
        case .legs: "Quads, hamstrings, calves and glutes"
        case .glutes: "Focus on the hump 🍑"
        case .back: "Upper and lower back"
        case .chest: "Pectoralis major and minor"
        case .shoulders: "Deltoids, rotator and traps"
        case .biceps: "Front of upper arm"
        case .triceps: "Back of upper arm"
        case .core: "Abdominal and lower back"
        case .cardio: "Cardiovascular system"
        }
    }

    /// Empty means all of them.
    var targets: [MuscleGroup] {
        switch self {
        case .custom, .fullBody: []
        case .push: [.chest, .shoulders, .triceps]
        case .pull: [.back, .biceps]
        case .upperBody: [.chest, .back, .shoulders, .biceps, .triceps]
        case .legs: [.legs, .glutes]
        case .glutes: [.glutes]
        case .back: [.back]
        case .chest: [.chest]
        case .shoulders: [.shoulders]
        case .biceps: [.biceps]
        case .triceps: [.triceps]
        case .core: [.core]
        case .cardio: [.cardio]
        }
    }
}
