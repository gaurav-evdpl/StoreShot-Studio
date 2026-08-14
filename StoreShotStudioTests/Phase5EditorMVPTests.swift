import XCTest
import SwiftUI
@testable import StoreShotStudio

final class Phase5EditorMVPTests: XCTestCase {
    
    func testNormalizedCoordinateTranslationMath() {
        let canvasWidth: CGFloat = 390
        let canvasHeight: CGFloat = 844
        let zoomScale: CGFloat = 1.5
        
        let initialCenterX: Double = 0.5
        let initialCenterY: Double = 0.5
        
        let dragDeltaX: CGFloat = 39.0 // 10% of canvasWidth in viewport pixels
        let dragDeltaY: CGFloat = 84.4 // 10% of canvasHeight in viewport pixels
        
        let normalizedDeltaX = Double(dragDeltaX / (canvasWidth * zoomScale))
        let normalizedDeltaY = Double(dragDeltaY / (canvasHeight * zoomScale))
        
        let newCenterX = initialCenterX + normalizedDeltaX
        let newCenterY = initialCenterY + normalizedDeltaY
        
        // At zoom scale 1.5, 39px translates to 0.1 / 1.5 = 0.0667 normalized
        XCTAssertEqual(newCenterX, 0.5666, accuracy: 0.001)
        XCTAssertEqual(newCenterY, 0.5666, accuracy: 0.001)
    }

    func testCanvasPanClampsToZoomedBounds() {
        let offset = EditorCanvasViewport.clampedOffset(
            CGSize(width: 200, height: -150),
            canvasSize: CGSize(width: 300, height: 600),
            viewportSize: CGSize(width: 360, height: 700),
            zoom: 1.5
        )

        XCTAssertEqual(offset.width, 45, accuracy: 0.001)
        XCTAssertEqual(offset.height, -100, accuracy: 0.001)

        let fittedOffset = EditorCanvasViewport.clampedOffset(
            CGSize(width: 40, height: 50),
            canvasSize: CGSize(width: 300, height: 600),
            viewportSize: CGSize(width: 360, height: 700),
            zoom: 1
        )

        XCTAssertEqual(fittedOffset, .zero)
    }

    func testPinchZoomKeepsFingerAnchorStationary() {
        let viewportSize = CGSize(width: 400, height: 800)
        let anchor = CGPoint(x: 300, y: 500)
        let newOffset = EditorCanvasViewport.offsetKeepingAnchor(
            startOffset: .zero,
            anchor: anchor,
            viewportSize: viewportSize,
            startZoom: 1,
            newZoom: 2
        )

        XCTAssertEqual(newOffset.width, -100, accuracy: 0.001)
        XCTAssertEqual(newOffset.height, -100, accuracy: 0.001)

        let originalCanvasPoint = CGPoint(
            x: anchor.x - viewportSize.width / 2,
            y: anchor.y - viewportSize.height / 2
        )
        let zoomedCanvasPoint = CGPoint(
            x: (anchor.x - viewportSize.width / 2 - newOffset.width) / 2,
            y: (anchor.y - viewportSize.height / 2 - newOffset.height) / 2
        )

        XCTAssertEqual(zoomedCanvasPoint.x, originalCanvasPoint.x, accuracy: 0.001)
        XCTAssertEqual(zoomedCanvasPoint.y, originalCanvasPoint.y, accuracy: 0.001)
    }
    
    @MainActor
    func testRenderServicePageExport() {
        let renderService = RenderService()
        let preset = CanvasPreset.iphone15Pro
        let page = ScreenshotPage(
            pageName: "Export Test Page",
            orderIndex: 0,
            background: BackgroundDefinition(style: .solid, primaryColorHex: "#6c5ce7"),
            elements: [
                CanvasElement(
                    name: "Heading Text",
                    elementType: .text,
                    textContent: "Render Test"
                ),
                CanvasElement(
                    name: "Glass Card",
                    elementType: .card,
                    normalizedCenterX: 0.5,
                    normalizedCenterY: 0.7,
                    normalizedWidth: 0.55,
                    normalizedHeight: 0.18,
                    cardTypeRaw: "glass_card",
                    fillColorHex: "#6c5ce7"
                ),
                CanvasElement(
                    name: "Pro Badge",
                    elementType: .badge,
                    normalizedCenterX: 0.5,
                    normalizedCenterY: 0.2,
                    normalizedWidth: 0.22,
                    normalizedHeight: 0.08,
                    textContent: "PRO"
                )
            ]
        )
        
        let pngData = renderService.renderPageToData(page: page, preset: preset, format: .png)
        XCTAssertNotNil(pngData)
        XCTAssertGreaterThan(pngData?.count ?? 0, 100)
        
        let jpegData = renderService.renderPageToData(page: page, preset: preset, format: .jpeg, quality: 0.8)
        XCTAssertNotNil(jpegData)
        XCTAssertGreaterThan(jpegData?.count ?? 0, 100)
    }
    
    func testBackgroundDefinitionMutation() {
        var page = ScreenshotPage(pageName: "Background Test", orderIndex: 0, background: .defaultDark)
        XCTAssertEqual(page.background.style, .solid)
        
        page.background.style = .linearGradient
        page.background.primaryColorHex = "#6c5ce7"
        page.background.secondaryColorHex = "#00d2ff"
        
        XCTAssertEqual(page.background.style, .linearGradient)
        XCTAssertEqual(page.background.primaryColorHex, "#6c5ce7")
        XCTAssertEqual(page.background.secondaryColorHex, "#00d2ff")
    }

    func testCornerResizeKeepsOppositeCornerAnchored() {
        let initialFrame = CGRect(x: 100, y: 100, width: 120, height: 160)
        let resizedFrame = ElementResizeGeometry.resizedFrame(
            initialFrame: initialFrame,
            handle: .bottomRight,
            translation: CGSize(width: 30, height: 40),
            rotationDegrees: 0,
            canvasSize: CGSize(width: 390, height: 844),
            preservesAspectRatio: false
        )

        XCTAssertEqual(resizedFrame.minX, initialFrame.minX, accuracy: 0.001)
        XCTAssertEqual(resizedFrame.minY, initialFrame.minY, accuracy: 0.001)
        XCTAssertEqual(resizedFrame.width, 150, accuracy: 0.001)
        XCTAssertEqual(resizedFrame.height, 200, accuracy: 0.001)
    }

    func testCornerResizeClampsWithoutMovingOppositeCorner() {
        let initialFrame = CGRect(x: 100, y: 100, width: 120, height: 160)
        let resizedFrame = ElementResizeGeometry.resizedFrame(
            initialFrame: initialFrame,
            handle: .topLeft,
            translation: CGSize(width: 500, height: 500),
            rotationDegrees: 0,
            canvasSize: CGSize(width: 390, height: 844),
            preservesAspectRatio: false
        )

        XCTAssertEqual(resizedFrame.maxX, initialFrame.maxX, accuracy: 0.001)
        XCTAssertEqual(resizedFrame.maxY, initialFrame.maxY, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(resizedFrame.width, 24)
        XCTAssertGreaterThanOrEqual(resizedFrame.height, 24)
    }

    func testAspectLockedCornerResizeUsesBothDragAxes() {
        let initialFrame = CGRect(x: 100, y: 100, width: 100, height: 200)
        let resizedFrame = ElementResizeGeometry.resizedFrame(
            initialFrame: initialFrame,
            handle: .bottomRight,
            translation: CGSize(width: 50, height: 0),
            rotationDegrees: 0,
            canvasSize: CGSize(width: 390, height: 844),
            preservesAspectRatio: true
        )

        XCTAssertEqual(resizedFrame.minX, initialFrame.minX, accuracy: 0.001)
        XCTAssertEqual(resizedFrame.minY, initialFrame.minY, accuracy: 0.001)
        XCTAssertEqual(
            resizedFrame.width / resizedFrame.height,
            initialFrame.width / initialFrame.height,
            accuracy: 0.001
        )
        XCTAssertGreaterThan(resizedFrame.width, initialFrame.width)
    }

    func testBadgeLayoutProvidesMoreWidthForLongLabels() {
        let compactWidth = BadgeLayout.recommendedNormalizedWidth(for: "PRO")
        let longWidth = BadgeLayout.recommendedNormalizedWidth(for: "4.9 ★ TOP RATED")

        XCTAssertGreaterThan(longWidth, compactWidth)
        XCTAssertGreaterThanOrEqual(compactWidth, 0.26)
        XCTAssertLessThanOrEqual(longWidth, 0.48)
        XCTAssertEqual(BadgeLayout.iconName(for: "secure"), "shield.fill")
    }
}
