import SwiftUI
import Observation

// MARK: - Global App Environment

@Observable
@MainActor
public final class AppEnvironment {
    public let router: AppRouter
    public let projectFileStore: ProjectFileStore
    public var projects: [StoreProject] = []
    public var isLoading: Bool = false
    public var searchQuery: String = ""
    public private(set) var persistenceErrorMessage: String?
    
    @MainActor
    public init(
        router: AppRouter? = nil,
        projectFileStore: ProjectFileStore? = nil
    ) {
        self.router = router ?? AppRouter()
        self.projectFileStore = projectFileStore ?? ProjectFileStore()
        reloadProjects()
    }
    
    public var filteredProjects: [StoreProject] {
        if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return projects
        }
        let query = searchQuery.lowercased()
        return projects.filter {
            $0.name.lowercased().contains(query) ||
            $0.platform.rawValue.lowercased().contains(query)
        }
    }
    
    public func reloadProjects() {
        projects = ((try? projectFileStore.loadAllProjects()) ?? [])
            .filter { !Self.isLegacyInjectedSample($0) }
    }

    private static func isLegacyInjectedSample(_ project: StoreProject) -> Bool {
        let orderedPageNames = project.pages
            .sorted { $0.orderIndex < $1.orderIndex }
            .map(\.pageName)

        switch project.name {
        case "Finance App Launch":
            return orderedPageNames == [
                "Main Dashboard",
                "Live Tracking",
                "Progress Charts"
            ]
        case "PulseFit Set":
            return orderedPageNames == [
                "Workout Dashboard",
                "Heart Rate Graph"
            ]
        case "Zen Tasks Pro":
            return orderedPageNames == ["Focus Planner"]
        default:
            return false
        }
    }

    public func projectNameExists(_ name: String, excluding projectID: UUID? = nil) -> Bool {
        let candidate = canonicalProjectName(name)
        guard !candidate.isEmpty else { return false }

        return projects.contains {
            $0.id != projectID && canonicalProjectName($0.name) == candidate
        }
    }

    public func cleanedProjectName(_ name: String) -> String {
        name
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    public func availableProjectName(for baseName: String) -> String {
        let cleanedBaseName = cleanedProjectName(baseName)
        let resolvedBaseName = cleanedBaseName.isEmpty
            ? "Untitled Project"
            : cleanedBaseName

        guard projectNameExists(resolvedBaseName) else {
            return resolvedBaseName
        }

        var suffix = 1
        while projectNameExists("\(resolvedBaseName) \(suffix)") {
            suffix += 1
        }
        return "\(resolvedBaseName) \(suffix)"
    }

    @discardableResult
    public func createProject(
        name: String,
        platform: TargetPlatform,
        preset: CanvasPreset
    ) -> StoreProject? {
        let cleanedName = cleanedProjectName(name)
        guard !cleanedName.isEmpty, !projectNameExists(cleanedName) else {
            return nil
        }

        let newProject = StoreProject(
            name: cleanedName,
            platform: platform,
            preset: preset,
            pages: [ScreenshotPage(pageName: "Page 1", orderIndex: 0)]
        )
        projects.insert(newProject, at: 0)
        persistProject(newProject)
        return newProject
    }

    @discardableResult
    public func addProject(_ project: StoreProject) -> Bool {
        guard !projectNameExists(project.name, excluding: project.id) else {
            return false
        }

        projects.removeAll(where: { $0.id == project.id })
        projects.insert(project, at: 0)
        persistProject(project)
        return true
    }

    public func updateProject(_ project: StoreProject, persist: Bool = true) {
        guard let index = projects.firstIndex(where: { $0.id == project.id }) else {
            _ = addProject(project)
            return
        }

        projects.remove(at: index)
        projects.insert(project, at: 0)

        if persist {
            persistProject(project)
        }
    }

    public func persistProject(_ project: StoreProject) {
        do {
            try projectFileStore.saveProjectAtomic(project)
            persistenceErrorMessage = nil
        } catch {
            persistenceErrorMessage = error.localizedDescription
        }
    }

    public func persistAllProjects() {
        for project in projects {
            persistProject(project)
        }
    }
    
    @discardableResult
    public func duplicateProject(_ project: StoreProject) -> StoreProject {
        var copy = project
        let newId = UUID()
        let newName = availableCopyName(for: project.name)
        let newPages = project.pages.map { page in
            ScreenshotPage(
                id: UUID(),
                pageName: page.pageName,
                orderIndex: page.orderIndex,
                background: page.background,
                elements: page.elements.map(duplicateElement)
            )
        }
        
        copy = StoreProject(
            id: newId,
            name: newName,
            platform: project.platform,
            preset: project.preset,
            pages: newPages,
            createdDate: Date(),
            updatedDate: Date()
        )
        
        projects.insert(copy, at: 0)
        persistProject(copy)
        return copy
    }
    
    private func duplicateElement(_ element: CanvasElement) -> CanvasElement {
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
            badgeVariantRaw: element.badgeVariantRaw
        )
    }
    
    @discardableResult
    public func renameProject(_ project: StoreProject, newName: String) -> Bool {
        let cleanedName = cleanedProjectName(newName)
        guard
            !cleanedName.isEmpty,
            !projectNameExists(cleanedName, excluding: project.id),
            let index = projects.firstIndex(where: { $0.id == project.id })
        else {
            return false
        }

        projects[index].name = cleanedName
        projects[index].updatedDate = Date()
        let updatedProject = projects[index]
        persistProject(updatedProject)
        return true
    }
    
    public func deleteProject(_ project: StoreProject) {
        projects.removeAll(where: { $0.id == project.id })
        do {
            try projectFileStore.deleteProjectDirectory(for: project.id)
            persistenceErrorMessage = nil
        } catch {
            persistenceErrorMessage = error.localizedDescription
        }
    }

    private func canonicalProjectName(_ name: String) -> String {
        cleanedProjectName(name)
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive],
                locale: .current
            )
    }

    private func availableCopyName(for originalName: String) -> String {
        let baseName = "\(cleanedProjectName(originalName)) Copy"
        guard projectNameExists(baseName) else {
            return baseName
        }

        var copyNumber = 2
        while projectNameExists("\(baseName) \(copyNumber)") {
            copyNumber += 1
        }
        return "\(baseName) \(copyNumber)"
    }
}

// MARK: - EnvironmentKey Extension

private struct AppEnvironmentKey: @preconcurrency EnvironmentKey {
    @MainActor static let defaultValue = AppEnvironment()
}

extension EnvironmentValues {
    public var appEnvironment: AppEnvironment {
        get { self[AppEnvironmentKey.self] }
        set { self[AppEnvironmentKey.self] = newValue }
    }
}
