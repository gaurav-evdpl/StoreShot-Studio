import SwiftUI

// MARK: - StoreShot Studio App Main Entry Point hello

struct AppRootHostView: View {
    @Environment(\.appEnvironment) private var env
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppPreferenceKeys.appearancePreference)
    private var appearanceRaw = AppearancePreference.dark.rawValue
    @State private var isShowingLaunch = true

    private var appearance: AppearancePreference {
        AppearancePreference(rawValue: appearanceRaw) ?? .dark
    }

    var body: some View {
        ZStack {
            AppTabView()

            if isShowingLaunch {
                LaunchScreenView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        // Applied here rather than on the scene so changing the setting takes effect immediately.
        // `.system` resolves to nil, which hands control back to the device appearance.
        .preferredColorScheme(appearance.colorScheme)
        .task {
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation(.easeInOut(duration: 0.6)) {
                isShowingLaunch = false
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                env.persistAllProjects()
            }
        }
    }
}

#if os(iOS)
@main
struct StoreShotStudioApp: App {
    @UIApplicationDelegateAdaptor(NotificationAppDelegate.self)
    private var notificationAppDelegate
    @State private var environment = AppEnvironment()
    
    var body: some Scene {
        WindowGroup {
            AppRootHostView()
                .environment(\.appEnvironment, environment)
        }
    }
}
#else
struct StoreShotStudioApp: App {
    @State private var environment = AppEnvironment()
    
    var body: some Scene {
        WindowGroup {
            AppRootHostView()
                .environment(\.appEnvironment, environment)
        }
    }
}
#endif
