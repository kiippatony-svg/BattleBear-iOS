import SwiftUI
import UserNotifications

@main struct BattleBearApp: App {
    @StateObject private var store = AppStore()
    @Environment(\.scenePhase) private var phase
    @UIApplicationDelegateAdaptor(NotificationDelegate.self) var delegate
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store).preferredColorScheme(.dark)
                .onAppear { delegate.store = store; store.playMusic(active: true) }
                .onChange(of: phase) { _, value in
                    store.playMusic(active: value == .active)
                    if value == .active { store.refresh() }
                }
        }
    }
}

final class NotificationDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    weak var store: AppStore?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self; return true
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let timestamp = response.notification.request.content.userInfo["reportTimestamp"] as? String
        Task { @MainActor in self.store?.refresh(); self.store?.openReportTimestamp = timestamp }
        completionHandler()
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) { completionHandler([.banner, .sound]) }
}
