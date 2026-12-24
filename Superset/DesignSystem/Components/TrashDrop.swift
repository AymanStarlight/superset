//
//  TrashDrop.swift
//  Superset
//
//  The trash that shows up at the bottom while a card is dragged, near the thumb. With the
//  finger on it, it rises above the fingertip, turns white and says what letting go does.
//

import SwiftUI

@Observable
final class TrashDrop {
    private(set) var isShown = false
    private(set) var isOver = false

    /// On the screen, while nothing is on it.
    @ObservationIgnored fileprivate var center = CGPoint.zero
    /// A card can be picked up right where the trash appears. That's not a choice yet.
    @ObservationIgnored private var hasBeenAway = false

    /// Bigger than the button, and harder to leave than to enter, so it doesn't flicker.
    private let entering: CGFloat = 52
    private let leaving: CGFloat = 80

    func show() {
        hasBeenAway = false
        isShown = true
    }

    /// Whether the finger is on it.
    func follow(_ finger: CGPoint) -> Bool {
        let distance = hypot(finger.x - center.x, finger.y - center.y)
        if distance > leaving { hasBeenAway = true }
        let isNear = hasBeenAway && distance < (isOver ? leaving : entering)
        if isNear != isOver {
            isOver = isNear
            // A bit softer than a pull between exercises, which uses the same taps.
            (isNear ? TapHaptic.snapIn : .snapOut).play(strength: 0.75)
        }
        return isOver
    }

    func hide() {
        isShown = false
        isOver = false
    }
}

/// Goes over the bottom of the page.
struct TrashTarget: View {
    let trash: TrashDrop

    var body: some View {
        let isOver = trash.isOver

        // The label is inside the button: beside it, the card would be in the way.
        HStack(spacing: Theme.Spacing.xs) {
            Icon.remove.image
                .font(.title2.weight(.semibold))
                .fitsFixedBox()
            if isOver {
                Text("Delete")
                    .textStyle(.label)
                    .fixedSize()
                    .transition(.opacity)
            }
        }
        .foregroundStyle(isOver ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary)
        .padding(.horizontal, isOver ? Theme.Spacing.lg : 0)
        .frame(minWidth: Theme.Size.iconButton, minHeight: Theme.Size.iconButton)
        .background(isOver ? Theme.Colors.accent : Theme.Colors.canvas, in: .capsule)
        .overlay {
            Capsule().strokeBorder(isOver ? Theme.Colors.accent : Theme.Colors.borderStrong, lineWidth: Theme.Size.border)
        }
        .clipShape(.capsule)
        // One piece, or the label would stay behind when the button shrinks.
        .geometryGroup()
        // Lifts it off the cards it may lie on.
        .shadow(color: Theme.Colors.canvas, radius: Theme.Spacing.lg)
        .offset(y: isOver ? -Theme.Spacing.xxxl : 0)
        .animation(Theme.Motion.snap, value: isOver)
        .offset(y: trash.isShown ? 0 : Theme.Spacing.xxl)
        .opacity(trash.isShown ? 1 : 0)
        .animation(Theme.Motion.base, value: trash.isShown)
        .frame(maxWidth: .infinity)
        // Outside the offsets, so it's measured where it rests.
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            trash.center = CGPoint(x: $0.midX, y: $0.midY)
        }
        .allowsHitTesting(false)
        // VoiceOver has a Delete action on the card.
        .accessibilityHidden(true)
    }
}
