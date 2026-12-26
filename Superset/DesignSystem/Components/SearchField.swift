//
//  SearchField.swift
//  Superset
//
//  A search field that hangs above a page's title. It comes down with a pull (`PullToReveal`)
//  or from a button, and goes back up when the keyboard does.
//

import SwiftUI

struct SearchField: View {
    @Binding var text: String
    let label: String
    let pull: RevealPull
    let isOpen: Bool
    @FocusState.Binding var isFocused: Bool
    let onSubmit: () -> Void
    /// The ✕: empties it and puts it away.
    let onClear: () -> Void

    var body: some View {
        let isSolid = isOpen || pull.isReady

        HStack(spacing: 0) {
            Icon.search.image
                .font(.title2.weight(.medium))
                .fitsFixedBox()
                .accessibilityHidden(true)
            TextField(label, text: $text, prompt: Text("Search…").fontWeight(.regular).foregroundStyle(Theme.Colors.textSecondary))
                .textStyle(.title3)
                .focused($isFocused)
                .submitLabel(.done)
                .autocorrectionDisabled()
                .onSubmit(onSubmit)
                .padding(.leading, Theme.Spacing.sm)
            Button(action: onClear) {
                Icon.clear.image
                    .font(.body.weight(.semibold))
                    .fitsFixedBox()
                    .frame(width: Theme.Size.searchField, height: Theme.Size.searchField)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Clear search")
        }
        .foregroundStyle(Theme.Colors.textPrimary)
        .padding(.leading, Theme.Spacing.md)
        .frame(minHeight: Theme.Size.searchField)
        .background {
            Capsule()
                .fill(Theme.Colors.surfaceRaised.opacity(isSolid ? 1 : 0))
                .strokeBorder(Theme.Colors.borderStrong.opacity(isSolid ? 0 : 1), lineWidth: Theme.Size.border)
                .animation(Theme.Motion.fast, value: isSolid)
        }
        // Keeps the fill's animation off the position, or the capsule trails behind the pull.
        .geometryGroup()
        // Anywhere in it starts typing, not only the text.
        .contentShape(.interaction, .capsule)
        .onTapGesture { isFocused = true }
        .overlay(alignment: .bottom) { progress }
    }

    /// Fills up while it's being pulled out, halfway between the field and the title.
    private var progress: some View {
        let size = CGSize(width: 76, height: 4)
        return Capsule()
            .fill(Theme.Colors.accentTrack)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Theme.Colors.accent)
                    .frame(width: size.width * pull.progress)
            }
            .clipShape(.capsule)
            .frame(width: size.width, height: size.height)
            .opacity(isOpen || pull.isReady || pull.distance == 0 ? 0 : 1)
            .offset(y: Theme.Spacing.sm + size.height / 2)
            .accessibilityHidden(true)
    }
}
