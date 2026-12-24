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

extension View {
    /// For icons in a box that can't grow: they stop growing with the text size
    /// before they'd stick out.
    func fitsFixedBox() -> some View { dynamicTypeSize(...DynamicTypeSize.xxLarge) }
}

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
    /// Lighter, to stand out from a surface instead of the canvas.
    var isOnSurface = false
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
        case .secondary: isOnSurface ? Theme.Colors.surfaceTop : Theme.Colors.surfaceRaised
        case .outline: .clear
        }
    }
}

/// One of several choices in a sheet. Changes instantly, like a checkbox.
struct ChipButtonStyle: ButtonStyle {
    let isSelected: Bool
    /// Off on the canvas, where the lighter gray would be too much.
    var isOnSurface = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.label)
            .foregroundStyle(isSelected ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary)
            .padding(.horizontal, Theme.Spacing.lg)
            .frame(minHeight: Theme.Size.pillHeight)
            .background(fill, in: .capsule)
            .transaction { $0.animation = nil }
    }

    private var fill: Color {
        if isSelected { return Theme.Colors.accent }
        return isOnSurface ? Theme.Colors.surfaceTop : Theme.Colors.surfaceRaised
    }
}

/// A full-width rounded button for the choices at the bottom of a sheet.
struct ActionButtonStyle: ButtonStyle {
    var prominence: ButtonProminence = .secondary
    /// Red, for the last step before something is gone.
    var isDestructive = false
    /// Lighter, to stand out from a surface instead of the canvas.
    var isOnSurface = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.bodyStrong)
            .foregroundStyle(prominence == .primary && !isDestructive ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.chipHeight)
            .background(background, in: .rect(cornerRadius: Theme.Radius.control))
            .overlay {
                if prominence == .outline {
                    RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(Theme.Colors.borderStrong, lineWidth: Theme.Size.border)
                }
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(Theme.Motion.fast, value: configuration.isPressed)
    }

    private var background: Color {
        if isDestructive { return Theme.Colors.destructive }
        return switch prominence {
        case .primary: Theme.Colors.accent
        case .secondary: isOnSurface ? Theme.Colors.surfaceTop : Theme.Colors.surfaceRaised
        case .outline: .clear
        }
    }
}

/// A round icon button. Icon-only, so it requires an accessibility label.
struct CircleIconButton: View {
    let icon: Icon
    let label: String
    var isFilled = true
    var fill = Theme.Colors.surfaceRaised
    /// White, for a button that shows something is switched on.
    var isOn = false
    var iconFont = Font.title3
    /// Turns the icon only, not the button.
    var rotation: Angle = .zero
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            icon.image
                .font(iconFont.weight(.semibold))
                .foregroundStyle(iconColor)
                .rotationEffect(rotation)
                .fitsFixedBox()
                // Without a disc, the icon itself lines up with the screen margin.
                .frame(
                    width: Theme.Size.iconButton, height: Theme.Size.iconButton,
                    alignment: isFilled ? .center : .leading
                )
                .background(isOn ? Theme.Colors.accent : isFilled ? fill : .clear, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var iconColor: Color {
        guard isEnabled else { return Theme.Colors.textTertiary }
        return isOn ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary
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
