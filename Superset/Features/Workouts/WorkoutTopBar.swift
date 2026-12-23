//
//  WorkoutTopBar.swift
//  Superset
//
//  One top bar for the workout sheet and the exercise chooser. It stays put
//  while the pages slide: the arrow turns, Done arrives with the chooser, and
//  the workout's own buttons leave.
//

import SwiftUI

struct WorkoutTopBar: View {
    /// How much room the pages leave for the bar.
    static let height = Theme.Spacing.xl + Theme.Spacing.xxs + Theme.Size.iconButton + Theme.Spacing.md

    let chooser: PagePosition
    let isChoosing: Bool
    let canStart: Bool
    let canFinish: Bool
    /// The arrow: closes the sheet, or goes back from the chooser.
    let onArrow: () -> Void
    let onStart: () -> Void
    let onDone: () -> Void

    @State private var width: CGFloat = 0
    @State private var buttonsWidth: CGFloat = 0

    /// How the workout's buttons look right now. Leaving and coming back differ in
    /// timing and path. Both have a scale of 0 when the chooser is fully in, so
    /// switching from one to the other never shows.
    private var buttonsLook: (scale: CGFloat, opacity: CGFloat, x: CGFloat) {
        let progress = chooser.value
        if chooser.hasArrived {
            // Powers below 1 rise fast at first: a tenth of the way into a swipe
            // back they're already at a quarter of their size, so you see them
            // respond to your finger right away.
            // They start in the middle of the screen and end up in their place.
            let center = width - Theme.Spacing.screenMargin - buttonsWidth / 2
            return (pow(1 - progress, 0.6), pow(1 - progress, 0.5), (width / 2 - center) * progress)
        }
        // Gone before the chooser has settled, just as Done arrives.
        let shown = 1 - min(progress / 0.85, 1)
        // The page underneath also moves left by about a third.
        return (shown, shown, -0.3 * width * progress)
    }

    var body: some View {
        // Follows the page itself rather than a timer, so it's always in step.
        let progress = chooser.value
        let buttons = buttonsLook

        HStack {
            CircleIconButton(
                icon: .close, label: isChoosing ? "Back" : "Close", isFilled: false,
                rotation: .degrees(90 * progress), action: onArrow
            )
            Spacer()
            ZStack(alignment: .trailing) {
                workoutButtons
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { buttonsWidth = $0 }
                    // On the row, not each button, so the gaps shrink too.
                    .scaleEffect(buttons.scale)
                    .offset(x: buttons.x)
                    .opacity(buttons.opacity)
                    .allowsHitTesting(!isChoosing)
                    .accessibilityHidden(isChoosing)
                Button("Done", action: onDone)
                    .buttonStyle(PillButtonStyle(prominence: .primary))
                    .disabled(!canFinish)
                    .offset(x: width * (1 - progress))
                    .allowsHitTesting(isChoosing)
                    .accessibilityHidden(!isChoosing)
            }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var workoutButtons: some View {
        HStack(spacing: Theme.Spacing.md) {
            // Not wired up yet: what they open still has to be decided.
            CircleIconButton(icon: .settings, label: "Workout settings") {}
            CircleIconButton(icon: .notes, label: "Workout notes") {}
            Button("Start", action: onStart)
                .buttonStyle(PillButtonStyle(prominence: .primary))
                .disabled(!canStart)
        }
    }
}

extension View {
    /// Goes on each page under the bar: keeps content below it, and hides what
    /// scrolls behind it.
    func leavesRoomForTopBar() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Theme.Colors.canvas.frame(height: WorkoutTopBar.height)
        }
    }
}
