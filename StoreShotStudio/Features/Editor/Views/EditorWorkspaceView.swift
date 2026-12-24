import SwiftUI
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Editor Workspace View

enum EditorCanvasViewport {
    static let minimumZoom: CGFloat = 0.5
    static let maximumZoom: CGFloat = 2
    static let fitZoom: CGFloat = 1
    static let zoomStep: CGFloat = 0.1

    static func clampedZoom(_ zoom: CGFloat) -> CGFloat {
        min(max(zoom, minimumZoom), maximumZoom)
    }

    static func clampedOffset(
        _ offset: CGSize,
        canvasSize: CGSize,
        viewportSize: CGSize,
        zoom: CGFloat
    ) -> CGSize {
        let maximumX = max(0, (canvasSize.width * zoom - viewportSize.width) / 2)
        let maximumY = max(0, (canvasSize.height * zoom - viewportSize.height) / 2)

        return CGSize(
            width: min(max(offset.width, -maximumX), maximumX),
            height: min(max(offset.height, -maximumY), maximumY)
        )
    }

    static func offsetKeepingAnchor(
        startOffset: CGSize,
        anchor: CGPoint,
        viewportSize: CGSize,
        startZoom: CGFloat,
        newZoom: CGFloat
    ) -> CGSize {
        guard startZoom > 0 else { return startOffset }

        let viewportCenter = CGPoint(
            x: viewportSize.width / 2,
            y: viewportSize.height / 2
        )
        let zoomRatio = newZoom / startZoom
        let anchorFromCanvasCenter = CGPoint(
            x: anchor.x - viewportCenter.x - startOffset.width,
            y: anchor.y - viewportCenter.y - startOffset.height
        )

        return CGSize(
            width: startOffset.width + anchorFromCanvasCenter.x * (1 - zoomRatio),
            height: startOffset.height + anchorFromCanvasCenter.y * (1 - zoomRatio)
        )
    }
}

private enum EditorSaveState: Equatable {
    case saving
    case saved

    var title: String {
        switch self {
        case .saving: return "Saving…"
        case .saved: return "Saved"
        }
    }

    var iconName: String {
        switch self {
        case .saving: return "arrow.triangle.2.circlepath"
        case .saved: return "checkmark.circle.fill"
        }
    }
}

enum EditorDeviceSuggestion {
    static func profile(
        pixelWidth: Int,
        pixelHeight: Int,
        platform: TargetPlatform
    ) -> DeviceFrameProfile {
        let isLandscape = pixelWidth > pixelHeight
        let sourceWidth = Double(isLandscape ? pixelHeight : pixelWidth)
        let sourceHeight = Double(isLandscape ? pixelWidth : pixelHeight)
        let sourceAspect = sourceWidth / max(sourceHeight, 1)

        let candidates: [DeviceFrameProfile] = [
            .iPhone15Pro,
            .iPhone15ProMax,
            .pixel8,
            .iPadPro11
        ]

        let bestMatch = candidates.min { lhs, rhs in
            score(lhs, width: sourceWidth, height: sourceHeight, aspect: sourceAspect)
                < score(rhs, width: sourceWidth, height: sourceHeight, aspect: sourceAspect)
        }

        guard let bestMatch else { return .fallbackPhone }
        let bestScore = score(
            bestMatch,
            width: sourceWidth,
            height: sourceHeight,
            aspect: sourceAspect
        )

        if bestScore < 0.32 {
            return bestMatch
        }

        if sourceAspect > 0.62 {
            return .iPadPro11
        }
        return platform == .googlePlay ? .pixel8 : .iPhone15Pro
    }

    static func orientation(pixelWidth: Int, pixelHeight: Int) -> String {
        pixelWidth > pixelHeight ? "Landscape" : "Portrait"
    }

    private static func score(
        _ profile: DeviceFrameProfile,
        width: Double,
        height: Double,
        aspect: Double
    ) -> Double {
        let widthDelta = abs(width - profile.displayWidthPixels) / max(profile.displayWidthPixels, 1)
        let heightDelta = abs(height - profile.displayHeightPixels) / max(profile.displayHeightPixels, 1)
        let aspectDelta = abs(aspect - profile.portraitDisplayAspectRatio)
        return widthDelta + heightDelta + (aspectDelta * 2)
    }
}

/// Main Editor Workspace matching Stitch exports 10_main_editor_workspace.html, 07_screenshot_tool_panel.html, and 03_layers_panel.html
public struct EditorWorkspaceView: View {
    @Environment(\.appEnvironment) private var env
    @State public var project: StoreProject
    
    @State private var activeTool: EditorTool? = nil
    @State private var activePageIndex: Int = 0
    @State private var selectedElementId: UUID? = nil
    /// Which pane the elements sheet opens on — the library when adding, the editor when editing.
    @State private var elementsInspectorTab: ElementsInspectorView.InspectorTab = .library
    @State private var zoomScale: CGFloat = 1.0
    /// The zoom the canvas is currently laid out at. See `settleCanvasLayout()`.
    @State private var canvasLayoutZoom: CGFloat = 1.0
    @State private var canvasOffset: CGSize = .zero
    @State private var panStartOffset: CGSize?
    @State private var pinchStartZoom: CGFloat?
    @State private var pinchStartOffset: CGSize?
    @State private var undoManager = UndoManagerService()
    @State private var isPreviewActive = false
    @State private var isShowingExportSheet = false
    @State private var isShowingDeviceInspector = false
    @State private var isShowingScreenshotPicker = false
    @State private var pendingScreenshotItems: [PhotosPickerItem] = []
    @State private var isImportingScreenshot = false
    @State private var importedItemCount = 0
    @State private var totalImportItemCount = 0
    @State private var importErrorMessage: String?
    @State private var autosaveTask: Task<Void, Never>?
    @State private var toastTask: Task<Void, Never>?
    @State private var saveState: EditorSaveState = .saved
    @State private var toastMessage: String?
    @State private var isShowingProjectDetails = false
    @State private var isShowingGestureHint = false
    @State private var dismissedEmptyStatePageIDs: Set<UUID> = []
    @State private var pageIDBeingRenamed: UUID?
    @State private var pageRenameDraft = ""
    @State private var canvasColorPickingSession: CanvasColorPickingSession?
    @AppStorage("hasSeenEditorCanvasGestures") private var hasSeenCanvasGestures = false
    
    public init(project: StoreProject) {
        self._project = State(initialValue: project)
    }
    
    private var currentPage: Binding<ScreenshotPage> {
        Binding(
            get: {
                if project.pages.indices.contains(activePageIndex) {
                    return project.pages[activePageIndex]
                }
                return ScreenshotPage(pageName: "Canvas", orderIndex: 0)
            },
            set: { newPage in
                if project.pages.indices.contains(activePageIndex) {
                    project.pages[activePageIndex] = newPage
                }
            }
        )
    }

    private var selectedElement: CanvasElement? {
        guard
            project.pages.indices.contains(activePageIndex),
            let selectedElementId
        else {
            return nil
        }

        return project.pages[activePageIndex].elements.first {
            $0.id == selectedElementId
        }
    }

    private var hasExportableContent: Bool {
        project.pages.contains { page in
            page.elements.contains { element in
                guard !element.isHidden else { return false }
                switch element.elementType {
                case .screenshot:
                    return element.imageRelativePath != nil
                case .text:
                    return !(element.textContent ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                default:
                    return true
                }
            }
        }
    }

    private func recordSnapshot() {
        undoManager.registerSnapshot(project)
        project.updatedDate = Date()
    }

    private func synchronizeProject(_ updatedProject: StoreProject) {
        saveState = .saving
        env.updateProject(updatedProject, persist: false)
        autosaveTask?.cancel()
        autosaveTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                return
            }

            guard !Task.isCancelled else { return }
            env.persistProject(updatedProject)
            withAnimation(.easeOut(duration: 0.2)) {
                saveState = .saved
            }
        }
    }

    private func flushProject() {
        autosaveTask?.cancel()
        env.updateProject(project)
        saveState = .saved
    }

    @MainActor
    private func beginCanvasColorPicking(target: BackgroundColorTarget) {
        guard project.pages.indices.contains(activePageIndex) else { return }

        let sampleWidth: CGFloat = 390
        let sampleHeight = sampleWidth / max(project.preset.aspectRatio, 0.01)
        let renderView = ExportCanvasView(
            page: project.pages[activePageIndex],
            preset: project.preset,
            fileStore: env.projectFileStore
        )
        .frame(width: sampleWidth, height: sampleHeight)
        let renderer = ImageRenderer(content: renderView)
        renderer.proposedSize = ProposedViewSize(width: sampleWidth, height: sampleHeight)
        renderer.scale = 1
        renderer.isOpaque = true

        guard
            let image = renderer.cgImage,
            let sampleBuffer = CanvasColorSampleBuffer(image: image)
        else {
            showToast("Couldn’t prepare the canvas eyedropper")
            return
        }

        let initialLocation = CGPoint(x: 0.5, y: 0.5)
        let initialHex = sampleBuffer.hexColor(at: initialLocation)
        canvasColorPickingSession = CanvasColorPickingSession(
            target: target,
            originalBackground: project.pages[activePageIndex].background,
            sampleBuffer: sampleBuffer,
            normalizedLocation: initialLocation,
            sampledHex: initialHex
        )
        selectedElementId = nil
        activeTool = nil
        applySampledCanvasColor(initialHex, to: target)
    }

    private func updateCanvasColorPicker(to normalizedLocation: CGPoint) {
        guard var session = canvasColorPickingSession else { return }

        let clampedLocation = CGPoint(
            x: min(max(normalizedLocation.x, 0), 1),
            y: min(max(normalizedLocation.y, 0), 1)
        )
        let hex = session.sampleBuffer.hexColor(at: clampedLocation)
        session.normalizedLocation = clampedLocation
        session.sampledHex = hex
        canvasColorPickingSession = session
        applySampledCanvasColor(hex, to: session.target)
    }

    private func cancelCanvasColorPicking() {
        guard
            let session = canvasColorPickingSession,
            project.pages.indices.contains(activePageIndex)
        else { return }

        project.pages[activePageIndex].background = session.originalBackground
        canvasColorPickingSession = nil
    }

    private func commitCanvasColorPicking() {
        guard
            let session = canvasColorPickingSession,
            project.pages.indices.contains(activePageIndex)
        else { return }

        let selectedBackground = project.pages[activePageIndex].background
        project.pages[activePageIndex].background = session.originalBackground
        recordSnapshot()
        project.pages[activePageIndex].background = selectedBackground
        canvasColorPickingSession = nil
        showToast("Canvas color applied")
    }

    private func applySampledCanvasColor(
        _ hex: String,
        to target: BackgroundColorTarget
    ) {
        guard project.pages.indices.contains(activePageIndex) else { return }

        switch target {
        case .primary:
            project.pages[activePageIndex].background.primaryColorHex = hex
        case .secondary:
            project.pages[activePageIndex].background.secondaryColorHex = hex
        }
    }

    private func addPage() {
        recordSnapshot()
        let sourcePage = project.pages.indices.contains(activePageIndex)
            ? project.pages[activePageIndex]
            : nil
        let newPage = ScreenshotPage(
            pageName: "Page \(project.pages.count + 1)",
            orderIndex: project.pages.count,
            background: sourcePage?.background ?? .defaultDark,
            elements: sourcePage.map(styledElementsForNewPage(from:)) ?? []
        )
        project.pages.append(newPage)
        activePageIndex = project.pages.count - 1
        selectedElementId = nil
        fitCanvas()
    }

    private func duplicatePage(at index: Int) {
        guard project.pages.indices.contains(index) else { return }
        recordSnapshot()

        let source = project.pages[index]
        let duplicate = ScreenshotPage(
            pageName: "\(source.pageName) Copy",
            orderIndex: index + 1,
            background: source.background,
            elements: source.elements.map {
                duplicateElement($0, centerOffset: 0, zIndex: $0.zIndex)
            }
        )
        project.pages.insert(duplicate, at: index + 1)
        normalizePageOrder()
        activePageIndex = index + 1
        selectedElementId = nil
        fitCanvas()
    }

    private func deletePage(at index: Int) {
        guard project.pages.count > 1, project.pages.indices.contains(index) else { return }
        recordSnapshot()
        project.pages.remove(at: index)
        normalizePageOrder()
        activePageIndex = min(activePageIndex, project.pages.count - 1)
        selectedElementId = nil
        fitCanvas()
    }

    private func normalizePageOrder() {
        for index in project.pages.indices {
            project.pages[index].orderIndex = index
        }
    }

    private var pageRenameAlertIsPresented: Binding<Bool> {
        Binding(
            get: { pageIDBeingRenamed != nil },
            set: { isPresented in
                if !isPresented {
                    cancelPageRename()
                }
            }
        )
    }

    private var cleanedPageRenameDraft: String {
        pageRenameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func beginPageRename(_ page: ScreenshotPage) {
        pageRenameDraft = page.pageName
        pageIDBeingRenamed = page.id
    }

    private func cancelPageRename() {
        pageIDBeingRenamed = nil
        pageRenameDraft = ""
    }

    private func commitPageRename() {
        guard let pageIDBeingRenamed,
              let pageIndex = project.pages.firstIndex(where: { $0.id == pageIDBeingRenamed })
        else {
            cancelPageRename()
            return
        }

        let newName = String(cleanedPageRenameDraft.prefix(60))
        guard !newName.isEmpty else { return }

        if project.pages[pageIndex].pageName != newName {
            recordSnapshot()
            project.pages[pageIndex].pageName = newName
        }
        cancelPageRename()
    }

    private func editSelectedElement() {
        guard let selectedElement else { return }

        switch selectedElement.elementType {
        case .text:
            activeTool = .text
        case .screenshot:
            activeTool = .screenshot
        case .deviceFrame:
            isShowingDeviceInspector = true
        default:
            // Everything else (cards, badges, charts, icons, shapes…) is edited in the elements
            // sheet. Open its editor pane rather than the library — the person already has the
            // element they want, so offering the insert grid was a dead end.
            elementsInspectorTab = .editor
            activeTool = .elements
        }
    }

    /// The text styles offered when adding text from the Text tool.
    ///
    /// These mirror the presets in the elements library so a headline added here and a headline
    /// added there are the same object — otherwise the two entry points would drift apart.
    enum TextPreset: String, CaseIterable, Identifiable {
        case headline
        case subheading
        case body
        case caption

        var id: String { rawValue }

        var title: String {
            switch self {
            case .headline: return "Headline"
            case .subheading: return "Subheading"
            case .body: return "Body Text"
            case .caption: return "Caption"
            }
        }

        var sampleText: String {
            switch self {
            case .headline: return "Big Bold Headline"
            case .subheading: return "A supporting subheading"
            case .body: return "Describe the feature in a sentence or two."
            case .caption: return "Small caption"
            }
        }

        var fontSize: Double {
            switch self {
            case .headline: return 36
            case .subheading: return 24
            case .body: return 16
            case .caption: return 12
            }
        }

        /// Roughly how much vertical space the preset needs at its font size.
        var normalizedHeight: Double {
            switch self {
            case .headline: return 0.15
            case .subheading: return 0.10
            case .body: return 0.09
            case .caption: return 0.06
            }
        }
    }

    /// Inserts a text element and selects it so the sheet flips straight to the formatting controls.
    ///
    /// New text lands below whatever is already on the page rather than always at the same spot —
    /// adding three headlines in a row used to stack them exactly on top of each other.
    private func addTextElement(_ preset: TextPreset) {
        guard project.pages.indices.contains(activePageIndex) else { return }

        recordSnapshot()

        let existingTextCount = project.pages[activePageIndex].elements
            .filter { $0.elementType == .text }
            .count
        let verticalOffset = Double(existingTextCount % 5) * 0.06
        let nextZIndex = (project.pages[activePageIndex].elements.map(\.zIndex).max() ?? -1) + 1

        let element = CanvasElement(
            name: preset.title,
            elementType: .text,
            normalizedCenterX: 0.5,
            normalizedCenterY: min(0.25 + verticalOffset, 0.9),
            normalizedWidth: 0.7,
            normalizedHeight: preset.normalizedHeight,
            zIndex: nextZIndex,
            textContent: preset.sampleText,
            textFontSize: preset.fontSize
        )

        project.pages[activePageIndex].elements.append(element)
        selectedElementId = element.id
    }

    /// Shown by the Text tool when nothing is selected.
    ///
    /// No selection means the person opened this tool to *add* text rather than restyle it, so the
    /// old "tap a text headline on the canvas" message left them with nothing to do. Inserting a
    /// preset selects it, which flips this pane straight to the formatting controls.
    private var addTextPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add Text")
                        .font(DesignTokens.Typography.headlineSm)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Text("Pick a style to drop it on the canvas, or tap text already there to restyle it.")
                        .font(DesignTokens.Typography.bodyMd)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }

                ForEach(TextPreset.allCases) { preset in
                    Button {
                        addTextElement(preset)
                    } label: {
                        HStack(spacing: DesignTokens.Spacing.md) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.title)
                                    .font(DesignTokens.Typography.labelMd)
                                    .foregroundStyle(DesignTokens.Colors.onBackground)
                                Text(preset.sampleText)
                                    .font(.system(size: CGFloat(min(preset.fontSize, 20)), weight: .semibold))
                                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(DesignTokens.Colors.primary)
                        }
                        .padding(DesignTokens.Spacing.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassSurface(.card, cornerRadius: DesignTokens.Radii.lg)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(DesignTokens.Spacing.lg)
        }
    }

    private func duplicateSelectedElement() {
        guard
            project.pages.indices.contains(activePageIndex),
            let selectedElement
        else {
            return
        }

        recordSnapshot()
        let nextZIndex = (project.pages[activePageIndex].elements.map(\.zIndex).max() ?? -1) + 1
        let duplicate = duplicateElement(
            selectedElement,
            centerOffset: 0.035,
            zIndex: nextZIndex,
            name: "\(selectedElement.name) Copy"
        )
        project.pages[activePageIndex].elements.append(duplicate)
        selectedElementId = duplicate.id
    }

    private func toggleSelectedElementLock() {
        guard
            project.pages.indices.contains(activePageIndex),
            let selectedElementId,
            let elementIndex = project.pages[activePageIndex].elements.firstIndex(
                where: { $0.id == selectedElementId }
            )
        else {
            return
        }

        recordSnapshot()
        project.pages[activePageIndex].elements[elementIndex].isLocked.toggle()
    }

    private func deleteSelectedElement() {
        guard
            project.pages.indices.contains(activePageIndex),
            let selectedElementId
        else {
            return
        }

        recordSnapshot()
        withAnimation(.easeInOut(duration: 0.2)) {
            project.pages[activePageIndex].elements.removeAll {
                $0.id == selectedElementId
            }
            self.selectedElementId = nil
        }
    }

    private func importScreenshots(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty, project.pages.indices.contains(activePageIndex) else { return }

        isImportingScreenshot = true
        importedItemCount = 0
        totalImportItemCount = items.count
        importErrorMessage = nil
        let projectSnapshot = project

        Task { @MainActor in
            var payloads: [ImportedImagePayload] = []
            var failedImports = 0
            let importService = ImageImportService()

            for (index, item) in items.enumerated() {
                do {
                    guard let data = try await item.loadTransferable(type: Data.self) else {
                        failedImports += 1
                        importedItemCount = index + 1
                        continue
                    }

                    let payload = try await importService.processAndSaveImageData(
                        data,
                        originalFilename: "Screenshot_\(Int(Date().timeIntervalSince1970))_\(index + 1).png",
                        for: projectSnapshot
                    )
                    payloads.append(payload)
                } catch is CancellationError {
                    return
                } catch {
                    failedImports += 1
                }

                importedItemCount = index + 1
            }

            defer {
                isImportingScreenshot = false
                pendingScreenshotItems = []
                importedItemCount = 0
                totalImportItemCount = 0
            }

            guard !payloads.isEmpty else {
                importErrorMessage = "The selected images could not be imported. Please try PNG or JPEG screenshots."
                return
            }

            recordSnapshot()
            let pagesCreated = applyImportedPayloads(payloads)
            let lowResolutionCount = payloads.filter(\.isLowResolution).count
            let pageLabel = pagesCreated == 1 ? "new page" : "new pages"
            var summary = payloads.count == 1
                ? "Screenshot imported and framed"
                : "\(payloads.count) screenshots ready • \(pagesCreated) \(pageLabel)"

            if lowResolutionCount > 0 {
                summary += " • \(lowResolutionCount) may be low resolution"
            }
            showToast(summary)

            if failedImports > 0 {
                importErrorMessage = "\(failedImports) selected image\(failedImports == 1 ? "" : "s") could not be imported."
            }
        }
    }

    @discardableResult
    private func applyImportedPayloads(_ payloads: [ImportedImagePayload]) -> Int {
        guard project.pages.indices.contains(activePageIndex) else { return 0 }

        var workingPageIndex = activePageIndex
        var pagesCreated = 0
        var lastSelectedElementID: UUID?

        for payload in payloads {
            let pageHasScreenshot = project.pages[workingPageIndex].elements.contains {
                $0.elementType == .screenshot && $0.imageRelativePath != nil
            }

            if pageHasScreenshot {
                let sourcePage = project.pages[workingPageIndex]
                let newPage = ScreenshotPage(
                    pageName: "Page \(project.pages.count + 1)",
                    orderIndex: workingPageIndex + 1,
                    background: sourcePage.background,
                    elements: sourcePage.elements.map {
                        duplicateElement($0, centerOffset: 0, zIndex: $0.zIndex)
                    }
                )
                project.pages.insert(newPage, at: workingPageIndex + 1)
                workingPageIndex += 1
                pagesCreated += 1
            }

            lastSelectedElementID = apply(
                payload,
                toPageAt: workingPageIndex
            )
        }

        normalizePageOrder()
        activePageIndex = workingPageIndex
        selectedElementId = lastSelectedElementID
        fitCanvas()
        return pagesCreated
    }

    private func apply(
        _ payload: ImportedImagePayload,
        toPageAt pageIndex: Int
    ) -> UUID? {
        guard project.pages.indices.contains(pageIndex) else { return nil }

        let profile = EditorDeviceSuggestion.profile(
            pixelWidth: payload.pixelWidth,
            pixelHeight: payload.pixelHeight,
            platform: project.platform
        )
        let orientation = EditorDeviceSuggestion.orientation(
            pixelWidth: payload.pixelWidth,
            pixelHeight: payload.pixelHeight
        )

        if let screenshotIndex = project.pages[pageIndex].elements.firstIndex(
            where: { $0.elementType == .screenshot }
        ) {
            let current = project.pages[pageIndex].elements[screenshotIndex]
            let size = DeviceFrameSizing.normalizedSize(
                profile: profile,
                orientationRaw: orientation,
                canvasAspectRatio: Double(project.preset.aspectRatio),
                currentWidth: current.normalizedWidth,
                currentHeight: current.normalizedHeight
            )
            project.pages[pageIndex].elements[screenshotIndex].name = profile.displayName
            project.pages[pageIndex].elements[screenshotIndex].imageRelativePath = payload.relativeWorkingPath
            project.pages[pageIndex].elements[screenshotIndex].deviceFrameModelRaw = profile.id
            project.pages[pageIndex].elements[screenshotIndex].frameStyleRaw = "Minimal"
            project.pages[pageIndex].elements[screenshotIndex].frameOrientationRaw = orientation
            project.pages[pageIndex].elements[screenshotIndex].normalizedWidth = size.width
            project.pages[pageIndex].elements[screenshotIndex].normalizedHeight = size.height
            project.pages[pageIndex].elements[screenshotIndex].isAspectRatioLocked = true
            return project.pages[pageIndex].elements[screenshotIndex].id
        }

        let size = DeviceFrameSizing.normalizedSize(
            profile: profile,
            orientationRaw: orientation,
            canvasAspectRatio: Double(project.preset.aspectRatio)
        )
        let nextZIndex = (project.pages[pageIndex].elements.map(\.zIndex).max() ?? -1) + 1
        let screenshot = CanvasElement(
            name: profile.displayName,
            elementType: .screenshot,
            normalizedCenterX: 0.5,
            normalizedCenterY: 0.56,
            normalizedWidth: size.width,
            normalizedHeight: size.height,
            zIndex: nextZIndex,
            imageRelativePath: payload.relativeWorkingPath,
            cornerRadius: 24,
            shadowRadius: 16,
            deviceFrameModelRaw: profile.id,
            frameStyleRaw: "Minimal",
            frameOrientationRaw: orientation
        )
        project.pages[pageIndex].elements.append(screenshot)
        return screenshot.id
    }

    private func duplicateElement(
        _ element: CanvasElement,
        centerOffset: Double,
        zIndex: Int,
        name: String? = nil
    ) -> CanvasElement {
        CanvasElement(
            name: name ?? element.name,
            elementType: element.elementType,
            normalizedCenterX: min(0.94, element.normalizedCenterX + centerOffset),
            normalizedCenterY: min(0.94, element.normalizedCenterY + centerOffset),
            normalizedWidth: element.normalizedWidth,
            normalizedHeight: element.normalizedHeight,
            rotationDegrees: element.rotationDegrees,
            opacity: element.opacity,
            zIndex: zIndex,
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

    private func styledElementsForNewPage(from page: ScreenshotPage) -> [CanvasElement] {
        page.elements.map { element in
            var duplicate = duplicateElement(
                element,
                centerOffset: 0,
                zIndex: element.zIndex
            )
            if duplicate.elementType == .screenshot {
                duplicate.imageRelativePath = nil
                duplicate.name = "Screenshot Placeholder"
            }
            return duplicate
        }
    }

    private func pageNeedsScreenshot(_ page: ScreenshotPage) -> Bool {
        !page.elements.contains {
            $0.elementType == .screenshot && $0.imageRelativePath != nil
        }
    }

    private func movePage(_ sourceID: UUID, before destinationID: UUID) -> Bool {
        guard sourceID != destinationID,
              let sourceIndex = project.pages.firstIndex(where: { $0.id == sourceID }),
              project.pages.contains(where: { $0.id == destinationID })
        else {
            return false
        }

        recordSnapshot()
        let activePageID = project.pages.indices.contains(activePageIndex)
            ? project.pages[activePageIndex].id
            : nil
        let movingPage = project.pages.remove(at: sourceIndex)
        guard let destinationIndex = project.pages.firstIndex(where: { $0.id == destinationID }) else {
            return false
        }
        project.pages.insert(movingPage, at: destinationIndex)
        normalizePageOrder()
        if let activePageID,
           let updatedIndex = project.pages.firstIndex(where: { $0.id == activePageID }) {
            activePageIndex = updatedIndex
        }
        showToast("Pages reordered")
        return true
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.snappy) {
            toastMessage = message
        }
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                toastMessage = nil
            }
        }
    }

    private func setZoom(
        _ requestedZoom: CGFloat,
        canvasSize: CGSize,
        viewportSize: CGSize,
        anchor: CGPoint? = nil
    ) {
        let nextZoom = EditorCanvasViewport.clampedZoom(requestedZoom)
        let zoomAnchor = anchor ?? CGPoint(
            x: viewportSize.width / 2,
            y: viewportSize.height / 2
        )
        let nextOffset = EditorCanvasViewport.offsetKeepingAnchor(
            startOffset: canvasOffset,
            anchor: zoomAnchor,
            viewportSize: viewportSize,
            startZoom: zoomScale,
            newZoom: nextZoom
        )

        zoomScale = nextZoom
        canvasOffset = EditorCanvasViewport.clampedOffset(
            nextOffset,
            canvasSize: canvasSize,
            viewportSize: viewportSize,
            zoom: nextZoom
        )
    }

    /// Lays the canvas out at the current zoom once zooming pauses.
    ///
    /// `scaleEffect` only stretches pixels that were already drawn, so text and artwork look soft
    /// when enlarged. It keeps the gesture itself smooth; re-laying the canvas out afterwards
    /// redraws everything sharply at the size it is shown.
    private func settleCanvasLayout() async {
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        canvasLayoutZoom = max(EditorCanvasViewport.fitZoom, zoomScale)
    }

    private func fitCanvas() {
        zoomScale = EditorCanvasViewport.fitZoom
        canvasOffset = .zero
        panStartOffset = nil
        pinchStartZoom = nil
        pinchStartOffset = nil
    }

    private func updateCanvasPan(
        translation: CGSize,
        canvasSize: CGSize,
        viewportSize: CGSize
    ) {
        guard zoomScale > EditorCanvasViewport.fitZoom else { return }

        if panStartOffset == nil {
            panStartOffset = canvasOffset
        }
        guard let panStartOffset else { return }

        canvasOffset = EditorCanvasViewport.clampedOffset(
            CGSize(
                width: panStartOffset.width + translation.width,
                height: panStartOffset.height + translation.height
            ),
            canvasSize: canvasSize,
            viewportSize: viewportSize,
            zoom: zoomScale
        )
    }

    private func endCanvasPan() {
        panStartOffset = nil
    }

    private func beginCanvasPinch() {
        pinchStartZoom = zoomScale
        pinchStartOffset = canvasOffset
    }

    private func updateCanvasPinch(
        magnification: CGFloat,
        anchor: CGPoint,
        canvasSize: CGSize,
        viewportSize: CGSize
    ) {
        if pinchStartZoom == nil || pinchStartOffset == nil {
            beginCanvasPinch()
        }
        guard let pinchStartZoom, let pinchStartOffset else { return }

        let nextZoom = EditorCanvasViewport.clampedZoom(
            pinchStartZoom * magnification
        )
        let nextOffset = EditorCanvasViewport.offsetKeepingAnchor(
            startOffset: pinchStartOffset,
            anchor: anchor,
            viewportSize: viewportSize,
            startZoom: pinchStartZoom,
            newZoom: nextZoom
        )

        zoomScale = nextZoom
        canvasOffset = EditorCanvasViewport.clampedOffset(
            nextOffset,
            canvasSize: canvasSize,
            viewportSize: viewportSize,
            zoom: nextZoom
        )
    }

    private func endCanvasPinch(
        canvasSize: CGSize,
        viewportSize: CGSize
    ) {
        canvasOffset = EditorCanvasViewport.clampedOffset(
            canvasOffset,
            canvasSize: canvasSize,
            viewportSize: viewportSize,
            zoom: zoomScale
        )
        pinchStartZoom = nil
        pinchStartOffset = nil
    }
 
    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.surfaceContainerLowest,
                    DesignTokens.Colors.background
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    DesignTokens.Colors.primaryContainer.opacity(0.14),
                    Color.clear
                ],
                center: .center,
                startRadius: 40,
                endRadius: 480
            )
            .ignoresSafeArea()

            if isPreviewActive {
                previewMode
                    .transition(.opacity)
            } else {
                VStack(spacing: 0) {
                    EditorTopToolbar(
                        projectName: project.name,
                        saveState: saveState,
                        canUndo: undoManager.canUndo,
                        canRedo: undoManager.canRedo,
                        canPreview: hasExportableContent,
                        canExport: hasExportableContent,
                        onBack: {
                            flushProject()
                            env.router.closeEditor()
                        },
                        onTitleTapped: {
                            isShowingProjectDetails = true
                        },
                        onUndo: {
                            if let previous = undoManager.undo(currentProject: project) {
                                withAnimation {
                                    project = previous
                                }
                            }
                        },
                        onRedo: {
                            if let next = undoManager.redo(currentProject: project) {
                                withAnimation {
                                    project = next
                                }
                            }
                        },
                        onPreview: {
                            guard hasExportableContent else { return }
                            withAnimation {
                                isPreviewActive = true
                            }
                        },
                        onExport: {
                            guard hasExportableContent else { return }
                            flushProject()
                            isShowingExportSheet = true
                        }
                    )
                    .disabled(canvasColorPickingSession != nil)

                    pageFilmstrip
                        .disabled(canvasColorPickingSession != nil)

                    canvasWorkspace
                        .padding(.horizontal, DesignTokens.Spacing.sm)
                        .padding(.vertical, 6)

                    GlassToolDock(
                        activeTool: $activeTool,
                        selectedElement: selectedElement,
                        onToolSelected: { tool in
                            if tool == .device {
                                isShowingDeviceInspector = true
                            } else if tool == .screenshot {
                                activeTool = nil
                                isShowingScreenshotPicker = true
                            } else if tool == .elements {
                                // Tapping "Elements" in the dock means "add something", so send the
                                // sheet back to the library — otherwise it would stay on the editor
                                // pane the Edit button last left it on.
                                elementsInspectorTab = .library
                            }
                        },
                        onEditSelection: editSelectedElement,
                        onDuplicateSelection: duplicateSelectedElement,
                        onArrangeSelection: {
                            activeTool = .layers
                        },
                        onToggleSelectionLock: toggleSelectedElementLock,
                        onDeleteSelection: deleteSelectedElement
                    )
                    .disabled(canvasColorPickingSession != nil)
                }
            }
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                EditorToastView(message: toastMessage)
                    .padding(.horizontal, DesignTokens.Spacing.lg)
                    .padding(.top, 62)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        // Workable Tool Inspector Sheet Router
        .sheet(item: $activeTool) { tool in
            Group {
                switch tool {
                case .templates:
                    TemplateInspectorView(
                        project: $project,
                        activePageIndex: activePageIndex,
                        onApplyTemplate: { template in
                            recordSnapshot()
                            let repo = TemplateRepository()
                            let cloned = repo.createProject(from: template, projectName: project.name, preset: project.preset)
                            project.pages = cloned.pages
                            activeTool = nil
                        }
                    )
                case .screenshot:
                    if let selectedId = selectedElementId,
                       let elemIndex = currentPage.wrappedValue.elements.firstIndex(where: { $0.id == selectedId }) {
                        ScreenshotToolPanelView(
                            element: Binding(
                                get: { currentPage.wrappedValue.elements[elemIndex] },
                                set: { currentPage.wrappedValue.elements[elemIndex] = $0 }
                            ),
                            onMutation: { recordSnapshot() }
                        )
                    } else {
                        VStack(spacing: DesignTokens.Spacing.md) {
                            Text("Screenshot Options")
                                .font(DesignTokens.Typography.headlineSm)
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                            Text("Tap a screenshot on the canvas to inspect framing, corner radius, and opacity.")
                                .font(DesignTokens.Typography.bodyMd)
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                .multilineTextAlignment(.center)
                            Spacer()
                        }
                        .padding(DesignTokens.Spacing.lg)
                    }
                case .device:
                    EmptyView()
                case .text:
                    // Only a *text* element belongs in the formatting pane. With a card selected,
                    // the old check still opened the text inspector, whose font and alignment
                    // controls do nothing for a card — so fall through to the add pane instead.
                    if let selectedId = selectedElementId,
                       let elemIndex = currentPage.wrappedValue.elements.firstIndex(where: { $0.id == selectedId }),
                       currentPage.wrappedValue.elements[elemIndex].elementType == .text {
                        TextInspectorView(
                            element: Binding(
                                get: { currentPage.wrappedValue.elements[elemIndex] },
                                set: { currentPage.wrappedValue.elements[elemIndex] = $0 }
                            ),
                            onMutation: { recordSnapshot() }
                        )
                    } else {
                        addTextPane
                    }
                case .elements:
                    ElementsInspectorView(
                        page: currentPage,
                        selectedElementId: $selectedElementId,
                        onMutation: { recordSnapshot() },
                        onElementInserted: {
                            activeTool = nil
                        },
                        initialTab: elementsInspectorTab
                    )
                case .background:
                    BackgroundInspectorView(
                        background: currentPage.background,
                        onApplyToAll: {
                            recordSnapshot()
                            let bg = currentPage.wrappedValue.background
                            for idx in project.pages.indices {
                                project.pages[idx].background = bg
                            }
                            activeTool = nil
                        },
                        onPickColorFromCanvas: beginCanvasColorPicking
                    )
                case .layers:
                    LayersPanelView(
                        page: currentPage,
                        selectedElementId: $selectedElementId,
                        onMutation: { recordSnapshot() }
                    )
                case .pages:
                    PagesInspectorView(
                        project: $project,
                        activePageIndex: $activePageIndex,
                        onMutation: { recordSnapshot() }
                    )
                }
            }
            .modifier(EditorInspectorGlassPanelModifier())
            #if os(iOS)
            .presentationDetents([.height(420), .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Color.clear)
            #endif
        }
        // Export Sheet Modal directly inside EditorWorkspaceView
        .sheet(isPresented: $isShowingExportSheet) {
            ExportSettingsView(
                project: project,
                currentPageID: project.pages.indices.contains(activePageIndex)
                    ? project.pages[activePageIndex].id
                    : nil
            )
        }
        .photosPicker(
            isPresented: $isShowingScreenshotPicker,
            selection: $pendingScreenshotItems,
            maxSelectionCount: 20,
            matching: .images
        )
        // Device Inspector as full-screen cover so it opens fully
        #if os(iOS)
        .fullScreenCover(isPresented: $isShowingDeviceInspector) {
            DeviceInspectorView(
                project: $project,
                page: currentPage,
                selectedElementId: $selectedElementId,
                onMutation: { recordSnapshot() }
            )
        }
        #else
        .sheet(isPresented: $isShowingDeviceInspector) {
            DeviceInspectorView(
                project: $project,
                page: currentPage,
                selectedElementId: $selectedElementId,
                onMutation: { recordSnapshot() }
            )
        }
        #endif
        .onChange(of: project) { _, updatedProject in
            synchronizeProject(updatedProject)
        }
        .onChange(of: pendingScreenshotItems) { _, items in
            guard !items.isEmpty else { return }
            importScreenshots(items)
        }
        .onChange(of: activePageIndex) { _, _ in
            selectedElementId = nil
            fitCanvas()
        }
        .onDisappear {
            flushProject()
        }
        .task {
            guard !hasSeenCanvasGestures else { return }
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) {
                isShowingGestureHint = true
            }
            hasSeenCanvasGestures = true
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                isShowingGestureHint = false
            }
        }
        .alert(project.name, isPresented: $isShowingProjectDetails) {
            Button("Done", role: .cancel) {}
        } message: {
            Text("\(project.preset.platform.rawValue)\n\(project.preset.pixelWidth) × \(project.preset.pixelHeight) px")
        }
        .alert(
            "Import Incomplete",
            isPresented: Binding(
                get: { importErrorMessage != nil },
                set: { if !$0 { importErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                importErrorMessage = nil
            }
        } message: {
            Text(importErrorMessage ?? "Please try again.")
        }
    }

    private var pageFilmstrip: some View {
        HStack(spacing: 7) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Pages")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Text("\(min(activePageIndex + 1, max(project.pages.count, 1)))/\(max(project.pages.count, 1))")
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.84))
                    .monospacedDigit()
            }
            .frame(width: 38, alignment: .leading)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 7) {
                        ForEach(Array(project.pages.enumerated()), id: \.element.id) { index, page in
                            let isSelected = activePageIndex == index

                            Button {
                                withAnimation(.snappy) {
                                    activePageIndex = index
                                }
                            } label: {
                                ZStack(alignment: .topLeading) {
                                    PageThumbnailView(
                                        page: page,
                                        preset: project.preset,
                                        size: CGSize(width: 30, height: 44)
                                    )
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .allowsHitTesting(false)

                                    Text("\(index + 1)")
                                        .font(.system(size: 8, weight: .bold, design: .rounded))
                                        .foregroundStyle(DesignTokens.Colors.onPrimaryAction)
                                        .frame(width: 16, height: 16)
                                        .background(
                                            isSelected
                                                ? DesignTokens.Colors.primaryAction
                                                : Color.black.opacity(0.58),
                                            in: Circle()
                                        )
                                        .offset(x: 1, y: 1)
                                }
                                .padding(3)
                                .background(
                                    isSelected
                                        ? DesignTokens.Colors.primary.opacity(0.14)
                                        : DesignTokens.Colors.surfaceContainerLowest.opacity(0.74),
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10)
                                        .strokeBorder(
                                            isSelected
                                                ? DesignTokens.Colors.primary
                                                : DesignTokens.Colors.specular(0.08),
                                            lineWidth: isSelected ? 2 : 1
                                        )
                                }
                            }
                            .buttonStyle(.plain)
                            .id(page.id)
                            .draggable(page.id.uuidString)
                            .dropDestination(for: String.self) { values, _ in
                                guard let value = values.first,
                                      let sourceID = UUID(uuidString: value)
                                else {
                                    return false
                                }
                                return movePage(sourceID, before: page.id)
                            }
                            .accessibilityLabel("\(page.pageName), page \(index + 1)")
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                            .accessibilityAction(named: Text("Move page left")) {
                                guard index > 0 else { return }
                                _ = movePage(page.id, before: project.pages[index - 1].id)
                            }
                            .accessibilityAction(named: Text("Move page right")) {
                                guard index < project.pages.count - 1 else { return }
                                _ = movePage(project.pages[index + 1].id, before: page.id)
                            }
                            .accessibilityAction(named: Text("Rename page")) {
                                beginPageRename(page)
                            }
                            .contextMenu {
                                Button {
                                    beginPageRename(page)
                                } label: {
                                    Label("Rename Page", systemImage: "pencil")
                                }

                                Button {
                                    duplicatePage(at: index)
                                } label: {
                                    Label("Duplicate Page", systemImage: "plus.square.on.square")
                                }

                                Button {
                                    guard index > 0 else { return }
                                    _ = movePage(page.id, before: project.pages[index - 1].id)
                                } label: {
                                    Label("Move Left", systemImage: "arrow.left")
                                }
                                .disabled(index == 0)

                                Button {
                                    guard index < project.pages.count - 1 else { return }
                                    _ = movePage(project.pages[index + 1].id, before: page.id)
                                } label: {
                                    Label("Move Right", systemImage: "arrow.right")
                                }
                                .disabled(index >= project.pages.count - 1)

                                Button(role: .destructive) {
                                    deletePage(at: index)
                                } label: {
                                    Label("Delete Page", systemImage: "trash")
                                }
                                .disabled(project.pages.count <= 1)
                            }
                        }

                        Button(action: addPage) {
                            VStack(spacing: 3) {
                                Image(systemName: "plus")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("Add")
                                    .font(.system(size: 7.5, weight: .semibold, design: .rounded))
                            }
                                .foregroundStyle(DesignTokens.Colors.primary)
                                .frame(width: 40, height: 52)
                                .background(
                                    DesignTokens.Colors.primaryContainer.opacity(0.12),
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10)
                                        .strokeBorder(
                                            DesignTokens.Colors.primary.opacity(0.45),
                                            style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                                        )
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Add page")
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 4)
                }
                .onChange(of: activePageIndex) { _, newIndex in
                    guard project.pages.indices.contains(newIndex) else { return }
                    withAnimation(.snappy) {
                        proxy.scrollTo(project.pages[newIndex].id, anchor: .center)
                    }
                }
            }

            Button {
                activeTool = .pages
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "rectangle.stack")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Manage")
                        .font(.system(size: 7.5, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                .frame(width: 48, height: 48)
                .background(
                    DesignTokens.Colors.surfaceContainerHigh.opacity(0.56),
                    in: RoundedRectangle(cornerRadius: 12)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Manage pages")
            .accessibilityHint("Opens page reordering, duplication, and deletion controls")
        }
        .padding(.horizontal, DesignTokens.Spacing.gutter)
        .frame(height: 62)
        .background(DesignTokens.Colors.surfaceContainerLow.opacity(0.62))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(DesignTokens.Colors.specular(0.06))
                .frame(height: 1)
        }
        .alert("Rename Page", isPresented: pageRenameAlertIsPresented) {
            TextField("Page name", text: $pageRenameDraft)
                .textInputAutocapitalization(.words)

            Button("Cancel", role: .cancel) {
                cancelPageRename()
            }

            Button("Rename") {
                commitPageRename()
            }
            .disabled(cleanedPageRenameDraft.isEmpty)
        } message: {
            Text("Choose a clear name that describes this screenshot. Up to 60 characters.")
        }
    }

    private var canvasWorkspace: some View {
        GeometryReader { geometry in
            let stageInset: CGFloat = 12
            let stageCornerRadius = DesignTokens.Radii.xl2
            let availableWidth = max(100, geometry.size.width - (stageInset * 2))
            let availableHeight = max(140, geometry.size.height - (stageInset * 2))
            let aspectRatio = max(0.01, project.preset.aspectRatio)
            let fittedWidth = min(availableWidth, availableHeight * aspectRatio)
            let fittedHeight = fittedWidth / aspectRatio
            let canvasSize = CGSize(width: fittedWidth, height: fittedHeight)
            let viewportSize = CGSize(width: availableWidth, height: availableHeight)
            let sideGutter = max(0, (geometry.size.width - fittedWidth) / 2)
            let usesVerticalZoomControls = sideGutter >= 50
            let displayedCanvasRect = CGRect(
                x: (geometry.size.width - fittedWidth * zoomScale) / 2 + canvasOffset.width,
                y: (geometry.size.height - fittedHeight * zoomScale) / 2 + canvasOffset.height,
                width: fittedWidth * zoomScale,
                height: fittedHeight * zoomScale
            )

            ZStack {
                ZStack {
                    LinearGradient(
                        colors: [
                            DesignTokens.Colors.editorPasteboardTop,
                            DesignTokens.Colors.editorPasteboardBottom
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    RadialGradient(
                        colors: [
                            DesignTokens.Colors.specular(0.09),
                            Color.clear
                        ],
                        center: .top,
                        startRadius: 20,
                        endRadius: max(geometry.size.width, geometry.size.height) * 0.72
                    )

                    EditorPasteboardPattern()
                        .opacity(0.12)
                }

                if project.pages.isEmpty {
                    VStack(spacing: DesignTokens.Spacing.md) {
                        Image(systemName: "rectangle.stack.badge.plus")
                            .font(.system(size: 34, weight: .light))
                            .foregroundStyle(DesignTokens.Colors.primary)

                        Text("Start your screenshot set")
                            .font(DesignTokens.Typography.headlineSm)
                            .foregroundStyle(DesignTokens.Colors.onBackground)

                        Button("Add Page", action: addPage)
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundStyle(DesignTokens.Colors.onPrimaryAction)
                            .padding(.horizontal, 18)
                            .frame(height: 42)
                            .background(DesignTokens.Colors.primaryAction, in: Capsule())
                    }
                } else {
                    TabView(selection: $activePageIndex) {
                        ForEach(Array(project.pages.enumerated()), id: \.element.id) { idx, page in
                            ZStack {
                                // The page fills the paging viewport, while the canvas only occupies
                                // its fitted rect. Keep the empty pasteboard tappable so selection can
                                // be cleared without forcing the user to tap back inside the canvas.
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation {
                                            selectedElementId = nil
                                        }
                                    }
                                    .accessibilityHidden(true)

                                ZStack {
                                    CanvasView(
                                        page: Binding(
                                            get: { project.pages[idx] },
                                            set: { project.pages[idx] = $0 }
                                        ),
                                        preset: project.preset,
                                        selectedElementId: $selectedElementId,
                                        zoomScale: zoomScale / canvasLayoutZoom,
                                        isPanEnabled: zoomScale > EditorCanvasViewport.fitZoom,
                                        isZooming: pinchStartZoom != nil,
                                        cornerRadius: 14 * canvasLayoutZoom,
                                        onElementMutated: {
                                            recordSnapshot()
                                        },
                                        onCanvasPanChanged: { translation in
                                            updateCanvasPan(
                                                translation: translation,
                                                canvasSize: canvasSize,
                                                viewportSize: viewportSize
                                            )
                                        },
                                        onCanvasPanEnded: {
                                            endCanvasPan()
                                        }
                                    )

                                    RoundedRectangle(cornerRadius: 14 * canvasLayoutZoom)
                                        .strokeBorder(
                                            DesignTokens.Colors.specular(0.2),
                                            lineWidth: canvasLayoutZoom
                                        )
                                        .allowsHitTesting(false)
                                }
                                .frame(
                                    width: fittedWidth * canvasLayoutZoom,
                                    height: fittedHeight * canvasLayoutZoom
                                )
                                .background {
                                    RoundedRectangle(cornerRadius: 14 * canvasLayoutZoom)
                                        .fill(Color.black)
                                        .shadow(
                                            color: Color.black.opacity(0.52),
                                            radius: 20 * canvasLayoutZoom,
                                            x: 0,
                                            y: 12 * canvasLayoutZoom
                                        )
                                }
                                .scaleEffect(zoomScale / canvasLayoutZoom)
                                .frame(width: fittedWidth, height: fittedHeight)
                                .offset(canvasOffset)

                                if pageNeedsScreenshot(page),
                                   idx == activePageIndex,
                                   !dismissedEmptyStatePageIDs.contains(page.id) {
                                    EditorCanvasEmptyState(
                                        selectedItems: $pendingScreenshotItems,
                                        isImporting: isImportingScreenshot,
                                        importedItemCount: importedItemCount,
                                        totalImportItemCount: totalImportItemCount,
                                        maximumWidth: max(180, min(220, fittedWidth - 20)),
                                        onChooseTemplate: {
                                            activeTool = .templates
                                        },
                                        onDismiss: {
                                            withAnimation(.snappy) {
                                                _ = dismissedEmptyStatePageIDs.insert(page.id)
                                            }
                                        }
                                    )
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .accessibilityLabel("\(page.pageName), page \(idx + 1)")
                            .tag(idx)
                        }
                    }
                    #if os(iOS)
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    #endif
                    // The fitted canvas already accounts for `stageInset`. Keeping the
                    // paging viewport full-size lets a zoomed canvas expand into that
                    // inset instead of being clipped behind top and bottom bands.
                    #if canImport(UIKit)
                    .background {
                        EditorCanvasGestureBridge(
                            onPinchBegan: { _ in
                                beginCanvasPinch()
                            },
                            onPinchChanged: { magnification, anchor in
                                updateCanvasPinch(
                                    magnification: magnification,
                                    anchor: anchor,
                                    canvasSize: canvasSize,
                                    viewportSize: viewportSize
                                )
                            },
                            onPinchEnded: {
                                endCanvasPinch(
                                    canvasSize: canvasSize,
                                    viewportSize: viewportSize
                                )
                            },
                            onDoubleTap: {
                                withAnimation(.snappy) {
                                    fitCanvas()
                                }
                            },
                            onTwoFingerTap: {
                                withAnimation(.snappy) {
                                    setZoom(
                                        zoomScale - EditorCanvasViewport.zoomStep,
                                        canvasSize: canvasSize,
                                        viewportSize: viewportSize
                                    )
                                }
                            }
                        )
                    }
                    #endif
                    .task(id: zoomScale) {
                        await settleCanvasLayout()
                    }
                    .accessibilityHint(
                        "Pinch to zoom, drag the canvas to pan, or double-tap to fit."
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: stageCornerRadius))
            .overlay {
                zoomControls(
                    canvasSize: canvasSize,
                    viewportSize: viewportSize,
                    isVertical: usesVerticalZoomControls
                )
                .opacity(selectedElement == nil ? 1 : 0.72)
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity,
                    alignment: usesVerticalZoomControls ? .bottomTrailing : .bottom
                )
                .padding(.trailing, usesVerticalZoomControls ? 10 : 0)
                .padding(.bottom, usesVerticalZoomControls ? 10 : 2)
            }
            .overlay(alignment: .bottomLeading) {
                if isShowingGestureHint {
                    EditorGestureHint()
                        .padding(10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .overlay {
                if let canvasColorPickingSession {
                    CanvasColorEyedropperOverlay(
                        canvasRect: displayedCanvasRect,
                        session: canvasColorPickingSession,
                        onLocationChanged: updateCanvasColorPicker,
                        onCancel: cancelCanvasColorPicking,
                        onCommit: commitCanvasColorPicking
                    )
                    .transition(.opacity)
                }
            }
            .appShadow(DesignTokens.Shadows.cardShadow)
        }
    }

    private func zoomControls(
        canvasSize: CGSize,
        viewportSize: CGSize,
        isVertical: Bool
    ) -> some View {
        let layout = isVertical
            ? AnyLayout(VStackLayout(spacing: 0))
            : AnyLayout(HStackLayout(spacing: 1))

        return layout {
            Button {
                withAnimation(.snappy) {
                    setZoom(
                        zoomScale - EditorCanvasViewport.zoomStep,
                        canvasSize: canvasSize,
                        viewportSize: viewportSize
                    )
                }
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Zoom out")
            .accessibilityValue("\(Int(zoomScale * 100)) percent")
            .disabled(zoomScale <= EditorCanvasViewport.minimumZoom)

            Text("\(Int(zoomScale * 100))%")
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .frame(width: 38)

            Button {
                withAnimation(.snappy) {
                    setZoom(
                        zoomScale + EditorCanvasViewport.zoomStep,
                        canvasSize: canvasSize,
                        viewportSize: viewportSize
                    )
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Zoom in")
            .accessibilityValue("\(Int(zoomScale * 100)) percent")
            .disabled(zoomScale >= EditorCanvasViewport.maximumZoom)

            Divider()
                .frame(
                    width: isVertical ? 18 : nil,
                    height: isVertical ? nil : 16
                )
                .overlay(DesignTokens.Colors.specular(0.12))

            Button {
                withAnimation(.snappy) {
                    fitCanvas()
                }
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 32, height: 32)
            }
            .accessibilityLabel("Fit canvas")
            .accessibilityHint("Fits the canvas in the workspace")
        }
        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
        .buttonStyle(.plain)
        .padding(3)
        .glassSurface(.regular, cornerRadius: 16)
    }

    private var previewMode: some View {
        ZStack {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.surfaceContainerLowest,
                    DesignTokens.Colors.background
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    DesignTokens.Colors.primaryContainer.opacity(0.2),
                    Color.clear
                ],
                center: .center,
                startRadius: 40,
                endRadius: 360
            )
            .ignoresSafeArea()

            VStack(spacing: DesignTokens.Spacing.sm) {
                previewHeader

                previewStage

                previewPageBar
            }
            .padding(.horizontal, DesignTokens.Spacing.md)
            .padding(.top, DesignTokens.Spacing.xs)
            .padding(.bottom, DesignTokens.Spacing.sm)
        }
    }

    private var previewHeader: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Button {
                withAnimation(.snappy) {
                    isPreviewActive = false
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .frame(width: 38, height: 38)
                    .background(DesignTokens.Colors.surfaceContainerHighest.opacity(0.72), in: Circle())
            }
            .accessibilityLabel("Exit preview")

            VStack(alignment: .leading, spacing: 1) {
                Text("Preview")
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Text(project.name)
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    .lineLimit(1)
            }

            Spacer(minLength: DesignTokens.Spacing.xs)

            Button {
                isShowingExportSheet = true
            } label: {
                Label("Export", systemImage: "square.and.arrow.up")
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.onPrimaryAction)
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .background(DesignTokens.Colors.primaryAction, in: Capsule())
            }
            .accessibilityHint("Opens export settings")
        }
        .buttonStyle(.plain)
        .padding(7)
        .glassSurface(.prominent, cornerRadius: DesignTokens.Radii.xl2)
    }

    private var previewStage: some View {
        GeometryReader { geometry in
            let stageInset: CGFloat = 14
            let availableWidth = max(100, geometry.size.width - (stageInset * 2))
            let availableHeight = max(140, geometry.size.height - (stageInset * 2))
            let aspectRatio = max(0.01, project.preset.aspectRatio)
            let width = min(availableWidth, availableHeight * aspectRatio)
            let height = width / aspectRatio

            ZStack {
                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                    .fill(DesignTokens.Colors.surfaceContainerLow.opacity(0.46))

                if project.pages.indices.contains(activePageIndex) {
                    ExportCanvasView(page: project.pages[activePageIndex], preset: project.preset)
                        .frame(width: width, height: height)
                        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2))
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                                .strokeBorder(DesignTokens.Colors.specular(0.12), lineWidth: 1)
                        )
                        .appShadow(DesignTokens.Shadows.canvasShadow)
                } else {
                    ContentUnavailableView(
                        "Nothing to Preview",
                        systemImage: "rectangle.on.rectangle.slash",
                        description: Text("Add a page to this project first.")
                    )
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                    .strokeBorder(DesignTokens.Colors.specular(0.06), lineWidth: 1)
            )
        }
    }

    private var previewPageBar: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Button {
                guard activePageIndex > 0 else { return }
                withAnimation(.snappy) {
                    activePageIndex -= 1
                }
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 38, height: 38)
            }
            .disabled(activePageIndex == 0)
            .accessibilityLabel("Previous page")

            VStack(alignment: .leading, spacing: 1) {
                Text(previewPageName)
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .lineLimit(1)

                Text("\(activePageIndex + 1) of \(max(project.pages.count, 1))  •  \(project.preset.pixelWidth) × \(project.preset.pixelHeight)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
            }

            Spacer(minLength: 4)

            Button {
                guard activePageIndex < project.pages.count - 1 else { return }
                withAnimation(.snappy) {
                    activePageIndex += 1
                }
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 38, height: 38)
            }
            .disabled(activePageIndex >= project.pages.count - 1)
            .accessibilityLabel("Next page")
        }
        .foregroundStyle(DesignTokens.Colors.onBackground)
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .glassSurface(.prominent, cornerRadius: DesignTokens.Radii.xl2)
    }

    private var previewPageName: String {
        guard project.pages.indices.contains(activePageIndex) else {
            return "No Page"
        }
        return project.pages[activePageIndex].pageName
    }
}

// MARK: - Canvas Color Eyedropper

private struct CanvasColorPickingSession {
    let target: BackgroundColorTarget
    let originalBackground: BackgroundDefinition
    let sampleBuffer: CanvasColorSampleBuffer
    var normalizedLocation: CGPoint
    var sampledHex: String
}

private struct CanvasColorSampleBuffer {
    let width: Int
    let height: Int
    private let pixels: Data

    init?(image: CGImage) {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return nil }

        let bytesPerRow = width * 4
        var pixels = Data(count: bytesPerRow * height)
        let didRender = pixels.withUnsafeMutableBytes { bytes in
            guard
                let baseAddress = bytes.baseAddress,
                let context = CGContext(
                    data: baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow,
                    space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
            else { return false }

            context.interpolationQuality = .high
            context.draw(
                image,
                in: CGRect(x: 0, y: 0, width: width, height: height)
            )
            return true
        }
        guard didRender else { return nil }

        self.width = width
        self.height = height
        self.pixels = pixels
    }

    func hexColor(at normalizedLocation: CGPoint) -> String {
        let x = min(
            max(Int((normalizedLocation.x * CGFloat(width - 1)).rounded()), 0),
            width - 1
        )
        let y = min(
            max(Int((normalizedLocation.y * CGFloat(height - 1)).rounded()), 0),
            height - 1
        )
        let offset = (y * width + x) * 4

        return pixels.withUnsafeBytes { bytes in
            let red = bytes[offset]
            let green = bytes[offset + 1]
            let blue = bytes[offset + 2]
            return String(format: "#%02X%02X%02X", red, green, blue)
        }
    }
}

private struct CanvasColorEyedropperOverlay: View {
    let canvasRect: CGRect
    let session: CanvasColorPickingSession
    let onLocationChanged: (CGPoint) -> Void
    let onCancel: () -> Void
    let onCommit: () -> Void

    @State private var eyedropperDragStart: CGPoint?

    private var pickerPosition: CGPoint {
        CGPoint(
            x: canvasRect.minX + session.normalizedLocation.x * canvasRect.width,
            y: canvasRect.minY + session.normalizedLocation.y * canvasRect.height
        )
    }

    private var dropPosition: CGPoint {
        let preferredY = pickerPosition.y - 48
        let y = preferredY < canvasRect.minY + 34
            ? pickerPosition.y + 48
            : preferredY
        return CGPoint(x: pickerPosition.x, y: y)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.08)
                .contentShape(Rectangle())
                .onTapGesture { }

            Rectangle()
                .fill(Color.clear)
                .contentShape(Rectangle())
                .frame(width: max(canvasRect.width, 1), height: max(canvasRect.height, 1))
                .position(x: canvasRect.midX, y: canvasRect.midY)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            onLocationChanged(
                                CGPoint(
                                    x: value.location.x / max(canvasRect.width, 1),
                                    y: value.location.y / max(canvasRect.height, 1)
                                )
                            )
                        }
                )
                .accessibilityLabel("Canvas color picker")
                .accessibilityHint("Drag over the canvas to sample a color")

            Circle()
                .strokeBorder(Color.white, lineWidth: 2)
                .background(Circle().fill(Color(appHex: session.sampledHex)))
                .frame(width: 18, height: 18)
                .shadow(color: .black.opacity(0.5), radius: 3)
                .position(pickerPosition)
                .allowsHitTesting(false)

            CanvasColorPickerEyedropper(hex: session.sampledHex)
                .position(dropPosition)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let start = eyedropperDragStart ?? session.normalizedLocation
                            if eyedropperDragStart == nil {
                                eyedropperDragStart = start
                            }

                            onLocationChanged(
                                CGPoint(
                                    x: start.x + value.translation.width / max(canvasRect.width, 1),
                                    y: start.y + value.translation.height / max(canvasRect.height, 1)
                                )
                            )
                        }
                        .onEnded { _ in
                            eyedropperDragStart = nil
                        }
                )
                .accessibilityLabel("Canvas eyedropper")
                .accessibilityHint("Drag to sample a color without changing the initial position")

            VStack(spacing: 0) {
                Label("Drag the eyedropper to sample the canvas", systemImage: "eyedropper.halffull")
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .glassSurface(.regular, cornerRadius: DesignTokens.Radii.full)

                Spacer()

                HStack(spacing: DesignTokens.Spacing.sm) {
                    Button("Cancel", action: onCancel)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .glassSurface(.regular, cornerRadius: DesignTokens.Radii.full)

                    Button(action: onCommit) {
                        HStack(spacing: 7) {
                            Circle()
                                .fill(Color(appHex: session.sampledHex))
                                .frame(width: 18, height: 18)
                                .overlay {
                                    Circle().strokeBorder(Color.white.opacity(0.6), lineWidth: 1)
                                }
                            Text("Use \(session.sampledHex)")
                        }
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .glassSurface(.prominent, cornerRadius: DesignTokens.Radii.full)
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(10)
        }
    }
}

private struct CanvasColorPickerEyedropper: View {
    let hex: String

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 58, height: 58)
                    .overlay {
                        Circle()
                            .strokeBorder(Color.white.opacity(0.72), lineWidth: 1.5)
                    }

                Image(systemName: "eyedropper.halffull")
                    .font(.system(size: 30, weight: .semibold))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(Color(appHex: hex), Color.white)
            }

            Text(hex)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .frame(height: 17)
                .background(Color.black.opacity(0.62), in: Capsule())
        }
        .shadow(color: .black.opacity(0.42), radius: 7, y: 4)
    }
}

// MARK: - Editor Inspector Glass

private struct EditorInspectorGlassPanelModifier: ViewModifier {
    private let cornerRadius: CGFloat = 34

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                EditorInspectorGlassBackground(cornerRadius: cornerRadius)
            }
    }
}

private struct EditorInspectorGlassBackground: View {
    let cornerRadius: CGFloat

    var body: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Color.clear
                .glassEffect(
                    .regular.tint(DesignTokens.Colors.surfaceContainerLowest.opacity(0.32)),
                    in: .rect(cornerRadius: cornerRadius)
                )
        } else {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(DesignTokens.Colors.surfaceContainerLowest.opacity(0.58))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    DesignTokens.Colors.specular(0.34),
                                    DesignTokens.Colors.specular(0.07)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
        }
    }
}

#if canImport(UIKit)
private struct EditorCanvasGestureBridge: UIViewRepresentable {
    let onPinchBegan: (CGPoint) -> Void
    let onPinchChanged: (CGFloat, CGPoint) -> Void
    let onPinchEnded: () -> Void
    let onDoubleTap: () -> Void
    let onTwoFingerTap: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onPinchBegan: onPinchBegan,
            onPinchChanged: onPinchChanged,
            onPinchEnded: onPinchEnded,
            onDoubleTap: onDoubleTap,
            onTwoFingerTap: onTwoFingerTap
        )
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.update(
            onPinchBegan: onPinchBegan,
            onPinchChanged: onPinchChanged,
            onPinchEnded: onPinchEnded,
            onDoubleTap: onDoubleTap,
            onTwoFingerTap: onTwoFingerTap
        )

        DispatchQueue.main.async { [weak uiView, weak coordinator = context.coordinator] in
            guard let uiView, let coordinator else { return }
            coordinator.install(on: uiView.window, proxy: uiView)
        }
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.uninstall()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private var onPinchBegan: (CGPoint) -> Void
        private var onPinchChanged: (CGFloat, CGPoint) -> Void
        private var onPinchEnded: () -> Void
        private var onDoubleTap: () -> Void
        private var onTwoFingerTap: () -> Void

        private weak var hostWindow: UIWindow?
        private weak var proxy: UIView?
        private var recognizers: [UIGestureRecognizer] = []

        init(
            onPinchBegan: @escaping (CGPoint) -> Void,
            onPinchChanged: @escaping (CGFloat, CGPoint) -> Void,
            onPinchEnded: @escaping () -> Void,
            onDoubleTap: @escaping () -> Void,
            onTwoFingerTap: @escaping () -> Void
        ) {
            self.onPinchBegan = onPinchBegan
            self.onPinchChanged = onPinchChanged
            self.onPinchEnded = onPinchEnded
            self.onDoubleTap = onDoubleTap
            self.onTwoFingerTap = onTwoFingerTap
        }

        func update(
            onPinchBegan: @escaping (CGPoint) -> Void,
            onPinchChanged: @escaping (CGFloat, CGPoint) -> Void,
            onPinchEnded: @escaping () -> Void,
            onDoubleTap: @escaping () -> Void,
            onTwoFingerTap: @escaping () -> Void
        ) {
            self.onPinchBegan = onPinchBegan
            self.onPinchChanged = onPinchChanged
            self.onPinchEnded = onPinchEnded
            self.onDoubleTap = onDoubleTap
            self.onTwoFingerTap = onTwoFingerTap
        }

        func install(on window: UIWindow?, proxy: UIView) {
            self.proxy = proxy
            guard let window else { return }
            guard hostWindow !== window else { return }

            uninstallRecognizers()
            hostWindow = window

            let pinch = UIPinchGestureRecognizer(
                target: self,
                action: #selector(handlePinch(_:))
            )
            configure(pinch)

            let doubleTap = UITapGestureRecognizer(
                target: self,
                action: #selector(handleDoubleTap)
            )
            doubleTap.numberOfTapsRequired = 2
            doubleTap.numberOfTouchesRequired = 1
            configure(doubleTap)

            let twoFingerTap = UITapGestureRecognizer(
                target: self,
                action: #selector(handleTwoFingerTap)
            )
            twoFingerTap.numberOfTapsRequired = 1
            twoFingerTap.numberOfTouchesRequired = 2
            configure(twoFingerTap)

            recognizers = [pinch, doubleTap, twoFingerTap]
            recognizers.forEach(window.addGestureRecognizer)
        }

        func uninstall() {
            uninstallRecognizers()
            hostWindow = nil
            proxy = nil
        }

        private func configure(_ recognizer: UIGestureRecognizer) {
            recognizer.cancelsTouchesInView = false
            recognizer.delaysTouchesBegan = false
            recognizer.delaysTouchesEnded = false
            recognizer.delegate = self
        }

        private func uninstallRecognizers() {
            guard let hostWindow else {
                recognizers.removeAll()
                return
            }

            recognizers.forEach(hostWindow.removeGestureRecognizer)
            recognizers.removeAll()
        }

        @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            guard let proxy else { return }
            let anchor = recognizer.location(in: proxy)

            switch recognizer.state {
            case .began:
                onPinchBegan(anchor)
            case .changed:
                onPinchChanged(recognizer.scale, anchor)
            case .ended, .cancelled, .failed:
                onPinchEnded()
            default:
                break
            }
        }

        @objc private func handleDoubleTap() {
            onDoubleTap()
        }

        @objc private func handleTwoFingerTap() {
            onTwoFingerTap()
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldReceive touch: UITouch
        ) -> Bool {
            guard let proxy, proxy.window != nil else { return false }
            return proxy.bounds.contains(touch.location(in: proxy))
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}
#endif

private struct EditorPasteboardPattern: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 24
            let dotSize: CGFloat = 1.1

            for x in stride(from: spacing / 2, through: size.width, by: spacing) {
                for y in stride(from: spacing / 2, through: size.height, by: spacing) {
                    let dot = CGRect(
                        x: x - dotSize / 2,
                        y: y - dotSize / 2,
                        width: dotSize,
                        height: dotSize
                    )
                    context.fill(
                        Path(ellipseIn: dot),
                        with: .color(DesignTokens.Colors.editorPasteboardMark)
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct EditorCanvasEmptyState: View {
    @Binding var selectedItems: [PhotosPickerItem]
    let isImporting: Bool
    let importedItemCount: Int
    let totalImportItemCount: Int
    let maximumWidth: CGFloat
    let onChooseTemplate: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: DesignTokens.Radii.lg)
                    .fill(DesignTokens.Colors.primaryContainer.opacity(0.18))
                    .frame(width: 44, height: 44)

                if isImporting {
                    ProgressView()
                        .tint(DesignTokens.Colors.primary)
                } else {
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(DesignTokens.Colors.primary)
                }
            }

            VStack(spacing: 3) {
                Text(importTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text("Import one or many. Frames and pages are prepared automatically.")
                    .font(.system(size: 9, weight: .regular))
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.88))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }

            HStack(spacing: 7) {
                PhotosPicker(
                    selection: $selectedItems,
                    maxSelectionCount: 20,
                    matching: .images
                ) {
                    Label("Import", systemImage: "photo.badge.plus")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(DesignTokens.Colors.onPrimaryAction)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(DesignTokens.Colors.primaryAction, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isImporting)
                .accessibilityHint("Choose up to 20 screenshots. Each screenshot can become a styled page.")

                Button(action: onChooseTemplate) {
                    Label("Template", systemImage: "paintpalette")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(
                            DesignTokens.Colors.surfaceContainerHighest.opacity(0.92),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 15)
        .frame(width: maximumWidth)
        .background(DesignTokens.Colors.surfaceContainerLow.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                .strokeBorder(DesignTokens.Colors.specular(0.1), lineWidth: 1)
        }
        .overlay(alignment: .topTrailing) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    .frame(width: 26, height: 26)
                    .background(
                        DesignTokens.Colors.surfaceContainerHighest.opacity(0.86),
                        in: Circle()
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(8)
            .accessibilityLabel("Dismiss screenshot suggestions")
            .accessibilityHint("You can import screenshots later from the Import tool")
        }
        .appShadow(DesignTokens.Shadows.cardShadow)
        .accessibilityElement(children: .contain)
    }

    private var importTitle: String {
        guard isImporting else { return "Add your screenshots" }
        guard totalImportItemCount > 1 else { return "Importing screenshot…" }
        return "Importing \(min(importedItemCount + 1, totalImportItemCount)) of \(totalImportItemCount)…"
    }
}

private struct EditorGestureHint: View {
    var body: some View {
        Label("Pinch to zoom  •  Drag to pan  •  Double-tap to fit", systemImage: "hand.draw")
            .font(.system(size: 8.5, weight: .semibold, design: .rounded))
            .foregroundStyle(DesignTokens.Colors.onBackground)
            .padding(.horizontal, 10)
            .frame(height: 30)
            .glassSurface(.regular, cornerRadius: DesignTokens.Radii.full)
            .accessibilityLabel("Canvas gestures")
            .accessibilityValue("Pinch to zoom, drag to pan, and double-tap to fit")
    }
}

private struct EditorToastView: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(DesignTokens.Colors.onBackground)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .glassSurface(.regular, cornerRadius: DesignTokens.Radii.full)
            .overlay {
                Capsule()
                    .strokeBorder(DesignTokens.Colors.primary.opacity(0.34), lineWidth: 1)
            }
            .accessibilityAddTraits(.isStaticText)
    }
}

// MARK: - Editor Top Toolbar

private struct EditorTopToolbar: View {
    let projectName: String
    let saveState: EditorSaveState
    let canUndo: Bool
    let canRedo: Bool
    let canPreview: Bool
    let canExport: Bool
    let onBack: () -> Void
    let onTitleTapped: () -> Void
    let onUndo: () -> Void
    let onRedo: () -> Void
    let onPreview: () -> Void
    let onExport: () -> Void
    
    var body: some View {
        HStack(spacing: 5) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .frame(width: 36, height: 36)
                    .background(DesignTokens.Colors.surfaceContainerHigh.opacity(0.84), in: Circle())
            }
            .accessibilityLabel("Back to projects")

            Button(action: onTitleTapped) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(projectName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Label(saveState.title, systemImage: saveState.iconName)
                        .font(.system(size: 8, weight: .medium, design: .rounded))
                        .foregroundStyle(
                            saveState == .saved
                                ? DesignTokens.Colors.primary
                                : DesignTokens.Colors.onSurfaceVariant
                        )
                        .lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(1)
            .accessibilityLabel("Project \(projectName), \(saveState.title)")
            .accessibilityHint("Shows the complete project name and canvas details")
            
            HStack(spacing: 2) {
                Button(action: onUndo) {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(canUndo ? DesignTokens.Colors.onBackground : DesignTokens.Colors.onSurfaceVariant.opacity(0.28))
                        .frame(width: 28, height: 36)
                }
                .disabled(!canUndo)
                .accessibilityLabel("Undo")
                
                Button(action: onRedo) {
                    Image(systemName: "arrow.uturn.forward")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(canRedo ? DesignTokens.Colors.onBackground : DesignTokens.Colors.onSurfaceVariant.opacity(0.28))
                        .frame(width: 28, height: 36)
                }
                .disabled(!canRedo)
                .accessibilityLabel("Redo")
            }
            
            Button(action: onPreview) {
                Image(systemName: "play.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(
                        canPreview
                            ? DesignTokens.Colors.onBackground
                            : DesignTokens.Colors.onSurfaceVariant.opacity(0.36)
                    )
                    .frame(width: 36, height: 36)
                    .background(DesignTokens.Colors.surfaceContainerHigh.opacity(0.72), in: Circle())
            }
            .disabled(!canPreview)
            .accessibilityLabel("Preview")
            .accessibilityHint(canPreview ? "Opens full-screen preview" : "Add content before previewing")
            
            Button(action: onExport) {
                Text("Export")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(canExport ? DesignTokens.Colors.onPrimaryAction : DesignTokens.Colors.onSurfaceVariant.opacity(0.5))
                    .frame(width: 64, height: 36)
                    .background(
                        canExport
                            ? DesignTokens.Colors.primaryAction
                            : DesignTokens.Colors.surfaceContainerHigh.opacity(0.72)
                    )
                    .clipShape(Capsule())
            }
            .disabled(!canExport)
            .accessibilityHint(canExport ? "Opens export settings" : "Add content before exporting")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, DesignTokens.Spacing.gutter)
        .frame(height: 52)
        .background(DesignTokens.Colors.surfaceContainerLow.opacity(0.82))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(DesignTokens.Colors.specular(0.06))
                .frame(height: 1)
        }
    }
}
