import Foundation
import UserNotifications

enum ReminderKind: String, CaseIterable, Identifiable {
    case morning
    case gym
    case goals

    var id: String { rawValue }
    var notificationID: String { "glut-reminder-\(rawValue)" }

    var time: DateComponents {
        switch self {
        case .morning: DateComponents(hour: 8, minute: 0)
        case .gym: DateComponents(hour: 17, minute: 0)
        case .goals: DateComponents(hour: 20, minute: 0)
        }
    }

    var title: String {
        switch self {
        case .morning: "Guten Morgen!"
        case .gym: "Zeit fürs Gym"
        case .goals: "Deine Tagesziele"
        }
    }

    var message: String {
        switch self {
        case .morning: "Du schaffst das heute – Schritt für Schritt."
        case .gym: "Dein Training wartet. Auch eine kurze Einheit zählt."
        case .goals: "Wie sieht’s aus? Vielleicht schaffst du heute noch ein Ziel."
        }
    }

    static func setEnabled(_ kind: ReminderKind, enabled: Bool) async throws {
        let center = UNUserNotificationCenter.current()
        guard enabled else {
            center.removePendingNotificationRequests(withIdentifiers: [kind.notificationID])
            return
        }

        let settings = await center.notificationSettings()
        let authorized: Bool
        if settings.authorizationStatus == .notDetermined {
            authorized = try await center.requestAuthorization(options: [.alert, .sound])
        } else {
            authorized = settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
                || settings.authorizationStatus == .ephemeral
        }

        guard authorized else {
            throw NSError(
                domain: "GlutNotifications",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Mitteilungen sind für Glut deaktiviert. Erlaube sie in den iPhone-Einstellungen."]
            )
        }

        let content = UNMutableNotificationContent()
        content.title = kind.title
        content.body = kind.message
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: kind.time, repeats: true)
        let request = UNNotificationRequest(
            identifier: kind.notificationID,
            content: content,
            trigger: trigger
        )

        try await center.add(request)
    }
}
