//
//  DeleteWorkoutSheet.swift
//  Superset
//
//  Asks before a workout is deleted. Not while it's in progress: its session would be
//  left without a workout to go back to.
//

import SwiftUI

struct DeleteWorkoutSheet: View {
    let name: String
    let isInProgress: Bool
    let onAnswer: (_ deletes: Bool) -> Void

    var body: some View {
        if isInProgress {
            QuestionSheet(title: "Still in progress", message: "Finish or discard “\(name)” first. After that you can delete it.") {
                Button("OK") { onAnswer(false) }
                    .buttonStyle(ActionButtonStyle(isOnSurface: true))
            }
        } else {
            // One button: pulling down or tapping outside keeps the workout.
            QuestionSheet(title: "Delete “\(name)”?", message: "Only the plan goes. Everything you've logged with it stays.") {
                Button("Delete", role: .destructive) { onAnswer(true) }
                    .buttonStyle(ActionButtonStyle(isDestructive: true))
            }
        }
    }
}

#Preview("Delete") {
    @Previewable @State var isPresented = false
    Color.clear.onAppear { isPresented = true }.bottomSheet(isPresented: $isPresented) {
        DeleteWorkoutSheet(name: "Push day", isInProgress: false) { _ in }
    }
    .preferredColorScheme(.dark)
}

#Preview("In progress") {
    @Previewable @State var isPresented = false
    Color.clear.onAppear { isPresented = true }.bottomSheet(isPresented: $isPresented) {
        DeleteWorkoutSheet(name: "Push day", isInProgress: true) { _ in }
    }
    .preferredColorScheme(.dark)
}
