//
//  Buttons.swift
//  Superset
//
//  Shared button styles: pills ("Start", "Done"), round icon buttons, and
//  switches that change instantly (checkboxes, radios, superset links).
//

import SwiftUI

/// How loud a button is. `.primary` is the one main action on a screen.
enum ButtonProminence { case primary, secondary, outline }

/// For anything that switches on and off. No press effect: even `.plain` fades a
/// button while it's held down. Here the color change and the haptic are the feedback.
struct InstantButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .transaction { $0.animation = nil }
    }
}

/// A capsule button ("Start", "Finish", "Next").
struct PillButtonStyle: ButtonStyle {
    typealias Prominence = ButtonProminence

    var prominence: Prominence = .secondary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.label)
            // Always as wide as its text; whatever is beside it gives way instead.
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(foreground)
            .padding(.horizontal, Theme.Spacing.lg)
            .frame(minHeight: Theme.Size.pillHeight)
            .background(background, in: .capsule)
            .overlay {
                if prominence == .outline {
                    Capsule().strokeBorder(Theme.Colors.borderStrong, lineWidth: Theme.Size.border)
                }
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(Theme.Motion.fast, value: configuration.isPressed)
    }

    private var foreground: Color {
        guard isEnabled else { return Theme.Colors.textTertiary }
        return prominence == .primary ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary
    }

    private var background: Color {
        switch prominence {
        case .primary: isEnabled ? Theme.Colors.accent : Theme.Colors.surfaceRaised
        case .secondary: Theme.Colors.surfaceRaised
        case .outline: .clear
        }
    }
}

/// One of several choices in a sheet. Changes instantly, like a checkbox.
struct ChipButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.label)
            .foregroundStyle(isSelected ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary)
            .padding(.horizontal, Theme.Spacing.lg)
            .frame(minHeight: Theme.Size.pillHeight)
            .background(isSelected ? Theme.Colors.accent : Theme.Colors.surfaceTop, in: .capsule)
            .transaction { $0.animation = nil }
    }
}

/// A full-width rounded button for the choices at the bottom of a sheet.
struct ActionButtonStyle: ButtonStyle {
    var prominence: ButtonProminence = .secondary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.bodyStrong)
            .foregroundStyle(prominence == .primary ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.chipHeight)
            .background(
                prominence == .primary ? Theme.Colors.accent : Theme.Colors.surfaceRaised,
                in: .rect(cornerRadius: Theme.Radius.control)
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(Theme.Motion.fast, value: configuration.isPressed)
    }
}

/// A round icon button. Icon-only, so it requires an accessibility label.
struct CircleIconButton: View {
    let icon: Icon
    let label: String
    var isFilled = true
    var fill = Theme.Colors.surfaceRaised
    var iconFont = Font.title3
    /// Turns the icon only, not the button.
    var rotation: Angle = .zero
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            icon.image
                .font(iconFont.weight(.semibold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .rotationEffect(rotation)
                // Without a disc, the icon itself lines up with the screen margin.
                .frame(
                    width: Theme.Size.iconButton, height: Theme.Size.iconButton,
                    alignment: isFilled ? .center : .leading
                )
                .background(isFilled ? fill : .clear, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

#Preview {
    VStack(spacing: Theme.Spacing.md) {
        Button("Start") {}.buttonStyle(PillButtonStyle(prominence: .primary))
        Button("Start") {}.buttonStyle(PillButtonStyle(prominence: .primary)).disabled(true)
        Button("Done") {}.buttonStyle(PillButtonStyle())
        Button("Finish") {}.buttonStyle(PillButtonStyle(prominence: .outline))
        Button("Log session") {}.buttonStyle(ActionButtonStyle(prominence: .primary))
        CircleIconButton(icon: .add, label: "Add") {}
        CircleIconButton(icon: .close, label: "Close", isFilled: false) {}
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
