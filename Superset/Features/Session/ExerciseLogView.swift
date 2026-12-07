//
//  ExerciseLogView.swift
//  Superset
//
//  Logging one exercise during a session: tick sets, edit weight/reps,
//  add or remove sets, change a set's kind, and take notes.
//

import SwiftData
import SwiftUI

struct ExerciseLogView: View {
    @Bindable var entry: SessionExercise
    @Environment(\.modelContext) private var context

    @State private var editing: SetValueEditor.Target?
    @State private var setWithOptions: SetEntry?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                sets
                Rectangle()
                    .fill(Theme.Colors.borderSubtle)
                    .frame(height: Theme.Size.border)
                notes
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xxxl)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.Colors.canvas)
        .sheet(item: $editing) { target in
            SetValueEditor(target: target)
                .presentationDetents([.height(240)])
        }
        .confirmationDialog(
            "Set options",
            isPresented: Binding(get: { setWithOptions != nil }, set: { if !$0 { setWithOptions = nil } }),
            titleVisibility: .hidden,
            presenting: setWithOptions
        ) { set in
            ForEach(SetKind.allCases.filter { $0 != set.kind }, id: \.self) { kind in
                Button("Make \(kind.displayName)") { set.kind = kind }
            }
            Button("Delete set", role: .destructive) { delete(set) }
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(entry.exercise?.name ?? "Exercise")
                .textStyle(.title1)
                .foregroundStyle(Theme.Colors.textPrimary)
            Text("Add or remove sets as you need. When you're ready, perform a set, then tick the checkbox to log it.")
                .textStyle(.body)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .padding(.top, Theme.Spacing.md)
    }

    private var sets: some View {
        let ordered = entry.orderedSets
        let previous = previousSets.matched(to: ordered.map(\.kind))

        return VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            ForEach(Array(ordered.enumerated()), id: \.element.id) { index, set in
                SetRow(
                    number: index + 1,
                    kind: set.kind,
                    isCompleted: completion(of: set),
                    weight: SetFormatting.weight(set.weightKg),
                    reps: SetFormatting.reps(set.reps),
                    previous: SetFormatting.previous(previous[index]),
                    onWeightTap: { editing = .init(set: set, field: .weight) },
                    onRepsTap: { editing = .init(set: set, field: .reps) },
                    onMoreTap: { setWithOptions = set }
                )
            }

            Button(action: addSet) {
                HStack(spacing: Theme.Spacing.sm) {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
                        .background(Theme.Colors.surfaceRaised, in: .circle)
                    Text("Add set")
                        .textStyle(.bodyStrong)
                }
                .foregroundStyle(Theme.Colors.textPrimary)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.top, Theme.Spacing.xs)
        }
    }

    private var notes: some View {
        TextField(
            "Notes",
            text: $entry.notes,
            prompt: Text("Type anything…").foregroundStyle(Theme.Colors.textTertiary),
            axis: .vertical
        )
        .textStyle(.body)
        .foregroundStyle(Theme.Colors.textPrimary)
        .lineLimit(3...)
    }

    // MARK: - Data

    /// Sets from the last time this exercise was done, in order. Paired with
    /// today's sets by kind and occurrence (`matched(to:)`, ADR 0002).
    private var previousSets: [SetEntry] {
        entry.exercise?.previousEntry(excluding: entry.session)?.orderedSets ?? []
    }

    /// A custom binding: ticking a set also records *when* it was completed.
    private func completion(of set: SetEntry) -> Binding<Bool> {
        Binding(
            get: { set.isCompleted },
            set: { set.setCompleted($0) }
        )
    }

    /// A new working set copies last session's matching working set, or else
    /// today's last working set, or else today's last set of any kind.
    private func addSet() {
        let ordered = entry.orderedSets
        let kinds = ordered.map(\.kind) + [.normal]
        // `.last` of an array of optionals is a double optional; `?? nil` flattens it.
        let fromLastTime = previousSets.matched(to: kinds).last ?? nil
        let template = fromLastTime ?? ordered.last(where: { $0.kind == .normal }) ?? ordered.last
        let set = SetEntry(order: ordered.count, kind: .normal, weightKg: template?.weightKg, reps: template?.reps)
        context.insert(set)
        set.sessionExercise = entry
    }

    private func delete(_ set: SetEntry) {
        entry.sets.removeAll { $0 === set }
        context.delete(set)
        for (index, remaining) in entry.orderedSets.enumerated() {
            remaining.order = index
        }
    }
}

// MARK: - Helpers

private extension SetKind {
    var displayName: String {
        switch self {
        case .normal: "working set"
        case .warmup: "warm-up set"
        case .drop: "drop set"
        }
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let session = PreviewData.activeSession(in: container.mainContext)

    NavigationStack {
        ExerciseLogView(entry: session.orderedExercises[0])
    }
    .modelContainer(container)
}
