//
//  RestLengthWheel.swift
//  Superset
//
//  Picks how long a rest takes.
//

import SwiftUI

struct RestLengthWheel: View {
    @Binding var seconds: Int
    /// Off shows the length that's used instead, and can't be turned.
    var isEnabled = true

    var body: some View {
        SettingWheel(items: RestSetting.lengths, selection: $seconds, isEnabled: isEnabled, text: RestSetting.text)
        // VoiceOver gets one plain element to swipe up and down on instead.
        .accessibilityRepresentation {
            Text("Rest length")
                .accessibilityValue(Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide)))
                .accessibilityAdjustableAction { direction in
                    let next = seconds + (direction == .increment ? 15 : -15)
                    if isEnabled, RestSetting.lengths.contains(next) { seconds = next }
                }
        }
    }
}

/// The wheel on a page, with a heading.
struct RestLengthSection: View {
    @Binding var seconds: Int
    let isEnabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text("Minutes")
                .textStyle(.title3)
                .foregroundStyle(Theme.Colors.textPrimary)
                .padding(.horizontal, Theme.Spacing.screenMargin)
            RestLengthWheel(seconds: $seconds, isEnabled: isEnabled)
        }
    }
}

#Preview {
    @Previewable @State var seconds = 60
    VStack {
        RestLengthWheel(seconds: $seconds)
        RestLengthWheel(seconds: $seconds, isEnabled: false)
    }
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
