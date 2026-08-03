import SwiftUI

// MARK: - App Main Tab Navigation Shell

public struct AppTabView: View {
    @Environment(\.appEnvironment) private var env
    
    public init() {}
    
    public var body: some View {
        @Bindable var router = env.router
        
        Group {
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
            if router.activeEditorRoute == nil {
                GlassTabBar(selectedTab: $router.selectedTab)
                    .offset(y: 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        #if os(iOS)
        // Full-screen Editor Workspace Presentation
        .fullScreenCover(item: Binding(
            get: { router.activeEditorRoute },
            set: { router.activeEditorRoute = $0 }
        )) { route in
            EditorDestinationHost(route: route)
        }
        #else
        .sheet(item: Binding(
            get: { router.activeEditorRoute },
            set: { router.activeEditorRoute = $0 }
        )) { route in
            EditorDestinationHost(route: route)
        }
        #endif
        // Modal Sheet Destination Driver
        .sheet(item: $router.presentedSheet) { destination in
            SheetDestinationHost(destination: destination)
        }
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
