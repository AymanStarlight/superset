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
            rootView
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

    /// Tests run inside the app. They bring their own data, so they shouldn't open the real
    /// one, or wait for a permission nobody answers.
    @ViewBuilder private var rootView: some View {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            RootView()
        } else {
            Color.clear
        }
    }
}
