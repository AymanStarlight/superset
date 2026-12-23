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
    /// Draws only this half, for lists where each row owns its side of the link.
    var half: VerticalEdge?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            (isLinked ? Icon.supersetOn : .supersetOff).image
                .font(.title3.weight(.medium))
                .foregroundStyle(isLinked ? Theme.Colors.accent : Theme.Colors.borderStrong)
                .frame(width: Theme.Size.iconButton, height: Theme.Spacing.lg)
                .frame(height: half == nil ? nil : Theme.Spacing.lg / 2, alignment: half == .bottom ? .bottom : .top)
                // Cuts at the middle only, so large text sizes aren't clipped outside.
                .mask { Rectangle().padding(outerEdges, -Theme.Spacing.lg) }
                // Reaches into the gaps around it. Both halves together make 44pt.
                .padding(outerEdges, Theme.Spacing.sm)
                .contentShape(.rect)
                .padding(outerEdges, -Theme.Spacing.sm)
        }
        .buttonStyle(InstantButtonStyle())
        .sensoryFeedback(trigger: isLinked) { _, _ in
            // Two halves of one link: only one of them speaks and taps.
            half == .bottom ? nil : .impact(weight: .medium)
        }
        // Above its neighbours, so the larger target wins over the rows.
        .zIndex(1)
        .accessibilityLabel("Superset \(names.0) with \(names.1)")
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(isLinked ? "On" : "Off")
        .accessibilityHidden(half == .bottom)
    }

    /// Every side but the one where the halves meet.
    private var outerEdges: Edge.Set {
        switch half {
        case nil: .all
        case .top: [.top, .horizontal]
        case .bottom: [.bottom, .horizontal]
        }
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
