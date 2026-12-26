//
//  TopPull.swift
//  Superset
//
//  Pulling a page down from its top, for something of our own. A sheet moves along with its
//  page's scrolling there, to close. So this one pull never reaches the scroll view or the
//  sheet. The sheet still closes from its top bar.
//

import UIKit

/// Goes behind the content of a vertical scroll view. Subclasses decide what a pull does.
class TopPullView: UIView, UIGestureRecognizerDelegate {
    private(set) weak var page: UIScrollView?
    private lazy var topDrag = UIPanGestureRecognizer(target: self, action: #selector(pulledDown))

    init() {
        super.init(frame: .zero)
        // Lies behind the whole page. A touch that lands on it would ask it whether the
        // page may scroll, and it only knows about its own drag.
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

    // MARK: - For subclasses

    var canPull: Bool { true }
    func attached(to page: UIScrollView) {}
    /// `distance` is how far the page should be down, which is less than the finger.
    func pulled(to distance: CGFloat) {}
    /// `isLetGo` is false when iOS took the touch away.
    func released(isLetGo: Bool) {}

    // MARK: - The drag

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, page == nil,
              let page = sequence(first: self as UIView, next: \.superview).compactMap({ $0 as? UIScrollView }).first
        else { return }
        self.page = page
        topDrag.delegate = self
        topDrag.maximumNumberOfTouches = 1
        page.addGestureRecognizer(topDrag)
        page.panGestureRecognizer.require(toFail: topDrag)
        attached(to: page)
    }

    /// Straight down, from the top. Anything else is a normal scroll.
    override func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard gesture === topDrag, let page, canPull else { return false }
        let speed = topDrag.velocity(in: page)
        return speed.y > abs(speed.x) && page.contentOffset.y <= -page.adjustedContentInset.top + 1
    }

    /// Also keeps the sheet's own drag waiting.
    func gestureRecognizer(
        _ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        other is UIPanGestureRecognizer && other.view !== page && !(other.view is UIScrollView)
    }

    @objc private func pulledDown(_ drag: UIPanGestureRecognizer) {
        guard let page else { return }
        switch drag.state {
        case .began, .changed:
            if drag.state == .began { TapHaptic.prepare() }
            let finger = max(0, drag.translation(in: page.superview).y)
            // What a scroll view does past its end.
            let height = page.bounds.height
            pulled(to: (1 - 1 / (finger * 0.55 / height + 1)) * height)
        default:
            released(isLetGo: drag.state == .ended)
        }
    }
}
