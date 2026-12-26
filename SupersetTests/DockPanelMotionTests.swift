//
//  DockPanelMotionTests.swift
//  SupersetTests
//

import CoreGraphics
import Testing
@testable import Superset

@MainActor
struct DockPanelMotionTests {
    /// Open, with a finger on it.
    private func grabbed(docks: Bool = true) -> DockPanelMotion {
        let motion = DockPanelMotion(openness: SheetOpenness())
        motion.setDocks(docks)
        motion.barHeight = 100
        motion.open()
        motion.setScreen(.init(height: 874, openTop: 78, bottomInset: 34))
        motion.grab()
        // From where it was, off the screen, up to its open place.
        motion.drag(by: 78 - motion.top)
        motion.grab()
        return motion
    }

    @Test func aFlickDecidesHoweverShort() {
        let motion = grabbed()
        motion.drag(by: 20)
        motion.release(velocity: 900)
        #expect(motion.place == .docked)

        motion.grab()
        motion.drag(by: -10)
        motion.release(velocity: -900)
        #expect(motion.place == .open)
    }

    @Test(arguments: [(100.0, DockPanelMotion.Place.open), (500, .docked)])
    func withoutAFlickTheNearestPlaceWins(distance: CGFloat, place: DockPanelMotion.Place) {
        let motion = grabbed()
        motion.drag(by: distance)
        motion.release(velocity: 0)
        #expect(motion.place == place)
    }

    @Test func leavesTheScreenWithoutABar() {
        let motion = grabbed(docks: false)
        motion.release(velocity: 900)
        #expect(motion.place == .away)
    }

    @Test func aLockedPanelOnlyGivesWayALittle() {
        let motion = grabbed()
        motion.isLocked = true
        motion.drag(by: 500)
        #expect(motion.top < 140)
        motion.release(velocity: 3000)
        #expect(motion.place == .open)
    }

    @Test func turnsIntoTheBarOnTheWayDown() {
        let motion = grabbed()
        #expect(motion.growth == 1)
        #expect(motion.openness.value > 0.99)
        motion.drag(by: motion.dockTop - 78)
        #expect(motion.growth == 0)
        #expect(motion.barOpacity == 1)
        #expect(motion.contentOpacity == 0)
        #expect(motion.openness.value == 0)
    }
}
