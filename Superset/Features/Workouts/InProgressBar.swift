//
//  InProgressBar.swift
//  Superset
//
//  What's in the bar that the running workout's panel folds into. The panel draws the bar
//  itself and handles the touches.
//

import SwiftData
import SwiftUI

struct InProgressBar: View {
    let workout: LiveWorkout

    var body: some View {
        // Once a second, so it also notices when a rest is over.
        TimelineView(.periodic(from: workout.state.rest?.start ?? workout.activity.startedAt, by: 1)) { context in
            content(at: context.date)
        }
        .padding(Theme.Spacing.md)
        // Leaves room for the handle.
        .padding(.top, Theme.Spacing.xs)
    }

    private func content(at date: Date) -> some View {
        let rest = workout.state.rest.flatMap { rest in
            rest.elapsed(at: date).map {
                (rest, RestSetting.shownSeconds(elapsed: $0, of: rest.duration, countsDown: rest.countsDown))
            }
        }

        return HStack(spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: 0) {
                Text(SessionClock.text(for: rest?.1 ?? date.timeIntervalSince(workout.activity.startedAt)))
                    .textStyle(.metric)
                status(rest?.0)
                    .textStyle(.caption)
                    .lineLimit(1)
            }
            .foregroundStyle(Theme.Colors.textPrimary)
            .id(rest == nil)
            .transition(.blurReplace)
            Spacer(minLength: 0)
            Icon.nextAbove.image
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .fitsFixedBox()
                .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
                .background(Theme.Colors.surfaceTop, in: .circle)
                .accessibilityHidden(true)
        }
        .animation(Theme.Motion.base, value: rest == nil)
        .accessibilityElement(children: .combine)
    }

    private func status(_ rest: WorkoutActivity.Rest?) -> Text {
        guard let rest else {
            return Text("\(Text(workout.activity.title).fontWeight(.semibold)) · In progress")
        }
        let title = Text(rest.isPaused ? "Paused" : "Rest").fontWeight(.semibold)
        return rest.next.map { Text("\(title) · \($0)") } ?? title
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let session = PreviewData.activeSession(in: container.mainContext)
    VStack {
        Button("Rest") { session.startRest() }
        InProgressBar(workout: LiveWorkout(session))
            .background(Theme.Colors.surfaceRaised, in: .rect(cornerRadius: Theme.Radius.card))
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
