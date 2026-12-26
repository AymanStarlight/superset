//
//  ExerciseSearch.swift
//  Superset
//
//  Searching the list of exercises. The field and the keyboard are only there while typing.
//  After that the results stay, until the search is cleared or the list closes.
//

import SwiftUI

@Observable
final class ExerciseSearch {
    var text = ""
    /// The field is out, and the keyboard with it.
    private(set) var isOpen = false
    /// The last few searches, newest first.
    private(set) var recent: [String]

    @ObservationIgnored private let defaults: UserDefaults
    private static let recentKey = "recentExerciseSearches"
    /// What fits between the top bar and the keyboard on the smallest phone.
    private static let maxRecent = 4

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        recent = defaults.stringArray(forKey: Self.recentKey) ?? []
    }

    /// nil when there's nothing to look for.
    var query: SearchQuery? { SearchQuery(text) }

    func open() { isOpen = true }

    /// Puts the field away and keeps the results.
    func close() {
        guard isOpen else { return }
        isOpen = false
        remember()
    }

    func clear() {
        text = ""
        isOpen = false
    }

    func use(_ search: String) {
        text = search
        close()
    }

    private func remember() {
        let search = text.trimmed
        guard query != nil else { return }
        recent = Array(([search] + recent.filter { $0.lowercased() != search.lowercased() }).prefix(Self.maxRecent))
        defaults.set(recent, forKey: Self.recentKey)
    }
}

/// Words to look for in a name. All of them have to be in it, in any order: "press bench"
/// finds "Bench press". Accents, capitals and hyphens don't matter.
nonisolated struct SearchQuery {
    /// As it was typed.
    let text: String
    private let words: [String]

    init?(_ text: String) {
        words = Self.words(in: text)
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if words.isEmpty { return nil }
    }

    func matches(_ name: String) -> Bool {
        let parts = name.split(separator: " ").flatMap(Self.spellings)
        return words.allSatisfy { word in parts.contains { Self.finds(word, $0) } }
    }

    /// The words of a name, and whether the search is about them.
    func marked(_ name: String) -> [(word: String, isMatch: Bool)] {
        name.split(separator: " ").map { part in
            (String(part), Self.spellings(part).contains { spelling in words.contains { Self.finds($0, spelling) } })
        }
    }

    /// From the start of a word: "arm" shouldn't find "Farmer's carry". Also when it's
    /// typed as more than one: "squats", "presses".
    private static func finds(_ word: String, _ part: String) -> Bool {
        if part.hasPrefix(word) { return true }
        return ["s", "es"].contains { word.hasSuffix($0) && part == word.dropLast($0.count) }
    }

    /// "Push-up" can be found as "push", "up" and "pushup".
    private static func spellings(_ part: Substring) -> [String] {
        let words = words(in: String(part))
        return words.count > 1 ? words + [words.joined()] : words
    }

    private static func words(in text: String) -> [String] {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}

/// Right above the keyboard while searching: earlier searches, and a way to put the keyboard away.
struct SearchKeyboardBar: View {
    let search: ExerciseSearch
    let menus: PopupMenuState
    let onUse: (String) -> Void
    let onHide: () -> Void

    @State private var historyFrame = CGRect.zero

    var body: some View {
        HStack {
            if !search.recent.isEmpty {
                Button(action: toggleHistory) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Icon.history.image
                            .font(.title3.weight(.medium))
                            .fitsFixedBox()
                            .accessibilityHidden(true)
                        Text("History")
                    }
                }
                .buttonStyle(PillButtonStyle(prominence: menus.menu == nil ? .secondary : .primary))
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { historyFrame = $0 }
            }
            Spacer()
            HideKeyboardButton(action: onHide)
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.bottom, Theme.Spacing.sm)
        .onDisappear { menus.menu = nil }
    }

    private func toggleHistory() {
        withAnimation(Theme.Motion.base) {
            menus.menu = menus.menu != nil ? nil : PopupMenu(
                source: historyFrame, opensUp: true,
                actions: search.recent.map { text in MenuAction(title: "\"\(text)\"") { onUse(text) } }
            )
        }
    }
}
