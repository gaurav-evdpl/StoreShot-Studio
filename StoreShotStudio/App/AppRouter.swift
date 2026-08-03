import SwiftUI
import Observation

public struct EditorProjectRoute: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let projectID: UUID

    public init(id: UUID = UUID(), projectID: UUID) {
        self.id = id
        self.projectID = projectID
    }
}

// MARK: - App Navigation Router

@Observable
@MainActor
public final class AppRouter {
    /// Active main navigation tab
    public var selectedTab: AppTab = .projects
    
    /// Lightweight route for the active editor. Project data is resolved by UUID
    /// from AppEnvironment when the destination is presented.
    public var activeEditorRoute: EditorProjectRoute? = nil
    
    /// Modal sheet destination driven by item selection
    public var presentedSheet: AppDestination? = nil
    
    /// Inline alert or confirmation state
    public var presentedAlertMessage: String? = nil
    
    public init() {}
    
    public func navigateToTab(_ tab: AppTab) {
        selectedTab = tab
    }
    
    public func openEditor(for project: StoreProject) {
        activeEditorRoute = EditorProjectRoute(projectID: project.id)
    }
    
    public func closeEditor() {
        activeEditorRoute = nil
    }
    
    public func presentSheet(_ destination: AppDestination) {
        presentedSheet = destination
    }
    
    public func dismissSheet() {
        presentedSheet = nil
    }

    public func returnToProjectsHome() {
        presentedSheet = nil
        activeEditorRoute = nil
        selectedTab = .projects
    }
}
