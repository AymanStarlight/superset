//
//  RootView.swift
//  Superset
//
//  The app's top level: shows the Workouts screen, opens the settings and prepares the data at launch.
//

import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var context

    @State private var settings = AppSettings()
    @State private var isInSettings = false
    @State private var sheetOpenness = SheetOpenness()

    var body: some View {
        WorkoutsView(sheetOpenness: sheetOpenness) { isInSettings = true }
            .freshSheet(isPresented: $isInSettings) {
                SettingsView(settings: settings).reportsOpenness(to: sheetOpenness)
            }
            .appSettings(settings)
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
