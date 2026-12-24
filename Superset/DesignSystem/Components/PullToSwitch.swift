//
//  PullToSwitch.swift
//  Superset
//
//  Pulling a page past its end or its top to go to the next or previous one. A circle
//  grows with the pull, then snaps to full size with a tap. Letting go makes the switch,
//  pulling back snaps it small again.
//

import SwiftUI

/// The pages a page can be pulled to. nil where there's none.
struct PullTargets {
    var above: String?
    var below: String?
    var onSwitch: (VerticalEdge) -> Void = { _ in }

    func name(at edge: VerticalEdge) -> String? { edge == .top ? above : below }
}

extension View {
    /// Goes on a vertical ScrollView, with `pullContent` on what's inside.
    func pullsToSwitch(_ targets: PullTargets, isEnabled: Bool = true) -> some View {
        modifier(PullToSwitch(targets: targets, isEnabled: isEnabled))
    }

    /// Goes on the content of that ScrollView.
    func pullContent() -> some View { modifier(PullContent()) }
}

/// How far the page is pulled. A class, so only the circle redraws with every step.
@Observable
private final class Pull {
    /// How far the page has to be pulled. The page lags behind the finger, which travels
    /// about twice as far.
    static let threshold: CGFloat = 100
    /// How far back cancels it. Less than the threshold, so a still finger can't make it flicker.
    private static let cancelThreshold: CGFloat = 88

    /// Points past the end of the page: below zero at the top, above zero at the bottom.
    var distance: CGFloat = 0
    /// The part of it that we move the page by, instead of the scroll view.
    var shift: CGFloat = 0
    /// The switch that letting go will make.
    private(set) var ready: VerticalEdge?
    @ObservationIgnored var targets = PullTargets()
    /// Let go, and on the way to the other page: nothing changes the pull anymore.
    @ObservationIgnored var isSwitching = false

    /// Pulling back before letting go cancels it.
    func updateReady(isDragging: Bool) {
        let edge: VerticalEdge = distance < 0 ? .top : .bottom
        let isFar = isDragging && abs(distance) >= (ready == edge ? Self.cancelThreshold : Self.threshold)
        let new = isFar && targets.name(at: edge) != nil ? edge : nil
        guard new != ready else { return }
        ready = new
        if new != nil {
            TapHaptic.snapIn.play()
        } else if isDragging {
            TapHaptic.snapOut.play()
        }
    }
}

private extension EnvironmentValues {
    @Entry var pull: Pull?
    @Entry var pullTargets = PullTargets()
}

extension EnvironmentValues {
    /// How far a page still has to slide to its place. Only what's in the scroll view moves,
    /// not the scroll view: that measures a finger against itself, so while it moved, a
    /// second swipe right after the first one came up short.
    @Entry var pageSlide: CGFloat = 0
}

private struct PullToSwitch: ViewModifier {
    let targets: PullTargets
    let isEnabled: Bool

    @State private var pull = Pull()
    @State private var phase = ScrollPhase.idle
    @Environment(\.pageSlide) private var slide

    func body(content: Content) -> some View {
        content
            .offset(y: -pull.shift)
            .onScrollGeometryChange(for: CGFloat.self, of: Self.distance) { _, distance in
                guard pull.shift == 0, !pull.isSwitching else { return }
                // While a page arrives, its distance isn't right yet.
                let isMoving = phase == .interacting || phase == .decelerating
                pull.distance = isEnabled && isMoving ? distance : 0
                // Only by hand: a fast scroll also shoots past the end.
                pull.updateReady(isDragging: phase == .interacting)
            }
            .onScrollPhaseChange { phase = $1 }
            .environment(\.pull, pull)
            .environment(\.pullTargets, isEnabled ? targets : PullTargets())
            .overlay(alignment: .top) { indicator(.top) }
            .overlay(alignment: .bottom) { indicator(.bottom) }
    }

    /// Also when the page is shorter than the screen.
    private static func distance(_ page: ScrollGeometry) -> CGFloat {
        let top = -page.contentInsets.top
        // The container is only the visible part, without what's behind the bars.
        let bottom = top + max(0, page.contentSize.height - page.containerSize.height)
        let y = page.contentOffset.y
        return y < top ? y - top : max(0, y - bottom)
    }

    @ViewBuilder private func indicator(_ edge: VerticalEdge) -> some View {
        if let name = targets.name(at: edge) {
            PullIndicator(pull: pull, edge: edge, name: name)
                .offset(y: slide)
        }
    }
}

/// Sits just outside the page and moves in with it. At the top it keeps clear of the title.
private struct PullIndicator: View {
    let pull: Pull
    let edge: VerticalEdge
    let name: String

    /// How big the circle gets before it snaps.
    private static let sizeBeforeSnap = 0.75

    var body: some View {
        let distance = edge == .top ? max(0, -pull.distance) : max(0, pull.distance)
        let isReady = pull.ready == edge
        let size = isReady ? 1 : min(distance / Pull.threshold, 1) * Self.sizeBeforeSnap
        let gap = edge == .top ? Theme.Spacing.sm : Theme.Spacing.lg
        let clearance = edge == .top ? Theme.Spacing.xxxl : 0

        (edge == .top ? Icon.nextAbove : .nextBelow).image
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Theme.Colors.textOnAccent)
            .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
            .background(Theme.Colors.accent, in: .circle)
            .scaleEffect(size)
            .opacity(size)
            // Growing follows the finger; only the snap is animated.
            .animation(Theme.Motion.snap, value: isReady)
            // Keeps the snap's animation off the position, or the circle drifts from its name.
            .geometryGroup()
            // Hangs off the circle, so the circle alone decides the position.
            .overlay(alignment: edge == .top ? .top : .bottom) {
                Text(name)
                    .textStyle(.title3)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    .fixedSize()
                    .alignmentGuide(edge == .top ? .top : .bottom) {
                        edge == .top ? $0[.bottom] + gap : $0[.top] - gap
                    }
            }
            .opacity(distance > 0 ? 1 : 0)
            .offset(y: (Theme.Size.iconButton / 2 + clearance - distance) * (edge == .top ? -1 : 1))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - The drag

private struct PullContent: ViewModifier {
    @Environment(\.pull) private var pull
    @Environment(\.pullTargets) private var targets
    @Environment(\.pageSlide) private var slide

    func body(content: Content) -> some View {
        content.background {
            if let pull { PullDrag(pull: pull, targets: targets).accessibilityHidden(true) }
        }
        .offset(y: slide)
    }
}

/// Follows the finger on the scroll view this is in. Two things need UIKit:
///
/// - Letting go. SwiftUI says so a frame late, when the page is already springing back.
/// - The pull at the top. A sheet moves along with its page's scrolling there, to close.
///   So that one pull is ours, and never reaches the scroll view or the sheet. The sheet
///   still closes from its top bar, and from a page with nothing above it.
private struct PullDrag: UIViewRepresentable {
    let pull: Pull
    let targets: PullTargets

    func makeUIView(context: Context) -> DragView { DragView(pull: pull) }
    func updateUIView(_ view: DragView, context: Context) { pull.targets = targets }

    final class DragView: UIView, UIGestureRecognizerDelegate {
        private let pull: Pull
        private weak var page: UIScrollView?
        private lazy var topDrag = UIPanGestureRecognizer(target: self, action: #selector(pulledDown))

        init(pull: Pull) {
            self.pull = pull
            super.init(frame: .zero)
            // Lies behind the whole page. A touch that lands on it would ask it whether the
            // page may scroll, and it only knows about its own drag.
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, page == nil,
                  let page = sequence(first: self as UIView, next: \.superview).compactMap({ $0 as? UIScrollView }).first
            else { return }
            self.page = page
            page.panGestureRecognizer.addTarget(self, action: #selector(scrolled))
            topDrag.delegate = self
            topDrag.maximumNumberOfTouches = 1
            page.addGestureRecognizer(topDrag)
            page.panGestureRecognizer.require(toFail: topDrag)
        }

        /// Straight down, from the top, with a page to go to. Anything else is a normal scroll.
        override func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard gesture === topDrag, let page, pull.targets.above != nil else { return false }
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
                pull.shift = -(1 - 1 / (finger * 0.55 / height + 1)) * height
                pull.distance = pull.shift
                pull.updateReady(isDragging: true)
            case .ended where pull.ready != nil:
                pull.targets.onSwitch(.top)
            default:
                withAnimation(Theme.Motion.slow) {
                    pull.shift = 0
                    pull.distance = 0
                }
                pull.updateReady(isDragging: false)
            }
        }

        @objc private func scrolled(_ drag: UIPanGestureRecognizer) {
            if drag.state == .began { TapHaptic.prepare() }
            guard drag.state == .ended, let page, let edge = pull.ready else { return }
            // First of all: the lines below can still trigger a scroll update.
            pull.isSwitching = true
            // The scroll view goes to rest at once, and the shift keeps the page in place.
            // Otherwise it would spring back while the next page comes in.
            let rest = page.contentOffset.y - pull.distance
            pull.shift = pull.distance
            page.setContentOffset(CGPoint(x: page.contentOffset.x, y: rest), animated: false)
            pull.targets.onSwitch(edge)
        }
    }
}

#Preview {
    ScrollView {
        Text("Pull me either way")
            .textStyle(.headline)
            .foregroundStyle(Theme.Colors.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.Spacing.xxxl)
            .pullContent()
    }
    .pullsToSwitch(PullTargets(above: "Bench press", below: "Dips"))
    .background(Theme.Colors.canvas)
    .preferredColorScheme(.dark)
}
