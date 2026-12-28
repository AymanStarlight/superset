//
//  WorkoutOrder.swift
//  Superset
//
//  The order of the workouts on the home screen, or in a folder.
//

import Foundation
import SwiftData

extension Workout {
    /// Workouts from before they could be moved all have the same place: newest first.
    static var homeOrder: [SortDescriptor<Workout>] {
        [SortDescriptor(\.order), SortDescriptor(\.createdAt, order: .reverse)]
    }

    static func setOrder(_ workouts: [Workout]) {
        for (index, workout) in workouts.enumerated() { workout.order = index }
    }
}
