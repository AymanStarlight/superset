//
//  InProgressBar.swift
//  Superset
//
//  The running workout at the bottom of the home screen while its sheet is closed.
//  Tapping it, or pulling it up, opens the sheet again.
//

import SwiftData
import SwiftUI

struct InProgressBar: View {
    let workout: LiveWorkout
    let onOpen: () -> Void

    @State private var pull: CGFloat = 0
    /// One pull opens the sheet once, however far the finger goes on.
    @State private var hasOpened = false

    /// How far the finger moves up before the sheet comes.
    private let pullToOpen: CGFloat = 32

    var body: some View {
        Button(action: onOpen) {
            // Once a second, so it also notices when a rest is over.
            TimelineView(.periodic(from: workout.state.rest?.start ?? workout.activity.startedAt, by: 1)) { context in
                content(at: context.date)
            }
        }
        .buttonStyle(InProgressBarStyle())
        .offset(y: pull)
        .simultaneousGesture(pullUp)
        .accessibilityHint("Opens the workout")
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

    private var pullUp: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { drag in
                guard !hasOpened else { return }
                let distance = drag.translation.height
                // Follows the finger up; down there's nothing, so it barely gives way.
                pull = distance < 0 ? distance / 2 : distance / 8
                guard distance < -pullToOpen else { return }
                hasOpened = true
                onOpen()
                withAnimation(Theme.Motion.slow) { pull = 0 }
            }
            .onEnded { _ in
                hasOpened = false
                withAnimation(Theme.Motion.base) { pull = 0 }
            }
    }
}

private struct InProgressBarStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card)

        configuration.label
            .padding(Theme.Spacing.md)
            .padding(.top, Theme.Spacing.xs)
            .background(Theme.Colors.surfaceRaised, in: shape)
            .overlay(alignment: .top) { SheetGrabber() }
            .overlay { shape.strokeBorder(Theme.Colors.separator, lineWidth: Theme.Size.border) }
            .contentShape(shape)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Theme.Motion.fast, value: configuration.isPressed)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let session = PreviewData.activeSession(in: container.mainContext)
    VStack {
        Button("Rest") { session.startRest() }
        InProgressBar(workout: LiveWorkout(session)) {}
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
