//
//  SoundVolumePage.swift
//  Superset
//
//  How loud the timers are, next to the phone's own volume (ADR 0014).
//

import SwiftUI

struct SoundVolumePage: View {
    @Bindable var settings: AppSettings

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                PageTitle(
                    title: "Sound volume",
                    subtitle: "Control how loud sounds are. This setting controls the volume for all timers including rest timers, interval timers and duration timers."
                )
                .padding(.horizontal, Theme.Spacing.screenMargin)
                .padding(.bottom, Theme.Spacing.md)
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    Text("Level")
                        .textStyle(.title3)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .padding(.horizontal, Theme.Spacing.screenMargin)
                    wheel
                }
            }
            .padding(.bottom, Theme.Spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .leavesRoomForTopBar()
        .onChange(of: settings.soundLevel) { RestSound.changeLevel(to: settings.soundLevel) }
    }

    private var wheel: some View {
        SettingWheel(items: Array(AppSettings.soundLevels), selection: $settings.soundLevel) { "\($0)" }
            // VoiceOver gets one plain element to swipe up and down on instead.
            .accessibilityRepresentation {
                Text("Level")
                    .accessibilityValue(settings.soundLevel == 0 ? "Off" : "\(settings.soundLevel)")
                    .accessibilityAdjustableAction { direction in
                        let next = settings.soundLevel + (direction == .increment ? 1 : -1)
                        if AppSettings.soundLevels.contains(next) { settings.soundLevel = next }
                    }
            }
    }
}

/// Plays the countdown, taps included, and spins meanwhile. In the top bar, where it comes in with the page.
struct TestSoundButton: View {
    let level: Int
    /// Its page is open. Leaving that stops the test.
    let isOpen: Bool

    /// nil while it isn't playing.
    @State private var startedAt: Date?
    @State private var playing: Task<Void, Never>?

    var body: some View {
        Button(action: test) {
            HStack(spacing: Theme.Spacing.xs) {
                Icon.sound.image
                Text("Test")
            }
            // Gone at once, while the button itself fades to gray.
            .opacity(startedAt == nil ? 1 : 0)
            .animation(nil, value: startedAt)
            // A little closer to the edge than a button with only text.
            .padding(.horizontal, -Theme.Spacing.xxs)
        }
        .buttonStyle(PillButtonStyle(prominence: .primary))
        .disabled(level == 0 || startedAt != nil)
        .overlay {
            if let startedAt {
                Spinner(lineWidth: 1.5, period: 2.4, start: startedAt).frame(width: 22, height: 22)
            }
        }
        // Back at once, or the ring and the text would show through each other.
        .animation(startedAt == nil ? nil : Theme.Motion.base, value: startedAt)
        .onChange(of: isOpen) { if !isOpen { playing?.cancel() } }
        .onDisappear { playing?.cancel() }
        .accessibilityLabel("Test the sound")
    }

    private func test() {
        startedAt = .now
        // A moment later than now, so the sound and the taps are both ready for the first beep.
        let end = Date.now.addingTimeInterval(RestSound.lead + 0.5)
        playing = Task {
            async let taps: Void = RestRumble.countDown(to: end)
            await RestSound.test(until: end, level: level)
            await taps
            startedAt = nil
        }
    }
}

#Preview {
    SoundVolumePage(settings: AppSettings(store: UserDefaults(suiteName: "preview")!))
        .background(Theme.Colors.canvas)
        .preferredColorScheme(.dark)
}
