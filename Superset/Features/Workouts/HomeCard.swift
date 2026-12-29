//
//  HomeCard.swift
//  Superset
//
//  What a workout and a folder have in common on the home screen: the shape, a quiet
//  settings button, a tap to open it and holding it to move it.
//

import SwiftUI

extension View {
    /// `settingsTop` is how far down the settings button sits.
    func homeCard(
        settingsTop: CGFloat, name: String, hint: String, isLifted: Bool,
        scrollsNearEdge: @escaping () -> Bool, onLift: @escaping (LiftPhase) -> Void,
        onOpen: @escaping () -> Void, onSettings: @escaping () -> Void, size: CardSize? = nil,
        onResize: @escaping (CardSize) -> Void = { _ in }
    ) -> some View {
        modifier(HomeCard(
            settingsTop: settingsTop, name: name, hint: hint, isLifted: isLifted,
            scrollsNearEdge: scrollsNearEdge, onLift: onLift, onOpen: onOpen, onSettings: onSettings, size: size, onResize: onResize
        ))
    }
}

private struct HomeCard: ViewModifier {
    let settingsTop: CGFloat
    let name: String
    let hint: String
    let isLifted: Bool
    let scrollsNearEdge: () -> Bool
    let onLift: (LiftPhase) -> Void
    let onOpen: () -> Void
    let onSettings: () -> Void
    /// nil for a card with only one size.
    let size: CardSize?
    let onResize: (CardSize) -> Void

    @State private var isPressed = false
    @State private var isPulling = false

    /// From the card's right side to the settings button.
    private let settingsInset = Theme.Spacing.xs

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card)

        content
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(isLifted ? Theme.Colors.borderStrong : Theme.Colors.borderSubtle, lineWidth: Theme.Size.border)
            }
            .overlay(alignment: .bottomTrailing) {
                if size != nil { CornerMark(isPulling: isPulling) }
            }
            .contentShape(shape)
            .onTapGesture(perform: onOpen)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(hint)
            .accessibilityAction(.default, onOpen)
            .overlay(alignment: .topTrailing) { settingsButton }
            .pressAndLift(
                isEnabled: true, buttonWidth: Theme.Size.iconButton, buttonInset: settingsInset,
                buttonHeight: settingsTop + Theme.Size.iconButton, hasCornerPull: size != nil, scrollsNearEdge: scrollsNearEdge,
                isPressed: $isPressed, onLift: onLift
            )
            .cornerPull(
                isEnabled: size != nil && !isLifted, isPulling: $isPulling,
                canPull: { size?.pulled($0) != nil }, onPull: { if let new = size?.pulled($0) { onResize(new) } }
            )
            .shadow(color: Theme.Colors.canvas.opacity(isLifted ? 0.6 : 0), radius: Theme.Spacing.lg)
            // Gives way under the finger, then comes up.
            .scaleEffect(isLifted ? 1.03 : isPressed ? 0.97 : 1)
            .animation(Theme.Motion.fast, value: isPressed)
    }

    private var settingsButton: some View {
        Button(action: onSettings) {
            Icon.settings.image
                .font(.title3.weight(.semibold))
                // Quiet: the name comes first.
                .foregroundStyle(Theme.Colors.borderStrong)
                .fitsFixedBox()
                .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.trailing, settingsInset)
        .padding(.top, settingsTop)
        .accessibilityLabel("Settings for \(name)")
    }
}
