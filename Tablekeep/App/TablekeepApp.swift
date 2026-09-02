import SwiftUI
import SwiftData
import UserNotifications

@main
struct TablekeepApp: App {
    private let persistence: PersistenceController
    @State private var settings = AppSettings.shared
    @State private var timers = TimerManager.shared

    init() {
        persistence = PersistenceController()
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        NotificationDelegate.configure()
    }

    var body: some Scene {
        WindowGroup {
            AppShellView(startupMessage: persistence.startupMessage)
                .environment(settings)
                .environment(timers)
                .tablekeepStyle()
        }
        .modelContainer(persistence.container)
    }
}

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    static let timerCategory = "TABLEKEEP_TIMER"
    static let stopTimerAction = "TABLEKEEP_STOP_TIMER"
    static let timerIDKey = "tablekeep.timerID"

    static func configure() {
        let stop = UNNotificationAction(identifier: stopTimerAction, title: "Stop Timer", options: [.destructive])
        let category = UNNotificationCategory(identifier: timerCategory, actions: [stop], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        if notification.request.content.categoryIdentifier == Self.timerCategory,
           let raw = notification.request.content.userInfo[Self.timerIDKey] as? String,
           let id = UUID(uuidString: raw) {
            Task { @MainActor in TimerManager.shared.ring(id) }
            completionHandler([.banner])
        } else {
            completionHandler([.banner, .sound])
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        defer { completionHandler() }
        guard response.actionIdentifier == Self.stopTimerAction,
              let raw = response.notification.request.content.userInfo[Self.timerIDKey] as? String,
              let id = UUID(uuidString: raw) else { return }
        Task { @MainActor in TimerManager.shared.cancel(id) }
    }
}
