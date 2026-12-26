//
//  DockPanel.swift
//  Superset
//
//  A page that folds into a bar at the bottom of the screen, like the player in Apple Music.
//  iOS's own sheet can't do that: it opens with an animation only, and once it's closing
//  it can't be caught (ADR 0015).
//
//  The page and the bar are laid out once and then only moved, faded and cut to shape. So a
//  frame of the animation costs next to nothing, however much there is on the page.
//

import SwiftData
import SwiftUI
import UIKit

/// Goes over the page behind, covering the whole screen. Touches next to the bar pass through.
struct DockPanel<Content: View, Bar: View>: UIViewControllerRepresentable {
    let motion: DockPanelMotion
    /// Of a sheet on top of this panel, which turns it into the card behind.
    let cover: SheetOpenness
    let barLabel: String
    @ViewBuilder let content: Content
    @ViewBuilder let bar: Bar

    func makeUIViewController(context: Context) -> DockPanelController {
        DockPanelController(motion: motion, cover: cover)
    }

    func updateUIViewController(_ controller: DockPanelController, context: Context) {
        // They're separate SwiftUI worlds, so they don't get the environment by themselves.
        controller.show(
            content: AnyView(content.passingOn(context.environment)),
            bar: AnyView(bar.passingOn(context.environment)),
            barLabel: barLabel
        )
    }
}

private extension View {
    /// What our views read. Not everything at once with `\.self`: that hides the page from
    /// VoiceOver. Text size, reduced motion and the like come from iOS by themselves.
    func passingOn(_ values: EnvironmentValues) -> some View {
        environment(\.modelContext, values.modelContext)
            .environment(\.weightUnit, values.weightUnit)
            .environment(\.restSetting, values.restSetting)
            .environment(\.soundLevel, values.soundLevel)
            .environment(\.scenePhase, values.scenePhase)
    }
}

final class DockPanelController: UIViewController, UIGestureRecognizerDelegate {
    private let motion: DockPanelMotion
    private let cover: SheetOpenness

    private let dimming = UIView()
    /// Everything that moves. It's laid out where the open panel is and only shifted from
    /// there, so nothing inside is ever laid out again on the way.
    private let panel = UIView()
    private let shape = CALayer()
    private let fill = UIView()
    private let barFill = UIView()
    private let edge = UIView()
    private let coverTint = UIView()
    private let grabber = UIView()
    private let page = UIHostingController(rootView: AnyView(EmptyView()))
    private let bar = UIHostingController(rootView: AnyView(EmptyView()))
    private let barButton = BarButton()
    private weak var finger: UITouch?
    /// How much lower the page's title is than the bar's.
    private static let titleGap: CGFloat = 56

    init(motion: DockPanelMotion, cover: SheetOpenness) {
        self.motion = motion
        self.cover = cover
        super.init(nibName: nil, bundle: nil)
        motion.clear = { [weak self] in self?.page.rootView = AnyView(EmptyView()) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

    func show(content: AnyView, bar: AnyView, barLabel: String) {
        page.rootView = content
        self.bar.rootView = bar
        barButton.accessibilityLabel = barLabel
        view.setNeedsLayout()
    }

    // MARK: - Setup

    override func loadView() {
        let view = PassthroughView()
        view.owner = self
        self.view = view
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        dimming.backgroundColor = .black
        dimming.isUserInteractionEnabled = false
        view.addSubview(dimming)
        view.addSubview(panel)

        shape.backgroundColor = UIColor.black.cgColor
        shape.cornerCurve = .continuous
        panel.layer.mask = shape
        fill.backgroundColor = UIColor(Theme.Colors.canvas)
        barFill.backgroundColor = UIColor(Theme.Colors.surfaceRaised)
        edge.layer.cornerCurve = .continuous
        edge.layer.borderWidth = Theme.Size.border
        edge.isUserInteractionEnabled = false
        coverTint.backgroundColor = UIColor(Theme.Colors.recedingPage)
        coverTint.isUserInteractionEnabled = false
        grabber.backgroundColor = UIColor(Theme.Colors.accent)
        grabber.layer.cornerRadius = 2
        grabber.isUserInteractionEnabled = false

        panel.addSubview(fill)
        panel.addSubview(barFill)
        for child in [page, bar] {
            addChild(child)
            child.view.backgroundColor = .clear
            panel.addSubview(child.view)
            child.didMove(toParent: self)
        }
        // Solid, so it fades as one. Its top bar would show as a darker band otherwise.
        page.view.backgroundColor = UIColor(Theme.Colors.canvas)
        bar.view.isUserInteractionEnabled = false
        bar.view.accessibilityElementsHidden = true
        // It's inside the panel already, away from the screen's edges.
        bar.safeAreaRegions = []
        bar.sizingOptions = .preferredContentSize
        for view in [barButton, coverTint, edge, grabber] { panel.addSubview(view) }

        barButton.addAction(UIAction { [motion] _ in motion.open() }, for: .touchUpInside)
        barButton.accessibilityHint = "Opens the workout"

        let pan = UIPanGestureRecognizer(target: self, action: #selector(dragged))
        pan.maximumNumberOfTouches = 1
        pan.delegate = self
        panel.addGestureRecognizer(pan)
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tappedBehind)))
        view.gestureRecognizers?.last?.delegate = self
    }

    /// The bar got taller or shorter, for example with a larger text size.
    override func preferredContentSizeDidChange(forChildContentContainer container: any UIContentContainer) {
        super.preferredContentSizeDidChange(forChildContentContainer: container)
        view.setNeedsLayout()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let window = view.window, view.bounds.height > 0 else { return }
        let openTop = window.safeAreaInsets.top + StackedSheet.gap
        let size = CGSize(width: view.bounds.width, height: view.bounds.height - openTop)
        dimming.frame = view.bounds
        // Not `frame`: that isn't defined while a view is shifted.
        panel.bounds = CGRect(origin: .zero, size: size)
        panel.center = CGPoint(x: size.width / 2, y: openTop + size.height / 2)
        if page.view.bounds.size != size {
            page.view.bounds = CGRect(origin: .zero, size: size)
            page.view.center = CGPoint(x: size.width / 2, y: size.height / 2)
        }

        let barWidth = size.width - 2 * Theme.Spacing.screenMargin
        let barSize = bar.sizeThatFits(in: CGSize(width: barWidth, height: .infinity))
        bar.view.frame = CGRect(x: Theme.Spacing.screenMargin, y: 0, width: barWidth, height: barSize.height)
        grabber.frame = CGRect(x: (size.width - 75) / 2, y: Theme.Spacing.xs, width: 75, height: 4)
        coverTint.frame = panel.bounds

        if motion.barHeight != barSize.height { motion.barHeight = barSize.height }
        motion.setScreen(.init(height: view.bounds.height, openTop: openTop, bottomInset: window.safeAreaInsets.bottom))
        // Its first run may have been too early, before there was a size.
        setNeedsUpdateProperties()
    }

    // MARK: - Drawing

    /// iOS calls this again whenever something read in here changes, right before the frame.
    override func updateProperties() {
        super.updateProperties()
        let height = panel.bounds.height
        guard height > 0 else { return }
        let growth = motion.growth
        let covered = cover.value
        let isVisible = motion.place != .away || !motion.isAtRest

        CATransaction.begin()
        // Without this every layer would add a little animation of its own.
        CATransaction.setDisableActions(true)
        panel.isHidden = !isVisible

        // As a card behind a sheet it's smaller, from its middle, and a bit higher up.
        let scale = 1 - (1 - StackedSheet.cardScale) * covered
        // Another sheet opens over the page behind: the bar gets out of its way.
        let tuck = motion.place == .docked && motion.isAtRest ? motion.openness.value : 0
        let shift = motion.top - motion.screen.openTop - StackedSheet.peek * covered
            - height / 2 * (1 - scale) + tuck * (motion.barHeight + motion.screen.bottomInset + Theme.Spacing.lg)
        panel.transform = CGAffineTransform(translationX: 0, y: shift).scaledBy(x: scale, y: scale)

        let radius = Theme.Radius.card + (Theme.Radius.sheetFull - Theme.Radius.card) * growth
        let inset = Theme.Spacing.screenMargin * (1 - growth)
        // Open it runs on past the screen, so its lower corners never show.
        let fullHeight = height + Theme.Radius.sheetFull * 2
        let shapeHeight = motion.barHeight + (fullHeight - motion.barHeight) * growth
        let frame = CGRect(x: inset, y: 0, width: panel.bounds.width - 2 * inset, height: shapeHeight)
        shape.frame = frame
        shape.cornerRadius = radius
        fill.frame = frame
        barFill.frame = frame
        barFill.alpha = 1 - growth
        edge.frame = frame
        barButton.frame = frame
        edge.layer.cornerRadius = radius
        edge.layer.borderColor = covered > 0
            ? UIColor(Theme.Colors.accent).withAlphaComponent(0.31 * covered).cgColor
            : UIColor(Theme.Colors.separator).withAlphaComponent(1 - growth).cgColor

        bar.view.alpha = motion.barOpacity
        page.view.alpha = motion.contentOpacity
        // Starts higher, with its title where the bar has its own, and settles into place.
        // So the two fade over each other as if they were one.
        page.view.transform = CGAffineTransform(translationX: inset, y: -Self.titleGap * (1 - growth))
        coverTint.alpha = 0.5 * covered
        grabber.alpha = 1 - covered
        // As dark as iOS makes the page behind a sheet.
        dimming.alpha = isVisible && !(motion.place == .docked && motion.isAtRest) ? 0.48 * motion.openness.value : 0
        CATransaction.commit()

        let isBar = motion.place == .docked
        barButton.isHidden = !isBar
        page.view.isUserInteractionEnabled = !isBar
        // Also takes it away from VoiceOver.
        page.view.isHidden = page.view.alpha == 0
        let readable: [UIView] = !isVisible ? [] : isBar ? [barButton] : [page.view]
        if (view.accessibilityElements as? [UIView]) != readable {
            view.accessibilityElements = readable
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }

    override func accessibilityPerformEscape() -> Bool {
        guard motion.place == .open, !motion.isLocked else { return false }
        motion.close()
        return true
    }

    // MARK: - Touches

    /// The panel's own, or nil for the page behind.
    fileprivate func target(at point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !panel.isHidden, motion.place != .away else { return nil }
        let inPanel = panel.convert(point, from: view)
        if shape.frame.contains(inPanel) { return panel.hitTest(inPanel, with: event) }
        return motion.place == .open ? view : nil
    }

    @objc private func tappedBehind() { if !motion.isLocked { motion.close() } }

    @objc private func dragged(_ pan: UIPanGestureRecognizer) {
        switch pan.state {
        case .began:
            view.endEditing(true)
            motion.grab()
            // The distance it took to recognize the drag would show as a jump.
            pan.setTranslation(.zero, in: view)
        case .changed: motion.drag(by: pan.translation(in: view).y)
        case .ended: motion.release(velocity: pan.velocity(in: view).y)
        case .cancelled, .failed: motion.release(velocity: 0)
        default: break
        }
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // The tap is only for next to the panel.
        guard gesture is UIPanGestureRecognizer else { return touch.view === view }
        finger = touch
        return true
    }

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard let pan = gesture as? UIPanGestureRecognizer else { return true }
        let velocity = pan.velocity(in: view)
        guard abs(velocity.y) >= abs(velocity.x) else { return false }
        // Caught on its way, or folded: any direction will do.
        guard motion.place == .open, motion.isAtRest else { return true }
        return velocity.y > 0 && isPageAtTop
    }

    /// Nothing under the finger can still scroll up.
    private var isPageAtTop: Bool {
        sequence(first: finger?.view, next: { $0?.superview })
            .prefix { $0 !== panel }
            .compactMap { $0 as? UIScrollView }
            .allSatisfy { $0.contentOffset.y <= -$0.adjustedContentInset.top + 1 }
    }

    /// Scrolling waits until it's clear that this isn't a pull on the panel.
    func gestureRecognizer(
        _ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        guard gesture is UIPanGestureRecognizer, let scroll = other.view as? UIScrollView else { return false }
        return other === scroll.panGestureRecognizer
    }
}

/// Lets touches through to the page behind, wherever the panel isn't.
private final class PassthroughView: UIView {
    weak var owner: DockPanelController?

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        owner?.target(at: point, with: event)
    }
}

/// The whole bar is one button. It gives way a little under the finger.
private final class BarButton: UIButton {
    override var isHighlighted: Bool {
        didSet {
            guard isHighlighted != oldValue else { return }
            UIView.animate(springDuration: 0.2, options: [.allowUserInteraction, .beginFromCurrentState]) {
                backgroundColor = UIColor.white.withAlphaComponent(isHighlighted ? 0.06 : 0)
            }
        }
    }
}
