//
//  SettingWheel.swift
//  Superset
//
//  Big numbers to turn through, for the settings. As wide as the screen, between two lines.
//

import SwiftUI

struct SettingWheel: View {
    let items: [Int]
    @Binding var selection: Int
    /// Off, it can't be turned.
    var isEnabled = true
    let text: (Int) -> String

    var body: some View {
        let rowHeight = Theme.Size.wheelNumber
        let height = Theme.Size.wheel

        SnapWheel(
            items: items, selection: $selection, rowHeight: rowHeight,
            height: height, slotTop: (height - rowHeight) / 2, dimmed: 0.15, speedsUp: true
        ) { item in
            Text(withRoomAtTheEnd(text(item)))
                .textStyle(.displayXL)
                .centersCapitals(of: .displayXL)
                .foregroundStyle(Theme.Colors.textPrimary)
                .padding(.horizontal, Theme.Spacing.screenMargin)
        }
        .opacity(isEnabled ? 1 : 0.25)
        .animation(Theme.Motion.base, value: isEnabled)
        // Not `disabled`: a disabled list doesn't scroll back to the default either.
        .allowsHitTesting(isEnabled)
        .overlay {
            VStack {
                Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
                Spacer()
                Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
            }
            .allowsHitTesting(false)
        }
    }

    /// The digits are set tightly, also after the last one. That makes the text narrower than
    /// what it draws, and iOS cuts off the edge of a round 0.
    private func withRoomAtTheEnd(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        if let last = result.characters.indices.last { result[last...].kern = 0 }
        return result
    }
}

#Preview {
    @Previewable @State var level = 7
    SettingWheel(items: Array(0...10), selection: $level) { "\($0)" }
        .frame(maxHeight: .infinity)
        .background(Theme.Colors.canvas)
}
