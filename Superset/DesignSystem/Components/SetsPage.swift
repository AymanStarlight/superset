//
//  SetsPage.swift
//  Superset
//
//  One exercise and its sets. A plan and a running workout both use this page,
//  so it looks and works the same before and after you start. It knows nothing
//  about saving: it shows values and reports what the user did.
//

import SwiftUI

/// A set as the page shows it, wherever it comes from.
struct SetItem<ID: Hashable & Sendable>: Identifiable {
    let id: ID
    let kind: SetKind
    var isCompleted = false
    let weightKg: Double?
    let reps: Int?
    /// What was done last time, e.g. "60 × 8".
    var previous: String?
}

/// Everything that can happen to the sets on the page.
enum SetAction<ID: Hashable & Sendable> {
    case check(ID)
    case setKind(ID, SetKind)
    case setWeight(ID, Double?)
    case setReps(ID, Int?)
    /// The number picker closed: a good moment to save.
    case finishEditing
    case delete(ID)
    case reorder([ID])
    case add
}

/// How far the page is scrolled. A class, so keeping track doesn't redraw the page.
private final class ScrolledDistance {
    var now: CGFloat = 0
    var beforeEditing: CGFloat = 0
}

struct SetsPage<ID: Hashable & Sendable, Footer: View>: View {
    let title: String
    var subtitle = "Tick the checkboxes as you complete the sets"
    /// A pill beside the subtitle.
    var tag: String?
    let sets: [SetItem<ID>]
    /// Shown by the screen around the page, so the menu can dim all of it.
    let menus: PopupMenuState
    /// The exercises before and after this one.
    var neighbours = PullTargets()
    /// Called when half of the title has scrolled out of sight, and when it's back.
    var onTitleHidden: (Bool) -> Void = { _ in }
    let perform: (SetAction<ID>) -> Void
    @ViewBuilder let footer: Footer

    @Environment(\.weightUnit) private var unit
    @State private var editing: EditedNumber<ID>?
    @State private var swipedSet: ID?
    @Environment(\.screenBottomInset) private var screenBottomInset
    /// What's in the way at the bottom of the page: a bar, or only the home indicator.
    @State private var bottomInset: CGFloat = 0
    @State private var position = ScrollPosition()
    @State private var scrolled = ScrolledDistance()
    @State private var titleHeight: CGFloat = 0
    /// Room to scroll the last set above the picker. Outlasts `editing`: taking it away
    /// before the page has scrolled back would make the page jump.
    @State private var hasPickerRoom = false
    @State private var hasOpened = false
    @FocusedValue(\.notesFocus) private var notesFocus

    var body: some View {
        ScrollViewReader { scroll in
            page
                // The set being edited stays in sight above the picker.
                .contentMargins(.bottom, hasPickerRoom ? pickerRoom : 0, for: .scrollContent)
                .onChange(of: editing?.set) {
                    guard let set = editing?.set else { return scrollBack() }
                    // Tapped again on the way back: that's still where to return to.
                    if !hasPickerRoom { scrolled.beforeEditing = scrolled.now }
                    hasPickerRoom = true
                    withAnimation(Theme.Motion.base) { scroll.scrollTo(set, anchor: .bottom) }
                }
                // The keyboard changes the insets too, but shouldn't move the page to a set.
                .onChange(of: notesFocus != nil) { hasOpened = true }
                .task(id: bottomInset) { await showNextSet(using: scroll) }
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
    }

    /// Coming back to a long exercise, the next set may be below the edge. Runs again while
    /// the page is opening and its insets are still changing, and then never again.
    private func showNextSet(using scroll: ScrollViewProxy) async {
        guard !hasOpened, sets.contains(where: \.isCompleted), let next = sets.first(where: { !$0.isCompleted }) else { return }
        scroll.scrollTo(next.id, anchor: .bottom)
        // Cancelled when the insets change.
        guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
        hasOpened = true
    }

    /// Whether sets were checked or unchecked, rather than added, deleted or moved.
    private static func wasChecked(_ old: [Bool], _ new: [Bool]) -> Bool {
        old.count == new.count && old.filter { $0 }.count != new.filter { $0 }.count
    }

    /// The part of the picker that isn't already covered by the bar.
    private var pickerRoom: CGFloat {
        NumberPicker.height(bottomInset: screenBottomInset) + screenBottomInset - bottomInset
    }

    /// Returns the page to where it was before the picker opened.
    private func scrollBack() {
        guard abs(scrolled.now - scrolled.beforeEditing) > 1 else { return hasPickerRoom = false }
        withAnimation(Theme.Motion.slow) { position.scrollTo(y: scrolled.beforeEditing) }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                VStack(alignment: .leading, spacing: 0) {
                    list
                        // A picked-up set passes over "Add set".
                        .zIndex(1)
                    addSet
                }
                footer
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xxxl)
            .pullContent()
        }
        .scrollPosition($position)
        .pullsToSwitch(neighbours, isEnabled: !hasPickerRoom && notesFocus == nil)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { scrolled.now = $1 }
        .onScrollGeometryChange(for: Bool.self) { [titleHeight] page in
            titleHeight > 0 && page.contentOffset.y + page.contentInsets.top >= titleHeight / 2
        } action: { onTitleHidden($1) }
        .scrollDismissesKeyboard(.interactively)
        .onScrollPhaseChange { _, phase in
            // Touching anything else closes an open row.
            if phase == .interacting { swipedSet = nil }
            // Back in place after editing.
            if phase == .idle, editing == nil { hasPickerRoom = false }
        }
        .simultaneousGesture(TapGesture().onEnded { swipedSet = nil })
        .sensoryFeedback(.impact(weight: .medium), trigger: sets.count) { old, new in new < old }
        // Here and not in the row, so a set and its drop sets give one tap together.
        .sensoryFeedback(.impact(weight: .medium), trigger: sets.map(\.isCompleted), condition: Self.wasChecked)
        .bottomSheet(item: $editing, isEdgeToEdge: true, onDismiss: { perform(.finishEditing) }) { edited in
            NumberPicker(kind: edited.kind, value: edited.value, unit: unit, bottomInset: screenBottomInset) { value in
                switch edited.kind {
                case .weight: perform(.setWeight(edited.set, value.map(unit.kg(from:))))
                case .reps: perform(.setReps(edited.set, value.map { Int($0) }))
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(title)
                .textStyle(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { titleHeight = $0 }
                // VoiceOver can't pull.
                .accessibilityActions {
                    if let name = neighbours.above { Button("Previous exercise, \(name)") { neighbours.onSwitch(.top) } }
                    if let name = neighbours.below { Button("Next exercise, \(name)") { neighbours.onSwitch(.bottom) } }
                }
            HStack(spacing: Theme.Spacing.sm) {
                Text(subtitle)
                    .textStyle(.caption)
                    .foregroundStyle(Theme.Colors.textPrimary)
                if let tag { TagPill(text: tag) }
            }
        }
    }

    private var list: some View {
        ReorderableList(
            items: sets,
            // Moving a working set takes its drop sets along (ADR 0004).
            followsAbove: { $0.kind == .drop },
            isAllowed: isAllowed,
            onPickUp: { swipedSet = nil },
            onMove: { _, order in perform(.reorder(order)) }
        ) { set, context in
            row(for: set, in: context)
        }
    }

    private func row(for set: SetItem<ID>, in context: ReorderContext<SetItem<ID>>) -> some View {
        let index = sets.firstIndex { $0.id == set.id } ?? 0
        let canBeWarmup = canBe(.warmup, set, at: index)
        let canBeDropSet = canBe(.drop, set, at: index)

        return SetRow(
            number: index + 1,
            kind: set.kind,
            isCompleted: set.isCompleted,
            weightKg: set.weightKg,
            reps: set.reps,
            previous: set.previous,
            canBeWarmup: canBeWarmup,
            canBeDropSet: canBeDropSet,
            isLifted: context.lifted == set.id,
            extraHeight: context.extraHeight,
            isOpen: Binding { swipedSet == set.id } set: { isOpen in
                if isOpen { swipedSet = set.id } else if swipedSet == set.id { swipedSet = nil }
            },
            onSwipe: { if swipedSet != set.id { swipedSet = nil } },
            onLift: context.onLift,
            onMoveUp: move(set, to: index - 1),
            onMoveDown: move(set, to: index + 1),
            onCheck: { perform(.check(set.id)) },
            onWeight: { edit(.weight, of: set) },
            onReps: { edit(.reps, of: set) },
            onMore: { openMenu(for: set, canBeWarmup: canBeWarmup, canBeDropSet: canBeDropSet, from: $0) },
            onToggle: { toggle($0, for: set) },
            onDelete: { delete(set) }
        )
    }

    private var addSet: some View {
        Button {
            withAnimation(Theme.Motion.base) { perform(.add) }
        } label: {
            HStack(spacing: Theme.Spacing.md) {
                RowBadge(icon: .add)
                    .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
                Text("Add set")
                    .textStyle(.title3)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Theme.Spacing.md)
            .contentShape(.rect)
        }
        .buttonStyle(RowButtonStyle())
    }

    // MARK: - Actions

    private func edit(_ kind: NumberInput.Kind, of set: SetItem<ID>) {
        swipedSet = nil
        editing = EditedNumber(set: set.id, kind: kind, value: kind == .weight ? set.weightKg.map(unit.value(fromKg:)) : set.reps.map(Double.init))
    }

    private func openMenu(for set: SetItem<ID>, canBeWarmup: Bool, canBeDropSet: Bool, from source: CGRect) {
        withAnimation(Theme.Motion.base) {
            menus.menu = PopupMenu(source: source, actions: [
                MenuAction(icon: .warmup, title: "Warm-up", isOn: set.kind == .warmup, isEnabled: canBeWarmup) {
                    toggle(.warmup, for: set)
                },
                MenuAction(icon: .dropSet, title: "Drop set", isOn: set.kind == .drop, isEnabled: canBeDropSet) {
                    toggle(.drop, for: set)
                },
                MenuAction(icon: .remove, title: "Delete") { delete(set) },
            ])
        }
    }

    private func toggle(_ kind: SetKind, for set: SetItem<ID>) {
        withAnimation(Theme.Motion.base) { perform(.setKind(set.id, set.kind == kind ? .normal : kind)) }
    }

    private func delete(_ set: SetItem<ID>) {
        withAnimation(Theme.Motion.slow) { perform(.delete(set.id)) }
    }

    /// nil where the set can't go.
    private func move(_ set: SetItem<ID>, to index: Int) -> (() -> Void)? {
        guard sets.indices.contains(index) else { return nil }
        var order = sets.map(\.id)
        order.removeAll { $0 == set.id }
        order.insert(set.id, at: index)
        guard isAllowed(order) else { return nil }
        return { withAnimation(Theme.Motion.base) { perform(.reorder(order)) } }
    }

    // MARK: - Rules

    /// What a set already is can always be switched off.
    private func canBe(_ kind: SetKind, _ set: SetItem<ID>, at index: Int) -> Bool {
        let kinds = sets.map(\.kind)
        return set.kind == kind || (kind == .warmup ? kinds.canBeWarmup(at: index) : kinds.canBeDropSet(at: index))
    }

    /// Moving a set shouldn't change the type of any set.
    private func isAllowed(_ order: [ID]) -> Bool {
        let kinds = order.compactMap { id in sets.first { $0.id == id }?.kind }
        return kinds == kinds.corrected
    }
}

extension EnvironmentValues {
    /// The space iOS keeps free at the bottom of the screen: none on a phone with a home
    /// button. Set by whoever adds a bar there, because the page itself then only sees the bar.
    @Entry var screenBottomInset: CGFloat = 0
}

/// A small white label: what kind of exercise this is.
private struct TagPill: View {
    let text: String

    var body: some View {
        Text(text)
            .textStyle(.index)
            .textCase(.uppercase)
            .foregroundStyle(Theme.Colors.textOnAccent)
            .lineLimit(1)
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, Theme.Spacing.xxs)
            .background(Theme.Colors.accent, in: .capsule)
            // Taller than the text beside it, but the page shouldn't move for it.
            .padding(.vertical, -Theme.Spacing.xxs)
    }
}

/// The number the picker is open for.
private struct EditedNumber<ID: Hashable>: Identifiable {
    let set: ID
    let kind: NumberInput.Kind
    let value: Double?

    var id: String { "\(set)-\(kind)" }
}

#Preview {
    SetsPage(
        title: "Bench press", subtitle: "1 of 3 sets done", tag: "Superset",
        sets: [
            SetItem(id: 1, kind: .warmup, weightKg: 20, reps: 12),
            SetItem(id: 2, kind: .normal, isCompleted: true, weightKg: 60, reps: 8, previous: "57.5 × 8"),
            SetItem(id: 3, kind: .drop, weightKg: nil, reps: nil),
        ],
        menus: PopupMenuState()
    ) { _ in } footer: {}
        .preferredColorScheme(.dark)
}
