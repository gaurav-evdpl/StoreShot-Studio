import SwiftUI

// MARK: - StoreShot Studio App Main Entry Point

struct AppRootHostView: View {
    @Environment(\.appEnvironment) private var env
    @Environment(\.scenePhase) private var scenePhase
    @State private var isShowingLaunch = true
    
    var body: some View {
        ZStack {
            AppTabView()
            
            if isShowingLaunch {
                LaunchScreenView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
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
                .preferredColorScheme(.dark)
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
                .preferredColorScheme(.dark)
        }
    }
}
#endif
