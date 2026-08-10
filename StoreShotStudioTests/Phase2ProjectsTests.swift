import XCTest
@testable import StoreShotStudio

final class Phase2ProjectsTests: XCTestCase {
    var tempDirectory: URL!
    var fileStore: ProjectFileStore!
    
    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        fileStore = ProjectFileStore(baseDirectory: tempDirectory)
    }
    
    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        super.tearDown()
    }
    
    func testProjectFileStoreAtomicSaveAndLoad() throws {
        let projectId = UUID()
        let project = StoreProject(
            id: projectId,
            name: "Test Atomic Project",
            platform: .appStore,
            preset: .iphone15Pro,
            pages: [
                ScreenshotPage(
                    pageName: "Main",
                    orderIndex: 0,
                    elements: [
                        CanvasElement(name: "Heading", elementType: .text, textContent: "Hello World")
                    ]
                )
            ]
        )
        
        // 1. Atomic Save
        try fileStore.saveProjectAtomic(project)
        
        // 2. Verify subdirectories created
        let projDir = fileStore.projectDirectory(for: projectId)
        XCTAssertTrue(FileManager.default.fileExists(atPath: projDir.appendingPathComponent("project.json").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: projDir.appendingPathComponent("originals").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: projDir.appendingPathComponent("working").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: projDir.appendingPathComponent("thumbnails").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: projDir.appendingPathComponent("exports").path))
        
        // 3. Load Project
        let loadedProject = try fileStore.loadProject(for: projectId)
        XCTAssertEqual(loadedProject.id, project.id)
        XCTAssertEqual(loadedProject.name, project.name)
        XCTAssertEqual(loadedProject.pages.count, 1)
        XCTAssertEqual(loadedProject.pages[0].pageName, "Main")
        XCTAssertEqual(loadedProject.pages[0].elements.count, 1)
        XCTAssertEqual(loadedProject.pages[0].elements[0].textContent, "Hello World")
    }
    
    func testProjectFileStoreRelativePathHandling() {
        let projectId = UUID()
        let projDir = fileStore.projectDirectory(for: projectId)
        let imageURL = projDir.appendingPathComponent("originals/screenshot1.png")
        
        let relative = fileStore.relativePath(for: imageURL)
        XCTAssertEqual(relative, "\(projectId.uuidString)/originals/screenshot1.png")
        
        let reconstructedURL = fileStore.absoluteURL(for: relative)
        XCTAssertEqual(reconstructedURL.path, imageURL.path)
    }
    
    @MainActor
    func testProjectDuplicationAndUUIDReplacement() {
        let env = AppEnvironment(
            projectFileStore: fileStore
        )
        let original = StoreProject(
            name: "Original Proj",
            platform: .appStore,
            preset: .iphone15Pro,
            pages: [
                ScreenshotPage(
                    pageName: "Page 1",
                    orderIndex: 0,
                    elements: [
                        CanvasElement(name: "Element 1", elementType: .screenshot)
                    ]
                )
            ]
        )
        
        _ = env.addProject(original)
        env.duplicateProject(original)
        
        XCTAssertEqual(env.projects.count, 2)
        let duplicate = env.projects[0]
        
        XCTAssertNotEqual(duplicate.id, original.id)
        XCTAssertEqual(duplicate.name, "Original Proj Copy")
        XCTAssertEqual(duplicate.pages.count, 1)
        XCTAssertNotEqual(duplicate.pages[0].id, original.pages[0].id)
        XCTAssertEqual(duplicate.pages[0].elements.count, 1)
        XCTAssertNotEqual(duplicate.pages[0].elements[0].id, original.pages[0].elements[0].id)
    }

    @MainActor
    func testEnvironmentRestoresEditedProjectAndRejectsDuplicateNames() {
        let firstEnvironment = AppEnvironment(
            projectFileStore: fileStore
        )

        guard var project = firstEnvironment.createProject(
            name: "Launch Screens",
            platform: .appStore,
            preset: .iphone15Pro
        ) else {
            XCTFail("Expected the initial project to be created")
            return
        }

        project.pages[0].background = .purpleCyanGradient
        project.pages[0].elements = [
            CanvasElement(
                name: "Persisted Headline",
                elementType: .text,
                textContent: "Visible after relaunch"
            )
        ]
        project.updatedDate = Date()
        firstEnvironment.updateProject(project)

        let relaunchedEnvironment = AppEnvironment(
            projectFileStore: fileStore
        )

        XCTAssertEqual(relaunchedEnvironment.projects.count, 1)
        let restoredProject = relaunchedEnvironment.projects[0]
        XCTAssertEqual(restoredProject.id, project.id)
        XCTAssertEqual(restoredProject.pages.count, 1)
        XCTAssertEqual(restoredProject.pages[0].background, .purpleCyanGradient)
        XCTAssertEqual(restoredProject.pages[0].elements.count, 1)
        XCTAssertEqual(
            restoredProject.pages[0].elements[0].textContent,
            "Visible after relaunch"
        )

        let duplicate = relaunchedEnvironment.createProject(
            name: "  launch   screens ",
            platform: .appStore,
            preset: .iphone15Pro
        )
        XCTAssertNil(duplicate)
        XCTAssertEqual(relaunchedEnvironment.projects.count, 1)
    }

    @MainActor
    func testAvailableProjectNameAddsSequentialSuffixes() {
        let environment = AppEnvironment(
            projectFileStore: fileStore
        )
        _ = environment.addProject(StoreProject(name: "My App Screenshots"))
        _ = environment.addProject(StoreProject(name: "My App Screenshots 1"))
        _ = environment.addProject(StoreProject(name: "my app screenshots 2"))

        XCTAssertEqual(
            environment.availableProjectName(for: "My App Screenshots"),
            "My App Screenshots 3"
        )
        XCTAssertEqual(
            environment.availableProjectName(for: "  New   Project  "),
            "New Project"
        )
    }

    @MainActor
    func testManualDuplicateNameStillFailsValidation() {
        let environment = AppEnvironment(
            projectFileStore: fileStore
        )
        _ = environment.createProject(
            name: "My App Screenshots",
            platform: .appStore,
            preset: .iphone15Pro
        )

        let duplicate = environment.createProject(
            name: "  MY APP SCREENSHOTS ",
            platform: .appStore,
            preset: .iphone15Pro
        )

        XCTAssertNil(duplicate)
        XCTAssertTrue(environment.projectNameExists("my app screenshots"))
    }

    @MainActor
    func testLegacyInjectedSamplesAreExcludedFromRecentProjects() throws {
        let legacySample = StoreProject(
            name: "Finance App Launch",
            pages: [
                ScreenshotPage(pageName: "Main Dashboard", orderIndex: 0),
                ScreenshotPage(pageName: "Live Tracking", orderIndex: 1),
                ScreenshotPage(pageName: "Progress Charts", orderIndex: 2)
            ]
        )
        let userProjectWithSimilarName = StoreProject(
            name: "Finance App Launch",
            pages: [
                ScreenshotPage(pageName: "My Custom Page", orderIndex: 0)
            ]
        )
        try fileStore.saveProjectAtomic(legacySample)
        try fileStore.saveProjectAtomic(userProjectWithSimilarName)

        let environment = AppEnvironment(projectFileStore: fileStore)

        XCTAssertFalse(
            environment.projects.contains(where: { $0.id == legacySample.id })
        )
        XCTAssertTrue(
            environment.projects.contains(
                where: { $0.id == userProjectWithSimilarName.id }
            )
        )
    }
    
    func testProjectFileStoreSafeDeletion() throws {
        let projectId = UUID()
        let project = StoreProject(id: projectId, name: "To Be Deleted")
        try fileStore.saveProjectAtomic(project)
        
        let projDir = fileStore.projectDirectory(for: projectId)
        XCTAssertTrue(FileManager.default.fileExists(atPath: projDir.path))
        
        try fileStore.deleteProjectDirectory(for: projectId)
        XCTAssertFalse(FileManager.default.fileExists(atPath: projDir.path))
    }

    func testTotalStorageUsageUsesActualProjectFiles() throws {
        let projectId = UUID()
        try fileStore.prepareProjectDirectories(for: projectId)
        let exportURL = fileStore
            .projectDirectory(for: projectId)
            .appendingPathComponent("exports/test.png")
        try Data(repeating: 0xAB, count: 2_048).write(to: exportURL)

        XCTAssertGreaterThanOrEqual(fileStore.calculateTotalStorageSize(), 2_048)
    }

    @MainActor
    func testDeferredEditIsFlushedOnceAndOnlyOnce() throws {
        let environment = AppEnvironment(projectFileStore: fileStore)
        guard let project = environment.createProject(
            name: "Dirty Tracking",
            platform: .appStore,
            preset: .iphone15Pro
        ) else {
            return XCTFail("Project creation failed")
        }

        // A fresh save leaves nothing pending.
        XCTAssertFalse(environment.hasUnsavedChanges)

        // The editor's debounced autosave path defers the write.
        var edited = project
        edited.name = "Dirty Tracking Edited"
        environment.updateProject(edited, persist: false)
        XCTAssertTrue(environment.hasUnsavedChanges)

        // Backgrounding flushes it, and the change actually reaches disk.
        environment.persistAllProjects()
        XCTAssertFalse(environment.hasUnsavedChanges)

        let reloaded = AppEnvironment(projectFileStore: fileStore)
        XCTAssertEqual(reloaded.projects.first?.name, "Dirty Tracking Edited")
        XCTAssertFalse(reloaded.hasUnsavedChanges)
    }

    @MainActor
    func testDeletedProjectIsNotResurrectedByLaterFlush() throws {
        let environment = AppEnvironment(projectFileStore: fileStore)
        guard let project = environment.createProject(
            name: "Doomed",
            platform: .appStore,
            preset: .iphone15Pro
        ) else {
            return XCTFail("Project creation failed")
        }

        var edited = project
        edited.name = "Doomed Edited"
        environment.updateProject(edited, persist: false)
        environment.deleteProject(edited)

        environment.persistAllProjects()

        let reloaded = AppEnvironment(projectFileStore: fileStore)
        XCTAssertTrue(reloaded.projects.isEmpty)
    }
}
