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
    static func resizedFrame(
        initialFrame: CGRect,
        handle: ElementResizeHandle,
        translation: CGSize,
        rotationDegrees: Double,
        canvasSize: CGSize,
        preservesAspectRatio: Bool
    ) -> CGRect {
        guard canvasSize.width > 0, canvasSize.height > 0 else {
            return initialFrame
        }

        let radians = rotationDegrees * .pi / 180
        let cosine = cos(radians)
        let sine = sin(radians)
        let localTranslation = CGSize(
            width: translation.width * cosine + translation.height * sine,
            height: -translation.width * sine + translation.height * cosine
        )

        let maximumWidth = canvasSize.width * 0.95
        let maximumHeight = canvasSize.height * 0.95
        let minimumWidth = min(maximumWidth, max(24, canvasSize.width * 0.05))
        let minimumHeight = min(maximumHeight, max(24, canvasSize.height * 0.02))

        if handle.isCorner && preservesAspectRatio {
            return aspectLockedFrame(
                initialFrame: initialFrame,
                handle: handle,
                translation: localTranslation,
                canvasSize: canvasSize,
                minimumWidth: minimumWidth,
                minimumHeight: minimumHeight,
                maximumWidth: maximumWidth,
                maximumHeight: maximumHeight
            )
        }

        var minimumX = initialFrame.minX
        var maximumX = initialFrame.maxX
        var minimumY = initialFrame.minY
        var maximumY = initialFrame.maxY

        switch handle {
        case .topLeft, .bottomLeft, .left:
            minimumX = clamp(
                initialFrame.minX + localTranslation.width,
                lower: max(0, initialFrame.maxX - maximumWidth),
                upper: initialFrame.maxX - minimumWidth
            )
        case .topRight, .bottomRight, .right:
            maximumX = clamp(
                initialFrame.maxX + localTranslation.width,
                lower: initialFrame.minX + minimumWidth,
                upper: min(canvasSize.width, initialFrame.minX + maximumWidth)
            )
        case .top, .bottom:
            break
        }

        switch handle {
        case .topLeft, .topRight, .top:
            minimumY = clamp(
                initialFrame.minY + localTranslation.height,
                lower: max(0, initialFrame.maxY - maximumHeight),
                upper: initialFrame.maxY - minimumHeight
            )
        case .bottomLeft, .bottomRight, .bottom:
            maximumY = clamp(
                initialFrame.maxY + localTranslation.height,
                lower: initialFrame.minY + minimumHeight,
                upper: min(canvasSize.height, initialFrame.minY + maximumHeight)
            )
        case .left, .right:
            break
        }

        return CGRect(
            x: minimumX,
            y: minimumY,
            width: maximumX - minimumX,
            height: maximumY - minimumY
        )
    }

    private static func aspectLockedFrame(
        initialFrame: CGRect,
        handle: ElementResizeHandle,
        translation: CGSize,
        canvasSize: CGSize,
        minimumWidth: CGFloat,
        minimumHeight: CGFloat,
        maximumWidth: CGFloat,
        maximumHeight: CGFloat
    ) -> CGRect {
        let directionX: CGFloat
        let directionY: CGFloat
        let anchor: CGPoint
        let movingCorner: CGPoint

        switch handle {
        case .topLeft:
            directionX = -1
            directionY = -1
            anchor = CGPoint(x: initialFrame.maxX, y: initialFrame.maxY)
            movingCorner = CGPoint(x: initialFrame.minX, y: initialFrame.minY)
        case .topRight:
            directionX = 1
            directionY = -1
            anchor = CGPoint(x: initialFrame.minX, y: initialFrame.maxY)
            movingCorner = CGPoint(x: initialFrame.maxX, y: initialFrame.minY)
        case .bottomLeft:
            directionX = -1
            directionY = 1
            anchor = CGPoint(x: initialFrame.maxX, y: initialFrame.minY)
            movingCorner = CGPoint(x: initialFrame.minX, y: initialFrame.maxY)
        case .bottomRight:
            directionX = 1
            directionY = 1
            anchor = CGPoint(x: initialFrame.minX, y: initialFrame.minY)
            movingCorner = CGPoint(x: initialFrame.maxX, y: initialFrame.maxY)
        case .top, .bottom, .left, .right:
            return initialFrame
        }

        let aspectRatio = max(0.001, initialFrame.width / max(0.001, initialFrame.height))
        let desiredCorner = CGPoint(
            x: movingCorner.x + translation.width,
            y: movingCorner.y + translation.height
        )
        let desiredVector = CGVector(
            dx: desiredCorner.x - anchor.x,
            dy: desiredCorner.y - anchor.y
        )
        let aspectVector = CGVector(
            dx: directionX * aspectRatio,
            dy: directionY
        )
        let projectionDenominator = (aspectVector.dx * aspectVector.dx)
            + (aspectVector.dy * aspectVector.dy)
        let projectedHeight = (
            desiredVector.dx * aspectVector.dx
                + desiredVector.dy * aspectVector.dy
        ) / projectionDenominator

        let horizontalBoundary = directionX > 0
            ? canvasSize.width - anchor.x
            : anchor.x
        let verticalBoundary = directionY > 0
            ? canvasSize.height - anchor.y
            : anchor.y
        let minimumScale = max(minimumHeight, minimumWidth / aspectRatio)
        let maximumScale = max(
            0,
            [
                maximumHeight,
                maximumWidth / aspectRatio,
                verticalBoundary,
                horizontalBoundary / aspectRatio
            ].min() ?? 0
        )
        let scale = clamp(
            projectedHeight,
            lower: min(minimumScale, maximumScale),
            upper: maximumScale
        )
        let width = scale * aspectRatio
        let height = scale
        let oppositeCorner = CGPoint(
            x: anchor.x + directionX * width,
            y: anchor.y + directionY * height
        )

        return CGRect(
            x: min(anchor.x, oppositeCorner.x),
            y: min(anchor.y, oppositeCorner.y),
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
    public var zoomScale: CGFloat
    public let onElementMutated: () -> Void
    public let onCanvasPanChanged: (CGSize) -> Void
    public let onCanvasPanEnded: () -> Void

    @AppStorage(AppPreferenceKeys.enableSnapping) private var enableSnapping = true
    @AppStorage(AppPreferenceKeys.enableAlignmentGuides) private var enableAlignmentGuides = true
    @AppStorage(AppPreferenceKeys.enableHaptics) private var enableHaptics = true
    
    @State private var dragOffset: CGSize = .zero
    @State private var initialDragCenter: (Double, Double)? = nil
    @State private var activeGuides: [AlignmentGuide] = []
    @State private var lastWasSnapped: Bool = false
    private let snapManager = SnapManager()
    
    public init(
        page: Binding<ScreenshotPage>,
        preset: CanvasPreset,
        selectedElementId: Binding<UUID?>,
        zoomScale: CGFloat = 1.0,
        onElementMutated: @escaping () -> Void,
        onCanvasPanChanged: @escaping (CGSize) -> Void = { _ in },
        onCanvasPanEnded: @escaping () -> Void = {}
    ) {
        self._page = page
        self.preset = preset
        self._selectedElementId = selectedElementId
        self.zoomScale = zoomScale
        self.onElementMutated = onElementMutated
        self.onCanvasPanChanged = onCanvasPanChanged
        self.onCanvasPanEnded = onCanvasPanEnded
    }
    
    public var body: some View {
        GeometryReader { geometry in
            let canvasWidth = geometry.size.width
            let canvasHeight = geometry.size.height
            
            ZStack {
                // Background Layer
                Rectangle()
                    .fill(Color.clear)
                    .overlay(
                        PageBackgroundView(background: page.background)
                    )
                    .overlay {
                        if zoomScale > EditorCanvasViewport.fitZoom {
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
                        let isSelected = (selectedElementId == element.id)
                        
                        InteractiveElementView(
                            element: $page.elements[index],
                            canvasWidth: canvasWidth,
                            canvasHeight: canvasHeight,
                            zoomScale: zoomScale,
                            isSelected: isSelected,
                            onTap: {
                                withAnimation {
                                    selectedElementId = element.id
                                }
                            },
                            onDragChanged: { gestureValue in
                                guard !element.isLocked else { return }
                                if initialDragCenter == nil {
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
                                initialDragCenter = nil
                                activeGuides = []
                                lastWasSnapped = false
                                onElementMutated()
                            },
                            onElementMutated: onElementMutated
                        )
                        .zIndex(Double(element.zIndex))
                    }
                }
                
                // Alignment Guides Overlay Layer
                AlignmentGuideView(
                    guides: enableAlignmentGuides ? activeGuides : [],
                    canvasSize: geometry.size
                )
            }
            .coordinateSpace(name: EditorCanvasCoordinateSpace.name)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl))
        }
    }
}

// MARK: - Interactive Element Render View

private struct InteractiveElementView: View {
    @Binding var element: CanvasElement
    let canvasWidth: CGFloat
    let canvasHeight: CGFloat
    let zoomScale: CGFloat
    let isSelected: Bool
    let onTap: () -> Void
    let onDragChanged: (DragGesture.Value) -> Void
    let onDragEnded: (DragGesture.Value) -> Void
    let onElementMutated: () -> Void
    
    @State private var initialResizeFrame: CGRect?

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

    private var deviceFrameRotationDegrees: Double {
        guard element.elementType == .screenshot else { return 0 }
        return DeviceFrameOrientationTransform.rotationDegrees(
            for: element.frameOrientationRaw
        )
    }

    private var effectiveRotationDegrees: Double {
        element.rotationDegrees + deviceFrameRotationDegrees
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
            rotationDegrees: effectiveRotationDegrees,
            canvasSize: CGSize(width: canvasWidth, height: canvasHeight),
            preservesAspectRatio: preservesAspectRatio
        )

        element.normalizedWidth = frame.width / canvasWidth
        element.normalizedHeight = frame.height / canvasHeight
        element.normalizedCenterX = frame.midX / canvasWidth
        element.normalizedCenterY = frame.midY / canvasHeight
    }
    
    private func finishResize() {
        initialResizeFrame = nil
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

    private func moveGesture() -> some Gesture {
        DragGesture(
            minimumDistance: 1,
            coordinateSpace: .named(EditorCanvasCoordinateSpace.name)
        )
        .onChanged(onDragChanged)
        .onEnded(onDragEnded)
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
            ? CGFloat(element.cornerRadius ?? 16)
            : 8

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
                    element.rotationDegrees = degrees - deviceFrameRotationDegrees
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
        
        ZStack {
            // Content comes from the one shared renderer so the editor and the exported
            // image can never drift apart. Selection chrome and gestures stay here.
            ElementContentView(
                element: element,
                canvasWidth: canvasWidth,
                canvasHeight: canvasHeight
            )
            .frame(width: elemW, height: elemH)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .gesture(moveGesture())
            
            selectionOverlay(
                elemW: elemW,
                elemH: elemH,
                posX: posX,
                posY: posY
            )
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
            .animation(
                .easeOut(duration: 0.12),
                value: isSelected
            )
        }
        .frame(
            width: elemW + selectionInteractionPadding * 2,
            height: elemH + selectionInteractionPadding * 2
        )
        .rotationEffect(.degrees(effectiveRotationDegrees))
        .opacity(element.opacity)
        .position(x: posX, y: posY)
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
                    .shadow(radius: 4)
            default:
                RoundedRectangle(cornerRadius: 12)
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
            let size = CGFloat(element.textFontSize ?? 28) * (canvasWidth / 390.0)
            let font = getFontForOption(id: element.textFontFamily, size: size)
            let textColor = Color(appHex: element.textColorHex, fallback: 0xE5E0ED)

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
    }

    private var outlineTextOffsets: [CGSize] {
        let distance = max(1, canvasWidth / 390.0)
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
            renderScale: canvasWidth / 390,
            appliesOrientationRotation: false
        ) {
            loadedScreenshot
        }
    }

    @ViewBuilder
    private var loadedScreenshot: some View {
        let placeholderRadius = CGFloat(element.cornerRadius ?? 16)

        if let relPath = element.imageRelativePath {
            let path = fileStore.absoluteURL(for: relPath).path
            #if os(iOS)
            if let uiImage = UIImage(contentsOfFile: path) {
                Image(uiImage: uiImage).resizable().scaledToFill()
            } else {
                PlaceholderScreenshotBox(cornerRadius: placeholderRadius)
            }
            #elseif os(macOS)
            if let nsImage = NSImage(contentsOfFile: path) {
                Image(nsImage: nsImage).resizable().scaledToFill()
            } else {
                PlaceholderScreenshotBox(cornerRadius: placeholderRadius)
            }
            #else
            PlaceholderScreenshotBox(cornerRadius: placeholderRadius)
            #endif
        } else {
            PlaceholderScreenshotBox(cornerRadius: placeholderRadius)
        }
    }

    // MARK: Badge

    private var badgeContent: some View {
        let accent = primaryFill
        let height = max(1, elementHeight)
        let horizontalInset = min(18, max(6, height * 0.18))
        let iconDiameter = min(34, max(14, height * 0.48))
        let fontSize = min(24, max(9, height * 0.26))

        return ZStack {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [accent.opacity(0.98), accent.opacity(0.68)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.22), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
                )
                .shadow(color: accent.opacity(0.32), radius: 8, x: 0, y: 4)

            HStack(spacing: max(4, height * 0.08)) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.18))
                    Image(systemName: BadgeLayout.iconName(for: element.badgeVariantRaw))
                        .font(.system(size: iconDiameter * 0.48, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: iconDiameter, height: iconDiameter)

                Text(element.textContent ?? "PRO")
                    .font(.system(size: fontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.35)
                    .allowsTightening(true)
                    .layoutPriority(1)
            }
            .padding(.horizontal, horizontalInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: elementWidth, height: elementHeight)
    }
}

enum BadgeLayout {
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
        let cardType = element.cardTypeRaw ?? ""
        let cornerR = CGFloat(element.cornerRadius ?? 16)
        let cardColor = primaryFill

        ZStack {
            if cardType == "gradient_card" {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(
                        LinearGradient(
                            colors: [
                                cardColor.opacity(0.9),
                                cardColor.opacity(0.4),
                                DesignTokens.Colors.surfaceContainerHigh
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerR)
                            .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(element.name.isEmpty ? "Gradient Card" : element.name)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                        Spacer()
                        Image(systemName: "sparkles")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    Text(element.textContent ?? "Stunning gradient highlight container")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                }
                .padding(12)
            } else if cardType == "glass_card" {
                glassCardSurface(
                    cornerRadius: cornerR,
                    tint: cardColor
                )

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Circle()
                            .fill(cardColor)
                            .frame(width: 8, height: 8)
                        Text(element.name.isEmpty ? "Glassmorphism Card" : element.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                    }
                    Text(element.textContent ?? "Glassmorphism backdrop container")
                        .font(.system(size: 10))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                }
                .padding(12)
            } else if cardType == "stat_card" {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(cardColor.opacity(element.showBackground ? 0.85 : 0.0))
                    .glassSurface(.regular, cornerRadius: cornerR)

                VStack(alignment: .leading, spacing: 4) {
                    Text(element.name.isEmpty ? "Weekly Active Users" : element.name)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)

                    HStack(alignment: .firstTextBaseline) {
                        Text(element.textContent ?? "45.2k")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(DesignTokens.Colors.onBackground)

                        Spacer()

                        HStack(spacing: 2) {
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9, weight: .bold))
                            Text(element.subtextContent ?? "+12.4%")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(DesignTokens.Colors.success)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(DesignTokens.Colors.success.opacity(0.15))
                        .clipShape(Capsule())
                    }
                    Spacer()
                }
                .padding(12)
            } else if cardType == "feature_card" {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(cardColor.opacity(element.showBackground ? 0.85 : 0.0))
                    .glassSurface(.regular, cornerRadius: cornerR)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(cardColor.opacity(0.2))
                                .frame(width: 24, height: 24)
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(cardColor)
                        }
                        Text(element.name.isEmpty ? "Feature Highlight" : element.name)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(cardColor)
                            Text(element.textContent ?? "Fast & Efficient Execution")
                                .font(.system(size: 10))
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        }
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(cardColor)
                            Text(element.subtextContent ?? "Cloud Sync Enabled")
                                .font(.system(size: 10))
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        }
                    }
                    Spacer()
                }
                .padding(10)
            } else if cardType == "floating_card" {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(cardColor.opacity(element.showBackground ? 0.85 : 0.0))
                    .shadow(color: Color.black.opacity(0.4), radius: 10, x: 0, y: 5)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerR)
                            .strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(element.name.isEmpty ? "Floating Card" : element.name)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                        Spacer()
                        Image(systemName: "square.stack.3d.up.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(cardColor)
                    }
                    Text(element.textContent ?? "Elevated card shadow container")
                        .font(.system(size: 10))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                }
                .padding(12)
            } else {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(cardColor.opacity(element.showBackground ? 0.85 : 0.0))
                    .glassSurface(.regular, cornerRadius: cornerR)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerR)
                            .strokeBorder(cardColor.opacity(0.4), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text(element.name)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    if let text = element.textContent, !text.isEmpty {
                        Text(text)
                            .font(DesignTokens.Typography.bodyMd)
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    }
                }
                .padding(8)
            }
        }
    }

    @ViewBuilder
    private func glassCardSurface(
        cornerRadius: CGFloat,
        tint: Color
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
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
                            DesignTokens.Colors.surfaceContainerHigh.opacity(0.46)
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
                lineWidth: 1.4
            )
        }
        .shadow(color: tint.opacity(0.16), radius: 12, x: 0, y: 7)
        .shadow(color: Color.black.opacity(0.16), radius: 8, x: 0, y: 5)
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
                .blur(radius: 4)
        case "rounded_rect":
            RoundedRectangle(cornerRadius: CGFloat(element.cornerRadius ?? 16))
                .fill(color)
        default:
            RoundedRectangle(cornerRadius: CGFloat(element.cornerRadius ?? 12))
                .fill(color)
        }
    }

    @ViewBuilder
    fileprivate func renderDecorationContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let decType = element.decorationTypeRaw ?? "gradient_blob"
        let decColor = primaryFill

        ZStack {
            switch decType {
            case "gradient_blob":
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [decColor.opacity(0.85), decColor.opacity(0.3), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: min(elemW, elemH) * 0.5
                        )
                    )
                    .blur(radius: 8)
            case "mesh_blob":
                ZStack {
                    Circle()
                        .fill(decColor.opacity(0.7))
                        .frame(width: elemW * 0.7, height: elemH * 0.7)
                        .blur(radius: 12)
                        .offset(x: -elemW * 0.1, y: -elemH * 0.1)
                    Circle()
                        .fill(DesignTokens.Colors.tertiary.opacity(0.6))
                        .frame(width: elemW * 0.6, height: elemH * 0.6)
                        .blur(radius: 10)
                        .offset(x: elemW * 0.15, y: elemH * 0.15)
                }
            case "glow":
                Circle()
                    .fill(decColor.opacity(0.5))
                    .blur(radius: 16)
            case "sparkle":
                ZStack {
                    Image(systemName: "sparkles")
                        .font(.system(size: min(elemW, elemH) * 0.6))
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
                .stroke(decColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            case "grid":
                VStack(spacing: elemH * 0.15) {
                    ForEach(0..<4, id: \.self) { _ in
                        Rectangle()
                            .fill(decColor.opacity(0.3))
                            .frame(height: 1)
                    }
                }
                .overlay(
                    HStack(spacing: elemW * 0.15) {
                        ForEach(0..<4, id: \.self) { _ in
                            Rectangle()
                                .fill(decColor.opacity(0.3))
                                .frame(width: 1)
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
                                    .frame(width: 6, height: 6)
                            }
                        }
                    }
                }
            default:
                Circle()
                    .fill(decColor.opacity(0.6))
                    .blur(radius: 8)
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
        let cornerR: CGFloat = element.showBackground ? CGFloat(element.cornerRadius ?? 16) : 0

        ZStack {
            if element.showBackground {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(compColor.opacity(0.85))
                    .glassSurface(.regular, cornerRadius: cornerR)
            }

            switch compType {
            case "search_bar":
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(compColor)
                    Text(element.textContent ?? "Search features & screens...")
                        .font(.system(size: 11))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }
                .padding(.horizontal, 12)
            case "nav_bar":
                HStack(spacing: 8) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Text(componentTitle(fallback: "Dashboard", catalogName: "Navigation Bar"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Spacer()
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }
                .padding(.horizontal, 12)
            case "tab_bar":
                HStack {
                    Spacer()
                    VStack(spacing: 2) {
                        Image(systemName: "house.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(compColor)
                        Circle()
                            .fill(compColor)
                            .frame(width: 4, height: 4)
                    }
                    Spacer()
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Image(systemName: "bell.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Image(systemName: "person.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                }
            case "alert":
                VStack(spacing: 6) {
                    Text(componentTitle(fallback: "Discard Changes?", catalogName: "Alert Box"))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Text(element.textContent ?? "Your current canvas edits will be lost.")
                        .font(.system(size: 10))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 8) {
                        Text(element.subtextContent ?? "Cancel")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(DesignTokens.Colors.surfaceContainerHigh)
                            .clipShape(Capsule())
                        Text(element.tertiaryTextContent ?? "Confirm")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(compColor)
                            .clipShape(Capsule())
                    }
                }
                .padding(10)
            case "popup":
                VStack(spacing: 6) {
                    Capsule()
                        .fill(Color.white.opacity(0.3))
                        .frame(width: 32, height: 4)
                    Text(componentTitle(fallback: "Select Action", catalogName: "Popup Modal"))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Spacer()
                }
                .padding(8)
            case "notification":
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(compColor)
                            .frame(width: 22, height: 22)
                        Image(systemName: "bell.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        HStack {
                            Text(componentTitle(fallback: "StoreShot", catalogName: "Notification Banner"))
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                            Spacer()
                            Text(element.subtextContent ?? "now")
                                .font(.system(size: 8))
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        }
                        Text(element.textContent ?? "Export completed successfully")
                            .font(.system(size: 9))
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    }
                }
                .padding(.horizontal, 10)
            case "fab":
                ZStack {
                    Circle()
                        .fill(compColor)
                        .shadow(color: compColor.opacity(0.5), radius: 8, x: 0, y: 4)
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
            case "dynamic_island":
                Capsule()
                    .fill(Color.black)
                    .overlay(
                        HStack(spacing: 6) {
                            Circle()
                                .fill(compColor)
                                .frame(width: 6, height: 6)
                            Text(componentTitle(fallback: "Live Call", catalogName: "Dynamic Island"))
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "waveform")
                                .font(.system(size: 9))
                                .foregroundStyle(compColor)
                        }
                        .padding(.horizontal, 10)
                    )
            default:
                HStack {
                    Text(element.name)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                }
                .padding(8)
            }
        }
    }

    private func componentTitle(fallback: String, catalogName: String) -> String {
        element.name.isEmpty || element.name == catalogName ? fallback : element.name
    }

    @ViewBuilder
    fileprivate func renderChartContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let chartType = element.chartTypeRaw ?? "bar_chart"
        let chartColor = primaryFill
        let cornerR: CGFloat = element.showBackground ? CGFloat(element.cornerRadius ?? 16) : 0

        ZStack {
            if element.showBackground {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(chartColor.opacity(0.85))
                    .glassSurface(.regular, cornerRadius: cornerR)
            }

            switch chartType {
            case "bar_chart":
                HStack(alignment: .bottom, spacing: 6) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(chartColor.opacity(0.5))
                        .frame(height: elemH * 0.35)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(chartColor)
                        .frame(height: elemH * 0.75)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(DesignTokens.Colors.tertiary)
                        .frame(height: elemH * 0.5)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(chartColor)
                        .frame(height: elemH * 0.85)
                }
                .padding(10)
            case "line_chart":
                ZStack {
                    Path { path in
                        let w = elemW - 20
                        let h = elemH - 20
                        path.move(to: CGPoint(x: 10, y: h * 0.8))
                        path.addCurve(
                            to: CGPoint(x: w * 0.35 + 10, y: h * 0.3),
                            control1: CGPoint(x: w * 0.15 + 10, y: h * 0.8),
                            control2: CGPoint(x: w * 0.25 + 10, y: h * 0.1)
                        )
                        path.addCurve(
                            to: CGPoint(x: w * 0.7 + 10, y: h * 0.6),
                            control1: CGPoint(x: w * 0.45 + 10, y: h * 0.5),
                            control2: CGPoint(x: w * 0.6 + 10, y: h * 0.8)
                        )
                        path.addCurve(
                            to: CGPoint(x: w + 10, y: h * 0.15),
                            control1: CGPoint(x: w * 0.85 + 10, y: h * 0.4),
                            control2: CGPoint(x: w * 0.95 + 10, y: h * 0.1)
                        )
                    }
                    .stroke(chartColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
                .padding(10)
            case "pie_chart":
                ZStack {
                    Circle()
                        .stroke(chartColor, lineWidth: 14)
                    Circle()
                        .trim(from: 0.0, to: 0.35)
                        .stroke(DesignTokens.Colors.tertiary, lineWidth: 14)
                    Text(element.textContent ?? "75%")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                }
                .padding(12)
            case "progress_ring":
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.15), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: 0.78)
                        .stroke(chartColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text(element.textContent ?? "78%")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                    }
                }
                .padding(10)
            case "progress_bar":
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(element.textContent ?? "Storage Used")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        Spacer()
                        Text(element.subtextContent ?? "64GB / 128GB")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(chartColor)
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.15))
                                .frame(height: 8)
                            Capsule()
                                .fill(chartColor)
                                .frame(width: g.size.width * 0.65, height: 8)
                        }
                    }
                    .frame(height: 8)
                }
                .padding(10)
            case "stats_widget":
                VStack(alignment: .leading, spacing: 4) {
                    Text(element.name.isEmpty ? "Total Revenue" : element.name)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Text(element.textContent ?? "$45,290")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Spacer()
                }
                .padding(10)
            default:
                HStack(alignment: .bottom, spacing: 4) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(chartColor)
                        .frame(height: 20)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(chartColor)
                        .frame(height: 35)
                }
                .padding(10)
            }
        }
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

private struct PlaceholderScreenshotBox: View {
    let cornerRadius: CGFloat
    
    var body: some View {
        ZStack {
            DesignTokens.Colors.surfaceContainerLowest
            
            VStack(spacing: 12) {
                // Mock App Header Bar
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Dashboard")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                        Text("Track Wealth Effortlessly")
                            .font(.system(size: 9))
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    }
                    Spacer()
                    Circle()
                        .fill(DesignTokens.Colors.primaryContainer)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Image(systemName: "person.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                        )
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)
                
                // Mock Balance Card Box
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total Portfolio")
                        .font(.system(size: 9))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Text("$45,392.14")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(DesignTokens.Colors.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(DesignTokens.Colors.surfaceContainerHigh)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal, 12)
                
                // Mock Chart Graph
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach([0.4, 0.7, 0.5, 0.9, 0.65, 0.85, 1.0], id: \.self) { val in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(
                                LinearGradient(
                                    colors: [DesignTokens.Colors.primary, DesignTokens.Colors.secondary],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 50 * val)
                    }
                }
                .frame(height: 50)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                
                Spacer()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}
