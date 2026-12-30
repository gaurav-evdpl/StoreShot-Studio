import XCTest
@testable import StoreShotStudio

final class Phase6AdvancedEditorTests: XCTestCase {
    
    @MainActor
    func testUndoManagerTransactionStack() {
        let undoManager = UndoManagerService()
        let initialProject = StoreProject(name: "Initial Project")
        
        XCTAssertFalse(undoManager.canUndo)
        XCTAssertFalse(undoManager.canRedo)
        
        // Register snapshot before mutation
        undoManager.registerSnapshot(initialProject)
        
        var mutatedProject = initialProject
        mutatedProject.name = "Mutated Project Name"
        
        XCTAssertTrue(undoManager.canUndo)
        XCTAssertFalse(undoManager.canRedo)
        
        // Perform Undo
        let undoneProject = undoManager.undo(currentProject: mutatedProject)
        XCTAssertEqual(undoneProject?.name, "Initial Project")
        XCTAssertFalse(undoManager.canUndo)
        XCTAssertTrue(undoManager.canRedo)
        
        // Perform Redo
        let redoneProject = undoManager.redo(currentProject: undoneProject!)
        XCTAssertEqual(redoneProject?.name, "Mutated Project Name")
        XCTAssertTrue(undoManager.canUndo)
        XCTAssertFalse(undoManager.canRedo)
    }
    
    func testSnappingEngineHorizontalAndVerticalCenter() {
        let engine = SnappingEngine(snapThreshold: 0.02)
        
        // Test within threshold (0.51 -> snaps to 0.5)
        let result1 = engine.snap(centerX: 0.51, centerY: 0.51)
        XCTAssertTrue(result1.isHorizontalCenterSnapped)
        XCTAssertTrue(result1.isVerticalCenterSnapped)
        XCTAssertEqual(result1.snappedX, 0.5)
        XCTAssertEqual(result1.snappedY, 0.5)
        
        // Test outside threshold (0.60 -> no snap)
        let result2 = engine.snap(centerX: 0.60, centerY: 0.60)
        XCTAssertFalse(result2.isHorizontalCenterSnapped)
        XCTAssertFalse(result2.isVerticalCenterSnapped)
        XCTAssertEqual(result2.snappedX, 0.60)
        XCTAssertEqual(result2.snappedY, 0.60)
    }
    
    func testLayersZIndexSortingAndVisibilityToggle() {
        var page = ScreenshotPage(
            pageName: "Layers Page",
            orderIndex: 0,
            elements: [
                CanvasElement(name: "Layer Low", elementType: .shape, zIndex: 0),
                CanvasElement(name: "Layer High", elementType: .text, zIndex: 5),
                CanvasElement(name: "Layer Mid", elementType: .screenshot, zIndex: 2)
            ]
        )
        
        let sorted = page.elements.sorted(by: { $0.zIndex > $1.zIndex })
        XCTAssertEqual(sorted[0].name, "Layer High")
        XCTAssertEqual(sorted[1].name, "Layer Mid")
        XCTAssertEqual(sorted[2].name, "Layer Low")
        
        // Toggle visibility on high layer
        page.elements[1].isHidden = true
        XCTAssertTrue(page.elements[1].isHidden)
    }

    func testLayerReorderingUpdatesCanonicalStackingOrder() {
        let bottom = CanvasElement(
            name: "Bottom",
            elementType: .shape,
            zIndex: 0
        )
        let middle = CanvasElement(
            name: "Middle",
            elementType: .card,
            zIndex: 1
        )
        let top = CanvasElement(
            name: "Top",
            elementType: .text,
            zIndex: 2
        )

        let reordered = LayerStacking.movingTopFirst(
            [bottom, middle, top],
            from: IndexSet(integer: 0),
            to: 3
        )

        XCTAssertEqual(
            LayerStacking.topFirst(reordered).map(\.name),
            ["Middle", "Bottom", "Top"]
        )
        XCTAssertEqual(reordered.map(\.zIndex), [0, 1, 2])
        XCTAssertEqual(LayerStacking.nextTopIndex(in: reordered), 3)
    }

    func testLayerStackingNormalizesDuplicateIndicesDeterministically() {
        let first = CanvasElement(
            name: "First",
            elementType: .shape,
            zIndex: 4
        )
        let second = CanvasElement(
            name: "Second",
            elementType: .text,
            zIndex: 4
        )

        let normalized = LayerStacking.normalized([first, second])

        XCTAssertEqual(normalized.map(\.zIndex), [0, 1])
        XCTAssertEqual(
            LayerStacking.topFirst(normalized).map(\.name),
            ["Second", "First"]
        )
    }
    
    func testSmartAlignmentCanvasCenterSnapping() {
        let snapManager = SnapManager(snapThresholdPoints: 8.0)
        let elementId = UUID()
        let canvasWidth: CGFloat = 400.0
        let canvasHeight: CGFloat = 800.0
        
        // Candidate center close to canvas center (201.0, 402.0 -> center is 200.0, 400.0)
        let candidateX = 201.0 / 400.0
        let candidateY = 402.0 / 800.0
        
        let result = snapManager.calculateSnapForMove(
            elementId: elementId,
            candidateCenterX: candidateX,
            candidateCenterY: candidateY,
            elementWidth: 100,
            elementHeight: 100,
            canvasWidth: canvasWidth,
            canvasHeight: canvasHeight,
            zoomScale: 1.0,
            otherElements: []
        )
        
        XCTAssertTrue(result.didSnap)
        XCTAssertEqual(result.snappedCenterX, 0.5, accuracy: 0.001)
        XCTAssertEqual(result.snappedCenterY, 0.5, accuracy: 0.001)
        XCTAssertFalse(result.activeGuides.isEmpty)
    }
    
    func testSmartAlignmentElementToElementEdgeSnapping() {
        let snapManager = SnapManager(snapThresholdPoints: 8.0)
        let targetId = UUID()
        let otherId = UUID()
        let canvasWidth: CGFloat = 400.0
        let canvasHeight: CGFloat = 800.0
        
        let otherElement = CanvasElement(
            id: otherId,
            name: "Other Element",
            elementType: .card,
            normalizedCenterX: 0.3, // midX = 120
            normalizedCenterY: 0.3,
            normalizedWidth: 0.2, // width = 80, minX = 80, maxX = 160
            normalizedHeight: 0.2
        )
        let otherFrame = ElementFrame(element: otherElement, canvasWidth: canvasWidth, canvasHeight: canvasHeight)
        
        // Candidate element centered at 0.3 (matching other element midX = 120)
        let candidateX = 122.0 / 400.0 // 122 is close to 120 (within 8pt threshold)
        let candidateY = 0.6
        
        let result = snapManager.calculateSnapForMove(
            elementId: targetId,
            candidateCenterX: candidateX,
            candidateCenterY: candidateY,
            elementWidth: 80,
            elementHeight: 80,
            canvasWidth: canvasWidth,
            canvasHeight: canvasHeight,
            zoomScale: 1.0,
            otherElements: [otherFrame]
        )
        
        XCTAssertTrue(result.didSnap)
        XCTAssertEqual(result.snappedCenterX, 0.3, accuracy: 0.001)
    }
    
    func testTextElementFontFamilyMutation() {
        var textElement = CanvasElement(
            name: "Headline",
            elementType: .text,
            textContent: "Outfit Headline",
            textFontFamily: "Outfit"
        )
        
        XCTAssertEqual(textElement.textFontFamily, "Outfit")
        textElement.textFontFamily = "Montserrat"
        XCTAssertEqual(textElement.textFontFamily, "Montserrat")
    }
    
    func testDeviceFrameStyleAndOrientationMutation() {
        let screenshotElement = CanvasElement(
            name: "Pixel 8 Frame",
            elementType: .screenshot,
            frameStyleRaw: "Minimal",
            frameOrientationRaw: "Landscape"
        )
        
        XCTAssertEqual(screenshotElement.frameStyleRaw, "Minimal")
        XCTAssertEqual(screenshotElement.frameOrientationRaw, "Landscape")
    }

    func testDeviceFrameOrientationRotationMapping() {
        XCTAssertEqual(
            DeviceFrameOrientationTransform.rotationDegrees(for: "Angled Left"),
            -12
        )
        XCTAssertEqual(
            DeviceFrameOrientationTransform.rotationDegrees(for: "Angled Right"),
            12
        )
        XCTAssertEqual(
            DeviceFrameOrientationTransform.rotationDegrees(for: "Portrait"),
            0
        )
        XCTAssertEqual(
            DeviceFrameOrientationTransform.rotationDegrees(for: "Landscape"),
            0
        )
        XCTAssertEqual(
            DeviceFrameOrientationTransform.rotationDegrees(for: nil),
            0
        )
    }

    func testOfficialDeviceProfilesUsePublishedDimensions() {
        let profile = DeviceFrameProfile.iPhone15ProMax

        XCTAssertEqual(profile.chassisWidthMillimeters, 76.7, accuracy: 0.001)
        XCTAssertEqual(profile.chassisHeightMillimeters, 159.9, accuracy: 0.001)
        XCTAssertEqual(profile.displayWidthPixels, 1_290)
        XCTAssertEqual(profile.displayHeightPixels, 2_796)
        XCTAssertEqual(
            profile.portraitChassisAspectRatio,
            76.7 / 159.9,
            accuracy: 0.000_001
        )
    }

    func testDeviceFrameSizingMatchesSelectedDeviceAspect() {
        let canvasAspect = Double(CanvasPreset.iphone15Pro.aspectRatio)
        let profile = DeviceFrameProfile.iPhone15ProMax
        let portrait = DeviceFrameSizing.normalizedSize(
            profile: profile,
            orientationRaw: "Portrait",
            canvasAspectRatio: canvasAspect
        )
        let landscape = DeviceFrameSizing.normalizedSize(
            profile: profile,
            orientationRaw: "Landscape",
            canvasAspectRatio: canvasAspect
        )

        XCTAssertEqual(
            portrait.width * canvasAspect / portrait.height,
            profile.portraitChassisAspectRatio,
            accuracy: 0.000_001
        )
        XCTAssertEqual(
            landscape.width * canvasAspect / landscape.height,
            1 / profile.portraitChassisAspectRatio,
            accuracy: 0.000_001
        )
    }

    func testDeviceFrameModelMetadataRoundTrips() throws {
        let element = CanvasElement(
            name: "iPhone 15 Pro Max",
            elementType: .screenshot,
            deviceFrameModelRaw: DeviceFrameProfile.iPhone15ProMax.id,
            frameStyleRaw: "Real 3D",
            frameOrientationRaw: "Portrait"
        )

        let encoded = try JSONEncoder().encode(element)
        let decoded = try JSONDecoder().decode(CanvasElement.self, from: encoded)

        XCTAssertEqual(
            decoded.deviceFrameModelRaw,
            DeviceFrameProfile.iPhone15ProMax.id
        )
        XCTAssertEqual(decoded.frameOrientationRaw, "Portrait")
    }

    func testEditorDeviceSuggestionMatchesImportedScreenshotDimensions() {
        XCTAssertEqual(
            EditorDeviceSuggestion.profile(
                pixelWidth: 1_179,
                pixelHeight: 2_556,
                platform: .appStore
            ),
            .iPhone15Pro
        )
        XCTAssertEqual(
            EditorDeviceSuggestion.profile(
                pixelWidth: 1_080,
                pixelHeight: 2_400,
                platform: .googlePlay
            ),
            .pixel8
        )
        XCTAssertEqual(
            EditorDeviceSuggestion.profile(
                pixelWidth: 1_668,
                pixelHeight: 2_388,
                platform: .appStore
            ),
            .iPadPro11
        )
    }

    func testEditorDeviceSuggestionDetectsLandscapeOrientation() {
        XCTAssertEqual(
            EditorDeviceSuggestion.orientation(pixelWidth: 2_556, pixelHeight: 1_179),
            "Landscape"
        )
        XCTAssertEqual(
            EditorDeviceSuggestion.orientation(pixelWidth: 1_179, pixelHeight: 2_556),
            "Portrait"
        )
    }
    
    func testModularElementCategoryEnum() {
        XCTAssertEqual(ElementCategoryType.allCases.count, 11)
        XCTAssertTrue(ElementCategoryType.allCases.contains(.uiComponents))
        XCTAssertTrue(ElementCategoryType.allCases.contains(.stickers))
    }
}
