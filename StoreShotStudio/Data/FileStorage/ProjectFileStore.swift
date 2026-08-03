import Foundation

// MARK: - Project File Store Service

public final class ProjectFileStore: Sendable {
    public let baseDocumentsDirectory: URL
    
    public init(baseDirectory: URL? = nil) {
        if let baseDirectory = baseDirectory {
            self.baseDocumentsDirectory = baseDirectory
        } else {
            let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
            self.baseDocumentsDirectory = paths[0].appendingPathComponent("Projects", isDirectory: true)
        }
        createBaseDirectoryIfNeeded()
    }
    
    private func createBaseDirectoryIfNeeded() {
        try? FileManager.default.createDirectory(at: baseDocumentsDirectory, withIntermediateDirectories: true)
    }
    
    public func projectDirectory(for projectId: UUID) -> URL {
        baseDocumentsDirectory.appendingPathComponent(projectId.uuidString, isDirectory: true)
    }
    
    public func relativePath(for absoluteURL: URL) -> String {
        let baseComponents = baseDocumentsDirectory.standardizedFileURL.pathComponents
        let targetComponents = absoluteURL.standardizedFileURL.pathComponents
        if targetComponents.starts(with: baseComponents) {
            return targetComponents
                .dropFirst(baseComponents.count)
                .joined(separator: "/")
        }
        return absoluteURL.lastPathComponent
    }
    
    public func absoluteURL(for relativePath: String) -> URL {
        baseDocumentsDirectory.appendingPathComponent(relativePath)
    }
    
    public func prepareProjectDirectories(for projectId: UUID) throws {
        let projDir = projectDirectory(for: projectId)
        let subdirs = ["originals", "working", "thumbnails", "exports", "autosave"]
        for subdir in subdirs {
            let dirURL = projDir.appendingPathComponent(subdir, isDirectory: true)
            try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
        }
    }
    
    /// Atomic save strategy for project configuration JSON
    public func saveProjectAtomic(_ project: StoreProject) throws {
        try prepareProjectDirectories(for: project.id)
        
        let projDir = projectDirectory(for: project.id)
        let targetConfigFile = projDir.appendingPathComponent("project.json")
        let tempConfigFile = projDir.appendingPathComponent("project.json.tmp")
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(project)
        
        // 1. Write data to temporary file
        try data.write(to: tempConfigFile, options: .atomic)
        
        // 2. Validate written data
        let reloadedData = try Data(contentsOf: tempConfigFile)
        _ = try JSONDecoder().decode(StoreProject.self, from: reloadedData)
        
        // 3. Replace target file atomically
        if FileManager.default.fileExists(atPath: targetConfigFile.path) {
            _ = try FileManager.default.replaceItemAt(targetConfigFile, withItemAt: tempConfigFile)
        } else {
            try FileManager.default.moveItem(at: tempConfigFile, to: targetConfigFile)
        }
    }
    
    public func loadProject(for projectId: UUID) throws -> StoreProject {
        let configFile = projectDirectory(for: projectId).appendingPathComponent("project.json")
        let data = try Data(contentsOf: configFile)
        return try JSONDecoder().decode(StoreProject.self, from: data)
    }

    /// Loads every valid project stored in the app's Projects directory.
    /// A damaged project is skipped so one bad file cannot hide every recent project.
    public func loadAllProjects() throws -> [StoreProject] {
        let projectDirectories = try FileManager.default.contentsOfDirectory(
            at: baseDocumentsDirectory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )

        return projectDirectories
            .compactMap { directory -> StoreProject? in
                guard
                    (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true,
                    let projectId = UUID(uuidString: directory.lastPathComponent)
                else {
                    return nil
                }

                return try? loadProject(for: projectId)
            }
            .sorted { $0.updatedDate > $1.updatedDate }
    }
    
    /// Safe project directory deletion
    public func deleteProjectDirectory(for projectId: UUID) throws {
        let projDir = projectDirectory(for: projectId)
        guard FileManager.default.fileExists(atPath: projDir.path) else { return }
        
        // Ensure path is inside baseDocumentsDirectory
        guard projDir.standardizedFileURL.pathComponents.starts(with: baseDocumentsDirectory.standardizedFileURL.pathComponents) else {
            throw NSError(domain: "ProjectFileStore", code: 403, userInfo: [NSLocalizedDescriptionKey: "Refusing to delete outside app project directory"])
        }
        
        // Move to temp directory first before final removal
        let tempTrash = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.moveItem(at: projDir, to: tempTrash)
        try? FileManager.default.removeItem(at: tempTrash)
    }
    
    public func calculateProjectSize(for projectId: UUID) -> Int64 {
        calculateDirectorySize(at: projectDirectory(for: projectId))
    }

    public func calculateTotalStorageSize() -> Int64 {
        calculateDirectorySize(at: baseDocumentsDirectory)
    }

    private func calculateDirectorySize(at directory: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey]
        ) else {
            return 0
        }
        
        var totalSize: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
               let size = resourceValues.fileSize {
                totalSize += Int64(size)
            }
        }
        return totalSize
    }
}
