//
//  WorkoutTopBar.swift
//  Superset
//
//  One top bar for the workout sheet and the pages pushed inside it. It stays put
//  while they slide: the arrow turns, the workout's own buttons leave, and Done
//  arrives with the exercise chooser.
//

import SwiftUI

struct WorkoutTopBar: View {
    /// The button that belongs to a page.
    enum PageAction { case none, done }

    private nonisolated static let space = "topBar"

    /// Of the page pushed from the workout.
    let page: PagePosition
    let isPagePushed: Bool
    /// Stays while the page slides out.
    let pageAction: PageAction
    let isInProgress: Bool
    let canStart: Bool
    let canFinish: Bool
    /// The arrow: closes the sheet, or goes back a page.
    let onArrow: () -> Void
    let onSettings: () -> Void
    let onStart: () -> Void
    let onFinish: () -> Void
    let onDone: () -> Void

    @State private var width: CGFloat = 0

    /// How the workout's buttons look right now. They shrink toward the middle of
    /// the screen as a page comes in, and grow back out of it.
    private var buttonsLook: (scale: CGFloat, opacity: CGFloat) {
        // Powers below 1 keep the buttons visible until the page has almost
        // settled, so both take equally long. On a swipe back it's the reverse:
        // they show up as soon as the finger moves.
        return (pow(1 - page.value, 0.6), pow(1 - page.value, 0.5))
    }

    var body: some View {
        // Follows the page itself rather than a timer, so it's always in step.
        let progress = page.value
        let buttons = buttonsLook

        HStack {
            CircleIconButton(
                icon: .close, label: isPagePushed ? "Back" : "Close", isFilled: false,
                rotation: .degrees(90 * progress), action: onArrow
            )
            Spacer()
            ZStack(alignment: .trailing) {
                workoutButtons
                    // On the row, not each button, so the gaps shrink too. Reads the sizes while
                    // drawing: keeping them in state made the bar redraw forever when the text
                    // size changed under an open page.
                    .visualEffect { row, space in
                        let middle = space.bounds(of: .named(Self.space))?.midX ?? 0
                        return row
                            .scaleEffect(buttons.scale)
                            .offset(x: (middle - space.size.width / 2) * progress)
                    }
                    .opacity(buttons.opacity)
                    .allowsHitTesting(!isPagePushed)
                    .accessibilityHidden(isPagePushed)
                Button("Done", action: onDone)
                    .buttonStyle(PillButtonStyle(prominence: .primary))
                    .disabled(!canFinish)
                    .offset(x: width * (1 - progress))
                    .opacity(pageAction == .done ? 1 : 0)
                    .allowsHitTesting(isPagePushed && pageAction == .done)
                    .accessibilityHidden(!isPagePushed || pageAction != .done)
            }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .coordinateSpace(.named(Self.space))
    }

    private var workoutButtons: some View {
        HStack(spacing: Theme.Spacing.md) {
            CircleIconButton(icon: .settings, label: "Workout settings", action: onSettings)
            if isInProgress {
                Button("Finish", action: onFinish)
                    .buttonStyle(PillButtonStyle(prominence: .outline))
            } else {
                Button("Start", action: onStart)
                    .buttonStyle(PillButtonStyle(prominence: .primary))
                    .disabled(!canStart)
            }
        }
    }
}
