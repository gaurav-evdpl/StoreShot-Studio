import XCTest
@testable import StoreShotStudio

final class Phase7ExportEngineTests: XCTestCase {
    var tempDirectory: URL!
    var fileStore: ProjectFileStore!
    var exporter: MultiPageExporter!
    
    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        fileStore = ProjectFileStore(baseDirectory: tempDirectory)
        exporter = MultiPageExporter(fileStore: fileStore)
    }
    
    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        super.tearDown()
    }
    
    @MainActor
    func testMultiPageExporterPNGGeneration() async throws {
        let projectId = UUID()
        let project = StoreProject(
            id: projectId,
            name: "Multi-Page Export Test",
            platform: .appStore,
            preset: .iphone15Pro,
            pages: [
                ScreenshotPage(pageName: "Main View", orderIndex: 0, background: BackgroundDefinition(style: .solid, primaryColorHex: "#6c5ce7")),
                ScreenshotPage(pageName: "Details View", orderIndex: 1, background: BackgroundDefinition(style: .solid, primaryColorHex: "#00d2ff")),
                ScreenshotPage(pageName: "Final View", orderIndex: 2, background: BackgroundDefinition(style: .solid, primaryColorHex: "#13121b"))
            ]
        )
        
        let batchResult = try await exporter.exportProject(project, format: .png)
        
        XCTAssertEqual(batchResult.pageCount, 3)
        XCTAssertEqual(batchResult.exportedURLs.count, 3)
        XCTAssertEqual(batchResult.format, .png)
        XCTAssertGreaterThan(batchResult.totalFileSizeBytes, 200)
        
        for fileURL in batchResult.exportedURLs {
            XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
            XCTAssertTrue(fileURL.pathExtension.lowercased() == "png")
        }
    }

    @MainActor
    func testMultiPageExporterJPEGGenerationPreservesSelectedFormat() async throws {
        let project = StoreProject(
            id: UUID(),
            name: "JPEG Export Test",
            platform: .appStore,
            preset: .iphone15Pro,
            pages: [
                ScreenshotPage(
                    pageName: "JPEG Page",
                    orderIndex: 0,
                    background: BackgroundDefinition(
                        style: .solid,
                        primaryColorHex: "#6c5ce7"
                    )
                )
            ]
        )

        let batchResult = try await exporter.exportProject(project, format: .jpeg)

        XCTAssertEqual(batchResult.pageCount, 1)
        XCTAssertEqual(batchResult.exportedURLs.count, 1)
        XCTAssertEqual(batchResult.format, .jpeg)
        XCTAssertEqual(batchResult.exportedURLs[0].pathExtension.lowercased(), "jpg")
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: batchResult.exportedURLs[0].path)
        )
    }

    @MainActor
    func testExporterHonorsSelectedPagesAndFilenameNumberingOption() async throws {
        let firstPage = ScreenshotPage(pageName: "Home", orderIndex: 0)
        let selectedPage = ScreenshotPage(pageName: "Feature Details", orderIndex: 1)
        let lastPage = ScreenshotPage(pageName: "Profile", orderIndex: 2)
        let project = StoreProject(
            id: UUID(),
            name: "Selected Pages Test",
            platform: .appStore,
            preset: .iphone15Pro,
            pages: [firstPage, selectedPage, lastPage]
        )

        let batchResult = try await exporter.exportProject(
            project,
            format: .png,
            pageIDs: [selectedPage.id],
            numberFilesAutomatically: false
        )

        XCTAssertEqual(batchResult.pageCount, 1)
        XCTAssertEqual(batchResult.exportedURLs.count, 1)
        XCTAssertEqual(
            batchResult.exportedURLs[0].lastPathComponent,
            "Feature_Details.png"
        )
    }

    @MainActor
    func testExportedProjectContentPersistsForRecentProjectReopen() async throws {
        let environment = AppEnvironment(
            projectFileStore: fileStore
        )
        let page = ScreenshotPage(
            pageName: "Saved Export Page",
            orderIndex: 0,
            background: BackgroundDefinition(
                style: .solid,
                primaryColorHex: "#6C5CE7"
            ),
            elements: [
                CanvasElement(
                    name: "Saved Headline",
                    elementType: .text,
                    textContent: "This project should reopen"
                )
            ]
        )
        let project = StoreProject(
            name: "Recent Exported Project",
            pages: [page]
        )

        XCTAssertTrue(environment.addProject(project))
        let result = try await exporter.exportProject(project, format: .png)
        environment.persistProject(project)

        let relaunchedEnvironment = AppEnvironment(
            projectFileStore: fileStore
        )
        let reopenedProject = try XCTUnwrap(
            relaunchedEnvironment.projects.first(where: { $0.id == project.id })
        )

        XCTAssertEqual(reopenedProject.name, project.name)
        XCTAssertEqual(reopenedProject.pages.first?.id, page.id)
        XCTAssertEqual(
            reopenedProject.pages.first?.elements.first?.textContent,
            "This project should reopen"
        )
        XCTAssertEqual(result.pageCount, 1)
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: result.exportedURLs[0].path
            )
        )
    }

    func testRenderFormatPreferenceMapping() {
        XCTAssertEqual(RenderFormat(preferenceValue: "PNG"), .png)
        XCTAssertEqual(RenderFormat(preferenceValue: "PNG (Lossless)"), .png)
        XCTAssertEqual(RenderFormat(preferenceValue: "JPEG"), .jpeg)
        XCTAssertEqual(RenderFormat(preferenceValue: "JPEG (High Quality)"), .jpeg)
    }

    @MainActor
    func testConfettiAnimationLoadsFromResourceBundle() {
        let isAvailable = ExportConfettiView.hasBundledAnimation
        XCTAssertTrue(isAvailable)
    }

    @MainActor
    func testSuccessAnimationLoadsFromResourceBundle() {
        let isAvailable = ExportConfettiView.hasBundledSuccessAnimation
        XCTAssertTrue(isAvailable)
    }

    @MainActor
    func testExportCompleteBadgeAnimationLoadsFromResourceBundle() {
        let isAvailable = ExportSuccessView.hasBundledBadgeAnimation
        XCTAssertTrue(isAvailable)
    }

    func testSimulatorAnimationsUseMainThreadRenderer() {
        #if targetEnvironment(simulator)
        XCTAssertEqual(
            StoreShotResourceBundle.animationConfiguration.renderingEngine,
            .mainThread
        )
        #endif
    }
}
