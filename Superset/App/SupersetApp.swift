//
//  SupersetApp.swift
//  Superset
//
//  Created by Ayman Ait Laaguid on 26/11/2026.
//

import SwiftData
import SwiftUI

@main
struct SupersetApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                // v1 is dark-only (docs/design-system.md). Applied at the root so
                // system UI (status bar, sheets, keyboards) matches the canvas.
                .preferredColorScheme(.dark)
                // Text cursors, toggles and system controls use our accent, not iOS blue.
                .tint(Theme.Colors.accent)
        }
        // Related models (WorkoutExercise, SessionExercise, SetEntry) are
        // discovered through relationships, so only the roots are listed.
        .modelContainer(for: [Workout.self, Session.self, Exercise.self])
    }
}
