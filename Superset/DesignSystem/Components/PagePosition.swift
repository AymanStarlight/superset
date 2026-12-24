//
//  PagePosition.swift
//  Superset
//
//  How far a pushed page has slid in, live. Lets things outside the page, like
//  a shared top bar, move with it: during the push, the pop, and a swipe back.
//

import SwiftUI

/// 0 is off screen, 1 is fully in place.
@Observable
final class PagePosition {
    fileprivate(set) var value: CGFloat = 0
}

extension View {
    /// Goes on the pushed page.
    func reportsPosition(to position: PagePosition) -> some View {
        background(alignment: .top) {
            PagePositionReader(position: position)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }
}

/// Same idea as the reader in SheetChrome: SwiftUI only knows where a page ends
/// up, UIKit also knows where it is right now.
private struct PagePositionReader: UIViewRepresentable {
    let position: PagePosition

    func makeUIView(context: Context) -> ReaderView { ReaderView(position: position) }
    func updateUIView(_ view: ReaderView, context: Context) {}

    final class ReaderView: UIView {
        /// In seconds. Short enough that a swipe back still feels attached to the finger.
        private static let catchUpTime = 0.025

        private let position: PagePosition
        private var displayLink: CADisplayLink?

        init(position: PagePosition) {
            self.position = position
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            displayLink?.invalidate()
            displayLink = nil

            guard window != nil else {
                // UIKit also takes a page out for a moment when another one covers it.
                // Only reset once it's really gone.
                Task { [weak self, position] in
                    try? await Task.sleep(for: .milliseconds(50))
                    if self?.window == nil { position.value = 0 }
                }
                return
            }
            let link = CADisplayLink(target: self, selector: #selector(readPosition(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        /// Called once per screen refresh.
        @objc private func readPosition(_ link: CADisplayLink) {
            guard let window, window.bounds.width > 0,
                  let visible = layer.presentation(),
                  let visibleWindow = window.layer.presentation() else { return }

            let left = visible.convert(CGPoint.zero, to: visibleWindow).x
            let target = min(max(1 - left / window.bounds.width, 0), 1)
            let distance = target - position.value
            guard distance != 0 else { return }
            // iOS moves the page while the app is still busy building it, so the
            // first reading comes about 50ms late. Closing the gap over a few
            // frames hides that; jumping straight to the target would show.
            let frame = link.targetTimestamp - link.timestamp
            let step = 1 - exp(-frame / Self.catchUpTime)
            position.value = abs(distance) < 0.002 ? target : position.value + distance * step
        }
    }
}
