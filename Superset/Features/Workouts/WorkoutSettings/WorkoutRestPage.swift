//
//  WorkoutRestPage.swift
//  Superset
//
//  The rest between sets in one workout, instead of the app's (ADR 0013).
//

import SwiftData
import SwiftUI

struct WorkoutRestPage: View {
    let workout: Workout
    @Environment(\.restSetting) private var setting

    var body: some View {
        let isOwn = workout.restSeconds != nil

        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                PageTitle(
                    title: "Rest timer",
                    subtitle: "Set the rest time you want between exercises in this workout. This setting can be overridden for individual exercises in this workout."
                )
                .padding(.horizontal, Theme.Spacing.screenMargin)
                .padding(.bottom, Theme.Spacing.md)
                RestLengthSection(seconds: seconds, isEnabled: isOwn)
                SwitchRow(
                    title: "Override default", icon: .power,
                    isOn: Binding { isOwn } set: { workout.restSeconds = $0 ? setting.seconds : nil }
                )
                .padding(.horizontal, Theme.Spacing.screenMargin)
            }
            .padding(.bottom, Theme.Spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .leavesRoomForTopBar()
        .onDisappear { workout.modelContext?.saveNow() }
    }

    private var seconds: Binding<Int> {
        Binding { workout.restSeconds ?? setting.seconds } set: { new in
            // The wheel may still be moving when it's switched off.
            if workout.restSeconds != nil { workout.restSeconds = new }
        }
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let workout = try! container.mainContext.fetch(FetchDescriptor<Workout>()).first!
    WorkoutRestPage(workout: workout)
        .background(Theme.Colors.canvas)
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
