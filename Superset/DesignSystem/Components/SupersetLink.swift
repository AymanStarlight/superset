//
//  SupersetLink.swift
//  Superset
//
//  The chain button between two neighbouring exercises. It's always there:
//  gray and open when they're separate, white and joined when they're done
//  as a superset. Tapping switches between the two, with a tap you can feel
//  each way.
//

import SwiftUI

struct SupersetLink: View {
    let isLinked: Bool
    /// The exercises above and below, for VoiceOver.
    let names: (String, String)
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            (isLinked ? Icon.supersetOn : .supersetOff).image
                .font(.title3.weight(.medium))
                .foregroundStyle(isLinked ? Theme.Colors.accent : Theme.Colors.borderStrong)
                .frame(width: Theme.Size.iconButton, height: Theme.Spacing.lg)
                // Reaches into the gaps above and below, for a 44pt target.
                .contentShape(.rect.inset(by: -Theme.Spacing.sm))
        }
        .buttonStyle(InstantButtonStyle())
        .sensoryFeedback(.impact(weight: .medium), trigger: isLinked)
        // Above its neighbours, so the larger target wins over the rows.
        .zIndex(1)
        .accessibilityLabel("Superset \(names.0) with \(names.1)")
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isLinked ? "On" : "Off")
    }
}

/// No press effect: even `.plain` fades a button while it's held down. Here the
/// color change and the haptic are the feedback.
private struct InstantButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .transaction { $0.animation = nil }
    }
}

#Preview {
    @Previewable @State var isLinked = false
    SupersetLink(isLinked: isLinked, names: ("Bench press", "Dips")) { isLinked.toggle() }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.canvas)
}
