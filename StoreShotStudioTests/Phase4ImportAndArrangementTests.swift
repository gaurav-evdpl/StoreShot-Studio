import XCTest
import CoreGraphics
@testable import StoreShotStudio

final class Phase4ImportAndArrangementTests: XCTestCase {
    var tempDirectory: URL!
    var fileStore: ProjectFileStore!
    var importService: ImageImportService!
    var testProject: StoreProject!
    
    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        fileStore = ProjectFileStore(baseDirectory: tempDirectory)
        importService = ImageImportService(fileStore: fileStore)
        testProject = StoreProject(name: "Import Test Project", platform: .appStore, preset: .iphone15Pro)
    }
    
    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        super.tearDown()
    }
    
    /// Helper creating minimal 100x100 PNG data
    private func createTestImageData(width: Int = 100, height: Int = 100) -> Data {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: colorSpace, bitmapInfo: bitmapInfo.rawValue) else {
            return Data()
        }
        context.setFillColor(red: 0.4, green: 0.3, blue: 0.9, alpha: 1.0)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        
        guard let cgImage = context.makeImage() else { return Data() }
        let mutableData = CFDataCreateMutable(nil, 0)!
        guard let destination = CGImageDestinationCreateWithData(mutableData, "public.png" as CFString, 1, nil) else { return Data() }
        CGImageDestinationAddImage(destination, cgImage, nil)
        CGImageDestinationFinalize(destination)
        return mutableData as Data
    }
    
    func testImageImportServiceProcessingAndLowResDetection() async throws {
        let rawData = createTestImageData(width: 100, height: 100)
        
        let payload = try await importService.processAndSaveImageData(
            rawData,
            originalFilename: "screen_dashboard.png",
            for: testProject
        )
        
        XCTAssertEqual(payload.originalFilename, "screen_dashboard.png")
        XCTAssertEqual(payload.pixelWidth, 100)
        XCTAssertEqual(payload.pixelHeight, 100)
        XCTAssertTrue(payload.isLowResolution) // 100x100 is below 1290x2796 / 2
        
        // Verify files written to disk
        let origURL = fileStore.absoluteURL(for: payload.relativeOriginalPath)
        let workURL = fileStore.absoluteURL(for: payload.relativeWorkingPath)
        XCTAssertTrue(FileManager.default.fileExists(atPath: origURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: workURL.path))
    }
    
    func testCorruptedImageDataRejection() async {
        let corruptData = Data("invalid_bytes_not_an_image".utf8)
        
        do {
            _ = try await importService.processAndSaveImageData(
                corruptData,
                originalFilename: "corrupted.png",
                for: testProject
            )
            XCTFail("Should have thrown error for corrupted image data")
        } catch {
            XCTAssertNotNil(error)
        }
    }
    
    func testImportedScreenshotItemMapping() {
        let item = ImportedScreenshotItem(
            filename: "01_Main.png",
            relativePath: "working/01_Main.png",
            pixelWidth: 1290,
            pixelHeight: 2796,
            isLowRes: false
        )
        
        let page = ScreenshotPage(
            pageName: "Page 1",
            orderIndex: 0,
            elements: [
                CanvasElement(name: "Screenshot", elementType: .screenshot, imageRelativePath: item.relativePath)
            ]
        )
        
        XCTAssertEqual(page.elements.count, 1)
        XCTAssertEqual(page.elements[0].imageRelativePath, "working/01_Main.png")
    }
}
