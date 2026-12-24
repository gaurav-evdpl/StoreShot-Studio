import XCTest
@testable import StoreShotStudio

final class Phase3CreationAndTemplateTests: XCTestCase {
    var templateRepo: TemplateRepository!
    
    override func setUp() {
        super.setUp()
        templateRepo = TemplateRepository()
    }
    
    func testBundledTemplatesLoading() {
        let templates = templateRepo.allTemplates()
        XCTAssertGreaterThanOrEqual(templates.count, 6)
        
        let neoBank = templateRepo.template(withId: "neo_bank")
        XCTAssertNotNil(neoBank)
        XCTAssertEqual(neoBank?.name, "Neo Bank")
        XCTAssertEqual(neoBank?.category, "Finance")
        XCTAssertEqual(neoBank?.pages.count, 3)
        
        let pulseFit = templateRepo.template(named: "Pulse Fit")
        XCTAssertNotNil(pulseFit)
        XCTAssertEqual(pulseFit?.category, "Fitness")
        XCTAssertEqual(pulseFit?.pages.count, 2)
        
        let shopFlow = templateRepo.template(withId: "shop_flow")
        XCTAssertNotNil(shopFlow)
        XCTAssertEqual(shopFlow?.category, "Commerce")
        XCTAssertGreaterThanOrEqual(shopFlow?.pages.count ?? 0, 2)
    }
    
    func testTemplateCloningEngine() {
        guard let tmpl = templateRepo.template(withId: "neo_bank") else {
            XCTFail("Failed to load neo_bank template")
            return
        }
        
        let project = templateRepo.createProject(from: tmpl, projectName: "Cloned Bank App", preset: .iphone15Pro)
        
        XCTAssertEqual(project.name, "Cloned Bank App")
        XCTAssertEqual(project.platform, .appStore)
        XCTAssertEqual(project.preset.pixelWidth, 1179)
        XCTAssertEqual(project.preset.pixelHeight, 2556)
        XCTAssertEqual(project.pages.count, tmpl.pages.count)
        
        // Verify UUID isolation
        XCTAssertNotEqual(project.pages[0].id, tmpl.pages[0].id)
        if let originalElem = tmpl.pages[0].elements.first, let clonedElem = project.pages[0].elements.first {
            XCTAssertNotEqual(clonedElem.id, originalElem.id)
            XCTAssertEqual(clonedElem.textContent, originalElem.textContent)
            XCTAssertEqual(clonedElem.normalizedCenterX, originalElem.normalizedCenterX)
            XCTAssertEqual(clonedElem.normalizedCenterY, originalElem.normalizedCenterY)
        } else {
            XCTFail("Missing template element")
        }
    }
    
    func testTemplatesKeepPhoneProportionsOnEveryCanvas() throws {
        let deviceAspect = DeviceFrameProfile.iPhone15Pro.portraitChassisAspectRatio

        for preset in CanvasPreset.allPresets {
            for template in templateRepo.allTemplates() {
                let project = templateRepo.createProject(from: template, projectName: "Fit", preset: preset)
                for element in project.pages.flatMap(\.elements) where element.elementType == .screenshot {
                    let aspect = element.normalizedWidth * Double(preset.pixelWidth)
                        / (element.normalizedHeight * Double(preset.pixelHeight))
                    XCTAssertEqual(aspect, deviceAspect, accuracy: deviceAspect * 0.02, preset.name)
                }
            }
        }
    }

    func testTemplatePlaceholderSurvivesCloningAndOldProjectsStillDecode() throws {
        let template = try XCTUnwrap(templateRepo.template(withId: "pulse_fit"))
        let project = templateRepo.createProject(from: template, projectName: "Fit")
        let screenshot = try XCTUnwrap(
            project.pages[0].elements.first { $0.elementType == .screenshot }
        )
        XCTAssertEqual(screenshot.placeholderStyleRaw, "fitness")

        var json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(screenshot)) as? [String: Any]
        )
        json.removeValue(forKey: "placeholderStyleRaw")
        let decoded = try JSONDecoder().decode(
            CanvasElement.self,
            from: JSONSerialization.data(withJSONObject: json)
        )
        XCTAssertNil(decoded.placeholderStyleRaw)
        XCTAssertEqual(MockScreenStyle(storedValue: nil), .finance)
    }

    func testCanvasPresetCustomDimensionValidation() {
        let customPreset = CanvasPreset(
            id: "custom_1080x1920",
            name: "Custom 1080x1920",
            platform: .googlePlay,
            pixelWidth: 1080,
            pixelHeight: 1920,
            descriptionText: "Custom Android"
        )
        
        XCTAssertEqual(customPreset.pixelWidth, 1080)
        XCTAssertEqual(customPreset.pixelHeight, 1920)
        XCTAssertEqual(customPreset.aspectRatio, 1080.0 / 1920.0, accuracy: 0.001)
    }
}
