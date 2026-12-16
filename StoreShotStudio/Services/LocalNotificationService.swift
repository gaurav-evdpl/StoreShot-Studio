import Foundation
import Combine

#if os(iOS)
import UIKit
import UserNotifications

final class NotificationAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        
        Task { @MainActor in
            QuickActionService.shared.updateShortcutItems()
        }
        
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if let shortcutItem = options.shortcutItem {
            if let action = QuickActionService.QuickAction(rawValue: shortcutItem.type) {
                Task { @MainActor in
                    QuickActionService.shared.actionToPerform = action
                }
            }
        }
        
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        if connectingSceneSession.role == .windowApplication {
            configuration.delegateClass = QuickActionSceneDelegate.self
        }
        return configuration
    }

    // `nonisolated` is required under the Swift 6 language mode: UserNotifications calls this
    // delegate method from a non-main context, and neither `UNUserNotificationCenter` nor
    // `UNNotification` is `Sendable`, so they cannot cross into a main-actor-isolated body.
    // Nothing here touches main-actor state, so opting out of isolation is safe.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
#endif

@MainActor
public struct LocalNotificationService {
    public init() {}

    /// Presents a local confirmation after Photos has accepted every exported image.
    /// Notification permission is requested lazily so users are only prompted when
    /// they use a feature that benefits from notifications.
    public func notifyPhotosSaved(count: Int) async {
        guard count > 0 else { return }

        #if os(iOS)
        let center = UNUserNotificationCenter.current()
        guard await canSendNotifications(using: center) else { return }

        let content = UNMutableNotificationContent()
        content.title = "Photos Saved Successfully"
        content.body = count == 1
            ? "Your photo was saved to Photos."
            : "\(count) photos were saved to Photos."
        content.sound = .default
        content.interruptionLevel = .active

        let request = UNNotificationRequest(
            identifier: "photos-saved-\(UUID().uuidString)",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(
                timeInterval: 0.5,
                repeats: false
            )
        )
        try? await center.add(request)
        #endif
    }

    #if os(iOS)
    private func canSendNotifications(
        using center: UNUserNotificationCenter
    ) async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) == true
        case .denied:
            return false
        @unknown default:
            return false
        }
    }
    #endif
}

// MARK: - Quick Action Service

#if os(iOS)
@MainActor
public final class QuickActionService: ObservableObject {
    public static let shared = QuickActionService()
    
    @Published public var actionToPerform: QuickAction?
    
    public enum QuickAction: String {
        case createProject = "com.storeshot.createProject"
        case browseTemplates = "com.storeshot.browseTemplates"
    }
    
    private init() {}
    
    public func updateShortcutItems() {
        let createProject = UIApplicationShortcutItem(
            type: QuickAction.createProject.rawValue,
            localizedTitle: "Create New Project",
            localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(systemImageName: "plus.circle"),
            userInfo: nil
        )
        
        let browseTemplates = UIApplicationShortcutItem(
            type: QuickAction.browseTemplates.rawValue,
            localizedTitle: "Browse Templates",
            localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(systemImageName: "photo.on.rectangle"),
            userInfo: nil
        )
        
        UIApplication.shared.shortcutItems = [createProject, browseTemplates]
    }
}

// MARK: - Scene Delegate for Quick Actions

class QuickActionSceneDelegate: UIResponder, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        if let action = QuickActionService.QuickAction(rawValue: shortcutItem.type) {
            Task { @MainActor in
                QuickActionService.shared.actionToPerform = action
            }
            completionHandler(true)
        } else {
            completionHandler(false)
        }
    }
}
#endif
