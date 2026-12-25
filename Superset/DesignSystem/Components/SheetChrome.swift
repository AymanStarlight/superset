//
//  SheetChrome.swift
//  Superset
//
//  The look around full-height sheets: a white grabber, and the previous page
//  shrinking into a card behind the sheet.
//
//  iOS only shrinks the page behind when a sheet opens on top of another sheet
//  (checked on 27.2), so over a normal page we do it ourselves. The sheet stays
//  native: we read its position every frame and size the page to match, so the
//  page follows the finger and the system's spring instead of its own timer.
//

import SwiftUI

/// How far a sheet is open: 0 is closed, 1 is fully open. Create one per sheet
/// and share it between the page (`recedes`) and the sheet (`reportsOpenness`).
@Observable
final class SheetOpenness {
    fileprivate(set) var value: CGFloat = 0
    /// The page behind is out of sight, apart from its top edge.
    var isFullyOpen: Bool { value > 0.99 }
    /// Where iOS has put the sheet behind this one, if there is one: it shrinks it and
    /// moves it, to a slightly different place than the card we make of a page.
    fileprivate var sheetBehind = SheetPlace()
}

private struct SheetPlace: Equatable {
    var scale: CGFloat = 1
    /// How far it moved down.
    var shift: CGFloat = 0
}

private enum StackedSheet {
    /// Transparent strip at the top of the sheet. Without it the page card behind
    /// would run into the clock and the Dynamic Island. A shorter detent isn't an
    /// option: iOS shows those as floating panels with gaps at the sides.
    static let gap: CGFloat = 16
    /// How fast the sheet closes: 1 is the system's speed, lower is slower.
    static let closingSpeed: Float = 0.7
    /// How much of the card shows above the sheet.
    static let peek: CGFloat = 20
    /// iOS puts a sheet over another sheet this much lower.
    static let step: CGFloat = 10
    /// How wide the card is, compared to the screen.
    static let cardScale: CGFloat = 0.9
}

extension View {
    /// Goes on the sheet's content: draws the visible panel and its grabber on a
    /// transparent system sheet. The system drag indicator can't be recolored or
    /// resized, so ours replaces it. Dragging is unaffected: the sheet handles
    /// that gesture, not the indicator.
    ///
    /// `behind` is for a sheet that opens on top of this one. iOS shrinks this one then,
    /// and we make it look like the card that a page turns into. That next sheet passes
    /// `isOnSheet`, so it opens at the same height as any other.
    func stackedSheet(behind next: SheetOpenness? = nil, isOnSheet: Bool = false) -> some View {
        let gap = StackedSheet.gap - (isOnSheet ? StackedSheet.step : 0)
        return overlay { if let next { RecedingSheetTint(openness: next, panel: panel) } }
        .overlay(alignment: .top) {
            FadingGrabber(openness: next)
        }
        // Clips scrolled content to the panel's rounded top.
        .mask { panel.ignoresSafeArea(edges: .bottom) }
        .modifier(RecedingSheet(openness: next, gap: gap))
        .padding(.top, gap)
        .presentationBackground {
            panel
                .fill(Theme.Colors.canvas)
                .modifier(RecedingSheet(openness: next, gap: gap))
                .padding(.top, gap)
                .ignoresSafeArea()
        }
        .presentationDragIndicator(.hidden)
    }

    private var panel: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: Theme.Radius.sheetFull,
            topTrailingRadius: Theme.Radius.sheetFull
        )
    }

    /// Goes on the sheet's content.
    func reportsOpenness(to openness: SheetOpenness) -> some View {
        background(alignment: .top) {
            SheetPositionReader(openness: openness)
                .frame(height: 1)
                .accessibilityHidden(true)
        }
    }

    /// Goes on the page that presents the sheet. `cover` is for a sheet on top of that one:
    /// the sheet becomes the card then, so this page fades out. Never two cards.
    func recedes(behind openness: SheetOpenness, cover: SheetOpenness) -> some View {
        modifier(RecedingPage(openness: openness))
            .modifier(FadingCard(cover: cover))
    }
}

/// The white handle at the top of our sheets. Only a hint: the sheet handles the drag.
struct SheetGrabber: View {
    var body: some View {
        Capsule()
            .fill(Theme.Colors.accent)
            .frame(width: 75, height: 4)
            .padding(.top, Theme.Spacing.xs)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Two handles above each other would look like a mistake.
private struct FadingGrabber: View {
    let openness: SheetOpenness?

    var body: some View {
        SheetGrabber().opacity(1 - (openness?.value ?? 0))
    }
}

private struct FadingCard: ViewModifier {
    let cover: SheetOpenness

    func body(content: Content) -> some View { content.opacity(1 - cover.value) }
}

/// Puts a covered sheet exactly where the card of a page would be, by correcting what iOS
/// does to it.
private struct RecedingSheet: ViewModifier {
    let openness: SheetOpenness?
    let gap: CGFloat

    func body(content: Content) -> some View {
        let progress = openness?.value ?? 0
        let place = progress > 0 ? openness?.sheetBehind ?? SheetPlace() : SheetPlace()
        let scale = 1 - (1 - StackedSheet.cardScale) * progress
        // On screen the panel's top is at `shift + scale * (gap + offset)`, and has to be
        // at `gap - peek * progress`.
        let offset = (gap - StackedSheet.peek * progress - place.shift) / place.scale - gap
        content
            .scaleEffect(scale / place.scale, anchor: .top)
            .offset(y: offset)
    }
}

/// A view of its own, so only this redraws on every frame and not the whole sheet.
private struct RecedingSheetTint<Panel: InsettableShape>: View {
    let openness: SheetOpenness
    let panel: Panel

    var body: some View {
        ZStack {
            // Both less than on a page: iOS dims a sheet behind another less than it dims a page.
            Theme.Colors.recedingPage.opacity(0.35 * openness.value)
            panel.strokeBorder(Theme.Colors.accent.opacity(0.2 * openness.value), lineWidth: Theme.Size.border)
        }
        // Like the panel's own edge. Further up, the light edge would be cut off.
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct RecedingPage: ViewModifier {
    let openness: SheetOpenness

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var insets = EdgeInsets()

    func body(content: Content) -> some View {
        let progress = reduceMotion ? 0 : openness.value
        let scale = 1 - (1 - StackedSheet.cardScale) * progress
        // The corners shrink with the page, as they do in iOS's own stacked sheets.
        let card = RoundedRectangle(cornerRadius: Theme.Radius.sheetFull * progress)

        content
            // Once the page is moved it no longer touches the safe area, so
            // `ignoresSafeArea` stops extending it. Negative padding always does.
            .background { Theme.Colors.canvas.padding(outsets) }
            // Our canvas is almost black, so the card needs lightening and a thin
            // edge to be visible. iOS dims both by about half behind the sheet.
            .overlay {
                Theme.Colors.recedingPage
                    .opacity(0.5 * progress)
                    .padding(outsets)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay {
                card
                    .strokeBorder(Theme.Colors.accent.opacity(0.31 * progress), lineWidth: Theme.Size.border)
                    .padding(outsets)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .mask { card.padding(outsets) }
            .scaleEffect(scale, anchor: .top)
            // Puts the card's top edge `peek` above the open sheet's.
            .offset(y: (insets.top * StackedSheet.cardScale + StackedSheet.gap - StackedSheet.peek) * progress)
            // Last on purpose: measured outside the scale and offset, so the
            // value stays the same while the page moves.
            .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { insets = $0 }
    }

    /// Grows a shape from the page's frame to the full screen.
    private var outsets: EdgeInsets {
        EdgeInsets(top: -insets.top, leading: 0, bottom: -insets.bottom, trailing: 0)
    }
}

/// An invisible UIKit view at the top of the sheet. SwiftUI only knows where a
/// sheet ends up; UIKit can also tell where it is mid-animation.
private struct SheetPositionReader: UIViewRepresentable {
    let openness: SheetOpenness

    func makeUIView(context: Context) -> ReaderView { ReaderView(openness: openness) }
    func updateUIView(_ view: ReaderView, context: Context) {}

    final class ReaderView: UIView {
        private let openness: SheetOpenness
        private var displayLink: CADisplayLink?

        init(openness: SheetOpenness) {
            self.openness = openness
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

        /// Runs when the sheet appears, and again (without a window) once it's gone.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            // Also breaks the retain cycle: a display link keeps its target alive.
            displayLink?.invalidate()
            displayLink = nil

            guard window != nil else {
                openness.value = 0
                return
            }
            clearSheetContainer()
            let link = CADisplayLink(target: self, selector: #selector(readPosition))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        /// iOS paints its own background behind ours, which `presentationBackground`
        /// doesn't remove; it would show in the transparent strip. The official
        /// `Detent.backgroundEffect` clears it too, but iOS fades it back in while
        /// the sheet closes. If a future iOS changes the views around a sheet, the
        /// worst case is a gray strip above the panel.
        ///
        /// It also cuts a covered sheet to its own, rounder shape, which would take the top
        /// off our card. The panel already clips its content.
        private func clearSheetContainer() {
            var ancestor = superview
            while let view = ancestor, !(view is UIWindow) {
                if let color = view.backgroundColor, color != .clear {
                    view.backgroundColor = .clear
                    view.layer.removeAnimation(forKey: "backgroundColor")
                }
                if view.clipsToBounds { view.clipsToBounds = false }
                ancestor = view.superview
            }
        }

        /// iOS has no setting for a sheet's closing speed. Every layer has its own
        /// clock though, so we slow the clock of the layer the sheet moves in.
        private func slowDownClosing() {
            let controller = sequence(first: self as UIResponder, next: \.next)
                .compactMap { $0 as? UIViewController }
                .first
            guard let controller,
                  let layer = controller.sheetPresentationController?.containerView?.layer else { return }

            let speed = controller.isBeingDismissed ? StackedSheet.closingSpeed : 1
            guard layer.speed != speed else { return }
            // Start the new speed from the layer's current time. Changing `speed`
            // alone would make a running animation jump.
            let now = CACurrentMediaTime()
            let layerTime = layer.convertTime(now, from: nil)
            layer.speed = speed
            layer.beginTime = now
            layer.timeOffset = layerTime
        }

        /// Called once per screen refresh.
        @objc private func readPosition() {
            clearSheetContainer()
            slowDownClosing()
            guard let window,
                  // The presentation layer is what's on screen right now; the
                  // normal layer already holds the animation's end value.
                  let visible = layer.presentation(),
                  let visibleWindow = window.layer.presentation() else { return }

            let top = visible.convert(CGPoint.zero, to: visibleWindow).y
            let closed = window.bounds.height
            let safeTop = window.safeAreaInsets.top
            let behind = sheetBehind(in: visibleWindow, top: safeTop)
            let open = safeTop + (behind == nil ? 0 : StackedSheet.step)
            guard closed > open else { return }

            let value = min(max((closed - top) / (closed - open), 0), 1)
            // Skip identical values so an idle sheet doesn't redraw the page.
            if value != openness.value { openness.value = value }
            if let behind, behind != openness.sheetBehind { openness.sheetBehind = behind }
        }

        private func sheetBehind(in window: CALayer, top: CGFloat) -> SheetPlace? {
            let controller = sequence(first: self as UIResponder, next: \.next)
                .compactMap { $0 as? UIViewController }
                .first
            guard let sheet = controller?.presentingViewController, sheet.presentingViewController != nil,
                  let layer = sheet.view.layer.presentation(), layer.bounds.width > 0 else { return nil }
            let frame = layer.convert(layer.bounds, to: window)
            return SheetPlace(scale: frame.width / layer.bounds.width, shift: frame.minY - top)
        }
    }
}
