//
//  WorkoutKind.swift
//  Superset
//
//  What a workout can be for. Suggests a name for a new one, and which exercises to show
//  first. A workout can have several (`Workout.targetKinds`).
//

import Foundation

nonisolated enum WorkoutKind: String, Codable, CaseIterable {
    case custom, push, pull, fullBody, upperBody, legs, glutes, back, chest, shoulders, biceps, triceps, forearms, core, cardio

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
        case .forearms: "Forearms"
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
        case .forearms: "Lower arm and grip"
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
        case .upperBody: [.chest, .back, .shoulders, .biceps, .triceps, .forearms]
        case .legs: [.legs, .glutes]
        case .glutes: [.glutes]
        case .back: [.back]
        case .chest: [.chest]
        case .shoulders: [.shoulders]
        case .biceps: [.biceps]
        case .triceps: [.triceps]
        case .forearms: [.forearms]
        case .core: [.core]
        case .cardio: [.cardio]
        }
    }
}

nonisolated extension WorkoutKind {
    /// What can be ticked in a workout's settings.
    static let selectable = allCases.filter { $0 != .custom }

    /// For a workout that only has muscles: the type with exactly those, or else one per muscle.
    static func matching(_ muscles: [MuscleGroup]) -> [WorkoutKind] {
        guard !muscles.isEmpty else { return [] }
        if let exact = selectable.first(where: { Set($0.targets) == Set(muscles) }) { return [exact] }
        return selectable.filter { kind in muscles.contains { $0.name == kind.name } }
    }
}

nonisolated extension [WorkoutKind] {
    /// The muscles of all of them together. Empty means every muscle.
    var muscles: [MuscleGroup] {
        guard !contains(.fullBody) else { return [] }
        let all = Set(flatMap(\.targets))
        return MuscleGroup.allCases.filter(all.contains)
    }

    /// "Chest, Glutes", or "Chest, Back and 3 more". One line on every phone.
    var summary: String {
        if isEmpty { return "All muscles" }
        guard count > 3 else { return map(\.name).joined(separator: ", ") }
        return "\(self[0].name), \(self[1].name) and \(count - 2) more"
    }

    /// "chest and glutes", in the middle of a sentence.
    var phrase: String {
        isEmpty ? "all muscles" : map { $0.name.lowercased() }.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
    }
}

extension Workout {
    var targetKinds: [WorkoutKind] {
        get { savedKinds.isEmpty ? WorkoutKind.matching(targets) : savedKinds }
        set {
            savedKinds = newValue
            targets = newValue.muscles
        }
    }
}
