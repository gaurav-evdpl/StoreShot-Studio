import Foundation

// MARK: - Template Repository Service

public final class TemplateRepository: Sendable {
    public init() {}
    
    public func allTemplates() -> [ScreenshotTemplate] {
        BundledTemplates.all
    }
    
    public func template(withId id: String) -> ScreenshotTemplate? {
        BundledTemplates.all.first(where: { $0.id == id })
    }
    
    public func template(named name: String) -> ScreenshotTemplate? {
        BundledTemplates.all.first(where: { $0.name.lowercased() == name.lowercased() })
    }
    
    /// Deep-clones a template into a new editable StoreProject instance with unique UUIDs
    public func createProject(from template: ScreenshotTemplate, projectName: String, preset: CanvasPreset = .iphone15Pro) -> StoreProject {
        let newProjectId = UUID()
        
        let clonedPages = template.pages(fittingAspectRatio: preset.aspectRatio).map { page in
            let newPageId = UUID()
            let clonedElements = page.elements.map(cloneElement)
            
            return ScreenshotPage(
                id: newPageId,
                pageName: page.pageName,
                orderIndex: page.orderIndex,
                background: page.background,
                elements: clonedElements
            )
        }
        
        return StoreProject(
            id: newProjectId,
            name: projectName,
            platform: preset.platform,
            preset: preset,
            pages: clonedPages,
            createdDate: Date(),
            updatedDate: Date()
        )
    }
    
    private func cloneElement(_ element: CanvasElement) -> CanvasElement {
        CanvasElement(
            id: UUID(),
            name: element.name,
            elementType: element.elementType,
            normalizedCenterX: element.normalizedCenterX,
            normalizedCenterY: element.normalizedCenterY,
            normalizedWidth: element.normalizedWidth,
            normalizedHeight: element.normalizedHeight,
            rotationDegrees: element.rotationDegrees,
            opacity: element.opacity,
            zIndex: element.zIndex,
            isLocked: element.isLocked,
            isHidden: element.isHidden,
            isAspectRatioLocked: element.isAspectRatioLocked,
            showBackground: element.showBackground,
            imageRelativePath: element.imageRelativePath,
            textContent: element.textContent,
            subtextContent: element.subtextContent,
            tertiaryTextContent: element.tertiaryTextContent,
            textFontSize: element.textFontSize,
            textColorHex: element.textColorHex,
            textFontFamily: element.textFontFamily,
            cornerRadius: element.cornerRadius,
            shadowRadius: element.shadowRadius,
            deviceFrameModelRaw: element.deviceFrameModelRaw,
            frameStyleRaw: element.frameStyleRaw,
            frameOrientationRaw: element.frameOrientationRaw,
            iconName: element.iconName,
            shapeTypeRaw: element.shapeTypeRaw,
            cardTypeRaw: element.cardTypeRaw,
            fillColorHex: element.fillColorHex,
            decorationTypeRaw: element.decorationTypeRaw,
            chartTypeRaw: element.chartTypeRaw,
            uiComponentTypeRaw: element.uiComponentTypeRaw,
            badgeVariantRaw: element.badgeVariantRaw,
            placeholderStyleRaw: element.placeholderStyleRaw
        )
    }
}
