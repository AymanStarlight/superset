//
//  WorkoutTopBar.swift
//  Superset
//
//  One top bar for the workout sheet and the pages pushed inside it. It stays put
//  while they slide: the arrow turns, the workout's own buttons leave, and the
//  button of the new page arrives with it.
//

import SwiftUI

struct WorkoutTopBar: View {
    /// The button that belongs to a page.
    /// Adding only has the search: a tick counts at once.
    enum PageAction { case none, adding, done, info }

    private nonisolated static let space = "topBar"

    /// Of the page pushed from the workout.
    let page: PagePosition
    let isPagePushed: Bool
    /// Stays while the page slides out.
    let pageAction: PageAction
    /// On top of that page.
    let infos: InfoPages
    let selection: ExerciseSelection
    let isInProgress: Bool
    let canStart: Bool
    /// The arrow: closes the sheet, or goes back a page.
    let onArrow: () -> Void
    let onSettings: () -> Void
    let onStart: () -> Void
    let onFinish: () -> Void
    let onDone: () -> Void
    let onSearch: () -> Void
    let onInfo: () -> Void

    @State private var width: CGFloat = 0

    /// How the workout's buttons look right now. They shrink toward the middle of
    /// the screen as a page comes in, and grow back out of it.
    private func look(covered: CGFloat) -> (scale: CGFloat, opacity: CGFloat) {
        // Powers below 1 keep the buttons visible until the page has almost
        // settled, so both take equally long. On a swipe back it's the reverse:
        // they show up as soon as the finger moves.
        return (pow(1 - covered, 0.6), pow(1 - covered, 0.5))
    }

    var body: some View {
        // Follows the page itself rather than a timer, so it's always in step.
        let progress = page.value
        let buttons = look(covered: progress)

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
                pageButton
                    .modifier(PageButtonPlace(
                        progress: progress, look: look(covered: infos.covered(at: 0)), width: width,
                        isActive: isPagePushed && infos.top == nil && pageAction != .none
                    ))
                if pageAction == .adding || pageAction == .done {
                    ForEach(Array(infos.pages.enumerated()), id: \.element) { level, info in
                        if info.content == .info {
                            InfoPageButton(page: info, selection: selection, onDone: infos.goBack)
                                .modifier(PageButtonPlace(
                                    progress: info.position.value, look: look(covered: infos.covered(at: level + 1)),
                                    width: width, isActive: infos.top === info
                                ))
                        }
                    }
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .coordinateSpace(.named(Self.space))
    }

    @ViewBuilder private var pageButton: some View {
        switch pageAction {
        case .none: EmptyView()
        case .adding: searchButton
        case .done:
            HStack(spacing: Theme.Spacing.md) {
                searchButton
                Button("Done", action: onDone)
                    .buttonStyle(PillButtonStyle(prominence: .primary))
            }
        case .info:
            CircleIconButton(icon: .info, label: "About this exercise", iconFont: .title2, action: onInfo)
        }
    }

    private var searchButton: some View {
        CircleIconButton(icon: .search, label: "Search exercises", action: onSearch)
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

/// A page's button slides in along with it, and shrinks away under the next page's.
private struct PageButtonPlace: ViewModifier {
    let progress: CGFloat
    let look: (scale: CGFloat, opacity: CGFloat)
    let width: CGFloat
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(look.scale)
            .opacity(look.opacity)
            .offset(x: width * (1 - progress))
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
    }
}
