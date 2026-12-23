//
//  FlowLayout.swift
//  Superset
//
//  Places views left to right and starts a new line when one doesn't fit, like
//  `flex-wrap: wrap`. SwiftUI has no built-in version.
//

import SwiftUI

struct FlowLayout: Layout {
    // No defaults from `Theme`: layouts can run off the main thread, `Theme` can't.
    let spacing: CGFloat
    let lineSpacing: CGFloat

    /// First question from SwiftUI: "how big are you in this much space?"
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, in: proposal.width ?? .infinity).size
    }

    /// Then: "here's your space, put your views in it."
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrange(subviews, in: bounds.width).frames
        for (view, frame) in zip(subviews, frames) {
            view.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func arrange(_ subviews: Subviews, in width: CGFloat) -> (size: CGSize, frames: [CGRect]) {
        var frames: [CGRect] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0

        for view in subviews {
            // Never wider than a line, so long text at large sizes wraps instead of running off.
            let size = view.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return (CGSize(width: frames.map(\.maxX).max() ?? 0, height: y + lineHeight), frames)
    }
}

#Preview {
    FlowLayout(spacing: Theme.Spacing.sm, lineSpacing: Theme.Spacing.md) {
        ForEach(["Back", "Biceps", "Chest", "Core", "Glutes", "Legs", "Shoulders"], id: \.self) { name in
            Button(name) {}.buttonStyle(ChipButtonStyle(isSelected: name == "Back"))
        }
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.surface)
}
