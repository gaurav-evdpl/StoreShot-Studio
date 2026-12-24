import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

private enum EditorCanvasCoordinateSpace {
    static let name = "editorCanvas"
}

enum ElementResizeHandle: Equatable {
    case topLeft, topRight, bottomLeft, bottomRight
    case top, bottom, left, right

    var isCorner: Bool {
        switch self {
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            return true
        case .top, .bottom, .left, .right:
            return false
        }
    }

    /// Which way the handle moves outward, or 0 on an axis it does not resize.
    var direction: CGVector {
        switch self {
        case .topLeft: return CGVector(dx: -1, dy: -1)
        case .topRight: return CGVector(dx: 1, dy: -1)
        case .bottomLeft: return CGVector(dx: -1, dy: 1)
        case .bottomRight: return CGVector(dx: 1, dy: 1)
        case .top: return CGVector(dx: 0, dy: -1)
        case .bottom: return CGVector(dx: 0, dy: 1)
        case .left: return CGVector(dx: -1, dy: 0)
        case .right: return CGVector(dx: 1, dy: 0)
        }
    }

    var accessibilityName: String {
        switch self {
        case .topLeft: return "Top left resize handle"
        case .topRight: return "Top right resize handle"
        case .bottomLeft: return "Bottom left resize handle"
        case .bottomRight: return "Bottom right resize handle"
        case .top: return "Top resize handle"
        case .bottom: return "Bottom resize handle"
        case .left: return "Left resize handle"
        case .right: return "Right resize handle"
        }
    }
}

struct ElementResizeGeometry {
    /// How far past the canvas an element may grow, as a multiple of the canvas size.
    ///
    /// Store screenshots routinely bleed off the page, so the canvas edge is not a limit: stopping
    /// there made anything placed near an edge refuse to enlarge.
    static let maximumCanvasMultiple: CGFloat = 2

    /// Returns the frame after dragging `handle`, keeping the opposite side fixed on screen.
    static func resizedFrame(
        initialFrame: CGRect,
        handle: ElementResizeHandle,
        translation: CGSize,
        rotationDegrees: Double,
        canvasSize: CGSize,
        preservesAspectRatio: Bool
    ) -> CGRect {
        guard
            canvasSize.width > 0, canvasSize.height > 0,
            initialFrame.width > 0, initialFrame.height > 0
        else {
            return initialFrame
        }

        let radians = rotationDegrees * .pi / 180
        let cosine = cos(radians)
        let sine = sin(radians)
        let localTranslation = CGSize(
            width: translation.width * cosine + translation.height * sine,
            height: -translation.width * sine + translation.height * cosine
        )

        // An element already outside the limits keeps its size instead of jumping to the limit
        // the moment a handle is touched.
        let maximumWidth = max(initialFrame.width, canvasSize.width * maximumCanvasMultiple)
        let maximumHeight = max(initialFrame.height, canvasSize.height * maximumCanvasMultiple)
        let minimumWidth = min(initialFrame.width, max(24, canvasSize.width * 0.05))
        let minimumHeight = min(initialFrame.height, max(24, canvasSize.height * 0.02))

        let direction = handle.direction
        var width = initialFrame.width + direction.dx * localTranslation.width
        var height = initialFrame.height + direction.dy * localTranslation.height

        if handle.isCorner && preservesAspectRatio {
            // Project the dragged corner onto the diagonal so both drag axes contribute.
            let initialWidth = initialFrame.width
            let initialHeight = initialFrame.height
            let projectedScale = (width * initialWidth + height * initialHeight)
                / (initialWidth * initialWidth + initialHeight * initialHeight)
            let scale = clamp(
                projectedScale,
                lower: max(minimumWidth / initialWidth, minimumHeight / initialHeight),
                upper: min(maximumWidth / initialWidth, maximumHeight / initialHeight)
            )
            width = initialWidth * scale
            height = initialHeight * scale
        } else {
            width = clamp(width, lower: minimumWidth, upper: maximumWidth)
            height = clamp(height, lower: minimumHeight, upper: maximumHeight)
        }

        // Elements rotate around their center, so the center has to travel along the rotated axes
        // for the opposite side to stay where it is.
        let localShift = CGSize(
            width: direction.dx * (width - initialFrame.width) / 2,
            height: direction.dy * (height - initialFrame.height) / 2
        )
        let center = CGPoint(
            x: initialFrame.midX + localShift.width * cosine - localShift.height * sine,
            y: initialFrame.midY + localShift.width * sine + localShift.height * cosine
        )

        return CGRect(
            x: center.x - width / 2,
            y: center.y - height / 2,
            width: width,
            height: height
        )
    }

    private static func clamp(_ value: CGFloat, lower: CGFloat, upper: CGFloat) -> CGFloat {
        min(max(value, lower), max(lower, upper))
    }
}

// MARK: - Interactive Editor Canvas View

public struct CanvasView: View {
    @Binding public var page: ScreenshotPage
    public let preset: CanvasPreset
    @Binding public var selectedElementId: UUID?
    /// Magnification applied by the parent on top of the size this view is laid out at. Handles
    /// and snapping divide by it so they stay the same physical size.
    public var zoomScale: CGFloat
    public var isPanEnabled: Bool
    /// True while a pinch is in progress. The first finger of a pinch usually lands on an element,
    /// so element drags are ignored until the fingers lift.
    public var isZooming: Bool
    public var cornerRadius: CGFloat
    public let onElementMutated: () -> Void
    public let onCanvasPanChanged: (CGSize) -> Void
    public let onCanvasPanEnded: () -> Void

    @AppStorage(AppPreferenceKeys.enableSnapping) private var enableSnapping = true
    @AppStorage(AppPreferenceKeys.enableAlignmentGuides) private var enableAlignmentGuides = true
    @AppStorage(AppPreferenceKeys.enableHaptics) private var enableHaptics = true
    
    @State private var dragOffset: CGSize = .zero
    @State private var initialDragCenter: (Double, Double)? = nil
    @State private var draggedElementId: UUID?
    @State private var isDragSuppressed = false
    @State private var activeGuides: [AlignmentGuide] = []
    @State private var lastWasSnapped: Bool = false
    private let snapManager = SnapManager()
    
    public init(
        page: Binding<ScreenshotPage>,
        preset: CanvasPreset,
        selectedElementId: Binding<UUID?>,
        zoomScale: CGFloat = 1.0,
        isPanEnabled: Bool = false,
        isZooming: Bool = false,
        cornerRadius: CGFloat = DesignTokens.Radii.xl,
        onElementMutated: @escaping () -> Void,
        onCanvasPanChanged: @escaping (CGSize) -> Void = { _ in },
        onCanvasPanEnded: @escaping () -> Void = {}
    ) {
        self._page = page
        self.preset = preset
        self._selectedElementId = selectedElementId
        self.zoomScale = zoomScale
        self.isPanEnabled = isPanEnabled
        self.isZooming = isZooming
        self.cornerRadius = cornerRadius
        self.onElementMutated = onElementMutated
        self.onCanvasPanChanged = onCanvasPanChanged
        self.onCanvasPanEnded = onCanvasPanEnded
    }
    
    public var body: some View {
        GeometryReader { geometry in
            let canvasWidth = geometry.size.width
            let canvasHeight = geometry.size.height
            
            ZStack {
                ZStack {
                    // Background Layer
                    Rectangle()
                        .fill(Color.clear)
                        .overlay(
                            PageBackgroundView(background: page.background)
                        )
                        .overlay {
                            if isPanEnabled {
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation {
                                            selectedElementId = nil
                                            activeGuides = []
                                        }
                                    }
                                    .gesture(
                                        DragGesture(
                                            minimumDistance: 3,
                                            coordinateSpace: .global
                                        )
                                        .onChanged { value in
                                            onCanvasPanChanged(value.translation)
                                        }
                                        .onEnded { _ in
                                            onCanvasPanEnded()
                                        }
                                    )
                            }
                        }
                        .onTapGesture {
                            withAnimation {
                                selectedElementId = nil
                                activeGuides = []
                            }
                        }
                
                    // Canvas Elements Layer
                    ForEach(Array(page.elements.enumerated()), id: \.element.id) { index, element in
                        if !element.isHidden {
                            InteractiveElementView(
                                element: $page.elements[index],
                                canvasWidth: canvasWidth,
                                canvasHeight: canvasHeight,
                                onTap: {
                                    withAnimation {
                                        selectedElementId = element.id
                                    }
                                },
                                onDragChanged: { gestureValue in
                                    guard !element.isLocked else { return }
                                    if isZooming {
                                        isDragSuppressed = true
                                    }
                                    guard !isDragSuppressed else { return }
                                    if initialDragCenter == nil {
                                        draggedElementId = element.id
                                        initialDragCenter = (element.normalizedCenterX, element.normalizedCenterY)
                                    }
                                
                                    let normalizedDeltaX = Double(gestureValue.translation.width / canvasWidth)
                                    let normalizedDeltaY = Double(gestureValue.translation.height / canvasHeight)
                                
                                    if let initial = initialDragCenter {
                                        let candidateX = initial.0 + normalizedDeltaX
                                        let candidateY = initial.1 + normalizedDeltaY
                                    
                                        let elemWidth = CGFloat(element.normalizedWidth) * canvasWidth
                                        let elemHeight = CGFloat(element.normalizedHeight) * canvasHeight
                                        let otherFrames = page.elements.map { ElementFrame(element: $0, canvasWidth: canvasWidth, canvasHeight: canvasHeight) }
                                    
                                        if enableSnapping {
                                            let snapResult = snapManager.calculateSnapForMove(
                                                elementId: element.id,
                                                candidateCenterX: candidateX,
                                                candidateCenterY: candidateY,
                                                elementWidth: elemWidth,
                                                elementHeight: elemHeight,
                                                canvasWidth: canvasWidth,
                                                canvasHeight: canvasHeight,
                                                zoomScale: zoomScale,
                                                otherElements: otherFrames
                                            )

                                            page.elements[index].normalizedCenterX = snapResult.snappedCenterX
                                            page.elements[index].normalizedCenterY = snapResult.snappedCenterY
                                            activeGuides = enableAlignmentGuides
                                                ? snapResult.activeGuides
                                                : []

                                            if enableHaptics && snapResult.didSnap && !lastWasSnapped {
                                                snapManager.triggerSnapHaptic()
                                            }
                                            lastWasSnapped = snapResult.didSnap
                                        } else {
                                            page.elements[index].normalizedCenterX = candidateX
                                            page.elements[index].normalizedCenterY = candidateY
                                            activeGuides = []
                                            lastWasSnapped = false
                                        }
                                    }
                                },
                                onDragEnded: { _ in
                                    if initialDragCenter != nil {
                                        onElementMutated()
                                    }
                                },
                                onDragFinished: resetDrag
                            )
                            .zIndex(Double(element.zIndex))
                        }
                    }
                }
                .frame(width: canvasWidth, height: canvasHeight)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                // Exports always render dark; the canvas has to match or a card's text would
                // change color between the editor and the finished image.
                .environment(\.colorScheme, .dark)

                // Drawn above every element and outside the canvas clip, so handles stay
                // reachable when another layer overlaps the selection or it runs off the page.
                if let selectedElement, !selectedElement.isHidden {
                    ElementSelectionOverlay(
                        element: selectionBinding(for: selectedElement),
                        canvasWidth: canvasWidth,
                        canvasHeight: canvasHeight,
                        zoomScale: zoomScale,
                        onElementMutated: onElementMutated
                    )
                    .id(selectedElement.id)
                    .transition(.opacity)
                }

                // Alignment Guides Overlay Layer
                AlignmentGuideView(
                    guides: enableAlignmentGuides ? activeGuides : [],
                    canvasSize: geometry.size
                )
            }
            .coordinateSpace(name: EditorCanvasCoordinateSpace.name)
            .onChange(of: isZooming) { _, isZooming in
                if isZooming { cancelDragForZoom() }
            }
        }
    }

    private func resetDrag() {
        initialDragCenter = nil
        draggedElementId = nil
        isDragSuppressed = false
        activeGuides = []
        lastWasSnapped = false
    }

    /// Puts back an element that started moving before the second finger of a pinch landed.
    private func cancelDragForZoom() {
        guard let initialDragCenter, let draggedElementId else { return }
        if let index = page.elements.firstIndex(where: { $0.id == draggedElementId }) {
            page.elements[index].normalizedCenterX = initialDragCenter.0
            page.elements[index].normalizedCenterY = initialDragCenter.1
        }
        resetDrag()
        isDragSuppressed = true
    }

    private var selectedElement: CanvasElement? {
        guard let selectedElementId else { return nil }
        return page.elements.first { $0.id == selectedElementId }
    }

    /// Looks the element up by id on every access: an index could go stale if a layer is deleted
    /// or reordered while the overlay is still on screen.
    private func selectionBinding(for element: CanvasElement) -> Binding<CanvasElement> {
        Binding(
            get: { page.elements.first { $0.id == element.id } ?? element },
            set: { updated in
                guard let index = page.elements.firstIndex(where: { $0.id == element.id }) else { return }
                page.elements[index] = updated
            }
        )
    }
}

// MARK: - Interactive Element Render View

private struct InteractiveElementView: View {
    @Binding var element: CanvasElement
    let canvasWidth: CGFloat
    let canvasHeight: CGFloat
    let onTap: () -> Void
    let onDragChanged: (DragGesture.Value) -> Void
    let onDragEnded: (DragGesture.Value) -> Void
    /// Called after every drag, including one the system cancels without an `onEnded`.
    let onDragFinished: () -> Void

    @GestureState private var isDragging = false

    var body: some View {
        // Content comes from the one shared renderer so the editor and the exported image can
        // never drift apart. Selection chrome lives in `ElementSelectionOverlay`.
        ElementContentView(
            element: element,
            canvasWidth: canvasWidth,
            canvasHeight: canvasHeight
        )
        .frame(
            width: element.normalizedWidth * canvasWidth,
            height: element.normalizedHeight * canvasHeight
        )
        .contentShape(hitShape)
        .onTapGesture(perform: onTap)
        .gesture(
            DragGesture(
                minimumDistance: 1,
                coordinateSpace: .named(EditorCanvasCoordinateSpace.name)
            )
            .updating($isDragging) { _, isDragging, _ in isDragging = true }
            .onChanged(onDragChanged)
            .onEnded(onDragEnded)
        )
        .onChange(of: isDragging) { _, isDragging in
            if !isDragging { onDragFinished() }
        }
        .rotationEffect(.degrees(element.displayRotationDegrees))
        .opacity(element.opacity)
        .position(
            x: element.normalizedCenterX * canvasWidth,
            y: element.normalizedCenterY * canvasHeight
        )
    }
}

private extension InteractiveElementView {
    /// A glow fades out long before its edge, so only its visible middle reacts to touches.
    /// Otherwise a large one would swallow taps meant for the empty page around it.
    var hitShape: AnyShape {
        guard element.elementType == .decoration, element.decorationTypeRaw == "glow" else {
            return AnyShape(Rectangle())
        }
        let side = min(
            element.normalizedWidth * canvasWidth,
            element.normalizedHeight * canvasHeight
        )
        return AnyShape(Circle().inset(by: side * 0.28))
    }
}

private extension CanvasElement {
    var frameRotationDegrees: Double {
        guard elementType == .screenshot else { return 0 }
        return DeviceFrameOrientationTransform.rotationDegrees(for: frameOrientationRaw)
    }

    var displayRotationDegrees: Double { rotationDegrees + frameRotationDegrees }
}

// MARK: - Selection Overlay

/// The border and handles around the selected element.
private struct ElementSelectionOverlay: View {
    @Binding var element: CanvasElement
    let canvasWidth: CGFloat
    let canvasHeight: CGFloat
    let zoomScale: CGFloat
    let onElementMutated: () -> Void

    @State private var initialResizeFrame: CGRect?
    @State private var initialFontSize: Double?

    private var inverseZoomScale: CGFloat {
        1 / max(0.5, zoomScale)
    }

    private var resizeHandleHitSize: CGFloat {
        44 * inverseZoomScale
    }

    private var selectionBorderMargin: CGFloat {
        3 * inverseZoomScale
    }

    private var selectionInteractionPadding: CGFloat {
        52 * inverseZoomScale + selectionBorderMargin
    }

    private func updateResize(handle: ElementResizeHandle, translation: CGSize) {
        guard !element.isLocked else { return }

        if initialResizeFrame == nil {
            initialResizeFrame = CGRect(
                x: (element.normalizedCenterX - element.normalizedWidth / 2) * canvasWidth,
                y: (element.normalizedCenterY - element.normalizedHeight / 2) * canvasHeight,
                width: element.normalizedWidth * canvasWidth,
                height: element.normalizedHeight * canvasHeight
            )
            initialFontSize = element.textFontSize ?? 28
        }
        guard let initialResizeFrame else { return }

        // Badges must remain freely resizable even in older projects where the model's historical
        // default stored `isAspectRatioLocked = true`. Their responsive pill layout handles any
        // sensible width/height without distorting or wrapping the label.
        let preservesAspectRatio = element.elementType == .badge
            ? false
            : element.isAspectRatioLocked
                || element.elementType == .screenshot
                || element.elementType == .sticker
                || element.elementType == .emoji
                || element.elementType == .icon
        let frame = ElementResizeGeometry.resizedFrame(
            initialFrame: initialResizeFrame,
            handle: handle,
            translation: translation,
            rotationDegrees: element.displayRotationDegrees,
            canvasSize: CGSize(width: canvasWidth, height: canvasHeight),
            preservesAspectRatio: preservesAspectRatio
        )

        element.normalizedWidth = frame.width / canvasWidth
        element.normalizedHeight = frame.height / canvasHeight
        element.normalizedCenterX = frame.midX / canvasWidth
        element.normalizedCenterY = frame.midY / canvasHeight

        // Corners scale the lettering along with its box. Side handles keep the font size and
        // only change where the lines wrap.
        if element.elementType == .text, handle.isCorner, let initialFontSize {
            element.textFontSize = initialFontSize * Double(
                min(
                    frame.width / initialResizeFrame.width,
                    frame.height / initialResizeFrame.height
                )
            )
        }
    }
    
    private func finishResize() {
        initialResizeFrame = nil
        initialFontSize = nil
        onElementMutated()
    }

    private func resizeGesture(for handle: ElementResizeHandle) -> some Gesture {
        DragGesture(
            minimumDistance: 0,
            coordinateSpace: .named(EditorCanvasCoordinateSpace.name)
        )
        .onChanged { value in
            updateResize(handle: handle, translation: value.translation)
        }
        .onEnded { _ in
            finishResize()
        }
    }

    @ViewBuilder
    private func resizeHandle(
        _ handle: ElementResizeHandle,
        xOffset: CGFloat,
        yOffset: CGFloat
    ) -> some View {
        ZStack {
            Color.clear

            if handle.isCorner {
                Circle()
                    .fill(DesignTokens.Colors.primary)
                    .frame(
                        width: 20 * inverseZoomScale,
                        height: 20 * inverseZoomScale
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(
                                Color.white.opacity(0.7),
                                lineWidth: inverseZoomScale
                            )
                    )
            } else if handle == .top || handle == .bottom {
                Capsule()
                    .fill(DesignTokens.Colors.primary)
                    .frame(
                        width: 26 * inverseZoomScale,
                        height: 12 * inverseZoomScale
                    )
            } else {
                Capsule()
                    .fill(DesignTokens.Colors.primary)
                    .frame(
                        width: 12 * inverseZoomScale,
                        height: 26 * inverseZoomScale
                    )
            }
        }
        .frame(width: resizeHandleHitSize, height: resizeHandleHitSize)
        .contentShape(Rectangle())
        .shadow(
            color: Color.black.opacity(0.35),
            radius: 3 * inverseZoomScale,
            x: 0,
            y: 2 * inverseZoomScale
        )
        .offset(x: xOffset, y: yOffset)
        .highPriorityGesture(resizeGesture(for: handle))
        .accessibilityLabel(handle.accessibilityName)
        .accessibilityHint("Drag to resize the selected element")
    }

    private func selectionOverlay(
        elemW: CGFloat,
        elemH: CGFloat,
        posX: CGFloat,
        posY: CGFloat
    ) -> some View {
        let strokeRadius = element.elementType == .card
            || element.elementType == .shape
            || element.elementType == .screenshot
            || element.elementType == .chart
            || element.elementType == .uiComponent
            ? min(
                CGFloat(element.cornerRadius ?? 16) * ElementContentScale.canvas(width: canvasWidth),
                min(elemW, elemH) / 2
            )
            : 8 * inverseZoomScale

        return ZStack {
            RoundedRectangle(cornerRadius: strokeRadius)
                .strokeBorder(
                    DesignTokens.Colors.primary,
                    lineWidth: 2 * inverseZoomScale
                )
                .frame(
                    width: elemW + selectionBorderMargin * 2,
                    height: elemH + selectionBorderMargin * 2
                )
                .allowsHitTesting(false)

            Rectangle()
                .fill(DesignTokens.Colors.primary)
                .frame(
                    width: 1.5 * inverseZoomScale,
                    height: 30 * inverseZoomScale
                )
                .offset(
                    y: -(elemH / 2)
                        - selectionBorderMargin
                        - 15 * inverseZoomScale
                )
                .allowsHitTesting(false)

            ZStack {
                Color.clear

                Circle()
                    .fill(DesignTokens.Colors.primary)
                    .frame(
                        width: 24 * inverseZoomScale,
                        height: 24 * inverseZoomScale
                    )
                    .overlay(
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(
                                .system(
                                    size: 11 * inverseZoomScale,
                                    weight: .bold
                                )
                            )
                            .foregroundStyle(.white)
                    )
            }
            .frame(width: resizeHandleHitSize, height: resizeHandleHitSize)
            .contentShape(Rectangle())
            .shadow(
                color: Color.black.opacity(0.35),
                radius: 3 * inverseZoomScale,
                x: 0,
                y: 2 * inverseZoomScale
            )
            .offset(
                y: -(elemH / 2)
                    - selectionBorderMargin
                    - 30 * inverseZoomScale
            )
            .highPriorityGesture(
                DragGesture(
                    minimumDistance: 0,
                    coordinateSpace: .named(EditorCanvasCoordinateSpace.name)
                )
                .onChanged { value in
                    let dx = value.location.x - posX
                    let dy = value.location.y - posY

                    var degrees = atan2(dy, dx) * (180 / .pi) + 90
                    if degrees < 0 {
                        degrees += 360
                    }

                    let cardinalThreshold = 4.0
                    for snapAngle in stride(from: 0.0, through: 360.0, by: 45.0) {
                        if abs(degrees - snapAngle) < cardinalThreshold {
                            degrees = snapAngle == 360 ? 0 : snapAngle
                            break
                        }
                    }
                    element.rotationDegrees = degrees - element.frameRotationDegrees
                }
                .onEnded { _ in
                    onElementMutated()
                }
            )
            .accessibilityLabel("Rotation handle")
            .accessibilityHint("Drag to rotate the selected element")

            resizeHandle(
                .topLeft,
                xOffset: -(elemW / 2) - selectionBorderMargin,
                yOffset: -(elemH / 2) - selectionBorderMargin
            )
            resizeHandle(
                .topRight,
                xOffset: elemW / 2 + selectionBorderMargin,
                yOffset: -(elemH / 2) - selectionBorderMargin
            )
            resizeHandle(
                .bottomLeft,
                xOffset: -(elemW / 2) - selectionBorderMargin,
                yOffset: elemH / 2 + selectionBorderMargin
            )
            resizeHandle(
                .bottomRight,
                xOffset: elemW / 2 + selectionBorderMargin,
                yOffset: elemH / 2 + selectionBorderMargin
            )
            // Small elements keep only the handles that leave room to grab and move them.
            if elemH * zoomScale >= 56 {
                resizeHandle(
                    .top,
                    xOffset: 0,
                    yOffset: -(elemH / 2) - selectionBorderMargin
                )
                resizeHandle(
                    .bottom,
                    xOffset: 0,
                    yOffset: elemH / 2 + selectionBorderMargin
                )
            }
            if elemW * zoomScale >= 56 {
                resizeHandle(
                    .left,
                    xOffset: -(elemW / 2) - selectionBorderMargin,
                    yOffset: 0
                )
                resizeHandle(
                    .right,
                    xOffset: elemW / 2 + selectionBorderMargin,
                    yOffset: 0
                )
            }
        }
        .frame(
            width: elemW + selectionInteractionPadding * 2,
            height: elemH + selectionInteractionPadding * 2
        )
    }
    
    var body: some View {
        let posX = element.normalizedCenterX * canvasWidth
        let posY = element.normalizedCenterY * canvasHeight
        let elemW = element.normalizedWidth * canvasWidth
        let elemH = element.normalizedHeight * canvasHeight
        
        selectionOverlay(elemW: elemW, elemH: elemH, posX: posX, posY: posY)
            .rotationEffect(.degrees(element.displayRotationDegrees))
            .position(x: posX, y: posY)
    }
}

// MARK: - Element Content Scale

/// Converts the fixed design sizes used by the element renderer into canvas points.
///
/// The same element is drawn in 30pt page chips, on the editor canvas and in 1290px exports, and
/// people resize it freely. Text, icons, padding and strokes therefore always scale with either
/// the canvas or the element's own box — never with a literal point size.
enum ElementContentScale {
    /// Canvas width that font sizes and corner radii are authored against.
    static let referenceCanvasWidth: CGFloat = 390

    static func canvas(width: CGFloat) -> CGFloat {
        max(0.01, width / referenceCanvasWidth)
    }

    /// The factor for content laid out inside an element's own box.
    ///
    /// Using the tighter of the two axes means enlarging from a corner enlarges everything, while
    /// stretching a single side only adds room and never pushes content out of the box.
    static func content(for element: CanvasElement, width: CGFloat, height: CGFloat) -> CGFloat {
        let design = designSize(for: element)
        return max(0.01, min(width / design.width, height / design.height))
    }

    /// The box, in points, at which an element's content is drawn at its authored size.
    private static func designSize(for element: CanvasElement) -> CGSize {
        switch element.elementType {
        case .card:
            switch element.cardTypeRaw {
            case "stat_card": return CGSize(width: 180, height: 62)
            case "feature_card": return CGSize(width: 180, height: 76)
            default: return CGSize(width: 180, height: 60)
            }
        case .chart:
            switch element.chartTypeRaw {
            case "pie_chart", "progress_ring": return CGSize(width: 100, height: 100)
            case "progress_bar": return CGSize(width: 180, height: 42)
            case "stats_widget": return CGSize(width: 130, height: 54)
            default: return CGSize(width: 180, height: 96)
            }
        case .uiComponent:
            switch element.uiComponentTypeRaw {
            case "alert": return CGSize(width: 200, height: 84)
            case "popup": return CGSize(width: 200, height: 44)
            case "notification": return CGSize(width: 200, height: 42)
            case "dynamic_island": return CGSize(width: 180, height: 32)
            default: return CGSize(width: 200, height: 38)
            }
        default:
            return CGSize(width: referenceCanvasWidth, height: referenceCanvasWidth)
        }
    }
}

// MARK: - Shared Element Content Renderer

/// Draws a single canvas element's visual content.
///
/// This is the one and only element renderer. The interactive editor wraps it with selection
/// chrome and gestures; `ExportCanvasView` draws it with `glassRenderMode` set to `.rasterized`.
/// Because both paths render this same tree, an element cannot look one way while editing and
/// another way once exported — which is exactly the drift this type was extracted to remove.
public struct ElementContentView: View {
    private let element: CanvasElement
    private let canvasWidth: CGFloat
    private let canvasHeight: CGFloat
    private let fileStore: ProjectFileStore

    @Environment(\.glassRenderMode) private var renderMode

    public init(
        element: CanvasElement,
        canvasWidth: CGFloat,
        canvasHeight: CGFloat,
        fileStore: ProjectFileStore = ProjectFileStore()
    ) {
        self.element = element
        self.canvasWidth = canvasWidth
        self.canvasHeight = canvasHeight
        self.fileStore = fileStore
    }

    private var elementWidth: CGFloat { element.normalizedWidth * canvasWidth }
    private var elementHeight: CGFloat { element.normalizedHeight * canvasHeight }
    private var canvasScale: CGFloat { ElementContentScale.canvas(width: canvasWidth) }

    private var contentScale: CGFloat {
        ElementContentScale.content(for: element, width: elementWidth, height: elementHeight)
    }

    /// The stored radius in canvas points, capped so a small element becomes a pill rather than
    /// an over-rounded shape.
    private func scaledCornerRadius(default fallback: Double = 16) -> CGFloat {
        min(
            CGFloat(element.cornerRadius ?? fallback) * canvasScale,
            min(elementWidth, elementHeight) / 2
        )
    }

    /// Fill color shared by cards, shapes, decorations, charts, and UI components.
    private var primaryFill: Color {
        Color(
            appHex: element.fillColorHex ?? element.textColorHex,
            fallback: 0x6C5CE7
        )
    }

    public var body: some View {
        Group {
            switch element.elementType {
            case .text:
                textContent
            case .screenshot:
                screenshotContent
            case .badge:
                badgeContent
            case .card:
                renderCardContent(elemW: elementWidth, elemH: elementHeight)
            case .icon:
                Image(systemName: element.iconName ?? "star.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(
                        Color(appHex: element.textColorHex, fallback: 0x6C5CE7)
                    )
            case .shape:
                renderShapeContent()
            case .decoration:
                renderDecorationContent(elemW: elementWidth, elemH: elementHeight)
            case .chart:
                renderChartContent(elemW: elementWidth, elemH: elementHeight)
            case .uiComponent:
                renderUIComponentContent(elemW: elementWidth, elemH: elementHeight)
            case .sticker, .emoji:
                Text(element.textContent ?? "🔥")
                    .font(.system(size: min(elementWidth, elementHeight) * 0.75))
                    .minimumScaleFactor(0.01)
                    .lineLimit(1)
                    .shadow(radius: min(elementWidth, elementHeight) * 0.04)
            default:
                RoundedRectangle(cornerRadius: 12 * canvasScale)
                    .fill(DesignTokens.Colors.surfaceContainerHigh)
            }
        }
    }

    // MARK: Text

    /// Empty text shows an editor-only hint. Exports omit it so a forgotten string never
    /// gets baked into a shipped screenshot as the literal word "Heading Text".
    @ViewBuilder
    private var textContent: some View {
        let resolved = element.resolvedTextContent ?? ""
        let display: String = {
            if resolved.isEmpty && renderMode == .interactive {
                return "Heading Text"
            }
            return resolved
        }()

        if !display.isEmpty {
            let font = getFontForOption(
                id: element.textFontFamily,
                size: CGFloat(element.textFontSize ?? 28)
            )
            let textColor = Color(appHex: element.textColorHex, fallback: 0xE5E0ED)

            ReferenceScaledText(
                boxSize: CGSize(width: elementWidth, height: elementHeight),
                pageHeight: canvasHeight,
                scale: canvasScale
            ) {
                if element.name == "Gradient Text" {
                    Text(display)
                        .font(font)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [textColor, DesignTokens.Colors.primary, DesignTokens.Colors.tertiary],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .multilineTextAlignment(.center)
                } else if element.name == "Outline Text" {
                    ZStack {
                        ForEach(outlineTextOffsets, id: \.self) { offset in
                            Text(display)
                                .font(font)
                                .foregroundStyle(textColor)
                                .offset(offset)
                        }

                        Text(display)
                            .font(font)
                            .foregroundStyle(Color.black.opacity(0.82))
                    }
                    .multilineTextAlignment(.center)
                } else {
                    Text(display)
                        .font(font)
                        .foregroundStyle(textColor)
                        .multilineTextAlignment(.center)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(display)
        }
    }

    private var outlineTextOffsets: [CGSize] {
        let distance: CGFloat = 1
        return [
            CGSize(width: -distance, height: -distance),
            CGSize(width: 0, height: -distance),
            CGSize(width: distance, height: -distance),
            CGSize(width: -distance, height: 0),
            CGSize(width: distance, height: 0),
            CGSize(width: -distance, height: distance),
            CGSize(width: 0, height: distance),
            CGSize(width: distance, height: distance)
        ]
    }

    // MARK: Screenshot

    @ViewBuilder
    private var screenshotContent: some View {
        DeviceFrameView(
            cornerRadius: CGFloat(element.cornerRadius ?? 20),
            deviceModelRaw: element.deviceFrameModelRaw,
            styleRaw: element.frameStyleRaw,
            orientationRaw: element.frameOrientationRaw,
            renderScale: canvasScale,
            appliesOrientationRotation: false
        ) {
            loadedScreenshot
        }
    }

    @ViewBuilder
    private var loadedScreenshot: some View {
        if let relPath = element.imageRelativePath,
           let image = ScreenshotImageCache.image(at: fileStore.absoluteURL(for: relPath)) {
            image.resizable().scaledToFill()
        } else {
            MockAppScreenView(
                style: MockScreenStyle(storedValue: element.placeholderStyleRaw),
                accent: Color(appHex: element.fillColorHex, fallback: 0x8B7CFF)
            )
        }
    }

    // MARK: Badge

    private var badgeContent: some View {
        let accent = primaryFill
        let ink = accent.readableForeground
        let label = element.textContent ?? "PRO"
        // Fit to whichever side is tighter so the label grows with the badge without truncating.
        let height = max(1, min(elementHeight, elementWidth / BadgeLayout.aspectRatio(for: label)))

        return HStack(spacing: height * 0.14) {
            Image(systemName: BadgeLayout.iconName(for: element.badgeVariantRaw))
                .font(.system(size: height * 0.32, weight: .bold))

            Text(label)
                .font(.system(size: height * 0.34, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.35)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, height * 0.3)
        .frame(width: elementWidth, height: elementHeight)
        .background {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [accent, accent.opacity(0.82)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    Capsule().strokeBorder(Color.white.opacity(0.3), lineWidth: height * 0.025)
                )
                .shadow(color: Color.black.opacity(0.22), radius: height * 0.2, y: height * 0.1)
        }
    }
}

/// Lays text out at the reference canvas size and draws the result scaled.
///
/// The system font changes its letter spacing with point size, so laying the same sentence out at
/// a preview's font size and at an export's font size can break its lines in different places.
/// Drawing through `Canvas` keeps one layout for every size and, unlike `scaleEffect`, still
/// rasterizes the glyphs at the final resolution.
private struct ReferenceScaledText<Content: View>: View {
    let boxSize: CGSize
    let pageHeight: CGFloat
    let scale: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        Canvas { context, size in
            guard let text = context.resolveSymbol(id: 0) else { return }
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.draw(text, at: .zero, anchor: .center)
        } symbols: {
            content
                .frame(width: boxSize.width / scale)
                // Show every line even when the box is too short; truncating with an ellipsis
                // would silently drop words from the exported screenshot.
                .fixedSize(horizontal: false, vertical: true)
                .tag(0)
        }
        // `Canvas` clips to its bounds, so leave room for lines that overflow the box.
        .frame(width: boxSize.width, height: max(boxSize.height, pageHeight))
        .frame(width: boxSize.width, height: boxSize.height)
    }
}

/// Decodes imported screenshots once. Resizing and zooming re-evaluate the canvas on every frame,
/// and reading the file each time made enlarging a screenshot stutter.
private enum ScreenshotImageCache {
    #if canImport(UIKit)
    private typealias PlatformImage = UIImage
    #else
    private typealias PlatformImage = NSImage
    #endif

    // `NSCache` is documented as thread-safe.
    nonisolated(unsafe) private static let cache = NSCache<NSString, PlatformImage>()

    static func image(at url: URL) -> Image? {
        let modified = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        let key = "\(url.path)|\(modified?.timeIntervalSince1970 ?? 0)" as NSString

        if let cached = cache.object(forKey: key) {
            return swiftUIImage(cached)
        }
        guard let loaded = PlatformImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(loaded, forKey: key)
        return swiftUIImage(loaded)
    }

    private static func swiftUIImage(_ image: PlatformImage) -> Image {
        #if canImport(UIKit)
        Image(uiImage: image)
        #else
        Image(nsImage: image)
        #endif
    }
}

enum BadgeLayout {
    /// Width-to-height ratio at which a label sits comfortably on one line.
    static func aspectRatio(for label: String) -> CGFloat {
        1.35 + CGFloat(label.count) * 0.235
    }

    static func recommendedNormalizedWidth(for label: String) -> Double {
        min(0.48, max(0.26, 0.18 + Double(label.count) * 0.017))
    }

    static func iconName(for variant: String?) -> String {
        switch variant {
        case "new": return "sparkles"
        case "pro": return "star.fill"
        case "ai": return "cpu.fill"
        case "premium": return "crown.fill"
        case "fast": return "bolt.fill"
        case "secure": return "shield.fill"
        case "bestseller": return "hand.thumbsup.fill"
        case "toprated": return "star.leadinghalf.filled"
        case "unlimited": return "infinity"
        default: return "seal.fill"
        }
    }
}

// MARK: - Shared Element Renderer: Cards & Shapes

extension ElementContentView {
    @ViewBuilder
    fileprivate func renderCardContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let u = contentScale
        let radius = scaledCornerRadius()
        let accent = primaryFill
        let usesGlass = element.cardTypeRaw == "glass_card"
        // Without its container a card sits straight on the page, which is usually dark.
        let ink = usesGlass || !element.showBackground ? Color.white : accent.readableForeground

        ZStack {
            if usesGlass {
                glassCardSurface(cornerRadius: radius, tint: accent)
            } else if element.showBackground {
                accentCardSurface(cornerRadius: radius, accent: accent)
            }

            Group {
                switch element.cardTypeRaw {
                case "stat_card":
                    statCardBody(u: u, ink: ink)
                case "feature_card":
                    featureCardBody(u: u, ink: ink)
                case "gradient_card":
                    titledCardBody(
                        icon: "sparkles",
                        title: element.name.isEmpty ? "Gradient Card" : element.name,
                        detail: element.textContent ?? "Stunning gradient highlight container",
                        u: u, ink: ink, chip: ink.opacity(0.16), chipInk: ink
                    )
                case "glass_card":
                    titledCardBody(
                        icon: "checkmark",
                        title: element.name.isEmpty ? "Glassmorphism Card" : element.name,
                        detail: element.textContent ?? "Glassmorphism backdrop container",
                        u: u, ink: ink, chip: accent, chipInk: accent.readableForeground
                    )
                case "floating_card":
                    titledCardBody(
                        icon: "square.stack.3d.up.fill",
                        title: element.name.isEmpty ? "Floating Card" : element.name,
                        detail: element.textContent ?? "Elevated card shadow container",
                        u: u, ink: ink, chip: ink.opacity(0.16), chipInk: ink
                    )
                default:
                    titledCardBody(
                        icon: nil,
                        title: element.name,
                        detail: element.textContent ?? "",
                        u: u, ink: ink, chip: .clear, chipInk: ink
                    )
                }
            }
            .padding(12 * u)
            .frame(width: elemW, height: elemH, alignment: .leading)
        }
    }

    private func titledCardBody(
        icon: String?,
        title: String,
        detail: String,
        u: CGFloat,
        ink: Color,
        chip: Color,
        chipInk: Color
    ) -> some View {
        HStack(spacing: 10 * u) {
            if let icon {
                cardChip(icon, u: u, fill: chip, ink: chipInk)
            }
            VStack(alignment: .leading, spacing: 2 * u) {
                Text(title)
                    .font(.system(size: 13 * u, weight: .bold))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 10 * u, weight: .medium))
                        .foregroundStyle(ink.opacity(0.78))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                }
            }
        }
    }

    private func statCardBody(u: CGFloat, ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 2 * u) {
            Text(element.name.isEmpty ? "Weekly Active Users" : element.name)
                .font(.system(size: 10 * u, weight: .semibold))
                .foregroundStyle(ink.opacity(0.78))
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(spacing: 4 * u) {
                Text(element.textContent ?? "45.2k")
                    .font(.system(size: 21 * u, weight: .bold, design: .rounded))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .layoutPriority(1)

                Spacer(minLength: 0)

                HStack(spacing: 2.5 * u) {
                    Image(systemName: "arrow.up.right")
                    Text(element.subtextContent ?? "+12.4%")
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .font(.system(size: 9.5 * u, weight: .bold))
                .foregroundStyle(ink)
                .padding(.horizontal, 7 * u)
                .padding(.vertical, 4 * u)
                .background(ink.opacity(0.15), in: Capsule())
            }
        }
    }

    private func featureCardBody(u: CGFloat, ink: Color) -> some View {
        HStack(alignment: .top, spacing: 10 * u) {
            cardChip("checkmark.seal.fill", u: u, fill: ink.opacity(0.16), ink: ink)

            VStack(alignment: .leading, spacing: 4 * u) {
                Text(element.name.isEmpty ? "Feature Highlight" : element.name)
                    .font(.system(size: 13 * u, weight: .bold))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                ForEach(
                    [
                        element.textContent ?? "Fast & Efficient Execution",
                        element.subtextContent ?? "Cloud Sync Enabled"
                    ].filter { !$0.isEmpty },
                    id: \.self
                ) { line in
                    HStack(spacing: 4 * u) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8 * u, weight: .heavy))
                        Text(line)
                            .font(.system(size: 10 * u, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(ink.opacity(0.82))
                }
            }
        }
    }

    private func cardChip(_ icon: String, u: CGFloat, fill: Color, ink: Color) -> some View {
        Circle()
            .fill(fill)
            .frame(width: 30 * u, height: 30 * u)
            .overlay {
                Image(systemName: icon)
                    .font(.system(size: 13 * u, weight: .bold))
                    .foregroundStyle(ink)
            }
    }

    private func accentCardSurface(cornerRadius: CGFloat, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return shape
            .fill(accent)
            .overlay {
                shape.fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.16), Color.clear, Color.black.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
            .overlay {
                shape.strokeBorder(Color.white.opacity(0.24), lineWidth: 1.2 * canvasScale)
            }
            .shadow(color: Color.black.opacity(0.28), radius: 18 * canvasScale, y: 9 * canvasScale)
    }

    /// A dark tinted panel for charts and controls, so details drawn in the accent color stand out.
    private func tintedPanel(cornerRadius: CGFloat, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return shape
            .fill(Color(hex: 0x151722))
            .overlay {
                shape.fill(
                    LinearGradient(
                        colors: [accent.opacity(0.24), accent.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
            .overlay {
                shape.strokeBorder(Color.white.opacity(0.14), lineWidth: 1.2 * canvasScale)
            }
            .shadow(color: Color.black.opacity(0.3), radius: 18 * canvasScale, y: 9 * canvasScale)
    }

    @ViewBuilder
    private func glassCardSurface(
        cornerRadius: CGFloat,
        tint: Color
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            // A dark base keeps the white copy readable over a bright screenshot.
            shape.fill(Color(hex: 0x171926).opacity(renderMode == .interactive ? 0.6 : 0.86))

            switch renderMode {
            case .interactive:
                if #available(iOS 26.0, macOS 26.0, *) {
                    shape
                        .fill(Color.white.opacity(0.04))
                        .glassEffect(
                            .regular.tint(tint.opacity(0.08)).interactive(),
                            in: .rect(cornerRadius: cornerRadius)
                        )
                } else {
                    shape
                        .fill(.ultraThinMaterial)
                        .background(shape.fill(tint.opacity(0.08)))
                }

            case .rasterized:
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.24),
                            tint.opacity(0.18),
                            Color(hex: 0x1C1D2A).opacity(0.62)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }

            shape.fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.16),
                        tint.opacity(0.055),
                        Color.clear,
                        Color.black.opacity(0.08)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.78),
                        Color.white.opacity(0.22),
                        tint.opacity(0.22)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.6 * canvasScale
            )
        }
        .shadow(color: Color.black.opacity(0.26), radius: 16 * canvasScale, y: 8 * canvasScale)
    }

    @ViewBuilder
    fileprivate func renderShapeContent() -> some View {
        let color = primaryFill
        let shapeType = element.shapeTypeRaw ?? "rectangle"

        switch shapeType {
        case "circle":
            Circle().fill(color)
        case "capsule":
            Capsule().fill(color)
        case "triangle":
            TriangleShape().fill(color)
        case "star":
            StarShape().fill(color)
        case "diamond":
            DiamondShape().fill(color)
        case "hexagon":
            HexagonShape().fill(color)
        case "arrow":
            Image(systemName: "arrow.up.right.square.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(color)
        case "blob":
            Circle()
                .fill(color)
                .blur(radius: min(elementWidth, elementHeight) * 0.04)
        case "rounded_rect":
            RoundedRectangle(cornerRadius: scaledCornerRadius(), style: .continuous)
                .fill(color)
        default:
            RoundedRectangle(cornerRadius: scaledCornerRadius(default: 12), style: .continuous)
                .fill(color)
        }
    }

    @ViewBuilder
    fileprivate func renderDecorationContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let decType = element.decorationTypeRaw ?? "gradient_blob"
        let decColor = primaryFill
        let side = min(elemW, elemH)

        ZStack {
            switch decType {
            case "gradient_blob":
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [decColor.opacity(0.85), decColor.opacity(0.3), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: side * 0.5
                        )
                    )
                    .blur(radius: side * 0.06)
            case "mesh_blob":
                ZStack {
                    Circle()
                        .fill(decColor.opacity(0.7))
                        .frame(width: elemW * 0.7, height: elemH * 0.7)
                        .blur(radius: side * 0.1)
                        .offset(x: -elemW * 0.1, y: -elemH * 0.1)
                    Circle()
                        .fill(DesignTokens.Colors.tertiary.opacity(0.6))
                        .frame(width: elemW * 0.6, height: elemH * 0.6)
                        .blur(radius: side * 0.08)
                        .offset(x: elemW * 0.15, y: elemH * 0.15)
                }
            case "glow":
                // A gradient instead of a blurred disc: a fixed blur radius left a hard-edged
                // circle in full-size exports.
                Circle()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: decColor.opacity(0.8), location: 0),
                                .init(color: decColor.opacity(0.42), location: 0.4),
                                .init(color: decColor.opacity(0.12), location: 0.75),
                                .init(color: decColor.opacity(0), location: 1)
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: side * 0.5
                        )
                    )
            case "sparkle":
                ZStack {
                    Image(systemName: "sparkles")
                        .font(.system(size: side * 0.6))
                        .foregroundStyle(decColor)
                }
            case "waves":
                Path { path in
                    let w = elemW
                    let h = elemH
                    path.move(to: CGPoint(x: 0, y: h * 0.5))
                    path.addCurve(
                        to: CGPoint(x: w * 0.5, y: h * 0.2),
                        control1: CGPoint(x: w * 0.25, y: h * 0.8),
                        control2: CGPoint(x: w * 0.35, y: 0)
                    )
                    path.addCurve(
                        to: CGPoint(x: w, y: h * 0.6),
                        control1: CGPoint(x: w * 0.65, y: h * 0.4),
                        control2: CGPoint(x: w * 0.85, y: h)
                    )
                }
                .stroke(decColor, style: StrokeStyle(lineWidth: side * 0.03, lineCap: .round))
            case "grid":
                VStack(spacing: elemH * 0.15) {
                    ForEach(0..<4, id: \.self) { _ in
                        Rectangle()
                            .fill(decColor.opacity(0.3))
                            .frame(height: canvasScale)
                    }
                }
                .overlay(
                    HStack(spacing: elemW * 0.15) {
                        ForEach(0..<4, id: \.self) { _ in
                            Rectangle()
                                .fill(decColor.opacity(0.3))
                                .frame(width: canvasScale)
                        }
                    }
                )
            case "dotted":
                VStack(spacing: elemH * 0.2) {
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: elemW * 0.2) {
                            ForEach(0..<3, id: \.self) { _ in
                                Circle()
                                    .fill(decColor.opacity(0.6))
                                    .frame(width: side * 0.07, height: side * 0.07)
                            }
                        }
                    }
                }
            default:
                Circle()
                    .fill(decColor.opacity(0.6))
                    .blur(radius: side * 0.06)
            }
        }
    }
}

// MARK: - Shared Element Renderer: Charts & UI Components

extension ElementContentView {
    @ViewBuilder
    fileprivate func renderUIComponentContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let compType = element.uiComponentTypeRaw ?? "search_bar"
        let compColor = primaryFill
        let cornerR = scaledCornerRadius()
        let u = contentScale

        ZStack {
            if element.showBackground {
                tintedPanel(cornerRadius: cornerR, accent: compColor)
            }

            switch compType {
            case "search_bar":
                HStack(spacing: 8 * u) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13 * u))
                        .foregroundStyle(compColor)
                    Text(element.textContent ?? "Search features & screens...")
                        .font(.system(size: 11 * u))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11 * u))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }
                .padding(.horizontal, 12 * u)
            case "nav_bar":
                HStack(spacing: 8 * u) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13 * u, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Text(componentTitle(fallback: "Dashboard", catalogName: "Navigation Bar"))
                        .font(.system(size: 13 * u, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Spacer()
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13 * u))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }
                .padding(.horizontal, 12 * u)
            case "tab_bar":
                HStack {
                    Spacer()
                    VStack(spacing: 2 * u) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 13 * u))
                            .foregroundStyle(compColor)
                        Circle()
                            .fill(compColor)
                            .frame(width: 4 * u, height: 4 * u)
                    }
                    Spacer()
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13 * u))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Image(systemName: "bell.fill")
                        .font(.system(size: 13 * u))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Image(systemName: "person.fill")
                        .font(.system(size: 13 * u))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                }
            case "alert":
                VStack(spacing: 6 * u) {
                    Text(componentTitle(fallback: "Discard Changes?", catalogName: "Alert Box"))
                        .font(.system(size: 12 * u, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Text(element.textContent ?? "Your current canvas edits will be lost.")
                        .font(.system(size: 10 * u))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 8 * u) {
                        Text(element.subtextContent ?? "Cancel")
                            .font(.system(size: 10 * u, weight: .semibold))
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4 * u)
                            .background(DesignTokens.Colors.surfaceContainerHigh)
                            .clipShape(Capsule())
                        Text(element.tertiaryTextContent ?? "Confirm")
                            .font(.system(size: 10 * u, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4 * u)
                            .background(compColor)
                            .clipShape(Capsule())
                    }
                }
                .padding(10 * u)
            case "popup":
                VStack(spacing: 6 * u) {
                    Capsule()
                        .fill(Color.white.opacity(0.3))
                        .frame(width: 32 * u, height: 4 * u)
                    Text(componentTitle(fallback: "Select Action", catalogName: "Popup Modal"))
                        .font(.system(size: 12 * u, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Spacer()
                }
                .padding(8 * u)
            case "notification":
                HStack(spacing: 8 * u) {
                    ZStack {
                        Circle()
                            .fill(compColor)
                            .frame(width: 22 * u, height: 22 * u)
                        Image(systemName: "bell.fill")
                            .font(.system(size: 10 * u))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 1 * u) {
                        HStack {
                            Text(componentTitle(fallback: "StoreShot", catalogName: "Notification Banner"))
                                .font(.system(size: 10 * u, weight: .bold))
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                            Spacer()
                            Text(element.subtextContent ?? "now")
                                .font(.system(size: 8 * u))
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        }
                        Text(element.textContent ?? "Export completed successfully")
                            .font(.system(size: 9 * u))
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    }
                }
                .padding(.horizontal, 10 * u)
            case "fab":
                ZStack {
                    Circle()
                        .fill(compColor)
                        .shadow(color: compColor.opacity(0.5), radius: 8 * canvasScale, x: 0, y: 4 * canvasScale)
                    Image(systemName: "plus")
                        .font(.system(size: min(elemW, elemH) * 0.36, weight: .bold))
                        .foregroundStyle(.white)
                }
            case "dynamic_island":
                Capsule()
                    .fill(Color.black)
                    .overlay(
                        HStack(spacing: 6 * u) {
                            Circle()
                                .fill(compColor)
                                .frame(width: 6 * u, height: 6 * u)
                            Text(componentTitle(fallback: "Live Call", catalogName: "Dynamic Island"))
                                .font(.system(size: 9 * u, weight: .semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "waveform")
                                .font(.system(size: 9 * u))
                                .foregroundStyle(compColor)
                        }
                        .padding(.horizontal, 10 * u)
                    )
            default:
                HStack {
                    Text(element.name)
                        .font(.system(size: 11 * u, weight: .semibold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                }
                .padding(8 * u)
            }
        }
    }

    private func componentTitle(fallback: String, catalogName: String) -> String {
        element.name.isEmpty || element.name == catalogName ? fallback : element.name
    }

    @ViewBuilder
    fileprivate func renderChartContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let u = contentScale
        let accent = primaryFill

        ZStack {
            if element.showBackground {
                tintedPanel(cornerRadius: scaledCornerRadius(), accent: accent)
            }

            Group {
                switch element.chartTypeRaw ?? "bar_chart" {
                case "line_chart":
                    chartWithHeader(u: u, accent: accent) {
                        ZStack {
                            TrendShape(values: Self.sampleTrend, isClosed: true)
                                .fill(
                                    LinearGradient(
                                        colors: [accent.opacity(0.42), accent.opacity(0)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                            TrendShape(values: Self.sampleTrend, isClosed: false)
                                .stroke(
                                    accent,
                                    style: StrokeStyle(lineWidth: 2.6 * u, lineCap: .round, lineJoin: .round)
                                )
                        }
                    }
                case "pie_chart":
                    ringChart(
                        value: 0.65, label: element.textContent ?? "75%",
                        lineWidth: 15, track: DesignTokens.Colors.tertiary, u: u, accent: accent
                    )
                case "progress_ring":
                    ringChart(
                        value: 0.78, label: element.textContent ?? "78%",
                        lineWidth: 10, track: Color.white.opacity(0.14), u: u, accent: accent
                    )
                case "progress_bar":
                    VStack(alignment: .leading, spacing: 6 * u) {
                        HStack {
                            Text(element.textContent ?? "Storage Used")
                                .foregroundStyle(.white)
                            Spacer(minLength: 4 * u)
                            Text(element.subtextContent ?? "64GB / 128GB")
                                .foregroundStyle(accent)
                        }
                        .font(.system(size: 10 * u, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)

                        Capsule()
                            .fill(Color.white.opacity(0.15))
                            .overlay(alignment: .leading) {
                                GeometryReader { geometry in
                                    Capsule()
                                        .fill(accent)
                                        .frame(width: geometry.size.width * 0.65)
                                }
                            }
                            .frame(height: 8 * u)
                    }
                case "stats_widget":
                    VStack(alignment: .leading, spacing: 3 * u) {
                        Text(element.name.isEmpty ? "Total Revenue" : element.name)
                            .font(.system(size: 10 * u, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                        Text(element.textContent ?? "$45,290")
                            .font(.system(size: 20 * u, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                default:
                    chartWithHeader(u: u, accent: accent) {
                        GeometryReader { geometry in
                            HStack(alignment: .bottom, spacing: geometry.size.width * 0.035) {
                                ForEach(Array(Self.sampleBars.enumerated()), id: \.offset) { _, value in
                                    RoundedRectangle(
                                        cornerRadius: geometry.size.width * 0.022,
                                        style: .continuous
                                    )
                                    .fill(accent.opacity(value == 1 ? 1 : 0.42))
                                    .frame(height: geometry.size.height * value)
                                }
                            }
                            .frame(height: geometry.size.height, alignment: .bottom)
                        }
                    }
                }
            }
            .padding(11 * u)
        }
        .frame(width: elemW, height: elemH)
    }

    private static let sampleTrend: [CGFloat] = [0.18, 0.34, 0.28, 0.52, 0.46, 0.74, 0.92]
    private static let sampleBars: [CGFloat] = [0.38, 0.56, 0.46, 0.7, 0.62, 0.84, 1]

    /// Bar and line charts only gain a header once they have a title, so charts added from the
    /// library keep using the whole box.
    private func chartWithHeader<Plot: View>(
        u: CGFloat,
        accent: Color,
        @ViewBuilder plot: () -> Plot
    ) -> some View {
        VStack(alignment: .leading, spacing: 8 * u) {
            if let title = element.textContent, !title.isEmpty {
                HStack {
                    Text(title)
                        .foregroundStyle(.white)
                    Spacer(minLength: 4 * u)
                    if let value = element.subtextContent, !value.isEmpty {
                        Text(value)
                            .foregroundStyle(accent)
                    }
                }
                .font(.system(size: 11 * u, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            }
            plot()
        }
    }

    private func ringChart(
        value: CGFloat,
        label: String,
        lineWidth: CGFloat,
        track: Color,
        u: CGFloat,
        accent: Color
    ) -> some View {
        ZStack {
            Circle()
                .stroke(track, lineWidth: lineWidth * u)
            Circle()
                .trim(from: 0, to: value)
                .stroke(
                    accent,
                    style: StrokeStyle(lineWidth: lineWidth * u, lineCap: lineWidth > 12 ? .butt : .round)
                )
                .rotationEffect(.degrees(-90))
            Text(label)
                .font(.system(size: 17 * u, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(lineWidth * u)
        }
        .padding(lineWidth * u / 2)
    }
}

// MARK: - Custom Primitive Shape Definitions

private struct TriangleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outerRadius = min(rect.width, rect.height) / 2.0
        let innerRadius = outerRadius * 0.4
        let pointsOnStar = 5
        var angle: CGFloat = -.pi / 2.0
        let angleIncrement = .pi / CGFloat(pointsOnStar)
        
        path.move(to: CGPoint(x: center.x + outerRadius * cos(angle), y: center.y + outerRadius * sin(angle)))
        for index in 1..<(pointsOnStar * 2) {
            angle += angleIncrement
            let radius = index.isMultiple(of: 2) ? outerRadius : innerRadius
            path.addLine(to: CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle)))
        }
        path.closeSubpath()
        return path
    }
}

private struct DiamondShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        return path
    }
}

private struct HexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = rect.width
        let height = rect.height
        path.move(to: CGPoint(x: width * 0.25, y: 0))
        path.addLine(to: CGPoint(x: width * 0.75, y: 0))
        path.addLine(to: CGPoint(x: width, y: height * 0.5))
        path.addLine(to: CGPoint(x: width * 0.75, y: height))
        path.addLine(to: CGPoint(x: width * 0.25, y: height))
        path.addLine(to: CGPoint(x: 0, y: height * 0.5))
        path.closeSubpath()
        return path
    }
}
