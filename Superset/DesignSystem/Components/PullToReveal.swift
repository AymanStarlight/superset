//
//  PullToReveal.swift
//  Superset
//
//  Pulling a page down from its top to bring out something that hangs above it, like a
//  search field. It has to come out all the way: then it clicks, and letting go opens it.
//  Pulling back first cancels it.
//

import SwiftUI

/// How far the page is pulled. A class, so only what moves redraws with every step.
@Observable
final class RevealPull {
    fileprivate(set) var distance: CGFloat = 0
    /// Letting go opens it.
    fileprivate(set) var isReady = false
    /// How far it has to come out: its own height.
    @ObservationIgnored var threshold: CGFloat = 90
    /// Already out: the page still gives way, but there's nothing to open.
    @ObservationIgnored var isOpen = false
    @ObservationIgnored var onReveal: () -> Void = {}

    /// From 0 to 1.
    var progress: CGFloat { min(distance / threshold, 1) }

    fileprivate func pull(to distance: CGFloat) {
        self.distance = distance
        // Back a little further than it clicked, so a still finger can't make it flicker.
        let isFar = !isOpen && distance >= threshold - (isReady ? 12 : 0)
        guard isFar != isReady else { return }
        isReady = isFar
        (isFar ? TapHaptic.snapIn : .snapOut).play()
    }

    fileprivate func release(isLetGo: Bool) {
        let opens = isReady && isLetGo
        withAnimation(Theme.Motion.slow) {
            distance = 0
            // In the same movement, so it goes from the finger to its place without a jump.
            if opens { onReveal() }
        }
        isReady = false
    }
}

extension View {
    /// Goes on the content of a vertical ScrollView. Only that moves: the scroll view itself
    /// would cut off what hangs above it.
    func pullsToReveal(_ pull: RevealPull) -> some View {
        background { RevealDrag(pull: pull).accessibilityHidden(true) }
            .modifier(PullShift(pull: pull))
    }
}

private struct PullShift: ViewModifier {
    let pull: RevealPull

    func body(content: Content) -> some View { content.offset(y: pull.distance) }
}

private struct RevealDrag: UIViewRepresentable {
    let pull: RevealPull

    func makeUIView(context: Context) -> DragView { DragView(pull: pull) }
    func updateUIView(_ view: DragView, context: Context) {}

    final class DragView: TopPullView {
        private let pull: RevealPull

        init(pull: RevealPull) {
            self.pull = pull
            super.init()
        }

        override func pulled(to distance: CGFloat) { pull.pull(to: distance) }
        override func released(isLetGo: Bool) { pull.release(isLetGo: isLetGo) }
    }
}
