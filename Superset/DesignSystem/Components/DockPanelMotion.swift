//
//  DockPanelMotion.swift
//  Superset
//
//  Where a `DockPanel` is: open, folded into its bar, or away. One number says it all, its
//  top edge on the screen. The finger sets it, and otherwise one spring does, starting from
//  wherever the panel is and as fast as it was going. So it can be caught at any moment.
//

import SwiftUI
import UIKit

@Observable
final class DockPanelMotion {
    enum Place { case open, docked, away }

    /// Fixed positions on this screen.
    struct Screen: Equatable {
        var height: CGFloat = 0
        /// The top edge of the open panel.
        var openTop: CGFloat = 0
        var bottomInset: CGFloat = 0
    }

    /// Where it is, or where it's going.
    private(set) var place = Place.away
    /// The panel's top edge right now.
    private(set) var top: CGFloat = 0
    /// Still, and nobody is holding it.
    private(set) var isAtRest = true
    /// It has a bar to fold into. Otherwise it closes by leaving the screen.
    private(set) var docks = false
    /// Can't be pulled down, because something would get lost.
    var isLocked = false
    var barHeight: CGFloat = 0 { didSet { if barHeight != oldValue { settleIfAtRest() } } }

    @ObservationIgnored private(set) var screen = Screen()
    /// Tells the page behind how far to step back.
    @ObservationIgnored let openness: SheetOpenness

    @ObservationIgnored private var velocity: CGFloat = 0
    @ObservationIgnored private var spring = Theme.Motion.panelOpen
    @ObservationIgnored private var clock: CADisplayLink?
    @ObservationIgnored private var onAway: (() -> Void)?
    /// Its content can go now.
    @ObservationIgnored var clear: () -> Void = {}
    @ObservationIgnored private var grabbedTop: CGFloat = 0

    init(openness: SheetOpenness) { self.openness = openness }

    /// Off the screen, and staying there.
    var isGone: Bool { place == .away && isAtRest }

    // MARK: - Places

    /// The bar's top edge.
    var dockTop: CGFloat { screen.height - screen.bottomInset - Theme.Spacing.xs - barHeight }
    private var awayTop: CGFloat { screen.height + Theme.Spacing.lg }

    private func top(of place: Place) -> CGFloat {
        switch place {
        case .open: screen.openTop
        case .docked: dockTop
        case .away: awayTop
        }
    }

    func setDocks(_ docks: Bool) {
        guard docks != self.docks, place != .away else { return self.docks = docks }
        self.docks = docks
        // The workout behind the bar is over.
        if !docks, place == .docked { go(to: .away) }
    }

    func setScreen(_ new: Screen) {
        guard new != screen else { return }
        let isFirst = screen.height == 0
        screen = new
        if isFirst {
            top = awayTop
            // Asked for before there was a screen to put it on.
            if place != .away { start() }
        } else {
            settleIfAtRest()
        }
    }

    private func settleIfAtRest() {
        guard isAtRest, screen.height > 0 else { return }
        top = top(of: place)
    }

    // MARK: - Moving

    func open() { go(to: .open) }
    /// Folds into the bar, or leaves when it has none.
    func close() { go(to: docks ? .docked : .away) }
    /// Leaves the screen, also when there's a bar. `completion` runs once it's gone.
    func leave(completion: @escaping () -> Void = {}) {
        guard place != .away || !isAtRest else { return completion() }
        onAway = completion
        docks = false
        go(to: .away)
    }

    private func go(to place: Place, velocity: CGFloat? = nil) {
        if place != .away { onAway = nil }
        self.place = place
        if let velocity { self.velocity = velocity }
        spring = switch place {
        case .open: Theme.Motion.panelOpen
        case .docked: Theme.Motion.panelDock
        case .away: Theme.Motion.panelAway
        }
        // The same, without the bounce.
        if UIAccessibility.isReduceMotionEnabled { spring = Theme.Motion.panelAway }
        if screen.height > 0 { start() }
    }

    func grab() {
        stop()
        isAtRest = false
        velocity = 0
        grabbedTop = top
    }

    func drag(by distance: CGFloat) {
        let wanted = grabbedTop + distance
        // Past its ends, and when it's locked, it only gives way a little.
        if wanted < screen.openTop {
            top = screen.openTop + (wanted - screen.openTop) / 8
        } else if isLocked {
            top = screen.openTop + (wanted - screen.openTop) / 10
        } else if docks, wanted > dockTop {
            top = dockTop + (wanted - dockTop) / 8
        } else {
            top = wanted
        }
        tellPageBehind()
    }

    func release(velocity: CGFloat) {
        let closed = docks ? dockTop : awayTop
        // The direction of a flick decides; without one, the nearest place does.
        let closes = abs(velocity) > 250 ? velocity > 0 : top > (screen.openTop + closed) / 2
        go(to: closes && !isLocked ? (docks ? .docked : .away) : .open, velocity: isLocked ? 0 : velocity)
    }

    private func start() {
        isAtRest = false
        guard clock == nil else { return }
        let clock = CADisplayLink(target: self, selector: #selector(step(_:)))
        clock.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        clock.add(to: .main, forMode: .common)
        self.clock = clock
    }

    private func stop() {
        // Also lets go of this object: a display link keeps its target alive.
        clock?.invalidate()
        clock = nil
    }

    @objc private func step(_ clock: CADisplayLink) {
        // After a hiccup the panel goes on where it was, instead of jumping ahead.
        let time = min(clock.targetTimestamp - clock.timestamp, 1 / 30)
        let target = top(of: place)
        spring.update(value: &top, velocity: &velocity, target: target, deltaTime: time)

        // Out of sight is far enough.
        let isGone = place == .away && top > screen.height
        if isGone || (abs(top - target) < 0.3 && abs(velocity) < 8) {
            top = target
            velocity = 0
            stop()
            isAtRest = true
        }
        tellPageBehind()
        if isAtRest, place == .away {
            clear()
            let onAway = onAway
            self.onAway = nil
            onAway?()
        }
    }

    private func tellPageBehind() {
        let closed = docks ? dockTop : screen.height
        let value = min(max((closed - top) / (closed - screen.openTop), 0), 1)
        if value != openness.value { openness.value = value }
    }

    // MARK: - Shape

    /// How much of the panel it is: 0 is the bar, 1 the full width.
    var growth: CGFloat {
        guard docks else { return 1 }
        let x = min(max((dockTop - top) / 240, 0), 1)
        return x * x * (3 - 2 * x)
    }

    /// The bar's text leaves first, so it's never mixed up with what's in the panel.
    var barOpacity: CGFloat { docks ? 1 - min(max((dockTop - top) / 70, 0), 1) : 0 }
    var contentOpacity: CGFloat { docks ? min(max((dockTop - top - 40) / 120, 0), 1) : 1 }
}
