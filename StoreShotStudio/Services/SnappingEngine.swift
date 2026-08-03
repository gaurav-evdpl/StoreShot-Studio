import CoreGraphics

// MARK: - Alignment Snap Result

public struct SnapResult: Sendable {
    public let snappedCenterX: Double
    public let snappedCenterY: Double
    public let snappedWidth: Double?
    public let snappedHeight: Double?
    public let activeGuides: [AlignmentGuide]
    public let didSnap: Bool
    
    // Backwards compatibility properties for Phase 6 unit tests
    public var snappedX: Double { snappedCenterX }
    public var snappedY: Double { snappedCenterY }
    public var isHorizontalCenterSnapped: Bool {
        activeGuides.contains(where: { $0.type == .canvasCenter && $0.orientation == .vertical })
    }
    public var isVerticalCenterSnapped: Bool {
        activeGuides.contains(where: { $0.type == .canvasCenter && $0.orientation == .horizontal })
    }
    
    public init(
        snappedCenterX: Double,
        snappedCenterY: Double,
        snappedWidth: Double? = nil,
        snappedHeight: Double? = nil,
        activeGuides: [AlignmentGuide] = [],
        didSnap: Bool = false
    ) {
        self.snappedCenterX = snappedCenterX
        self.snappedCenterY = snappedCenterY
        self.snappedWidth = snappedWidth
        self.snappedHeight = snappedHeight
        self.activeGuides = activeGuides
        self.didSnap = didSnap
    }
    
    public init(
        snappedX: Double,
        snappedY: Double,
        isHorizontalCenterSnapped: Bool,
        isVerticalCenterSnapped: Bool
    ) {
        self.snappedCenterX = snappedX
        self.snappedCenterY = snappedY
        self.snappedWidth = nil
        self.snappedHeight = nil
        var guides: [AlignmentGuide] = []
        if isHorizontalCenterSnapped {
            guides.append(AlignmentGuide(orientation: .vertical, position: 0, type: .canvasCenter))
        }
        if isVerticalCenterSnapped {
            guides.append(AlignmentGuide(orientation: .horizontal, position: 0, type: .canvasCenter))
        }
        self.activeGuides = guides
        self.didSnap = isHorizontalCenterSnapped || isVerticalCenterSnapped
    }
}

// MARK: - Snapping Engine

public final class SnappingEngine: Sendable {
    public let snapThreshold: Double
    private let manager: SnapManager
    
    public init(snapThreshold: Double = 0.02) {
        self.snapThreshold = snapThreshold
        self.manager = SnapManager(snapThresholdPoints: CGFloat(snapThreshold * 300.0))
    }
    
    /// Evaluates candidate center coordinates against canvas guide targets
    public func snap(centerX: Double, centerY: Double) -> SnapResult {
        var finalX = centerX
        var finalY = centerY
        var snapH = false
        var snapV = false
        
        if abs(centerX - 0.5) < snapThreshold {
            finalX = 0.5
            snapH = true
        }
        
        if abs(centerY - 0.5) < snapThreshold {
            finalY = 0.5
            snapV = true
        }
        
        return SnapResult(
            snappedX: finalX,
            snappedY: finalY,
            isHorizontalCenterSnapped: snapH,
            isVerticalCenterSnapped: snapV
        )
    }
}
