//
//  SlideUpTransition.swift
//  Superset
//

import SwiftUI

/// A removed row slides up and disappears behind its own top edge. The rows below
/// close the gap at the same speed, so it all moves as one and nothing overlaps.
struct SlideUpTransition: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .visualEffect { view, row in view.offset(y: phase.isIdentity ? 0 : -row.size.height) }
            .opacity(phase.isIdentity ? 1 : 0)
            // Up to the screen's edges, for a row that was swiped aside. Only cuts while
            // leaving: a row being dragged is far outside its own frame.
            .mask {
                Rectangle()
                    .padding(.horizontal, -Theme.Spacing.screenMargin)
                    .padding(.vertical, phase.isIdentity ? -10_000 : 0)
                    .animation(nil, value: phase.isIdentity)
            }
    }
}
