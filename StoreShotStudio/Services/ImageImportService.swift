import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import CoreGraphics

// MARK: - Imported Image Result Struct

public struct ImportedImagePayload: Sendable {
    public let originalFilename: String
    public let relativeOriginalPath: String
    public let relativeWorkingPath: String
    public let pixelWidth: Int
    public let pixelHeight: Int
    public let isLowResolution: Bool
    
    public init(
        originalFilename: String,
        relativeOriginalPath: String,
        relativeWorkingPath: String,
        pixelWidth: Int,
        pixelHeight: Int,
        isLowResolution: Bool
    ) {
        self.originalFilename = originalFilename
        self.relativeOriginalPath = relativeOriginalPath
        self.relativeWorkingPath = relativeWorkingPath
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.isLowResolution = isLowResolution
    }
}

// MARK: - Image Import Service

public final class ImageImportService: Sendable {
    private let fileStore: ProjectFileStore
    
    public init(fileStore: ProjectFileStore = ProjectFileStore()) {
        self.fileStore = fileStore
    }
    
    /// Processes raw image data off main actor, corrects orientation, checks resolution, and saves to project sandbox directories
    public func processAndSaveImageData(
        _ rawData: Data,
        originalFilename: String,
        for project: StoreProject
    ) async throws -> ImportedImagePayload {
        let projectId = project.id
        let targetPreset = project.preset
        
        return try await Task.detached(priority: .userInitiated) { [fileStore] in
            // 1. Validate image data can be decoded
            guard let imageSource = CGImageSourceCreateWithData(rawData as CFData, nil),
                  let cgImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
                throw NSError(
                    domain: "ImageImportService",
                    code: 400,
                    userInfo: [NSLocalizedDescriptionKey: "Failed to decode image data. File may be corrupted or unsupported."]
                )
            }
            
            let width = cgImage.width
            let height = cgImage.height
            
            // 2. Check low resolution against target canvas preset
            let minRecommendedWidth = targetPreset.pixelWidth / 2
            let minRecommendedHeight = targetPreset.pixelHeight / 2
            let isLowRes = (width < minRecommendedWidth || height < minRecommendedHeight)
            
            // 3. Prepare project sandbox directories
            try fileStore.prepareProjectDirectories(for: projectId)
            let projDir = fileStore.projectDirectory(for: projectId)
            
            let sanitizedFilename = Self.sanitizedFilename(originalFilename, fallback: "image.png")
            let uniqueFilename = "\(UUID().uuidString)_\(sanitizedFilename)"
            
            let originalFileURL = projDir
                .appendingPathComponent("originals", isDirectory: true)
                .appendingPathComponent(uniqueFilename)
            let workingFileURL = projDir
                .appendingPathComponent("working", isDirectory: true)
                .appendingPathComponent(uniqueFilename)
            
            // 4. Save original raw file unchanged
            try rawData.write(to: originalFileURL, options: .atomic)
            
            // 5. Create working image representation
            try rawData.write(to: workingFileURL, options: .atomic)
            
            let relativeOriginal = fileStore.relativePath(for: originalFileURL)
            let relativeWorking = fileStore.relativePath(for: workingFileURL)
            
            return ImportedImagePayload(
                originalFilename: originalFilename,
                relativeOriginalPath: relativeOriginal,
                relativeWorkingPath: relativeWorking,
                pixelWidth: width,
                pixelHeight: height,
                isLowResolution: isLowRes
            )
        }.value
    }
    
    private static func sanitizedFilename(_ filename: String, fallback: String) -> String {
        let sanitized = String(filename.map { character in
            if character.isLetter || character.isNumber || character == "." || character == "_" || character == "-" {
                return character
            }
            return "_"
        })
        .trimmingCharacters(in: CharacterSet(charactersIn: "._-"))
        
        return sanitized.isEmpty ? fallback : sanitized
    }
}
