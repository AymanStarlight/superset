//
//  ExerciseNotesPage.swift
//  Superset
//
//  The note of an exercise on a page of its own. It's the same note as below its sets.
//

import SwiftData
import SwiftUI

struct ExerciseNotesPage: View {
    let exercise: Exercise

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                PageTitle(title: "Notes", subtitle: "Your thoughts about \(exercise.name.lowercased())")
                ExerciseNotes(exercise: exercise)
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xxxl)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

/// The exercise's own notes: the same ones in the plan, in every session and in other plans.
struct ExerciseNotes: View {
    @Bindable var exercise: Exercise

    var body: some View {
        NotesField(label: "Exercise notes", text: $exercise.notes) {
            exercise.modelContext?.saveNow()
        }
    }
}

#Preview {
    ExerciseNotesPage(exercise: Exercise(name: "Arnold press"))
        .background(Theme.Colors.canvas)
        .modelContainer(PreviewData.makeContainer())
        .preferredColorScheme(.dark)
}
