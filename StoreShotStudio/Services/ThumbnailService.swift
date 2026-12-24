import SwiftUI
import Observation
import os

// MARK: - Thumbnail Service

/// Rasterizes page previews once and caches the result.
///
/// The project list used to embed a live `ExportCanvasView` per preview — up to four per card —
/// so scrolling re-evaluated every element of every visible page on each frame. Rendering each
/// page to a bitmap once and reusing it keeps scrolling cost independent of how complex the
/// pages are.
///
/// Thumbnails go through the same `ExportCanvasView` the exporter uses, so a card preview can't
/// drift from the image the person actually gets.
@Observable
@MainActor
public final class ThumbnailService {
    /// Identifies one rendered bitmap.
    ///
    /// The whole page is part of the key rather than an id plus a timestamp: any edit produces a
    /// different `ScreenshotPage` value, which misses the cache and re-renders. Keying on a
    /// separate revision stamp would leave stale previews behind whenever a mutation path forgot
    /// to bump it, and `updateProject(persist:)` has exactly that shape.
    public struct Key: Hashable, Sendable {
        public let page: ScreenshotPage
        public let pixelWidth: Int
        public let pixelHeight: Int
    }

    private var memoryCache: [Key: Image] = [:]
    /// Insertion order, used to evict the oldest entries once `cacheLimit` is exceeded.
    private var insertionOrder: [Key] = []
    private let cacheLimit: Int
    private let fileStore: ProjectFileStore

    static let log = Logger(subsystem: "com.storeshot.studio", category: "ThumbnailService")

    public init(fileStore: ProjectFileStore = ProjectFileStore(), cacheLimit: Int = 60) {
        self.fileStore = fileStore
        self.cacheLimit = max(1, cacheLimit)
    }

    /// Returns an already-rendered thumbnail, or `nil` when one has to be produced first.
    public func cachedThumbnail(for key: Key) -> Image? {
        memoryCache[key]
    }

    /// Renders a page thumbnail at `size`, reusing the cached bitmap when one exists.
    ///
    /// `displayScale` should be the view's own scale so the bitmap matches the screen it lands on;
    /// it is clamped because an oversized backing store costs memory without looking better.
    public func thumbnail(
        for page: ScreenshotPage,
        preset: CanvasPreset,
        size: CGSize,
        displayScale: CGFloat
    ) -> Image? {
        let scale = min(max(1, displayScale), 3)
        let pixelWidth = Int((size.width * scale).rounded())
        let pixelHeight = Int((size.height * scale).rounded())

        guard pixelWidth > 0, pixelHeight > 0 else { return nil }

        let key = Key(
            page: page,
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight
        )

        if let cached = memoryCache[key] {
            return cached
        }

        // Lay the page out at its real aspect ratio and let the caller crop. Squeezing it into a
        // differently shaped slot would move every layer.
        let aspectRatio = max(0.01, CGFloat(preset.aspectRatio))
        let canvasWidth = max(size.width, size.height * aspectRatio)
        let canvasSize = CGSize(width: canvasWidth, height: canvasWidth / aspectRatio)

        guard let rendered = render(page: page, preset: preset, size: canvasSize, scale: scale) else {
            return nil
        }

        store(rendered, for: key)
        return rendered
    }

    /// Drops every cached bitmap. Call when memory pressure is reported.
    public func clearCache() {
        memoryCache.removeAll()
        insertionOrder.removeAll()
    }

    /// Removes cached bitmaps for a page across every size and revision.
    public func invalidate(pageID: UUID) {
        let staleKeys = insertionOrder.filter { $0.page.id == pageID }
        for key in staleKeys {
            memoryCache.removeValue(forKey: key)
        }
        insertionOrder.removeAll { $0.page.id == pageID }
    }

    private func store(_ image: Image, for key: Key) {
        memoryCache[key] = image
        insertionOrder.append(key)

        while insertionOrder.count > cacheLimit {
            let evicted = insertionOrder.removeFirst()
            memoryCache.removeValue(forKey: evicted)
        }
    }

    /// Rasterizes one page through the export view tree.
    private func render(
        page: ScreenshotPage,
        preset: CanvasPreset,
        size: CGSize,
        scale: CGFloat
    ) -> Image? {
        let renderView = ExportCanvasView(
            page: page,
            preset: preset,
            fileStore: fileStore
        )
            .frame(width: size.width, height: size.height)

        let renderer = ImageRenderer(content: renderView)
        renderer.proposedSize = ProposedViewSize(width: size.width, height: size.height)
        renderer.scale = scale
        renderer.isOpaque = true

        guard let cgImage = renderer.cgImage else {
            Self.log.error(
                "Thumbnail rasterization failed for page \"\(page.pageName, privacy: .public)\""
            )
            return nil
        }

        // `decorative` because a thumbnail is a redundant visual of content already labelled by
        // the surrounding card; it must not add a second announcement for VoiceOver.
        return Image(decorative: cgImage, scale: scale)
    }
}

// MARK: - Environment Access

private struct ThumbnailServiceKey: @preconcurrency EnvironmentKey {
    @MainActor static let defaultValue = ThumbnailService()
}

extension EnvironmentValues {
    /// The shared thumbnail cache for the current view tree.
    public var thumbnailService: ThumbnailService {
        get { self[ThumbnailServiceKey.self] }
        set { self[ThumbnailServiceKey.self] = newValue }
    }
}

// MARK: - Cached Page Thumbnail

/// Draws a page preview from the thumbnail cache instead of a live view tree.
///
/// Drop-in replacement for embedding `ExportCanvasView` directly in a list row. The rendered
/// bitmap is identical to what the exporter produces, but costs one rasterization per page and
/// size rather than a full layout pass on every frame.
public struct PageThumbnailView: View {
    private let page: ScreenshotPage
    private let preset: CanvasPreset
    private let size: CGSize

    @Environment(\.thumbnailService) private var thumbnailService
    @Environment(\.displayScale) private var displayScale

    @State private var image: Image?

    public init(page: ScreenshotPage, preset: CanvasPreset, size: CGSize) {
        self.page = page
        self.preset = preset
        self.size = size
    }

    public var body: some View {
        ZStack {
            if let image {
                image
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else {
                // Shown only for the frame before the first render lands, and as the fallback if
                // rasterization fails — a page background alone still reads as the right project.
                PageBackgroundView(background: page.background)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        // Keyed on the values that change the bitmap so an edit or a resize re-renders, while a
        // plain scroll pass reuses the cached image.
        .task(id: RenderIdentity(page: page, size: size, scale: displayScale)) {
            image = thumbnailService.thumbnail(
                for: page,
                preset: preset,
                size: size,
                displayScale: displayScale
            )
        }
    }

    /// The inputs that invalidate a rendered thumbnail.
    private struct RenderIdentity: Equatable {
        let page: ScreenshotPage
        let size: CGSize
        let scale: CGFloat
    }
}
