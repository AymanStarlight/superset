//
//  RootView.swift
//  Superset
//
//  The app's top level: shows the Workouts screen and prepares the data at launch.
//

import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var context

    var body: some View {
        WorkoutsView()
            .task {
                #if DEBUG
                PreviewData.seedIfEmpty(context)
                #endif
                do {
                    try WorkoutExercise.upgradeOldSets(in: context)
                    try Exercise.upgradeOldNotes(in: context)
                    try StarterExercises.addOnFirstLaunch(to: context)
                } catch {
                    // Not marked as done, so the next launch tries again.
                    assertionFailure("Preparing the data failed: \(error)")
                }
            }
    }
}

#Preview {
    RootView()
        .modelContainer(PreviewData.makeContainer())
}
