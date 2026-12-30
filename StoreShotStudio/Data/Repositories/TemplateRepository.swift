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
            let clonedElements = page.elements.map { $0.duplicated() }
            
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
}
