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
    /// Distance from where it was picked up, including any scrolling since, and where the
    /// finger is on the screen.
    case moved(CGSize, finger: CGPoint)
    case dropped
}

extension View {
    /// A button near the end of the row is left alone: `buttonWidth` wide, and
    /// `buttonInset` from the right side. `buttonHeight` is for one that's only at the top.
    /// Holding the bottom corner does nothing with `hasCornerPull`: that's for pulling it.
    /// Dragging near the top or bottom scrolls the page while `scrollsNearEdge` says so.
    /// `flashesOnTap` is for rows that open something.
    func pressAndLift(
        isEnabled: Bool, buttonWidth: CGFloat, buttonInset: CGFloat = 0, buttonHeight: CGFloat = .infinity,
        hasCornerPull: Bool = false, flashesOnTap: Bool = true, scrollsNearEdge: @escaping () -> Bool = { true },
        isPressed: Binding<Bool>, onLift: @escaping (LiftPhase) -> Void
    ) -> some View {
        modifier(PressAndLift(
            isEnabled: isEnabled, buttonWidth: buttonWidth, buttonInset: buttonInset,
            buttonHeight: buttonHeight, hasCornerPull: hasCornerPull, flashesOnTap: flashesOnTap,
            scrollsNearEdge: scrollsNearEdge, isPressed: isPressed, onLift: onLift
        ))
    }

    /// Only the press, for rows that can't be picked up.
    func pressFeedback(isPressed: Binding<Bool>) -> some View {
        modifier(PressFeedback(area: RowTouchArea(width: .infinity), isPressed: isPressed))
    }
}

private struct PressAndLift: ViewModifier {
    let isEnabled: Bool
    let buttonWidth: CGFloat
    let buttonInset: CGFloat
    let buttonHeight: CGFloat
    let hasCornerPull: Bool
    let flashesOnTap: Bool
    let scrollsNearEdge: () -> Bool
    @Binding var isPressed: Bool
    let onLift: (LiftPhase) -> Void

    @State private var size = CGSize.zero
    private var width: CGFloat { size.width }

    func body(content: Content) -> some View {
        let area = RowTouchArea(
            width: isEnabled ? width : 0,
            button: (width - buttonInset - buttonWidth)..<max(width - buttonInset, width - buttonInset - buttonWidth),
            buttonHeight: buttonHeight
        )
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .modifier(PressFeedback(
                area: area, flashesOnTap: flashesOnTap, isPressed: $isPressed, onTouchDown: TapHaptic.prepare
            ))
            .gesture(HoldAndDrag(area: area.without(corner: hasCornerPull ? size : nil), scrollsNearEdge: scrollsNearEdge, onChange: onLift))
    }
}

/// Knows when a row should look pressed. A button's own `isPressed` misses quick
/// taps in a page that scrolls.
private struct PressFeedback: ViewModifier {
    let area: RowTouchArea
    var flashesOnTap = true
    @Binding var isPressed: Bool
    var onTouchDown: () -> Void = {}

    @State private var highlight: Task<Void, Never>?

    /// Long enough that scrolling past a row doesn't light it up. Where a tap
    /// shouldn't either, it waits until this can't be a tap anymore.
    private var highlightDelay: Duration { .milliseconds(flashesOnTap ? 80 : 180) }
    private let tapFlash = Duration.milliseconds(100)

    func body(content: Content) -> some View {
        content.gesture(TouchDown(area: area, onChange: touch))
    }

    private func touch(_ phase: TouchDown.Phase) {
        highlight?.cancel()
        switch phase {
        case .down:
            onTouchDown()
            highlight = Task {
                try? await Task.sleep(for: highlightDelay)
                if !Task.isCancelled { isPressed = true }
            }
        case .up:
            let wasShown = isPressed
            guard flashesOnTap || wasShown else { return }
            // A quick tap can be over before the highlight shows. Flash it anyway.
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

    let area: RowTouchArea
    let onChange: (Phase) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator(converter: converter) }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0
        press.cancelsTouchesInView = false
        press.delegate = context.coordinator
        context.coordinator.area = area
        return press
    }

    func updateUIGestureRecognizer(_ press: UILongPressGestureRecognizer, context: Context) {
        context.coordinator.area = area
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
    let area: RowTouchArea
    let scrollsNearEdge: () -> Bool
    let onChange: (LiftPhase) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator(converter: converter) }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let hold = UILongPressGestureRecognizer()
        hold.minimumPressDuration = 0.4
        hold.delegate = context.coordinator
        context.coordinator.area = area
        return hold
    }

    func updateUIGestureRecognizer(_ hold: UILongPressGestureRecognizer, context: Context) {
        context.coordinator.area = area
        context.coordinator.onChange = onChange
    }

    func handleUIGestureRecognizerAction(_ hold: UILongPressGestureRecognizer, context: Context) {
        let drag = context.coordinator
        drag.onChange = onChange
        drag.scrollsNearEdge = scrollsNearEdge
        switch hold.state {
        case .began: drag.begin(hold)
        case .changed: drag.report()
        case .ended, .cancelled, .failed: drag.end()
        default: break
        }
    }

    final class Coordinator: RowTouchFilter {
        var onChange: (LiftPhase) -> Void = { _ in }
        var scrollsNearEdge: () -> Bool = { true }

        private weak var hold: UILongPressGestureRecognizer?
        private weak var scrollView: UIScrollView?
        private var displayLink: CADisplayLink?
        private var startInPage = CGPoint.zero
        private var startOnScreen = CGPoint.zero
        private var hasMoved = false

        private let edgeZone: CGFloat = 80
        /// Points per second, with the finger right at the edge.
        private let topSpeed: CGFloat = 700

        /// Buttons inside the row wait until this can't be a hold anymore, which is as
        /// soon as the finger lifts. Otherwise they would take the touch, and fire after a drag.
        func gestureRecognizer(
            _ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            // Scrolling and swiping start right away. So does the highlight.
            !(other is UIPanGestureRecognizer) && !(other.delegate is TouchDown.Coordinator)
        }

        func begin(_ hold: UILongPressGestureRecognizer) {
            self.hold = hold
            scrollView = findScrollView(under: hold)
            startInPage = hold.location(in: scrollView)
            startOnScreen = hold.location(in: nil)
            hasMoved = false
            onChange(.lifted)

            let link = CADisplayLink(target: self, selector: #selector(scrollNearEdge))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        func report() {
            guard let hold else { return }
            let finger = hold.location(in: nil)
            if abs(finger.y - startOnScreen.y) > 10 { hasMoved = true }
            // Measured in the scrolled page, so scrolling counts as movement too.
            let inPage = hold.location(in: scrollView)
            let distance = CGSize(width: inPage.x - startInPage.x, height: inPage.y - startInPage.y)
            onChange(.moved(distance, finger: finger))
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
            guard hasMoved, scrollsNearEdge(), let hold, let scrollView else { return }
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

/// The part of a row that reacts to touches: all of it, except the button.
private struct RowTouchArea {
    var width: CGFloat = 0
    var button: Range<CGFloat> = 0..<0
    var buttonHeight: CGFloat = .infinity
    /// The size of a row whose bottom corner is left alone.
    var corner: CGSize?

    func without(corner size: CGSize?) -> RowTouchArea {
        var area = self
        area.corner = size
        return area
    }

    func contains(_ point: CGPoint) -> Bool {
        if let corner, CornerPullArea.contains(point, in: corner) { return false }
        return point.x < width && !(button.contains(point.x) && point.y < buttonHeight)
    }
}

/// Ignores touches that start on the button near the end of the row.
private class RowTouchFilter: NSObject, UIGestureRecognizerDelegate {
    var area = RowTouchArea()
    private let converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter

    init(converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter) {
        self.converter = converter
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        area.contains(converter.convert(globalPoint: touch.location(in: nil)))
    }
}
