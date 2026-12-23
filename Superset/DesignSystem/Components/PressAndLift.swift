//
//  PressAndLift.swift
//  Superset
//
//  Touch feedback for a row, and holding it to pick it up. UIKit gestures,
//  because once a UIKit long press succeeds it stops the scroll view and the
//  sheet from also following the finger.
//

import SwiftUI

enum LiftPhase {
    case lifted
    /// Distance from where it was picked up, including any scrolling since.
    case moved(CGFloat)
    case dropped
}

extension View {
    /// `trailingInset` is left alone, for a button at the end of the row.
    func pressAndLift(
        isEnabled: Bool, trailingInset: CGFloat, isPressed: Binding<Bool>, onLift: @escaping (LiftPhase) -> Void
    ) -> some View {
        modifier(PressAndLift(isEnabled: isEnabled, trailingInset: trailingInset, isPressed: isPressed, onLift: onLift))
    }
}

private struct PressAndLift: ViewModifier {
    let isEnabled: Bool
    let trailingInset: CGFloat
    @Binding var isPressed: Bool
    let onLift: (LiftPhase) -> Void

    @State private var width: CGFloat = 0
    @State private var highlight: Task<Void, Never>?

    /// Long enough that scrolling past a row doesn't light it up.
    private let highlightDelay = Duration.milliseconds(80)
    private let tapFlash = Duration.milliseconds(100)

    func body(content: Content) -> some View {
        let activeWidth = isEnabled ? width - trailingInset : 0
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .gesture(TouchDown(activeWidth: activeWidth, onChange: touch))
            .gesture(HoldAndDrag(activeWidth: activeWidth, onChange: onLift))
    }

    private func touch(_ phase: TouchDown.Phase) {
        highlight?.cancel()
        switch phase {
        case .down:
            LiftHaptic.prepare()
            highlight = Task {
                try? await Task.sleep(for: highlightDelay)
                if !Task.isCancelled { isPressed = true }
            }
        case .up:
            // A quick tap can be over before the highlight shows. Flash it anyway.
            let wasShown = isPressed
            isPressed = true
            highlight = Task {
                if !wasShown { try? await Task.sleep(for: tapFlash) }
                if !Task.isCancelled { release() }
            }
        case .cancelled:
            release()
        }
    }

    private func release() {
        withAnimation(Theme.Motion.fast) { isPressed = false }
    }
}

/// Reports touches without taking them away from any other gesture.
private struct TouchDown: UIGestureRecognizerRepresentable {
    enum Phase { case down, up, cancelled }

    let activeWidth: CGFloat
    let onChange: (Phase) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator(converter: converter) }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0
        press.cancelsTouchesInView = false
        press.delegate = context.coordinator
        context.coordinator.activeWidth = activeWidth
        return press
    }

    func updateUIGestureRecognizer(_ press: UILongPressGestureRecognizer, context: Context) {
        context.coordinator.activeWidth = activeWidth
    }

    func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
        let touch = context.coordinator
        let point = press.location(in: nil)
        switch press.state {
        case .began:
            touch.start = point
            onChange(.down)
        case .changed:
            // Moving means scrolling, swiping or dragging: no longer a press.
            guard let start = touch.start, hypot(point.x - start.x, point.y - start.y) > 10 else { return }
            touch.start = nil
            onChange(.cancelled)
        case .ended:
            if touch.start != nil { onChange(.up) }
            touch.start = nil
        case .cancelled, .failed:
            if touch.start != nil { onChange(.cancelled) }
            touch.start = nil
        default:
            break
        }
    }

    final class Coordinator: RowTouchFilter {
        var start: CGPoint?

        func gestureRecognizer(
            _ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool { true }
    }
}

/// Hold to pick up, then drag. Near the top or bottom edge the page scrolls along.
private struct HoldAndDrag: UIGestureRecognizerRepresentable {
    let activeWidth: CGFloat
    let onChange: (LiftPhase) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator(converter: converter) }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let hold = UILongPressGestureRecognizer()
        hold.minimumPressDuration = 0.4
        hold.delegate = context.coordinator
        context.coordinator.activeWidth = activeWidth
        return hold
    }

    func updateUIGestureRecognizer(_ hold: UILongPressGestureRecognizer, context: Context) {
        context.coordinator.activeWidth = activeWidth
        context.coordinator.onChange = onChange
    }

    func handleUIGestureRecognizerAction(_ hold: UILongPressGestureRecognizer, context: Context) {
        let drag = context.coordinator
        drag.onChange = onChange
        switch hold.state {
        case .began: drag.begin(hold)
        case .changed: drag.report()
        case .ended, .cancelled, .failed: drag.end()
        default: break
        }
    }

    final class Coordinator: RowTouchFilter {
        var onChange: (LiftPhase) -> Void = { _ in }

        private weak var hold: UILongPressGestureRecognizer?
        private weak var scrollView: UIScrollView?
        private var displayLink: CADisplayLink?
        private var startInPage: CGFloat = 0
        private var startOnScreen: CGFloat = 0
        private var hasMoved = false

        private let edgeZone: CGFloat = 80
        /// Points per second, with the finger right at the edge.
        private let topSpeed: CGFloat = 700

        func begin(_ hold: UILongPressGestureRecognizer) {
            self.hold = hold
            scrollView = findScrollView(under: hold)
            startInPage = hold.location(in: scrollView).y
            startOnScreen = hold.location(in: nil).y
            hasMoved = false
            onChange(.lifted)

            let link = CADisplayLink(target: self, selector: #selector(scrollNearEdge))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        func report() {
            guard let hold else { return }
            if abs(hold.location(in: nil).y - startOnScreen) > 10 { hasMoved = true }
            // Measured in the scrolled page, so scrolling counts as movement too.
            onChange(.moved(hold.location(in: scrollView).y - startInPage))
        }

        func end() {
            // Also breaks the retain cycle: a display link keeps its target alive.
            displayLink?.invalidate()
            displayLink = nil
            guard hold != nil else { return }
            hold = nil
            onChange(.dropped)
        }

        private func findScrollView(under hold: UILongPressGestureRecognizer) -> UIScrollView? {
            let touched = hold.view?.window?.hitTest(hold.location(in: nil), with: nil)
            return sequence(first: touched ?? hold.view, next: { $0?.superview })
                .lazy.compactMap { $0 as? UIScrollView }.first
        }

        @objc private func scrollNearEdge(_ link: CADisplayLink) {
            guard hasMoved, let hold, let scrollView else { return }
            let inset = scrollView.adjustedContentInset
            let visible = scrollView.bounds.inset(by: inset)
            let finger = hold.location(in: scrollView).y

            var pull: CGFloat = 0
            if finger < visible.minY + edgeZone { pull = (finger - visible.minY - edgeZone) / edgeZone }
            if finger > visible.maxY - edgeZone { pull = (finger - visible.maxY + edgeZone) / edgeZone }
            guard pull != 0 else { return }

            let step = min(max(pull, -1), 1) * topSpeed * (link.targetTimestamp - link.timestamp)
            let top = -inset.top
            let bottom = max(scrollView.contentSize.height + inset.bottom - scrollView.bounds.height, top)
            let target = min(max(scrollView.contentOffset.y + step, top), bottom)
            guard target != scrollView.contentOffset.y else { return }
            scrollView.contentOffset.y = target
            report()
        }
    }
}

/// Ignores touches that start on the button at the end of the row.
private class RowTouchFilter: NSObject, UIGestureRecognizerDelegate {
    var activeWidth: CGFloat = 0
    private let converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter

    init(converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter) {
        self.converter = converter
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        converter.convert(globalPoint: touch.location(in: nil)).x < activeWidth
    }
}
