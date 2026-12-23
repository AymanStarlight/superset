//
//  SwipeBack.swift
//  Superset
//
//  iOS turns off swiping back when the navigation bar is hidden, and we hide it
//  to draw our own. This turns the gesture back on.
//

import SwiftUI

extension View {
    /// Goes on the first page of a NavigationStack, so it lives as long as the stack.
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

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            // iOS's own delegate is what refuses the gesture without a bar.
            // The first starts at the screen edge, the second anywhere on the page.
            navigationController?.interactivePopGestureRecognizer?.delegate = self
            navigationController?.interactiveContentPopGestureRecognizer?.delegate = self
        }

        /// Swiping back on the first page would leave the stack stuck.
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let stack = navigationController else { return false }
            return stack.viewControllers.count > 1 && stack.transitionCoordinator == nil
        }
    }
}
