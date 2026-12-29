//
//  CornerPull.swift
//  Superset
//
//  Pull the bottom corner of a card to change its size: sideways for its width, up or down
//  for its height. It gives way a little under the finger, and clicks into the next size.
//

import SwiftUI

nonisolated enum PullDirection: CaseIterable {
    case left, right, up, down

    /// How much of a movement goes this way. Negative when it goes the other way.
    func amount(of movement: CGPoint) -> CGFloat {
        switch self {
        case .left: -movement.x
        case .right: movement.x
        case .up: -movement.y
        case .down: movement.y
        }
    }

    var opposite: PullDirection {
        switch self {
        case .left: .right
        case .right: .left
        case .up: .down
        case .down: .up
        }
    }
}

/// Turns the movement of a finger into steps.
nonisolated struct PullSteps {
    /// How far to pull for one step.
    static let length: CGFloat = 52

    /// Since the last step.
    private(set) var travel = CGPoint.zero
    private var last = CGPoint.zero
    /// A direction counts once, until the finger has gone back. Otherwise a drag down and to
    /// the left would switch between two sizes all the way.
    private var used: Set<PullDirection> = []

    var hasStepped: Bool { !used.isEmpty }

    /// `finger` is measured from where the pull began. Returns a direction when that's a step.
    mutating func move(to finger: CGPoint, canPull: (PullDirection) -> Bool) -> PullDirection? {
        let delta = CGPoint(x: finger.x - last.x, y: finger.y - last.y)
        last = finger
        // Only the main direction. No finger goes perfectly straight, and on a long pull the
        // drift would add up to a step.
        if abs(delta.x) > abs(delta.y) { travel.x += delta.x } else { travel.y += delta.y }
        // Going where there's nothing doesn't count, so turning around does at once.
        func isOpen(_ direction: PullDirection) -> Bool { !used.contains(direction) && canPull(direction) }
        if !isOpen(.right) { travel.x = min(travel.x, 0) }
        if !isOpen(.left) { travel.x = max(travel.x, 0) }
        if !isOpen(.down) { travel.y = min(travel.y, 0) }
        if !isOpen(.up) { travel.y = max(travel.y, 0) }

        guard let step = PullDirection.allCases.max(by: { $0.amount(of: travel) < $1.amount(of: travel) }),
              step.amount(of: travel) >= Self.length else { return nil }
        travel = .zero
        used.insert(step)
        used.remove(step.opposite)
        return step
    }
}

extension View {
    /// Draw a `CornerMark` on the card, so people know. `canPull` says whether there's another
    /// size in a direction, `onPull` changes to it.
    func cornerPull(
        isEnabled: Bool, isPulling: Binding<Bool>,
        canPull: @escaping (PullDirection) -> Bool, onPull: @escaping (PullDirection) -> Void
    ) -> some View {
        modifier(CornerPull(isEnabled: isEnabled, isPulling: isPulling, canPull: canPull, onPull: onPull))
    }
}

/// The part of a card that belongs to its corner.
enum CornerPullArea {
    static let side: CGFloat = 44

    static func contains(_ point: CGPoint, in size: CGSize) -> Bool {
        point.x > size.width - side && point.y > size.height - side
    }
}

private struct CornerPull: ViewModifier {
    let isEnabled: Bool
    @Binding var isPulling: Bool
    let canPull: (PullDirection) -> Bool
    let onPull: (PullDirection) -> Void

    @State private var size = CGSize.zero
    @State private var steps = PullSteps()
    /// A narrow card at the right side of the screen has no room to be pulled wider, and grows
    /// to the left. So for that whole pull, left is wider and right is narrower.
    @State private var isMirrored = false
    /// How far the card gives way, from -1 to 1.
    @State private var give = CGSize.zero

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .scaleEffect(x: 1 + give.width * 0.03, y: 1 + give.height * 0.03, anchor: .topLeading)
            .gesture(CornerPan(size: isEnabled ? size : .zero, onChange: follow))
    }

    private func follow(_ phase: CornerPan.Phase) {
        switch phase {
        case .began(let room):
            steps = PullSteps()
            isMirrored = room < PullSteps.length + Theme.Spacing.md && canPull(.right)
            TapHaptic.prepare()
            withAnimation(Theme.Motion.fast) { isPulling = true }
        case .moved(let finger):
            if let direction = steps.move(to: finger, canPull: { target($0) != nil }) {
                pull(direction)
            } else {
                give = CGSize(width: steps.travel.x / PullSteps.length, height: steps.travel.y / PullSteps.length)
            }
        case .ended(let velocity):
            // A quick flick is over before it gets that far.
            if !steps.hasStepped, let direction = strongest(velocity) { pull(direction) }
            withAnimation(Theme.Motion.base) {
                give = .zero
                isPulling = false
            }
        }
    }

    /// What a pull in this direction means, or nil when nothing does.
    private func target(_ direction: PullDirection) -> PullDirection? {
        let meanings: [PullDirection] = switch direction {
        case .left where isMirrored: [.right]
        // A short flick to the right still has enough room.
        case .right where isMirrored: [.right, .left]
        default: [direction]
        }
        return meanings.first(where: canPull)
    }

    private func strongest(_ velocity: CGPoint) -> PullDirection? {
        PullDirection.allCases
            .filter { target($0) != nil && $0.amount(of: velocity) > 300 }
            .max { $0.amount(of: velocity) < $1.amount(of: velocity) }
    }

    private func pull(_ direction: PullDirection) {
        guard let target = target(direction) else { return }
        onPull(target)
        TapHaptic.snapIn.play()
        withAnimation(Theme.Motion.base) { give = .zero }
    }
}

/// A quiet arc along the corner, to show that there's something to pull.
struct CornerMark: View {
    let isPulling: Bool

    var body: some View {
        let inset: CGFloat = 7
        let radius = Theme.Radius.card - inset

        Path { path in
            path.addArc(center: .zero, radius: radius, startAngle: .degrees(20), endAngle: .degrees(70), clockwise: false)
        }
        .stroke(isPulling ? Theme.Colors.accent : Theme.Colors.borderStrong, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        // The arc's center is the center of the card's rounded corner.
        .frame(width: Theme.Radius.card, height: Theme.Radius.card)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A drag that starts in the corner. The page doesn't scroll with it.
private struct CornerPan: UIGestureRecognizerRepresentable {
    enum Phase {
        /// `room` is how far the finger is from the right side of the screen.
        case began(room: CGFloat)
        case moved(CGPoint)
        case ended(velocity: CGPoint)
    }

    let size: CGSize
    let onChange: (Phase) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator(converter: converter) }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        context.coordinator.size = size
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        context.coordinator.size = size
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        // Measured on the screen: the card itself moves when its size changes.
        let distance = pan.translation(in: nil)
        let velocity = pan.velocity(in: nil)
        switch pan.state {
        case .began: onChange(.began(room: (pan.view?.window?.bounds.width ?? .infinity) - pan.location(in: nil).x))
        case .changed: onChange(.moved(distance))
        case .ended: onChange(.ended(velocity: velocity))
        case .cancelled, .failed: onChange(.ended(velocity: .zero))
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var size = CGSize.zero
        private let converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter

        init(converter: UIGestureRecognizerRepresentableCoordinateSpaceConverter) { self.converter = converter }

        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            size != .zero && CornerPullArea.contains(converter.convert(globalPoint: touch.location(in: nil)), in: size)
        }

        /// Scrolling waits for this one, which knows after the first few points.
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer
        }
    }
}
