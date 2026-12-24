//
//  SessionClock.swift
//  Superset
//
//  How long the workout has been going, counting up.
//

import SwiftUI

struct SessionClock: View {
    let start: Date

    var body: some View {
        // Redraws once a second; the time is derived from the start, so nothing
        // has to be stored or kept running in the background.
        TimelineView(.periodic(from: start, by: 1)) { context in
            Text(Self.elapsed(from: start, to: context.date))
                .textStyle(.displayL)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .accessibilityLabel("Workout time")
    }

    /// "32:08", or "1:04:10" past an hour.
    static func elapsed(from start: Date, to now: Date) -> String {
        text(for: now.timeIntervalSince(start))
    }

    static func text(for elapsed: TimeInterval) -> String {
        let seconds = max(0, Int(elapsed))
        let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3_600 ? .hourMinuteSecond : .minuteSecond
        return Duration.seconds(seconds).formatted(.time(pattern: pattern))
    }
}

#Preview {
    SessionClock(start: .now.addingTimeInterval(-3_590))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.canvas)
}
