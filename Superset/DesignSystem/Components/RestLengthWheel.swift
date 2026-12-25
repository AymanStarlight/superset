//
//  RestLengthWheel.swift
//  Superset
//
//  Picks how long a rest takes. As wide as the screen, between two lines.
//

import SwiftUI

struct RestLengthWheel: View {
    @Binding var seconds: Int
    /// Off shows the length that's used instead, and can't be turned.
    var isEnabled = true

    var body: some View {
        let rowHeight = Theme.Size.wheelNumber
        let height = Theme.Size.wheel

        SnapWheel(
            items: RestSetting.lengths, selection: $seconds, rowHeight: rowHeight,
            height: height, slotTop: (height - rowHeight) / 2, dimmed: 0.15, speedsUp: true
        ) { seconds in
            Text(RestSetting.text(seconds))
                .textStyle(.displayXL)
                .centersCapitals(of: .displayXL)
                .foregroundStyle(Theme.Colors.textPrimary)
                .padding(.horizontal, Theme.Spacing.screenMargin)
        }
        .opacity(isEnabled ? 1 : 0.25)
        .animation(Theme.Motion.base, value: isEnabled)
        // Not `disabled`: a disabled list doesn't scroll back to the default either.
        .allowsHitTesting(isEnabled)
        .overlay {
            VStack {
                Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
                Spacer()
                Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
            }
            .allowsHitTesting(false)
        }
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
