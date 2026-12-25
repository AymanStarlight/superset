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
}

extension View {
    /// Goes on the sheet's content: draws the visible panel and its grabber on a
    /// transparent system sheet. The system drag indicator can't be recolored or
    /// resized, so ours replaces it. Dragging is unaffected: the sheet handles
    /// that gesture, not the indicator.
    ///
    /// `behind` is for a sheet that opens on top of this one. iOS shrinks this one then,
    /// and we make it look like the card that a page turns into.
    func stackedSheet(behind next: SheetOpenness? = nil) -> some View {
        overlay { if let next { RecedingSheetTint(openness: next, panel: panel) } }
        .overlay(alignment: .top) {
            FadingGrabber(openness: next)
        }
        // Clips scrolled content to the panel's rounded top.
        .mask { panel.ignoresSafeArea(edges: .bottom) }
        .padding(.top, StackedSheet.gap)
        .presentationBackground {
            panel
                .fill(Theme.Colors.canvas)
                .padding(.top, StackedSheet.gap)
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

    /// Goes on the page that presents the sheet.
    func recedes(behind openness: SheetOpenness) -> some View {
        modifier(RecedingPage(openness: openness))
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

/// A view of its own, so only this redraws on every frame and not the whole sheet.
private struct RecedingSheetTint<Panel: InsettableShape>: View {
    let openness: SheetOpenness
    let panel: Panel

    var body: some View {
        ZStack {
            Theme.Colors.recedingPage.opacity(0.5 * openness.value)
            panel.strokeBorder(Theme.Colors.accent.opacity(0.31 * openness.value), lineWidth: Theme.Size.border)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct RecedingPage: ViewModifier {
    let openness: SheetOpenness

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var insets = EdgeInsets()

    private let openScale: CGFloat = 0.9

    func body(content: Content) -> some View {
        let progress = reduceMotion ? 0 : openness.value
        let scale = 1 - (1 - openScale) * progress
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
            .offset(y: (insets.top * openScale + StackedSheet.gap - StackedSheet.peek) * progress)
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
        private func clearSheetContainer() {
            var ancestor = superview
            while let view = ancestor, !(view is UIWindow) {
                if let color = view.backgroundColor, color != .clear {
                    view.backgroundColor = .clear
                    view.layer.removeAnimation(forKey: "backgroundColor")
                }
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
            let open = window.safeAreaInsets.top
            guard closed > open else { return }

            let value = min(max((closed - top) / (closed - open), 0), 1)
            // Skip identical values so an idle sheet doesn't redraw the page.
            if value != openness.value { openness.value = value }
        }
    }
}
