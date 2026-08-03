import Foundation
import CoreGraphics

// MARK: - Alignment Guide Types

public enum AlignmentGuideOrientation: String, Sendable, Hashable {
    case vertical // Line drawn vertically at X coordinate
    case horizontal // Line drawn horizontally at Y coordinate
}

public enum AlignmentGuideType: Sendable, Hashable {
    case canvasCenter
    case elementEdge
    case elementCenter
    case equalSpacing(distance: CGFloat)
}

// MARK: - Alignment Guide Model

public struct AlignmentGuide: Identifiable, Sendable, Hashable {
    public let id: String
    public let orientation: AlignmentGuideOrientation
    public let position: CGFloat // X coordinate for vertical guide, Y for horizontal guide
    public let start: CGFloat // Perpendicular start point
    public let end: CGFloat // Perpendicular end point
    public let type: AlignmentGuideType
    public let distanceLabel: String?
    
    public init(
        id: String = UUID().uuidString,
        orientation: AlignmentGuideOrientation,
        position: CGFloat,
        start: CGFloat = 0,
        end: CGFloat = 0,
        type: AlignmentGuideType,
        distanceLabel: String? = nil
    ) {
        self.id = id
        self.orientation = orientation
        self.position = position
        self.start = start
        self.end = end
        self.type = type
        self.distanceLabel = distanceLabel
    }
}
