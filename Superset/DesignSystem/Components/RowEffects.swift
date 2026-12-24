//
//  RowEffects.swift
//  Superset
//
//  What exercise rows and set rows share: the background while a row is pressed
//  or picked up, and the round buttons a swipe to the left uncovers.
//

import SwiftUI

extension View {
    /// Fills the row's band edge to edge while pressed. Picking the row up turns
    /// that same background into a card. `extraHeight` makes room for rows that travel along.
    func rowHighlight(isPressed: Bool, isLifted: Bool, extraHeight: CGFloat = 0) -> some View {
        background {
            RoundedRectangle(cornerRadius: isLifted ? Theme.Radius.row : 0)
                .fill(Theme.Colors.inset)
                .strokeBorder(Theme.Colors.borderSubtle.opacity(isLifted ? 1 : 0), lineWidth: Theme.Size.border)
                .padding(.bottom, -extraHeight)
                // Slow enough to see the press become a card.
                .animation(isLifted ? Theme.Motion.slow : Theme.Motion.fast, value: isLifted)
                .opacity(isPressed || isLifted ? 1 : 0)
                .padding(.horizontal, -Theme.Spacing.screenMargin)
                .accessibilityHidden(true)
        }
    }

    /// Attaches round buttons to the right side of a row, just off screen. Move the
    /// row with `swipeOpen`, by `SwipeButtons.distance`.
    func swipeButtons(isOpen: Binding<Bool>, count: Int, @ViewBuilder buttons: () -> some View) -> some View {
        // While open, a tap anywhere on the row closes it.
        overlay {
            if isOpen.wrappedValue {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { isOpen.wrappedValue = false }
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: SwipeButtons.gap, content: buttons)
                .fixedSize()
                .offset(x: SwipeButtons.distance(for: count))
                .accessibilityHidden(!isOpen.wrappedValue)
        }
    }
}

/// For rows that are one big button ("Add exercises", "Add set"): lights up the
/// same band as the rows above them.
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        RowButton(label: configuration.label)
    }

    /// A view of its own, because a style can't hold state.
    private struct RowButton: View {
        let label: Configuration.Label

        @State private var isPressed = false

        var body: some View {
            label
                .pressFeedback(isPressed: $isPressed)
                .rowHighlight(isPressed: isPressed, isLifted: false)
        }
    }
}

enum SwipeButtons {
    static let gap = Theme.Spacing.md

    /// How far a row slides to show this many buttons.
    static func distance(for count: Int) -> CGFloat {
        // Between the row's right side and the buttons: just enough to start off screen.
        let inset = Theme.Spacing.screenMargin * 2
        return CGFloat(count) * Theme.Size.iconButton + CGFloat(count - 1) * gap + inset
    }

    /// The ••• button is gone by halfway: next to the buttons it would look like another one.
    static func moreOpacity(at offset: CGFloat, distance: CGFloat) -> Double {
        1 - min(-offset / (distance / 2), 1)
    }
}
