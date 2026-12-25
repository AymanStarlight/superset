//
//  RestTimerPage.swift
//  Superset
//
//  The rest between sets, for every workout and exercise without one of its own (ADR 0013).
//

import SwiftUI

struct RestTimerPage: View {
    @Bindable var settings: AppSettings

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                PageTitle(
                    title: "Rest timer",
                    subtitle: "The rest timer automatically starts after you log a set, helping you keep track of how long you rest between sets. This setting affects all exercises done on sets, but can be overridden both for workouts and for exercises individually."
                )
                .padding(.horizontal, Theme.Spacing.screenMargin)
                .padding(.bottom, Theme.Spacing.md)
                RestLengthSection(seconds: $settings.rest.seconds, isEnabled: settings.rest.isOn)
                VStack(spacing: Theme.Spacing.md) {
                    SwitchRow(
                        title: "Reversed count", subtitle: "Count down, rather than up",
                        icon: .replace, isOn: $settings.rest.countsDown
                    )
                    SwitchRow(title: settings.rest.isOn ? "On" : "Off", icon: .power, isOn: $settings.rest.isOn)
                }
                .padding(.horizontal, Theme.Spacing.screenMargin)
            }
            .padding(.bottom, Theme.Spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .leavesRoomForTopBar()
    }
}

#Preview {
    RestTimerPage(settings: AppSettings(store: UserDefaults(suiteName: "preview")!))
        .background(Theme.Colors.canvas)
        .preferredColorScheme(.dark)
}
