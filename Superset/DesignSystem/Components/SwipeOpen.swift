//
//  SwipeOpen.swift
//  Superset
//
//  Slides a row left to uncover what's attached to its right side. Apple's
//  `swipeActions` always grows its buttons in; ours are simply part of the row.
//

import SwiftUI

extension View {
    /// `offset` is how far the row has moved: 0 when closed, `-distance` when open.
    func swipeOpen(
        isOpen: Binding<Bool>, offset: Binding<CGFloat>, distance: CGFloat, onStart: @escaping () -> Void
    ) -> some View {
        modifier(SwipeOpen(isOpen: isOpen, offset: offset, distance: distance, onStart: onStart))
    }
}

private struct SwipeOpen: ViewModifier {
    @Binding var isOpen: Bool
    @Binding var offset: CGFloat
    let distance: CGFloat
    let onStart: () -> Void

    @State private var startOffset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            // Moves everything as one. Otherwise each view inside animates its own
            // position, and one with animations off (the superset link) jumps ahead.
            .geometryGroup()
            .offset(x: offset)
            .gesture(SidewaysPan(isOpen: isOpen, onChange: follow, onEnd: settle))
            // Closed from outside, for example because another row was swiped.
            .onChange(of: isOpen) { move(to: isOpen ? -distance : 0, velocity: 0) }
    }

    private func follow(_ translation: CGFloat, isFirst: Bool) {
        if isFirst {
            startOffset = offset
            onStart()
        }
        let target = min(startOffset + translation, 0)
        let excess = min(target + distance, 0)
        // Past fully open it follows at a fifth of the speed, like the end of a list.
        offset = max(target, -distance) + excess / 5
    }

    private func settle(velocity: CGFloat) {
        // Where a flick would end up counts, not only where the finger let go.
        let opens = offset + velocity * 0.15 < -distance / 2
        move(to: opens ? -distance : 0, velocity: velocity)
        isOpen = opens
    }

    private func move(to target: CGFloat, velocity: CGFloat) {
        let remaining = target - offset
        guard remaining != 0 else { return }
        // Springs measure speed relative to the distance left. Starting at the
        // finger's speed hides the switch from finger to animation.
        let speed = abs(remaining) < 1 ? 0 : min(max(velocity / remaining, 0), 15)
        withAnimation(.interpolatingSpring(duration: 0.35, bounce: 0, initialVelocity: speed)) {
            offset = target
        }
    }
}

/// A drag that only starts when it's clearly sideways, so it never competes with
/// scrolling or with pulling a sheet down. SwiftUI's `DragGesture` can't refuse to start.
private struct SidewaysPan: UIGestureRecognizerRepresentable {
    let isOpen: Bool
    let onChange: (_ translation: CGFloat, _ isFirst: Bool) -> Void
    let onEnd: (_ velocity: CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        context.coordinator.isOpen = isOpen
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        context.coordinator.isOpen = isOpen
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        case .began:
            // The finger has already moved about 10pt. Counting that would make the row jump.
            pan.setTranslation(.zero, in: pan.view)
            onChange(0, true)
        case .changed:
            onChange(pan.translation(in: pan.view).x, false)
        case .ended:
            onEnd(pan.velocity(in: pan.view).x)
        case .cancelled, .failed:
            onEnd(0)
        default:
            break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var isOpen = false

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y) && (isOpen || velocity.x < 0)
        }
    }
}
