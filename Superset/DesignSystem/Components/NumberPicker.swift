//
//  NumberPicker.swift
//  Superset
//
//  Weight or reps: a wheel to nudge the number and a keypad to type a new one.
//  Changes apply right away, so there's no Done button. Goes in an edge-to-edge
//  bottom sheet.
//

import SwiftUI

struct NumberPicker: View {
    static let height = Theme.Size.wheel + Theme.Size.border + 4 * Theme.Size.key

    let onChange: (Double?) -> Void

    @State private var input: NumberInput
    /// The number the wheel counts its stops from.
    @State private var base: Double
    /// How many stops the wheel has turned. In between two while it's moving.
    @State private var position = 0.0
    @State private var dragStart: Double?
    @State private var wheelNow = WheelPosition()
    @State private var keyPresses = 0

    init(kind: NumberInput.Kind, value: Double?, onChange: @escaping (Double?) -> Void) {
        self.onChange = onChange
        _input = State(initialValue: NumberInput(kind: kind, value: value))
        _base = State(initialValue: value ?? 0)
    }

    var body: some View {
        VStack(spacing: 0) {
            wheel
            Theme.Colors.separator
                .frame(height: Theme.Size.border)
            keypad
        }
        .sensoryFeedback(.impact(weight: .light), trigger: keyPresses)
    }

    // MARK: - Wheel

    private var wheel: some View {
        HStack(spacing: 0) {
            stepButton(.minus, label: "Less", by: -1)
            NumberWheel(position: position, now: wheelNow, showsCursor: input.isTyping, text: text)
                .frame(maxWidth: .infinity)
            stepButton(.add, label: "More", by: 1)
        }
        .padding(.horizontal, Theme.Spacing.xxl)
        .frame(height: Theme.Size.wheel)
        // The number above fades out under the grabber.
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .center, endPoint: .bottom)
                    .frame(height: Theme.Spacing.xxxl)
                Color.black
            }
        }
        .background(Theme.Colors.inset)
        .contentShape(.rect)
        .gesture(turn)
        // VoiceOver gets one plain element to swipe up and down on instead.
        .accessibilityRepresentation {
            Text(input.kind == .weight ? "Weight" : "Reps")
                .accessibilityValue(spokenValue)
                .accessibilityAdjustableAction { step(by: $0 == .increment ? 1 : -1) }
        }
    }

    private var spokenValue: String {
        switch input.kind {
        case .weight: SetFormatting.weight(input.value) ?? "Empty"
        case .reps: SetFormatting.reps(input.value.map { Int($0) }) ?? "Empty"
        }
    }

    private func stepButton(_ icon: Icon, label: String, by count: Int) -> some View {
        Button { step(by: count) } label: {
            icon.image
                .font(.title2.weight(.medium))
                .foregroundStyle(Theme.Colors.textTertiary)
                .fitsFixedBox()
                .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }

    private func text(at stop: Int) -> String? {
        // Typed text as it is, so "62." shows its point.
        let text = stop == 0 && input.isTyping
            ? (input.text.isEmpty ? "0" : input.text)
            : input.value(stop, stopsFrom: base).map(NumberInput.text)
        return text?.replacingOccurrences(of: ".", with: Self.decimalSeparator)
    }

    private var turn: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { drag in
                // Catches the wheel where it is, even if it's still turning.
                let start = dragStart ?? wheelNow.value
                dragStart = start
                let target = start - drag.translation.height / Theme.Size.wheelRow
                position = resisting(target)
                use(stop: target)
            }
            .onEnded { drag in
                let start = dragStart ?? position
                dragStart = nil
                // Where a flick would carry it, not only where the finger let go.
                turn(to: start - drag.predictedEndTranslation.height / Theme.Size.wheelRow, .smooth(duration: 0.5))
            }
    }

    private func step(by count: Int) { turn(to: position.rounded() + Double(count), Theme.Motion.base) }

    private func turn(to target: Double, _ animation: Animation) {
        withAnimation(animation) { position = Double(use(stop: target)) }
    }

    /// Picks the nearest stop and returns it.
    @discardableResult
    private func use(stop target: Double) -> Int {
        let stops = input.stops(from: base)
        let stop = Int(min(max(target.rounded(), Double(stops.lowerBound)), Double(stops.upperBound)))
        if let value = input.value(stop, stopsFrom: base), value != input.value {
            input.set(value)
            onChange(value)
        }
        return stop
    }

    /// Past the first or last number it follows at a third of the speed.
    private func resisting(_ target: Double) -> Double {
        let stops = input.stops(from: base)
        let nearest = min(max(target, Double(stops.lowerBound)), Double(stops.upperBound))
        return nearest + (target - nearest) / 3
    }

    // MARK: - Keypad

    private var keypad: some View {
        VStack(spacing: 0) {
            ForEach([1, 4, 7], id: \.self) { first in
                HStack(spacing: 0) {
                    ForEach(first..<first + 3, id: \.self) { digit in key(.digit(digit)) }
                }
            }
            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    if input.allowsDecimals { key(.decimal) }
                    if input.allowsMinus { key(.minus) }
                }
                .frame(maxWidth: .infinity)
                key(.digit(0))
                key(.delete)
                    .buttonRepeatBehavior(.enabled)
            }
        }
    }

    private func key(_ key: NumberInput.Key) -> some View {
        Button { press(key) } label: {
            Group {
                switch key {
                case .digit(let digit): Text(digit, format: .number)
                case .decimal: Text(Self.decimalSeparator)
                case .minus: Text(verbatim: "-")
                case .delete: Icon.deleteKey.image
                }
            }
            .textStyle(.key)
            .foregroundStyle(Theme.Colors.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: Theme.Size.key)
            .contentShape(.rect)
        }
        .buttonStyle(KeyButtonStyle())
        .accessibilityLabel(label(for: key))
    }

    private func label(for key: NumberInput.Key) -> String {
        switch key {
        case .digit(let digit): "\(digit)"
        case .decimal: "Decimal point"
        case .minus: "Minus"
        case .delete: "Delete"
        }
    }

    private func press(_ key: NumberInput.Key) {
        keyPresses += 1
        let old = input.value
        input.press(key)
        // The wheel starts over from the typed number, without turning.
        var instantly = Transaction()
        instantly.disablesAnimations = true
        withTransaction(instantly) {
            base = input.value ?? 0
            position = 0
        }
        if input.value != old { onChange(input.value) }
    }

    private static var decimalSeparator: String { Locale.current.decimalSeparator ?? "." }
}

/// A soft disc behind the key while it's down.
private struct KeyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                Circle()
                    .fill(Theme.Colors.surfaceTop)
                    .padding(Theme.Spacing.xxs)
                    .opacity(configuration.isPressed ? 1 : 0)
                    // Appears at once, leaves softly.
                    .animation(configuration.isPressed ? nil : Theme.Motion.base, value: configuration.isPressed)
            }
    }
}

/// Where the wheel really is, also halfway through an animation. SwiftUI state
/// only knows where it's going.
private final class WheelPosition {
    var value = 0.0
}

/// Draws the numbers around `position`. `Animatable` makes SwiftUI run `body` again
/// for every frame, so the numbers in between scroll by instead of being skipped.
private struct NumberWheel: View, Animatable {
    var position: Double
    let now: WheelPosition
    let showsCursor: Bool
    let text: (Int) -> String?

    var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        now.value = position
        let nearest = Int(position.rounded())

        return ZStack {
            ForEach(nearest - 2...nearest + 2, id: \.self) { stop in
                if let number = text(stop) {
                    let distance = Double(stop) - position
                    Text(number)
                        .textStyle(.input)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .overlay(alignment: .trailing) {
                            if showsCursor, stop == nearest { Cursor().offset(x: Theme.Spacing.xs) }
                        }
                        // Room for the cursor.
                        .padding(.horizontal, Theme.Spacing.md)
                        .opacity(1 - 0.88 * min(abs(distance), 1))
                        .offset(y: distance * Theme.Size.wheelRow)
                }
            }
        }
        .frame(maxHeight: .infinity)
        .sensoryFeedback(.selection, trigger: nearest)
    }
}

private struct Cursor: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Capsule()
            .fill(Theme.Colors.accent)
            .frame(width: 3)
            .phaseAnimator(reduceMotion ? [1.0] : [1.0, 0.0]) { cursor, opacity in
                cursor.opacity(opacity)
            } animation: { _ in .easeInOut(duration: 0.5) }
    }
}

#Preview {
    @Previewable @State var isPresented = false
    Color.clear.onAppear { isPresented = true }
        .bottomSheet(isPresented: $isPresented, isEdgeToEdge: true) {
            NumberPicker(kind: .weight, value: 8.5) { _ in }
        }
        .preferredColorScheme(.dark)
}
