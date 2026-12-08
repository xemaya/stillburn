import Foundation
import UserNotifications

public extension Notification.Name {
    /// The keeper opened an evening reminder: the book turns to the Compass.
    static let stillburnOpenCompass = Notification.Name("stillburn.openCompass")
}

/// Lays the evening reminders out with the system, and answers when one is
/// opened. All of it is local: nothing is pushed from anywhere.
///
/// The system's notification centre exists only inside an app bundle, so in
/// tests and in the snapshot tool every call here quietly does nothing.
public final class EveningReminder: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    public static let shared = EveningReminder()

    private var center: UNUserNotificationCenter? {
        Bundle.main.bundleIdentifier == nil ? nil : UNUserNotificationCenter.current()
    }

    /// Call once, as the app starts, so a reminder opened from a cold start is heard.
    public func install() { center?.delegate = self }

    /// Asks for permission the first time; afterwards returns what was decided.
    public func authorize() async -> Bool {
        guard let center else { return false }
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        default: return (try? await center.requestAuthorization(options: [.alert])) ?? false
        }
    }

    /// Replace every pending reminder with the ones `store` calls for now.
    @MainActor public func reschedule(for store: AppStore) async {
        let notes = store.eveningNotes()
        guard let center else { return }
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.hasPrefix(EveningNote.idPrefix) })
        guard !notes.isEmpty else { return }
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: break
        default: return
        }
        let calendar = store.calendar
        for note in notes {
            let content = UNMutableNotificationContent()
            content.title = note.title
            content.body = note.body
            // A banner and no sound: a word in the evening, not an alarm.
            let when = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: note.fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: note.id, content: content, trigger: trigger))
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                       withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.notification.request.identifier.hasPrefix(EveningNote.idPrefix) {
            DispatchQueue.main.async { NotificationCenter.default.post(name: .stillburnOpenCompass, object: nil) }
        }
        completionHandler()
    }

    /// The book is already open in front of them: say nothing.
    public func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                       withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([])
    }
}
