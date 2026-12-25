//
//  RestAlert.swift
//  Superset
//
//  The end of a rest. In the app it's a buzz; anywhere else the Live Activity speaks up.
//  For that Superset has to be awake, which its Health workout takes care of. In case iOS
//  put it to sleep anyway, a notification waits a moment later, and is taken back when
//  it isn't needed.
//

import SwiftData
import SwiftUI
import UserNotifications

extension View {
    /// Ends the rest of the workout in progress when its time is up, and says so.
    /// `page` is the exercise that's open.
    func endsRest(of session: Session?, page: PersistentIdentifier?) -> some View {
        modifier(RestEndModifier(session: session, page: page))
    }
}

/// A modifier of its own, so checking off a set doesn't redraw the whole home screen.
private struct RestEndModifier: ViewModifier {
    let session: Session?
    let page: PersistentIdentifier?

    func body(content: Content) -> some View {
        let alert = session.flatMap(RestAlert.init)
        content
            .task(id: alert) { await RestAlert.schedule(alert) }
            .task(id: [session?.restStartedAt, session?.restPausedAt, session?.restEnd]) { await endOnTime() }
    }

    /// Done on the home screen, which is always there, so it also works while the
    /// workout's sheet is closed.
    private func endOnTime() async {
        guard let session, let start = session.restStartedAt, !session.isRestPaused else { return }
        // From when it was still going on: the Live Activity says what comes after it.
        let resting = LiveWorkout(session, page: page, at: start)
        var isOnTime = false
        if let elapsed = session.restElapsed() {
            let end = Date.now.addingTimeInterval(session.restLength - elapsed)
            do { try await Task.sleep(for: .seconds(end.timeIntervalSinceNow)) } catch { return }
            // The phone may have been asleep past the end. A buzz would come too late then.
            isOnTime = Date.now.timeIntervalSince(end) < 1
        }
        session.stopRest()
        session.modelContext?.saveNow()
        guard isOnTime else { return }

        if UIApplication.shared.applicationState == .active {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            RestAlert.cancel()
        } else {
            // On its own, because ending the rest also cancels this task.
            Task { if await LiveActivity.announceRestEnd(of: resting) { RestAlert.cancel() } }
        }
    }
}

/// The notification for when Superset is asleep. Normally nobody sees it.
struct RestAlert: Equatable {
    let end: Date
    /// The exercise to go on with.
    let next: String?

    /// nil when there's no rest running.
    init?(_ session: Session) {
        guard let end = session.restEnd else { return nil }
        self.end = end
        next = session.goingOnWith?.exercise?.name
    }

    private static let id = "rest"
    /// How long the Live Activity gets to go first.
    private static let headStart: TimeInterval = 2

    static func cancel() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    /// Replaces the alert that was planned before. nil only takes it back.
    fileprivate static func schedule(_ alert: RestAlert?) async {
        cancel()
        guard let alert, alert.end > .now else { return }

        // iOS only shows its question the first time; after that it returns the answer.
        let center = UNUserNotificationCenter.current()
        let isAllowed = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        // Answering takes a while. The rest may be over, or another one started.
        let remaining = alert.end.timeIntervalSinceNow
        guard isAllowed, !Task.isCancelled, remaining > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = "Rest is over"
        if let next = alert.next { content.body = "Next: \(next)" }
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: remaining + headStart, repeats: false)
        // Without the alert the timer still works, so a failure isn't worth interrupting for.
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
