//
//  PageChrome.swift
//  Superset
//
//  What every page in a full-height sheet has: room for the bar that stays put above the
//  pages, a big title, and our own background instead of iOS's navigation bar.
//

import SwiftUI

enum PageTopBar {
    /// How much room the pages leave for the bar.
    static let height = Theme.Spacing.xl + Theme.Spacing.xxs + Theme.Size.iconButton + Theme.Spacing.md
}

extension View {
    /// Goes on every page of a sheet's NavigationStack.
    func sheetPage() -> some View {
        containerBackground(Theme.Colors.canvas, for: .navigation)
            .toolbarVisibility(.hidden, for: .navigationBar)
    }
}

/// The big title at the top of a page.
struct PageTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(title)
                .textStyle(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                // Roomier than a caption in a row: this one can be a paragraph.
                .lineHeight(.multiple(factor: 1.45))
                .textStyle(.caption)
        }
        .foregroundStyle(Theme.Colors.textPrimary)
    }
}

/// A line from edge to edge between the parts of a page.
struct PageDivider: View {
    var body: some View {
        Theme.Colors.borderSubtle
            .frame(height: Theme.Size.border)
            .padding(.horizontal, -Theme.Spacing.screenMargin)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Goes on each page under the bar: keeps content below it, and hides what
    /// scrolls behind it. The title is part of the page, so it moves along with it.
    func leavesRoomForTopBar(title: String? = nil) -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Theme.Colors.canvas
                .frame(height: PageTopBar.height)
                .overlay(alignment: .bottom) { SmallTitle(text: title) }
        }
    }
}

extension View {
    /// For a button on the right of the top bar that belongs to one page: slides in along with
    /// it. `progress` runs from 0 to 1.
    func comesInWithPage(_ progress: CGFloat, isOpen: Bool) -> some View {
        visualEffect { [progress, margin = Theme.Spacing.screenMargin] button, space in
            button.offset(x: (space.size.width + margin) * (1 - progress))
        }
        .allowsHitTesting(isOpen)
        .accessibilityHidden(!isOpen)
    }
}

/// Stands in for a page's big title once half of that has scrolled away. In line with the arrow.
private struct SmallTitle: View {
    let text: String?

    var body: some View {
        ZStack {
            if let text {
                Text(text)
                    .textStyle(.title3)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    // The longest names just miss on narrow phones.
                    .minimumScaleFactor(0.8)
                    .fitsFixedBox()
                    // Another title is another view, so the old one fades out as it was.
                    .id(text)
                    .transition(.opacity)
            }
        }
        .animation(Theme.Motion.fast, value: text)
        .frame(maxWidth: .infinity)
        .frame(height: Theme.Size.iconButton)
        // Equal on both sides, so it's centered on the screen and clear of the arrow.
        .padding(.horizontal, Theme.Spacing.screenMargin + Theme.Size.iconButton + Theme.Spacing.sm)
        .padding(.bottom, Theme.Spacing.md)
        // VoiceOver already has the big one.
        .accessibilityHidden(true)
    }
}
