import ImageIO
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

    /// Random pixels are the hardest image to compress, so these cover the worst case.
    func testLargestCanvasFitsLimitWithoutResizing() throws {
        let preset = CanvasPreset.ipadPro13
        let image = try makeNoiseImage(width: preset.pixelWidth, height: preset.pixelHeight)

        for format in [RenderFormat.png, .jpeg] {
            let result = try ImageCompressionService().compress(
                image,
                format: format,
                minimumPixelWidth: preset.pixelWidth
            )
            let decoded = try decode(result.data)

            XCTAssertLessThanOrEqual(result.data.count, ImageCompressionService.maximumFileSizeBytes)
            XCTAssertEqual(decoded.type, format == .png ? "public.png" : "public.jpeg")
            XCTAssertEqual(decoded.image.width, preset.pixelWidth)
            XCTAssertEqual(decoded.image.height, preset.pixelHeight)
        }
    }

    func testScaledExportShrinksToFitButNotBelowCanvas() throws {
        let image = try makeNoiseImage(width: 1200, height: 1600)

        for format in [RenderFormat.png, .jpeg] {
            let result = try ImageCompressionService().compress(
                image,
                format: format,
                minimumPixelWidth: 300,
                maximumBytes: 300_000
            )
            let decoded = try decode(result.data)

            XCTAssertLessThanOrEqual(result.data.count, 300_000)
            XCTAssertLessThan(decoded.image.width, 1200)
            XCTAssertGreaterThanOrEqual(decoded.image.width, 300)
            XCTAssertEqual(
                Double(decoded.image.height) / Double(decoded.image.width),
                4.0 / 3.0,
                accuracy: 0.01
            )
        }
    }

    func testCompressionReportsFailureInsteadOfExceedingLimit() throws {
        let image = try makeNoiseImage(width: 300, height: 400)

        XCTAssertThrowsError(
            try ImageCompressionService().compress(
                image,
                format: .png,
                minimumPixelWidth: 300,
                maximumBytes: 1_000
            )
        )
    }

    func testImageWithinLimitStaysLossless() throws {
        let image = try makeNoiseImage(width: 200, height: 200)
        let result = try ImageCompressionService().compress(
            image,
            format: .png,
            minimumPixelWidth: 200
        )

        XCTAssertEqual(try rgbaPixels(decode(result.data).image), try rgbaPixels(image))
    }

    func testSlightlyOversizedPNGOnlyRoundsColors() throws {
        let image = try makeTexturedGradientImage(width: 400, height: 400)
        let lossless = try ImageCompressionService.encode(image, format: .png)
        let limit = lossless.count * 9 / 10
        let result = try ImageCompressionService().compress(
            image,
            format: .png,
            minimumPixelWidth: 400,
            maximumBytes: limit
        )

        XCTAssertLessThanOrEqual(result.data.count, limit)
        let largestChange = try zip(rgbaPixels(decode(result.data).image), rgbaPixels(image))
            .map { abs(Int($0) - Int($1)) }
            .max()
        XCTAssertLessThanOrEqual(try XCTUnwrap(largestChange), 2)
    }

    func testCompressedPNGKeepsTransparency() throws {
        // Left third transparent, middle third half transparent, right third opaque.
        let image = try makeNoiseImage(width: 600, height: 400) { x in
            x < 200 ? 0 : (x < 400 ? 128 : 255)
        }
        let result = try ImageCompressionService().compress(
            image,
            format: .png,
            minimumPixelWidth: 600,
            maximumBytes: 250_000
        )
        let pixels = try rgbaPixels(decode(result.data).image)

        XCTAssertLessThanOrEqual(result.data.count, 250_000)
        for y in stride(from: 0, to: 400, by: 40) {
            XCTAssertEqual(pixels[(y * 600 + 100) * 4 + 3], 0)
            XCTAssertEqual(Int(pixels[(y * 600 + 300) * 4 + 3]), 128, accuracy: 2)
            XCTAssertEqual(pixels[(y * 600 + 500) * 4 + 3], 255)
        }
    }

    private func makeNoiseImage(
        width: Int,
        height: Int,
        alpha: (Int) -> UInt8 = { _ in 255 }
    ) throws -> CGImage {
        let context = try ImageCompressionService.makeRGBAContext(width: width, height: height)
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        for y in 0..<height {
            for x in 0..<width {
                state ^= state << 13
                state ^= state >> 7
                state ^= state << 17
                let alpha = alpha(x)
                let offset = y * context.bytesPerRow + x * 4
                for channel in 0..<3 {
                    let value = Int(truncatingIfNeeded: state >> (channel * 8 + 16)) & 255
                    pixels[offset + channel] = UInt8(value * Int(alpha) / 255)
                }
                pixels[offset + 3] = alpha
            }
        }
        return try XCTUnwrap(context.makeImage())
    }

    /// A smooth gradient with faint grain, similar to a photo or a rendered background.
    private func makeTexturedGradientImage(width: Int, height: Int) throws -> CGImage {
        let context = try ImageCompressionService.makeRGBAContext(width: width, height: height)
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        for y in 0..<height {
            for x in 0..<width {
                state ^= state << 13
                state ^= state >> 7
                state ^= state << 17
                let offset = y * context.bytesPerRow + x * 4
                let bases = [x * 200 / width, y * 200 / height, (x + y) * 200 / (width + height)]
                for channel in 0..<3 {
                    let grain = Int(truncatingIfNeeded: state >> (channel * 8 + 16)) & 3
                    pixels[offset + channel] = UInt8(20 + bases[channel] + grain)
                }
                pixels[offset + 3] = 255
            }
        }
        return try XCTUnwrap(context.makeImage())
    }

    private func decode(_ data: Data) throws -> (image: CGImage, type: String) {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        return (image, try XCTUnwrap(CGImageSourceGetType(source)) as String)
    }

    private func rgbaPixels(_ image: CGImage) throws -> [UInt8] {
        let context = try ImageCompressionService.makeRGBAContext(width: image.width, height: image.height)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let data = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return Array(UnsafeBufferPointer(start: data, count: context.bytesPerRow * image.height))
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
