//
//  SnapWheel.swift
//  Superset
//
//  A list that always comes to rest with one row in a fixed slot: that's the chosen one.
//  A normal scroll view, so flicking feels like the rest of iOS; only where it stops is ours.
//

import SwiftUI

struct SnapWheel<Item: Hashable, Row: View>: View {
    let items: [Item]
    @Binding var selection: Item
    let rowHeight: CGFloat
    let height: CGFloat
    /// From the top of the wheel to the slot.
    let slotTop: CGFloat
    /// How visible the rows outside the slot are.
    var dimmed = 0.28
    /// For long lists: the faster the flick, the more rows it covers.
    var speedsUp = false
    /// Pulling down past the first row closes the sheet the wheel is in, like any list.
    /// Off for a small wheel on a page: there, a fast flick back would close it by accident.
    var closesSheet = false
    /// A tap on the row that's already in the slot.
    var onConfirm: () -> Void = {}
    @ViewBuilder let row: (Item) -> Row

    @State private var position = ScrollPosition()
    @State private var isMoving = false

    var body: some View {
        ScrollView {
            // Lazy, for the long lists. All rows are the same height, so the math below holds.
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(items, id: \.self) { item in
                    Button { choose(item) } label: {
                        row(item)
                            // Chosen or not, nothing in between: it switches with the haptic.
                            .opacity(item == selection ? 1 : dimmed)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: rowHeight)
                            .contentShape(.rect)
                    }
                    .buttonStyle(InstantButtonStyle())
                    .accessibilityAddTraits(item == selection ? .isSelected : [])
                }
            }
            // Lets the first and the last row reach the slot.
            .padding(.top, slotTop)
            .padding(.bottom, max(0, height - slotTop - rowHeight))
            .background { WheelBehavior(closesSheet: closesSheet).accessibilityHidden(true) }
        }
        .frame(height: height)
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        .scrollTargetBehavior(SnapToRow(height: rowHeight, speedsUp: speedsUp))
        .onScrollPhaseChange { _, phase in isMoving = phase != .idle }
        .onScrollGeometryChange(for: Int.self) { [rowHeight] page in
            Int(((page.contentOffset.y + page.contentInsets.top) / rowHeight).rounded())
        } action: { _, index in
            // Not while it's only being laid out.
            guard isMoving else { return }
            selection = items[min(max(index, 0), items.count - 1)]
        }
        .onAppear { if let index { position.scrollTo(y: CGFloat(index) * rowHeight) } }
        // Changed from outside: by VoiceOver, or back to a default.
        .onChange(of: selection) {
            guard !isMoving, let index else { return }
            withAnimation(Theme.Motion.slow) { position.scrollTo(y: CGFloat(index) * rowHeight) }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: selection)
    }

    private var index: Int? { items.firstIndex(of: selection) }

    private func choose(_ item: Item) {
        guard item != selection, let target = items.firstIndex(of: item) else { return onConfirm() }
        withAnimation(Theme.Motion.slow) { position.scrollTo(y: CGFloat(target) * rowHeight) }
    }
}

private struct SnapToRow: ScrollTargetBehavior {
    let height: CGFloat
    let speedsUp: Bool

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        var y = target.rect.origin.y
        if speedsUp {
            // One row stays one, four become seven. Never more than twelve, so the numbers
            // stay readable.
            let from = context.originalTarget.rect.origin.y
            let rows = (y - from) / height
            y = from + min(max(rows * (1 + abs(rows) / 6), -12), 12) * height
            y = min(max(y, 0), context.contentSize.height - context.containerSize.height)
        }
        target.rect.origin.y = (y / height).rounded() * height
    }
}

/// Makes a flick run out sooner, like in iOS's own pickers. At the normal rate the last row
/// creeps into place for seconds, and a tap meanwhile only stops the wheel.
///
/// Also keeps a drag on the wheel from moving the sheet. SwiftUI has no setting for either,
/// so this looks up the UIKit scroll view it's in.
private struct WheelBehavior: UIViewRepresentable {
    let closesSheet: Bool

    func makeUIView(context: Context) -> Finder {
        let view = Finder()
        view.closesSheet = closesSheet
        return view
    }

    func updateUIView(_ view: Finder, context: Context) {}

    final class Finder: UIView {
        var closesSheet = false

        override func didMoveToWindow() {
            super.didMoveToWindow()
            isUserInteractionEnabled = false
            guard window != nil,
                  let wheel = sequence(first: self as UIView, next: \.superview).lazy
                      .compactMap({ $0 as? UIScrollView }).first else { return }
            wheel.decelerationRate = .fast
            if !closesSheet { holdSheet(for: wheel) }
        }

        /// The sheet's drag waits until the wheel's has failed. That never happens for a drag
        /// up or down that starts on the wheel, and one that starts elsewhere doesn't wait.
        private func holdSheet(for wheel: UIScrollView) {
            let sheet = sequence(first: self as UIResponder, next: \.next).lazy
                .compactMap { ($0 as? UIViewController)?.sheetPresentationController?.presentedView }.first
            for case let drag as UIPanGestureRecognizer in sheet?.gestureRecognizers ?? [] {
                drag.require(toFail: wheel.panGestureRecognizer)
            }
        }
    }
}

#Preview {
    @Previewable @State var number = 3
    SnapWheel(items: Array(1...90), selection: $number, rowHeight: 90, height: 160, slotTop: 35, speedsUp: true) { number in
        Text(number, format: .number).textStyle(.displayXL).centersCapitals(of: .displayXL)
    }
    .foregroundStyle(Theme.Colors.textPrimary)
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
