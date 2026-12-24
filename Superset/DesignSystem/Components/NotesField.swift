//
//  NotesField.swift
//  Superset
//
//  Free text at the end of a page, under a line. While you type, the page shows a round
//  button that puts the keyboard away: Return starts a new line here, so it can't do that.
//

import SwiftUI

struct NotesField: View {
    /// For scrolling to it. There's one on a page.
    static let scrollID = "notes"

    /// For VoiceOver: whose notes these are.
    let label: String
    @Binding var text: String
    /// Typing stopped: a good moment to save.
    let onDone: () -> Void

    @FocusState private var isFocused: Bool

    /// Room for about three lines, so there's something to tap.
    @ScaledMetric(relativeTo: .body) private var minHeight = Theme.Size.iconButton * 2
    /// What `TextEditor` keeps free around its text. Taken back, so the text lines up with the page.
    private static let editorInsets = CGSize(width: 5, height: 8)

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            Theme.Colors.borderSubtle
                .frame(height: Theme.Size.border)
                .padding(.horizontal, -Theme.Spacing.screenMargin)
            // Not a growing `TextField`: that takes Return as "done", so there'd be no new lines.
            TextEditor(text: $text)
                .textStyle(.body)
                .foregroundStyle(Theme.Colors.textPrimary)
                .scrollContentBackground(.hidden)
                // The page scrolls; the field grows with its text.
                .scrollDisabled(true)
                .frame(minHeight: minHeight, alignment: .top)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, -Self.editorInsets.height)
                .padding(.horizontal, -Self.editorInsets.width)
                .background(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Add a note…")
                            .textStyle(.body)
                            .foregroundStyle(Theme.Colors.textTertiary)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(label)
                .focused($isFocused)
                .focusedValue(\.notesFocus, $isFocused)
        }
        .id(Self.scrollID)
        .onChange(of: isFocused) { if !isFocused { finish() } }
        // Leaving the page while typing.
        .onDisappear(perform: finish)
    }

    private func finish() {
        if text != text.trimmed { text = text.trimmed }
        onDone()
    }
}

extension FocusedValues {
    /// The notes being typed in, for whoever is around them. nil when nobody is typing.
    @Entry var notesFocus: FocusState<Bool>.Binding?
}

/// Sits right above the keyboard, on the side of the thumb.
struct HideKeyboardButton: View {
    let action: () -> Void

    var body: some View {
        CircleIconButton(icon: .close, label: "Hide keyboard", fill: Theme.Colors.canvas, action: action)
            .overlay {
                Circle()
                    .strokeBorder(Theme.Colors.borderStrong, lineWidth: Theme.Size.border)
                    .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.vertical, Theme.Spacing.sm)
    }
}

#Preview {
    @Previewable @State var text = ""
    NavigationStack {
        ScrollView {
            NotesField(label: "Notes", text: $text) {}
                .padding(Theme.Spacing.screenMargin)
        }
        .background(Theme.Colors.canvas)
    }
    .preferredColorScheme(.dark)
}
