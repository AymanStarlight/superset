//
//  DropTargets.swift
//  Superset
//
//  The trash, and the way out of a folder, that show up at the bottom while a card is
//  dragged, near the thumb. With the finger on one, it rises above the fingertip, turns
//  white and says what letting go does.
//

import SwiftUI

enum DropTarget {
    case takeOut, delete

    fileprivate var label: String {
        switch self {
        case .takeOut: "Take out"
        case .delete: "Delete"
        }
    }
}

@Observable
final class DropTargets {
    /// Side by side. Stay while they fade out.
    private(set) var all: [DropTarget] = [.delete]
    private(set) var isShown = false
    /// The one the finger is on.
    private(set) var over: DropTarget?

    /// On the screen, while nothing is on them.
    @ObservationIgnored fileprivate var centers: [DropTarget: CGPoint] = [:]
    /// A card can be picked up right where they appear. That's not a choice yet.
    @ObservationIgnored private var hasBeenAway = false

    /// Bigger than the button, and harder to leave than to enter, so it doesn't flicker.
    private let entering: CGFloat = 52
    private let leaving: CGFloat = 80

    func show(_ targets: [DropTarget]) {
        all = targets
        hasBeenAway = false
        isShown = true
    }

    /// Whether the finger is on one.
    func follow(_ finger: CGPoint) -> Bool {
        let distances = all.compactMap { target in
            centers[target].map { (target: target, distance: hypot(finger.x - $0.x, finger.y - $0.y)) }
        }
        guard let nearest = distances.min(by: { $0.distance < $1.distance }) else { return false }
        if nearest.distance > leaving { hasBeenAway = true }
        let isNear = hasBeenAway && nearest.distance < (over == nearest.target ? leaving : entering)
        let new = isNear ? nearest.target : nil
        if new != over {
            over = new
            // A bit softer than a pull between exercises, which uses the same taps.
            (new != nil ? TapHaptic.snapIn : .snapOut).play(strength: 0.75)
        }
        return new != nil
    }

    func hide() {
        isShown = false
        over = nil
    }
}

/// Goes over the bottom of the page.
struct DropTargetBar: View {
    let targets: DropTargets

    var body: some View {
        HStack(spacing: 0) {
            ForEach(targets.all, id: \.self) { DropTargetButton(target: $0, targets: targets) }
        }
        // Close enough for one thumb.
        .frame(maxWidth: 260)
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        // VoiceOver has these as actions on the card.
        .accessibilityHidden(true)
    }
}

private struct DropTargetButton: View {
    let target: DropTarget
    let targets: DropTargets

    var body: some View {
        let isOver = targets.over == target

        // The label is inside the button: beside it, the card would be in the way.
        HStack(spacing: Theme.Spacing.xs) {
            icon
                .font(.title2.weight(.semibold))
                .fitsFixedBox()
            if isOver {
                Text(target.label)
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
        .offset(y: targets.isShown ? 0 : Theme.Spacing.xxl)
        .opacity(targets.isShown ? 1 : 0)
        .animation(Theme.Motion.base, value: targets.isShown)
        .frame(maxWidth: .infinity)
        // Outside the offsets, so it's measured where it rests.
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            targets.centers[target] = CGPoint(x: $0.midX, y: $0.midY)
        }
    }

    @ViewBuilder private var icon: some View {
        switch target {
        // The same arrow as every other way back.
        case .takeOut: Icon.close.image.rotationEffect(.degrees(90))
        case .delete: Icon.remove.image
        }
    }
}
