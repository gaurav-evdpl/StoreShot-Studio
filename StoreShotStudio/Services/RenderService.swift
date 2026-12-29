import SwiftUI
import os
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Image Render Output Format

public enum RenderFormat: String, Sendable {
    case png
    case jpeg

    public init(preferenceValue: String) {
        self = preferenceValue.uppercased().hasPrefix("JPEG") ? .jpeg : .png
    }

    public var preferenceValue: String {
        switch self {
        case .png:
            return "PNG"
        case .jpeg:
            return "JPEG"
        }
    }

    public var displayName: String {
        switch self {
        case .png:
            return "PNG (Lossless)"
        case .jpeg:
            return "JPEG (Compressed)"
        }
    }
}

// MARK: - Render Failure

/// Identifies exactly which stage of the render pipeline failed.
///
/// Every failure path used to return a bare `nil`, which made an export failure impossible to
/// diagnose from a user report. Each case now maps to one specific step.
public enum RenderFailure: LocalizedError, Sendable {
    case invalidCanvasSize(width: Int, height: Int)
    case bitmapContextCreationFailed(width: Int, height: Int)
    case rasterizationFailed
    case imageDestinationCreationFailed(format: RenderFormat)
    case imageEncodingFailed(format: RenderFormat)
    case fileSizeLimitExceeded(maximumBytes: Int)

    public var errorDescription: String? {
        switch self {
        case .invalidCanvasSize(let width, let height):
            return "The canvas size \(width)×\(height) is not valid for export."
        case .bitmapContextCreationFailed(let width, let height):
            return "Could not allocate a \(width)×\(height) drawing buffer. The image may be too large for available memory."
        case .rasterizationFailed:
            return "The page could not be rasterized into an image."
        case .imageDestinationCreationFailed(let format):
            return "Could not prepare a \(format.preferenceValue) encoder."
        case .imageEncodingFailed(let format):
            return "Could not finish writing the \(format.preferenceValue) image data."
        case .fileSizeLimitExceeded(let maximumBytes):
            let limit = ByteCountFormatter.string(fromByteCount: Int64(maximumBytes), countStyle: .file)
            return "The image could not be compressed below \(limit)."
        }
    }
}

// MARK: - Render Service

public final class RenderService: Sendable {
    private let fileStore: ProjectFileStore

    static let log = Logger(subsystem: "com.storeshot.studio", category: "RenderService")

    public init(fileStore: ProjectFileStore = ProjectFileStore()) {
        self.fileStore = fileStore
    }

    /// Render a single screenshot page into PNG or JPEG image data at exact canvas pixel dimensions.
    ///
    /// Returns `nil` on failure to preserve the existing call sites; use ``renderPage(page:preset:format:scaleMultiplier:transparentBackground:quality:)``
    /// when the caller needs to know why a render failed.
    @MainActor
    public func renderPageToData(
        page: ScreenshotPage,
        preset: CanvasPreset,
        format: RenderFormat = .png,
        scaleMultiplier: CGFloat = 1.0,
        transparentBackground: Bool = false,
        quality: Double = 1.0
    ) -> Data? {
        do {
            return try renderPage(
                page: page,
                preset: preset,
                format: format,
                scaleMultiplier: scaleMultiplier,
                transparentBackground: transparentBackground,
                quality: quality
            )
        } catch {
            Self.log.error("Render failed for page \"\(page.pageName, privacy: .public)\": \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Render a single screenshot page, throwing a ``RenderFailure`` that identifies the failing stage.
    @MainActor
    public func renderPage(
        page: ScreenshotPage,
        preset: CanvasPreset,
        format: RenderFormat = .png,
        scaleMultiplier: CGFloat = 1.0,
        transparentBackground: Bool = false,
        quality: Double = 1.0
    ) throws -> Data {
        let image = try renderPageImage(
            page: page,
            preset: preset,
            format: format,
            scaleMultiplier: scaleMultiplier,
            transparentBackground: transparentBackground
        )
        return try ImageCompressionService.encode(image, format: format, quality: quality)
    }

    /// Rasterizes a page without encoding it, so the caller can compress it off the main actor.
    @MainActor
    public func renderPageImage(
        page: ScreenshotPage,
        preset: CanvasPreset,
        format: RenderFormat = .png,
        scaleMultiplier: CGFloat = 1.0,
        transparentBackground: Bool = false
    ) throws -> CGImage {
        let outputScale = max(1, scaleMultiplier)
        let pixelWidth = max(
            1,
            Int((CGFloat(preset.pixelWidth) * outputScale).rounded())
        )
        let pixelHeight = max(
            1,
            Int((CGFloat(preset.pixelHeight) * outputScale).rounded())
        )

        // Guard against overflow in the bytesPerRow calculation below.
        guard
            pixelWidth > 0,
            pixelHeight > 0,
            pixelWidth.multipliedReportingOverflow(by: 4).overflow == false
        else {
            throw RenderFailure.invalidCanvasSize(width: pixelWidth, height: pixelHeight)
        }

        let canvasWidth = CGFloat(pixelWidth)
        let canvasHeight = CGFloat(pixelHeight)

        let renderView = ExportCanvasView(
            page: page,
            preset: preset,
            fileStore: fileStore,
            transparentBackground: transparentBackground && format == .png
        )
            .frame(width: canvasWidth, height: canvasHeight)

        let renderer = ImageRenderer(content: renderView)
        renderer.proposedSize = ProposedViewSize(width: canvasWidth, height: canvasHeight)
        renderer.scale = 1.0
        renderer.isOpaque = !transparentBackground || format == .jpeg

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
            ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(
            rawValue: CGImageAlphaInfo.premultipliedLast.rawValue
        )

        guard let bitmapContext = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else {
            throw RenderFailure.bitmapContextCreationFailed(width: pixelWidth, height: pixelHeight)
        }

        var cgImage: CGImage?
        renderer.render(rasterizationScale: 1) { _, renderInContext in
            renderInContext(bitmapContext)
            cgImage = bitmapContext.makeImage()
        }

        guard let cgImage else {
            throw RenderFailure.rasterizationFailed
        }

        return cgImage
    }
}

// MARK: - Read-Only Export Canvas View

public struct ExportCanvasView: View {
    public let page: ScreenshotPage
    public let preset: CanvasPreset
    public let fileStore: ProjectFileStore
    public let transparentBackground: Bool
    
    public init(
        page: ScreenshotPage,
        preset: CanvasPreset,
        fileStore: ProjectFileStore = ProjectFileStore(),
        transparentBackground: Bool = false
    ) {
        self.page = page
        self.preset = preset
        self.fileStore = fileStore
        self.transparentBackground = transparentBackground
    }
    
    public var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width
            let h = geometry.size.height
            
            ZStack {
                // Render Background
                if !transparentBackground {
                    PageBackgroundView(background: page.background)
                }
                
                // Render Elements in Z-Index Order
                ForEach(page.elements.sorted(by: { $0.zIndex < $1.zIndex })) { element in
                    if !element.isHidden {
                        placedElement(element, canvasWidth: w, canvasHeight: h)
                    }
                }
            }
            // Layers may bleed off the page; previews must crop them the way an export does.
            .frame(width: w, height: h)
            .clipped()
        }
        // Materials render as empty pixels through `ImageRenderer`, so every glass surface in
        // this tree draws its opaque approximation instead. Setting it once here covers the
        // whole element tree.
        .environment(\.glassRenderMode, .rasterized)
        // Design tokens resolve per appearance, but an exported screenshot must look the same
        // no matter which theme the person is using the app in. Pinning the export tree to dark
        // keeps output deterministic — and keeps in-app thumbnails matching the real export.
        .environment(\.colorScheme, .dark)
    }

    /// Positions one element on the export canvas using the same geometry the editor uses.
    private func placedElement(
        _ element: CanvasElement,
        canvasWidth: CGFloat,
        canvasHeight: CGFloat
    ) -> some View {
        let deviceFrameRotation = element.elementType == .screenshot
            ? DeviceFrameOrientationTransform.rotationDegrees(for: element.frameOrientationRaw)
            : 0

        return ElementContentView(
            element: element,
            canvasWidth: canvasWidth,
            canvasHeight: canvasHeight,
            fileStore: fileStore
        )
        .frame(
            width: element.normalizedWidth * canvasWidth,
            height: element.normalizedHeight * canvasHeight
        )
        .rotationEffect(.degrees(element.rotationDegrees + deviceFrameRotation))
        .opacity(element.opacity)
        .position(
            x: element.normalizedCenterX * canvasWidth,
            y: element.normalizedCenterY * canvasHeight
        )
    }
}
