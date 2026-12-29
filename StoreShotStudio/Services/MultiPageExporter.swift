import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
import Photos
#endif

// MARK: - Export Payload Result Struct

public struct ExportBatchResult: Sendable {
    public let exportedURLs: [URL]
    public let totalFileSizeBytes: Int64
    public let pageCount: Int
    public let format: RenderFormat
    /// Pages exported below the requested dimensions to stay within the file size limit.
    public let resizedPageCount: Int
    
    public init(
        exportedURLs: [URL],
        totalFileSizeBytes: Int64,
        pageCount: Int,
        format: RenderFormat = .png,
        resizedPageCount: Int = 0
    ) {
        self.exportedURLs = exportedURLs
        self.totalFileSizeBytes = totalFileSizeBytes
        self.pageCount = pageCount
        self.format = format
        self.resizedPageCount = resizedPageCount
    }
}

public enum MultiPageExportError: LocalizedError {
    case noPages
    case pageRenderingFailed(String)
    case pageRenderingFailedWithReason(page: String, reason: String)

    public var errorDescription: String? {
        switch self {
        case .noPages:
            return "This project does not contain any pages to export."
        case .pageRenderingFailed(let pageName):
            return "The page “\(pageName)” could not be rendered. No incomplete export was reported."
        case .pageRenderingFailedWithReason(let pageName, let reason):
            return "The page “\(pageName)” could not be rendered. \(reason)"
        }
    }
}

// MARK: - Multi-Page Exporter Service

public final class MultiPageExporter: Sendable {
    private let renderService: RenderService
    private let fileStore: ProjectFileStore
    
    public init(renderService: RenderService? = nil, fileStore: ProjectFileStore = ProjectFileStore()) {
        self.fileStore = fileStore
        self.renderService = renderService ?? RenderService(fileStore: fileStore)
    }
    
    /// Renders all pages of a project and saves them to the project exports directory.
    ///
    /// Every file is compressed to at most ``ImageCompressionService/maximumFileSizeBytes``.
    @MainActor
    public func exportProject(
        _ project: StoreProject,
        format: RenderFormat = .png,
        scaleMultiplier: CGFloat = 1.0,
        pageIDs: Set<UUID>? = nil,
        transparentBackground: Bool = false,
        numberFilesAutomatically: Bool = true
    ) async throws -> ExportBatchResult {
        try fileStore.prepareProjectDirectories(for: project.id)
        let exportsDir = fileStore.projectDirectory(for: project.id).appendingPathComponent("exports", isDirectory: true)
        
        var urls: [URL] = []
        var totalSize: Int64 = 0
        var resizedPageCount = 0
        
        let orderedPages = project.pages
            .filter { pageIDs == nil || pageIDs?.contains($0.id) == true }
            .sorted { lhs, rhs in
                lhs.orderIndex < rhs.orderIndex
            }
        guard !orderedPages.isEmpty else {
            throw MultiPageExportError.noPages
        }

        for (index, page) in orderedPages.enumerated() {
            let extensionName = (format == .png) ? "png" : "jpg"
            let pageName = Self.sanitizedFileStem(page.pageName, fallback: "Page_\(index + 1)")
            let pageFilename = numberFilesAutomatically
                ? String(format: "%02d_%@.%@", index + 1, pageName, extensionName)
                : "\(pageName).\(extensionName)"
            let fileURL = exportsDir.appendingPathComponent(pageFilename)

            do {
                let image = try renderService.renderPageImage(
                    page: page,
                    preset: project.preset,
                    format: format,
                    scaleMultiplier: scaleMultiplier,
                    transparentBackground: transparentBackground
                )
                let compressed = try await Self.compress(
                    image,
                    format: format,
                    minimumPixelWidth: project.preset.pixelWidth
                )
                try compressed.data.write(to: fileURL, options: .atomic)
                urls.append(fileURL)
                totalSize += Int64(compressed.data.count)
                if compressed.pixelWidth < image.width {
                    resizedPageCount += 1
                }
            } catch let error as CancellationError {
                throw error
            } catch {
                throw MultiPageExportError.pageRenderingFailedWithReason(
                    page: page.pageName,
                    reason: error.localizedDescription
                )
            }
        }
        
        return ExportBatchResult(
            exportedURLs: urls,
            totalFileSizeBytes: totalSize,
            pageCount: urls.count,
            format: format,
            resizedPageCount: resizedPageCount
        )
    }

    /// Runs off the main actor so the export screen stays responsive.
    @concurrent
    private static func compress(
        _ image: CGImage,
        format: RenderFormat,
        minimumPixelWidth: Int
    ) async throws -> CompressedImage {
        try ImageCompressionService().compress(
            image,
            format: format,
            minimumPixelWidth: minimumPixelWidth
        )
    }
    
    private static func sanitizedFileStem(_ value: String, fallback: String) -> String {
        let sanitized = String(value.map { character in
            if character.isLetter || character.isNumber || character == "_" || character == "-" {
                return character
            }
            return "_"
        })
        .trimmingCharacters(in: CharacterSet(charactersIn: "_-"))
        
        return sanitized.isEmpty ? fallback : sanitized
    }
}

// MARK: - Photo Library Export Service

public enum PhotoLibraryExportError: LocalizedError {
    case noImages
    case fileMissing(String)
    case accessDenied
    case unsupportedPlatform
    case saveFailed

    public var errorDescription: String? {
        switch self {
        case .noImages:
            return "There are no exported images to save."
        case .fileMissing(let filename):
            return "The exported image “\(filename)” could not be found."
        case .accessDenied:
            return "Photo Library access was not allowed. Enable Photos access for StoreShot Studio in Settings and try again."
        case .unsupportedPlatform:
            return "Saving directly to Photos is only available on iPhone and iPad."
        case .saveFailed:
            return "The images could not be saved to the Photo Library."
        }
    }
}

public final class PhotoLibraryExportService: Sendable {
    public init() {}

    /// Adds every exported image file to Photos without re-encoding, preserving PNG or JPEG.
    public func saveImages(at urls: [URL]) async throws -> Int {
        guard !urls.isEmpty else {
            throw PhotoLibraryExportError.noImages
        }

        for url in urls where !FileManager.default.fileExists(atPath: url.path) {
            throw PhotoLibraryExportError.fileMissing(url.lastPathComponent)
        }

        #if os(iOS)
        let authorization = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard authorization == .authorized || authorization == .limited else {
            throw PhotoLibraryExportError.accessDenied
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                for url in urls {
                    let request = PHAssetCreationRequest.forAsset()
                    let options = PHAssetResourceCreationOptions()
                    options.shouldMoveFile = false
                    request.addResource(with: .photo, fileURL: url, options: options)
                }
            } completionHandler: { succeeded, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if succeeded {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: PhotoLibraryExportError.saveFailed)
                }
            }
        }

        return urls.count
        #else
        throw PhotoLibraryExportError.unsupportedPlatform
        #endif
    }
}
