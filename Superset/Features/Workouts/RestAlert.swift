//
//  RestAlert.swift
//  Superset
//
//  The notification at the end of a rest, for when the phone is locked or another
//  app is open. iOS delivers it, so Superset doesn't have to be running. While
//  Superset is on screen iOS keeps it quiet, and the bar's own buzz takes over.
//

import SwiftUI
import UserNotifications

extension View {
    /// Keeps the alert in step with the workout in progress: pausing, stopping,
    /// finishing and discarding all take it back.
    func restAlert(for session: Session?) -> some View { modifier(RestAlertModifier(session: session)) }
}

/// A modifier of its own, so checking off a set doesn't redraw the whole home screen.
private struct RestAlertModifier: ViewModifier {
    let session: Session?

    func body(content: Content) -> some View {
        let alert = session.flatMap(RestAlert.init)
        content.task(id: alert) { await RestAlert.schedule(alert) }
    }
}

struct RestAlert: Equatable {
    let end: Date
    /// The exercise to go on with.
    let next: String?

    /// nil when there's no rest running.
    init?(_ session: Session) {
        guard let end = session.restEnd else { return nil }
        self.end = end
        let current = session.lastWorkedOn
        next = (current?.isComplete == false ? current : session.upNext())?.exercise?.name
    }

    private static let id = "rest"

    /// Replaces the alert that was planned before. nil only takes it back.
    fileprivate static func schedule(_ alert: RestAlert?) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
        guard let alert, alert.end > .now else { return }

        // iOS only shows its question the first time; after that it returns the answer.
        let isAllowed = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        // Answering takes a while. The rest may be over, or another one started.
        let remaining = alert.end.timeIntervalSinceNow
        guard isAllowed, !Task.isCancelled, remaining > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Rest is over"
        if let next = alert.next { content.body = "Next: \(next)" }
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false)
        // Without the alert the timer still works, so a failure isn't worth interrupting for.
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
