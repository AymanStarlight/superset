//
//  HealthWorkout.swift
//  Superset
//
//  Tells iOS that a workout is going on. A workout is one of the few things an iPhone app
//  may keep running for while the phone is locked, so the Live Activity can say on time
//  that a rest is over (ADR 0010). Nothing is saved in Health.
//

import HealthKit
import SwiftUI

extension View {
    /// Runs a Health workout for as long as there's a workout in progress.
    func healthWorkout(since start: Date?) -> some View { modifier(HealthWorkoutModifier(start: start)) }
}

private struct HealthWorkoutModifier: ViewModifier {
    let start: Date?
    @Environment(\.scenePhase) private var scenePhase

    private struct Trigger: Equatable {
        let start: Date?
        let isInFront: Bool
    }

    func body(content: Content) -> some View {
        // Can only start while the app is in front, so coming back is a second chance.
        content.task(id: Trigger(start: start, isInFront: scenePhase == .active)) {
            if start == nil {
                await HealthWorkout.end()
            } else if scenePhase == .active {
                await HealthWorkout.begin()
            }
        }
    }
}

private enum HealthWorkout {
    private static let store = HKHealthStore()
    private static var session: HKWorkoutSession?

    static func begin() async {
        guard session == nil, HKHealthStore.isHealthDataAvailable() else { return }
        // Without permission, or if anything else goes wrong, the workout just goes on
        // without it. The rest then ends with a notification.
        do {
            await endLeftover()
            // iOS only asks the first time.
            try await store.requestAuthorization(toShare: [.workoutType()], read: [])
            guard session == nil, !Task.isCancelled else { return }
            let configuration = HKWorkoutConfiguration()
            configuration.activityType = .traditionalStrengthTraining
            configuration.locationType = .indoor
            let new = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let start = Date.now
            new.startActivity(with: start)
            session = new
            // Without collecting data, iOS doesn't see a reason to keep us awake.
            let builder = new.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            try? await builder.beginCollection(at: start)
        } catch {}
    }

    static func end() async {
        if let session { finish(session) } else { await endLeftover() }
        session = nil
    }

    /// Ends the one from before the app was closed. Carrying on with it would make sense,
    /// but iOS (27.2) then doesn't keep the app awake: it still counts the closed app.
    private static func endLeftover() async {
        guard HKHealthStore.isHealthDataAvailable(),
              let leftover = try? await store.recoverActiveWorkoutSession() else { return }
        finish(leftover)
        // iOS needs a moment to let go of it. Until then a new one isn't kept awake either.
        try? await Task.sleep(for: .seconds(1))
    }

    private static func finish(_ session: HKWorkoutSession) {
        session.end()
        session.associatedWorkoutBuilder().discardWorkout()
    }
}
