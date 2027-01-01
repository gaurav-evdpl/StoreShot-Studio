import SwiftUI

// MARK: - App Main Tab Navigation Shell

public struct AppTabView: View {
    @Environment(\.appEnvironment) private var env
    @State private var isKeyboardVisible = false
    
    public init() {}
    
    public var body: some View {
        @Bindable var router = env.router
        
        // A real container, not a Group: Group copies the modifiers onto each
        // screen, which rebuilds the tab bar on every switch and stops it animating.
        ZStack {
            switch router.selectedTab {
            case .projects:
                ProjectsHomeView()
            case .templates:
                TemplateGalleryView()
            case .settings:
                SettingsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if router.activeEditorRoute == nil && !isKeyboardVisible {
                GlassTabBar(selectedTab: $router.selectedTab)
                    .offset(y: 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) {
                isKeyboardVisible = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.2)) {
                isKeyboardVisible = false
            }
        }
        // Full-screen Editor Workspace Presentation
        .fullScreenCover(item: $router.activeEditorRoute) { route in
            EditorDestinationHost(route: route)
        }
        #else
        .sheet(item: $router.activeEditorRoute) { route in
            EditorDestinationHost(route: route)
        }
        #endif
        // Modal Sheet Destination Driver
        .sheet(item: $router.presentedSheet) { destination in
            SheetDestinationHost(destination: destination)
        }
        #if os(iOS)
        .onReceive(QuickActionService.shared.$actionToPerform) { action in
            guard let action = action else { return }
            switch action {
            case .createProject:
                // Dismiss any existing sheets before showing the create project sheet
                router.presentedSheet = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    router.presentedSheet = .createProject
                }
            case .browseTemplates:
                router.presentedSheet = nil
                router.selectedTab = .templates
            }
            // Reset action so it doesn't re-trigger
            QuickActionService.shared.actionToPerform = nil
        }
        #endif
    }
}

private struct EditorDestinationHost: View {
    @Environment(\.appEnvironment) private var env
    let route: EditorProjectRoute

    var body: some View {
        if let project = env.projects.first(
            where: { $0.id == route.projectID }
        ) {
            EditorWorkspaceView(project: project)
                .id(route.id)
        } else {
            ContentUnavailableView(
                "Project Not Found",
                systemImage: "folder.badge.questionmark",
                description: Text(
                    "This project is no longer available in Recent Projects."
                )
            )
            .task {
                env.router.closeEditor()
            }
        }
    }
}

// MARK: - Sheet Destination Host

private struct SheetDestinationHost: View {
    let destination: AppDestination

    #if os(iOS)
    private var presentationDetents: Set<PresentationDetent> {
        switch destination {
        case .projectDetails, .exportSettings:
            return [.large]
        default:
            return [.medium, .large]
        }
    }
    #endif
    
    var body: some View {
        Group {
            switch destination {
            case .createProject:
                CreateProjectView()
                
            case .projectDetails(let project):
                ProjectDetailsView(project: project)
                
            case .exportSettings(let project):
                ExportSettingsView(project: project)
                
            case .exportSuccess:
                ExportSuccessView()
                
            case .templatePreview(let templateName):
                if let tmpl = TemplateRepository().template(named: templateName) {
                    TemplatePreviewView(template: tmpl)
                } else if let fallback = TemplateRepository().allTemplates().first {
                    TemplatePreviewView(template: fallback)
                }
                
            case .screenshotImport(let project):
                ScreenshotImportView(project: project)
            }
        }
        .background(DesignTokens.Colors.background)
        #if os(iOS)
        .presentationDetents(presentationDetents)
        #endif
    }
}
