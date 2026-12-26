//
//  TouchSurface.swift
//  Superset
//
//  Reports where a finger is, from the moment it lands. A quick pull up or down still scrolls
//  or closes the sheet. After a short hold or a move sideways, the finger stays here until
//  it lifts, wherever it goes.
//

import SwiftUI
import UIKit.UIGestureRecognizerSubclass

struct TouchSurface: UIViewRepresentable {
    let onTouch: (CGPoint) -> Void
    /// `wasTap` when the finger was gone too soon to have read anything.
    let onEnd: (_ wasTap: Bool) -> Void

    func makeUIView(context: Context) -> TouchView { TouchView() }

    func updateUIView(_ view: TouchView, context: Context) {
        view.onTouch = onTouch
        view.onEnd = onEnd
    }

    /// Swiping back leaves this one alone (`SwipeBack.swift`), or sliding to the right would
    /// leave the page. From the screen's edge it still goes back.
    final class TouchView: UIView {
        var onTouch: (CGPoint) -> Void = { _ in }
        var onEnd: (Bool) -> Void = { _ in }
        private var start: TimeInterval = 0

        override init(frame: CGRect) {
            super.init(frame: frame)
            addGestureRecognizer(KeepFinger())
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let touch = touches.first else { return }
            start = touch.timestamp
            onTouch(touch.location(in: self))
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let touch = touches.first { onTouch(touch.location(in: self)) }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            onEnd((touches.first?.timestamp ?? start) - start < 0.25)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { onEnd(false) }
    }
}

/// Claims the finger, so that scrolling and the sheet can't take it away anymore. They wait
/// until this one has decided.
private final class KeepFinger: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private static let hold = Duration.milliseconds(150)
    /// Less than what scrolling needs to start (10 points).
    private static let slop: CGFloat = 8

    private var start = CGPoint.zero
    private var holding: Task<Void, Never>?

    init() {
        super.init(target: nil, action: nil)
        // The view keeps following the finger by itself.
        cancelsTouchesInView = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        // A second finger changes nothing.
        guard numberOfTouches == touches.count, let touch = touches.first else {
            touches.forEach { ignore($0, for: event) }
            return
        }
        start = touch.location(in: nil)
        holding = Task { [weak self] in
            try? await Task.sleep(for: Self.hold)
            guard !Task.isCancelled, let self, state == .possible else { return }
            state = .began
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard state == .possible else {
            state = .changed
            return
        }
        guard let now = touches.first?.location(in: nil) else { return }
        let x = abs(now.x - start.x), y = abs(now.y - start.y)
        guard hypot(x, y) > Self.slop else { return }
        // A thumb slides in an arc, so only a clearly vertical move is a scroll.
        state = y > x * 1.5 ? .failed : .began
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        state = state == .possible ? .failed : .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        state = state == .possible ? .failed : .cancelled
    }

    override func reset() {
        holding?.cancel()
        holding = nil
    }

    func gestureRecognizer(
        _ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        // Not the one at the screen's edge: that goes back, also from here.
        other is UIPanGestureRecognizer && !(other is UIScreenEdgePanGestureRecognizer)
    }
}
