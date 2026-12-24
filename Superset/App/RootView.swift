//
//  RootView.swift
//  Superset
//
//  The app's top level. Shows the Workouts screen, and an unfinished session
//  full-screen on top of everything (ADR 0007). The database decides whether
//  a workout is in progress, so a session survives the app being killed.
//

import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var context

    /// A live query: the view updates whenever a session starts or finishes.
    @Query(filter: #Predicate<Session> { $0.endedAt == nil }, sort: \Session.startedAt)
    private var activeSessions: [Session]

    var body: some View {
        WorkoutsView()
            .fullScreenCover(item: activeSession) { session in
                SessionView(session: session)
            }
            .task {
                #if DEBUG
                PreviewData.seedIfEmpty(context)
                #endif
                do {
                    try WorkoutExercise.upgradeOldSets(in: context)
                    try StarterExercises.addOnFirstLaunch(to: context)
                } catch {
                    // Not marked as done, so the next launch tries again.
                    assertionFailure("Preparing the data failed: \(error)")
                }
            }
    }

    /// Read-only on purpose: the cover closes when `Session.finish()` sets
    /// `endedAt` and the query stops matching, never by navigation alone.
    private var activeSession: Binding<Session?> {
        Binding(get: { activeSessions.first }, set: { _ in })
    }
}

#Preview {
    RootView()
        .modelContainer(PreviewData.makeContainer())
}
