import XCTest
@testable import StoreShotStudio

final class Phase1DesignSystemTests: XCTestCase {
    
    @MainActor
    func testDesignTokensInitialization() {
        // Verify spacing tokens
        XCTAssertEqual(DesignTokens.Spacing.xs, 4)
        XCTAssertEqual(DesignTokens.Spacing.sm, 8)
        XCTAssertEqual(DesignTokens.Spacing.gutter, 12)
        XCTAssertEqual(DesignTokens.Spacing.md, 16)
        XCTAssertEqual(DesignTokens.Spacing.lg, 24)
        XCTAssertEqual(DesignTokens.Spacing.xl, 32)
        
        // Verify radii tokens
        XCTAssertEqual(DesignTokens.Radii.sm, 4)
        XCTAssertEqual(DesignTokens.Radii.md, 8)
        XCTAssertEqual(DesignTokens.Radii.lg, 12)
        XCTAssertEqual(DesignTokens.Radii.xl, 16)
        XCTAssertEqual(DesignTokens.Radii.xl2, 24)
        XCTAssertEqual(DesignTokens.Radii.full, 9999)
    }
    
    @MainActor
    func testAppRouterStateTransitions() {
        let router = AppRouter()
        
        // Default state
        XCTAssertEqual(router.selectedTab, .projects)
        XCTAssertNil(router.activeEditorRoute)
        XCTAssertNil(router.presentedSheet)
        
        // Navigate tab
        router.navigateToTab(.templates)
        XCTAssertEqual(router.selectedTab, .templates)
        
        // Present sheet
        router.presentSheet(.createProject)
        XCTAssertEqual(router.presentedSheet, .createProject)
        
        // Dismiss sheet
        router.dismissSheet()
        XCTAssertNil(router.presentedSheet)
        
        // Open Editor
        let testProject = StoreProject(name: "Test Project")
        router.openEditor(for: testProject)
        XCTAssertEqual(router.activeEditorRoute?.projectID, testProject.id)
        let firstPresentationID = router.activeEditorRoute?.id

        // Reopening must replace the previous editor selection by stable ID.
        router.closeEditor()
        let nextProject = StoreProject(name: "Next Project")
        router.openEditor(for: nextProject)
        XCTAssertEqual(router.activeEditorRoute?.projectID, nextProject.id)
        XCTAssertNotEqual(
            router.activeEditorRoute?.projectID,
            testProject.id
        )
        XCTAssertNotEqual(router.activeEditorRoute?.id, firstPresentationID)

        // Completing export returns to Projects and closes every presentation.
        router.presentSheet(.exportSettings(project: testProject))
        router.returnToProjectsHome()
        XCTAssertEqual(router.selectedTab, .projects)
        XCTAssertNil(router.activeEditorRoute)
        XCTAssertNil(router.presentedSheet)
    }
    
    @MainActor
    func testAppEnvironmentProjectManagement() {
        let tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDirectory) }

        let env = AppEnvironment(
            projectFileStore: ProjectFileStore(baseDirectory: tempDirectory)
        )
        
        // A new user starts without synthetic/template projects in Recents.
        XCTAssertTrue(env.projects.isEmpty)
        let initialCount = env.projects.count
        
        // Create project
        guard let newProj = env.createProject(
            name: "New Test Proj",
            platform: .appStore,
            preset: .iphone15Pro
        ) else {
            XCTFail("Expected a uniquely named project to be created")
            return
        }
        XCTAssertEqual(env.projects.count, initialCount + 1)
        XCTAssertEqual(env.projects.first?.name, "New Test Proj")
        
        // Duplicate project
        env.duplicateProject(newProj)
        XCTAssertEqual(env.projects.count, initialCount + 2)
        XCTAssertTrue(env.projects.first?.name.contains("Copy") ?? false)
        
        // Rename project
        env.renameProject(newProj, newName: "Renamed Proj")
        XCTAssertNotNil(env.projects.first(where: { $0.name == "Renamed Proj" }))
        
        // Delete project
        env.deleteProject(newProj)
        XCTAssertNil(env.projects.first(where: { $0.id == newProj.id }))
    }
}
