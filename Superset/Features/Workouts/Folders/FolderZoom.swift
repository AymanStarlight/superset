//
//  FolderZoom.swift
//  Superset
//
//  Opening a folder: its card grows into the page, and the cards around it fly out of the
//  way, like a camera moving in. One number says how far along that is. A finger can set it,
//  so a swipe to the right takes you back out.
//

import SwiftUI

@Observable
final class FolderZoom {
    /// The one that's open, also while it's still closing.
    private(set) var folder: WorkoutFolder?
    /// 0 is the home screen, 1 is inside the folder. Only small modifiers read this: during a
    /// swipe it changes with every frame.
    private(set) var openness: CGFloat = 0
    /// Where the page is heading. Changes at once.
    private(set) var isOpen = false
    /// The folder's card inside the grid, and how wide the grid is.
    fileprivate private(set) var card = CGRect.zero
    fileprivate private(set) var width: CGFloat = 0

    static let spring = Animation.smooth(duration: 0.4)

    func open(_ folder: WorkoutFolder, from card: CGRect, width: CGFloat) {
        self.folder = folder
        self.card = card
        self.width = width
        isOpen = true
        // A moment later: a page that's added while it animates has no small size to grow from.
        Task {
            guard isOpen else { return }
            withAnimation(Self.spring) { openness = 1 }
        }
    }

    func close() {
        isOpen = false
        withAnimation(Self.spring) { openness = 0 } completion: {
            // Unless it was opened again on the way.
            if !self.isOpen { self.folder = nil }
        }
    }

    fileprivate func swipe(by distance: CGFloat, width: CGFloat) {
        openness = min(1, max(0, 1 - distance / width))
    }

    /// Whether it lets go of the folder.
    fileprivate func endSwipe(velocity: CGFloat) -> Bool {
        let closes = abs(velocity) > 200 ? velocity > 0 : openness < 0.6
        if !closes { withAnimation(Self.spring) { openness = 1 } }
        return closes
    }
}

extension View {
    /// Goes on the two pages: the home screen's grid, and what's in the folder.
    func zooms(with zoom: FolderZoom, isFolder: Bool) -> some View {
        modifier(ZoomingPage(zoom: zoom, isFolder: isFolder))
    }

    /// Fades one title into the other.
    func fades(with zoom: FolderZoom, isFolder: Bool) -> some View {
        modifier(FadingTitle(zoom: zoom, isFolder: isFolder))
    }

    /// Swipe to the right to leave the folder.
    func closesFolder(_ zoom: FolderZoom, onClose: @escaping () -> Void) -> some View {
        gesture(FolderSwipe(zoom: zoom, onClose: onClose))
    }
}

/// Both pages on top of each other, as tall as the one you see.
struct FolderPages<Content: View>: View {
    let zoom: FolderZoom
    @ViewBuilder let content: Content

    var body: some View {
        PagesLayout(openness: zoom.openness, isClosing: !zoom.isOpen) { content }
    }
}

private struct PagesLayout: Layout {
    var openness: CGFloat
    /// The home screen gets its full height back at once, so it can scroll to where it was.
    let isClosing: Bool

    var animatableData: CGFloat {
        get { openness }
        set { openness = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let page = ProposedViewSize(width: proposal.width, height: nil)
        let home = subviews.first?.sizeThatFits(page) ?? .zero
        guard subviews.count > 1, let folder = subviews.last?.sizeThatFits(page) else { return home }
        let height = home.height + (folder.height - home.height) * openness
        return CGSize(width: max(home.width, folder.width), height: isClosing ? max(home.height, height) : height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for page in subviews { page.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil)) }
    }
}

private struct ZoomingPage: ViewModifier {
    let zoom: FolderZoom
    let isFolder: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(Camera(openness: zoom.openness, card: zoom.card, width: zoom.width, isFolder: isFolder, onlyFades: reduceMotion))
            .allowsHitTesting(zoom.isOpen == isFolder)
            .accessibilityHidden(zoom.isOpen != isFolder)
    }
}

/// Moves and scales both pages so that the folder's card and the open page are always in
/// exactly the same place.
private struct Camera: ViewModifier, Animatable {
    var openness: CGFloat
    let card: CGRect
    let width: CGFloat
    let isFolder: Bool
    let onlyFades: Bool

    var animatableData: CGFloat {
        get { openness }
        set { openness = newValue }
    }

    func body(content: Content) -> some View {
        let isMoving = !onlyFades && card.width > 0 && width > 0
        // The size of the open page, compared to how big it ends up.
        let small = isMoving ? card.width / width : 1
        let page = small + (1 - small) * openness
        let corner = isMoving ? CGPoint(x: card.minX * (1 - openness), y: card.minY * (1 - openness)) : .zero

        let scale = isFolder ? page : page / small
        let offset = isFolder || !isMoving
            ? CGSize(width: corner.x, height: corner.y)
            : CGSize(width: corner.x - card.minX * scale, height: corner.y - card.minY * scale)

        content
            .scaleEffect(scale, anchor: .topLeading)
            .offset(offset)
            .opacity(isFolder ? ramp(from: 0.15, to: 0.6) : 1 - ramp(from: 0.05, to: 0.5))
    }

    private func ramp(from start: CGFloat, to end: CGFloat) -> CGFloat { openness.ramp(from: start, to: end) }
}

private nonisolated extension CGFloat {
    /// 0 before the first moment, 1 after the second.
    func ramp(from start: CGFloat, to end: CGFloat) -> CGFloat {
        Swift.min(1, Swift.max(0, (self - start) / (end - start)))
    }
}

private struct FadingTitle: ViewModifier {
    let zoom: FolderZoom
    let isFolder: Bool

    func body(content: Content) -> some View {
        content
            .modifier(TitleOpacity(openness: zoom.openness, isFolder: isFolder))
            .accessibilityHidden(zoom.isOpen != isFolder)
    }
}

/// One after the other: on top of each other they can't be read.
private struct TitleOpacity: ViewModifier, Animatable {
    var openness: CGFloat
    let isFolder: Bool

    var animatableData: CGFloat {
        get { openness }
        set { openness = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(isFolder ? openness.ramp(from: 0.45, to: 0.85) : 1 - openness.ramp(from: 0.05, to: 0.45))
    }
}

private struct FolderSwipe: UIGestureRecognizerRepresentable {
    let zoom: FolderZoom
    let onClose: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator(zoom: zoom) }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        // The distance it took to recognize the swipe would show as a jump.
        case .began: pan.setTranslation(.zero, in: pan.view)
        case .changed: zoom.swipe(by: pan.translation(in: pan.view).x, width: pan.view?.window?.bounds.width ?? 400)
        case .ended: if zoom.endSwipe(velocity: pan.velocity(in: pan.view).x) { onClose() }
        case .cancelled, .failed: if zoom.endSwipe(velocity: 0) { onClose() }
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private let zoom: FolderZoom
        init(zoom: FolderZoom) { self.zoom = zoom }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard zoom.isOpen, let pan = gesture as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return velocity.x > abs(velocity.y)
        }
    }
}
