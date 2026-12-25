//
//  SessionBar.swift
//  Superset
//
//  The bar under a running workout. Between sets it's the rest timer: it fills up
//  from the left, with a pause button and the time. Otherwise it shows the next
//  unfinished exercise and a button that goes there.
//

import SwiftData
import SwiftUI

struct SessionBar: View {
    let session: Session
    /// The exercise on screen. nil on the list.
    let openEntry: SessionExercise?
    let isOnList: Bool
    let onNext: () -> Void
    let onFinish: () -> Void

    @State private var pressed: PressedButton?

    var body: some View {
        let isResting = session.restElapsed() != nil

        content(.normal, isResting: isResting)
            .overlay {
                // The same bar in opposite colors, uncovered as the fill passes.
                if isResting {
                    content(.inverse, isResting: true)
                        .background(Theme.Colors.Inverse.canvas)
                        .mask { RestFill(session: session) }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
            }
            .background {
                // Runs down behind the home indicator, which the overlay doesn't.
                ZStack {
                    Theme.Colors.surface
                    if isResting {
                        RestFill(session: session)
                            .foregroundStyle(Theme.Colors.Inverse.canvas)
                            .transition(.opacity)
                    }
                }
                .ignoresSafeArea(edges: .bottom)
            }
            .overlay(alignment: .top) {
                Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
            }
            .animation(Theme.Motion.base, value: isResting)
    }

    // MARK: - Content

    private func content(_ colors: BarColors, isResting: Bool) -> some View {
        let next = session.upNext(besides: openEntry)
        // Still busy with this exercise: the time matters more than what's next.
        let isBusy = openEntry?.isDone == false
        let showsTime = isResting && (isOnList || isBusy) && !(isOnList && didJustFinishExercise)

        return HStack(spacing: Theme.Spacing.md) {
            if isResting {
                pauseButton(colors)
            } else if let next {
                BarBadge(icon: .check, colors: colors, progress: next.progress)
            }

            ZStack(alignment: .leading) {
                if showsTime {
                    RestClock(session: session)
                        .foregroundStyle(colors.text)
                        .transition(.blurReplace)
                } else {
                    title(next, isBusy: isBusy, colors: colors)
                        .id(next?.id)
                        .transition(.blurReplace)
                }
            }
            Spacer(minLength: 0)

            if isResting, isBusy {
                pill(colors, action: stopRest) { Text("Stop") }
                    .accessibilityLabel("Stop rest")
            } else if let next {
                // → opens it from the list; ↓ and ↑ point to where it slides in from.
                pill(colors, action: onNext) {
                    Label { Text("Next") } icon: { nextIcon(next).image }
                }
            } else {
                pill(isBusy ? colors : .inverse, action: onFinish) { Text("Finish") }
            }
        }
        .animation(Theme.Motion.base, value: showsTime)
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.vertical, Theme.Spacing.md)
    }

    private func nextIcon(_ next: SessionExercise) -> Icon {
        if isOnList { return .nextForward }
        return next.isAbove(openEntry) ? .nextAbove : .nextBelow
    }

    /// On the list, a finished exercise makes what's next the news, not the time.
    private var didJustFinishExercise: Bool { session.lastWorkedOn?.isDone == true }

    private func title(_ next: SessionExercise?, isBusy: Bool, colors: BarColors) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(next.map { $0.exercise?.name ?? "Exercise" } ?? (isBusy ? "Last exercise" : "All exercises done"))
                .textStyle(.panelTitle)
                .foregroundStyle(colors.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if next != nil {
                Text("Up next")
                    .textStyle(.caption)
                    .foregroundStyle(colors.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func pauseButton(_ colors: BarColors) -> some View {
        Button(action: togglePause) {
            BarBadge(icon: session.isRestPaused ? .play : .pause, colors: colors)
                .opacity(pressed == .pause ? 0.7 : 1)
                .contentShape(.circle)
        }
        .buttonStyle(PressReporter(button: .pause, pressed: $pressed))
        .accessibilityLabel(session.isRestPaused ? "Continue rest" : "Pause rest")
    }

    private func pill(
        _ colors: BarColors, action: @escaping () -> Void, @ViewBuilder label: () -> some View
    ) -> some View {
        Button(action: action) {
            label()
                .textStyle(.label)
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(colors.text)
                .padding(.horizontal, Theme.Spacing.lg)
                .frame(minHeight: Theme.Size.pillHeight)
                .background(colors.control, in: .capsule)
                .opacity(pressed == .main ? 0.7 : 1)
        }
        .buttonStyle(PressReporter(button: .main, pressed: $pressed))
    }

    // MARK: - Rest

    private func togglePause() {
        session.toggleRestPause()
        session.modelContext?.saveNow()
    }

    private func stopRest() {
        session.stopRest()
        session.modelContext?.saveNow()
    }
}

// MARK: - Room for the bar

extension EnvironmentValues {
    /// 0 while there's no bar.
    @Entry var sessionBarHeight: CGFloat = 0
}

extension View {
    /// Keeps the end of a page clear of the bar, and of the keyboard while typing notes.
    /// Every page does this itself: a `safeAreaInset` around the navigation stack doesn't
    /// reach the pages inside.
    func leavesRoomForSessionBar() -> some View { modifier(SessionBarRoom()) }
}

private struct SessionBarRoom: ViewModifier {
    @Environment(\.sessionBarHeight) private var height
    @Environment(\.screenBottomInset) private var screenBottomInset
    @FocusedValue(\.notesFocus) private var notesFocus
    /// The home indicator, or the keyboard while it's up.
    @State private var bottomInset: CGFloat = 0

    func body(content: Content) -> some View {
        ScrollViewReader { scroll in
            content
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: 0) {
                        if let notesFocus {
                            HideKeyboardButton { notesFocus.wrappedValue = false }
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .padding(.horizontal, Theme.Spacing.screenMargin)
                                .padding(.vertical, Theme.Spacing.sm)
                        }
                        // The keyboard covers the bar, so there's nothing left to stay clear of.
                        Color.clear.frame(height: max(0, height - max(0, bottomInset - screenBottomInset)))
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { old, new in
                    bottomInset = new
                    // Together with the keyboard. iOS itself only scrolls once that has arrived.
                    guard notesFocus != nil, new > old else { return }
                    // In a task, so the page has made room first: that would cut the slide short,
                    // and the page would jump.
                    Task {
                        withAnimation(Theme.Motion.slow) { scroll.scrollTo(NotesField.scrollID, anchor: .bottom) }
                    }
                }
        }
    }
}

// MARK: - Parts

private struct BarColors {
    let text: Color
    let textSecondary: Color
    /// Behind the icon and the button's text.
    let control: Color

    static let normal = BarColors(
        text: Theme.Colors.textPrimary, textSecondary: Theme.Colors.textSecondary, control: Theme.Colors.surfaceTop
    )
    static let inverse = BarColors(
        text: Theme.Colors.Inverse.text, textSecondary: Theme.Colors.Inverse.textSecondary,
        control: Theme.Colors.Inverse.surfaceRaised
    )
}

private enum PressedButton { case pause, main }

/// Tells the bar what's pressed, so both color versions of a button fade together.
private struct PressReporter: ButtonStyle {
    let button: PressedButton
    @Binding var pressed: PressedButton?

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .animation(Theme.Motion.fast, value: pressed)
            .onChange(of: configuration.isPressed) { pressed = configuration.isPressed ? button : nil }
    }
}

/// A disc with a ring around it, like an exercise's badge but lighter.
private struct BarBadge: View {
    let icon: Icon
    let colors: BarColors
    var progress: Double = 0

    var body: some View {
        ZStack {
            Circle().fill(colors.control)
            Circle()
                .strokeBorder(colors.control, lineWidth: 2)
                .overlay {
                    Circle()
                        .inset(by: 1)
                        .trim(to: progress)
                        .stroke(colors.text, lineWidth: 2)
                        .rotationEffect(.degrees(-90))
                }
                .padding(-Theme.Spacing.xxs)
            icon.image
                .font(.title3.weight(.medium))
                .foregroundStyle(colors.text)
                .fitsFixedBox()
        }
        .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
        .accessibilityHidden(true)
    }
}

/// Grows from the left edge to the right during the rest.
private struct RestFill: View {
    let session: Session
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(minimumInterval: 1 / 30, paused: session.isRestPaused)) { context in
                let progress = (session.restElapsed(at: context.date) ?? 0) / session.restLength
                // Whole pixels: a half-covered one would show, because the bar draws this twice.
                Rectangle().frame(width: (proxy.size.width * progress * displayScale).rounded() / displayScale)
            }
        }
    }
}

private struct RestClock: View {
    let session: Session
    @Environment(\.restSetting) private var setting

    var body: some View {
        TimelineView(.periodic(from: session.restStartedAt ?? .now, by: 1)) { context in
            let shown = session.restElapsed(at: context.date).map {
                RestSetting.shownSeconds(elapsed: $0, of: session.restLength, countsDown: setting.countsDown)
            }
            Text(SessionClock.text(for: shown ?? 0))
                .textStyle(.metric)
                .monospacedDigit()
        }
        .accessibilityLabel("Rest time")
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let session = PreviewData.activeSession(in: container.mainContext)
    VStack {
        Spacer()
        Button("Check off a set") {
            let entry = session.orderedExercises[0]
            if let set = entry.orderedSets.first(where: { !$0.isCompleted }) { entry.setCompleted(true, set) }
        }
        SessionBar(session: session, openEntry: session.orderedExercises[0], isOnList: false, onNext: {}, onFinish: {})
        SessionBar(session: session, openEntry: nil, isOnList: true, onNext: {}, onFinish: {})
    }
    .background(Theme.Colors.canvas)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
