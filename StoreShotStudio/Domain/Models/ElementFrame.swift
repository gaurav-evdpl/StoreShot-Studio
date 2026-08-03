import Foundation
import CoreGraphics

// MARK: - Element Bounding Frame

/// Captures an element's canvas point coordinates, center, and bounding box dimensions
public struct ElementFrame: Sendable, Hashable, Identifiable {
    public let id: UUID
    public let minX: CGFloat
    public let midX: CGFloat
    public let maxX: CGFloat
    public let minY: CGFloat
    public let midY: CGFloat
    public let maxY: CGFloat
    public let width: CGFloat
    public let height: CGFloat
    public let rotationDegrees: Double
    public let isLocked: Bool
    
    public init(
        id: UUID,
        minX: CGFloat,
        midX: CGFloat,
        maxX: CGFloat,
        minY: CGFloat,
        midY: CGFloat,
        maxY: CGFloat,
        width: CGFloat,
        height: CGFloat,
        rotationDegrees: Double = 0,
        isLocked: Bool = false
    ) {
        self.id = id
        self.minX = minX
        self.midX = midX
        self.maxX = maxX
        self.minY = minY
        self.midY = midY
        self.maxY = maxY
        self.width = width
        self.height = height
        self.rotationDegrees = rotationDegrees
        self.isLocked = isLocked
    }
    
    public init(element: CanvasElement, canvasWidth: CGFloat, canvasHeight: CGFloat) {
        self.id = element.id
        self.width = CGFloat(element.normalizedWidth) * canvasWidth
        self.height = CGFloat(element.normalizedHeight) * canvasHeight
        self.midX = CGFloat(element.normalizedCenterX) * canvasWidth
        self.midY = CGFloat(element.normalizedCenterY) * canvasHeight
        self.minX = self.midX - self.width / 2.0
        self.maxX = self.midX + self.width / 2.0
        self.minY = self.midY - self.height / 2.0
        self.maxY = self.midY + self.height / 2.0
        self.rotationDegrees = element.rotationDegrees
        self.isLocked = element.isLocked
    }
}
