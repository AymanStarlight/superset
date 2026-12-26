//
//  SwipeBack.swift
//  Superset
//
//  iOS turns off swiping back when the navigation bar is hidden, and we hide it
//  to draw our own. This turns the gesture back on.
//

import SwiftUI

extension View {
    /// Goes on the first page of a NavigationStack, and on any page the stack can open on:
    /// the first page doesn't appear then, so it can't turn the gesture on.
    func allowsSwipeBack() -> some View {
        background {
            SwipeBackEnabler()
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }
}

private struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            if let navigationController { SwipeBackRules.apply(to: navigationController) }
        }
    }
}

/// Decides when a swipe goes back. One per stack, kept alive by the stack: recognizers don't
/// keep their delegate, and pages come and go.
private final class SwipeBackRules: NSObject, UIGestureRecognizerDelegate {
    private static var key: UInt8 = 0
    private weak var stack: UINavigationController?
    private weak var finger: UITouch?
    /// Where the finger touched down.
    private var start = CGPoint.zero

    static func apply(to stack: UINavigationController) {
        let rules = objc_getAssociatedObject(stack, &key) as? SwipeBackRules ?? SwipeBackRules()
        rules.stack = stack
        objc_setAssociatedObject(stack, &key, rules, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        // iOS's own delegate is what refuses the gesture without a bar.
        // The first starts at the screen edge, the second anywhere on the page.
        stack.interactivePopGestureRecognizer?.delegate = rules
        stack.interactiveContentPopGestureRecognizer?.delegate = rules
    }

    /// Swiping back on the first page would leave the stack stuck. Refusing the touch
    /// also means that nothing there has to wait for it.
    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let stack else { return false }
        if touch.view is TouchSurface.TouchView, gesture === stack.interactiveContentPopGestureRecognizer { return false }
        finger = touch
        start = touch.location(in: stack.view)
        return stack.viewControllers.count > 1 && stack.transitionCoordinator == nil
    }

    /// More sideways than up or down. A thumb moves in an arc, so not only straight.
    /// Asks the finger: on a quick swipe the gesture's own speed and position lag behind here.
    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard let now = finger?.location(in: stack?.view) else { return false }
        return now.x - start.x > abs(now.y - start.y)
    }

    /// Scrolling and the drag that closes a sheet wait for that answer. Otherwise one of
    /// them claims every swipe that slants a little. A row's own swipe doesn't wait.
    func gestureRecognizer(
        _ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        guard other is UIPanGestureRecognizer, let view = other.view, let stack else { return false }
        return view is UIScrollView || (view !== stack.view && stack.view.isDescendant(of: view))
    }
}
