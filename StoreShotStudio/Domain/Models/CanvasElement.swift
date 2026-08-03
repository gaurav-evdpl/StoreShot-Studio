import Foundation
import CoreGraphics

// MARK: - Canvas Element Type

public enum ElementType: String, Codable, Hashable, Sendable {
    case screenshot
    case deviceFrame
    case text
    case shape
    case card
    case emoji
    case icon
    case badge
    case decoration
    case chart
    case uiComponent
    case sticker
}

// MARK: - Canvas Element Domain Model

public struct CanvasElement: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var elementType: ElementType
    
    /// Normalized center position (0.0 to 1.0 relative to canvas width/height)
    public var normalizedCenterX: Double
    public var normalizedCenterY: Double
    
    /// Normalized size (0.0 to 1.0 relative to canvas dimensions)
    public var normalizedWidth: Double
    public var normalizedHeight: Double
    
    public var rotationDegrees: Double
    public var opacity: Double
    public var zIndex: Int
    
    public var isLocked: Bool
    public var isHidden: Bool
    public var isAspectRatioLocked: Bool
    public var showBackground: Bool
    
    // Content payload properties
    public var imageRelativePath: String?
    public var textContent: String?
    public var subtextContent: String?
    public var textFontSize: Double?
    public var textColorHex: String?
    public var textFontFamily: String?
    public var cornerRadius: Double?
    public var shadowRadius: Double?
    
    // Frame mutation properties
    public var deviceFrameModelRaw: String?
    public var frameStyleRaw: String?
    public var frameOrientationRaw: String?
    
    // Rich elements properties
    public var iconName: String?
    public var shapeTypeRaw: String?
    public var cardTypeRaw: String?
    public var fillColorHex: String?
    public var decorationTypeRaw: String?
    public var chartTypeRaw: String?
    public var uiComponentTypeRaw: String?
    public var badgeVariantRaw: String?
    
    public init(
        id: UUID = UUID(),
        name: String,
        elementType: ElementType,
        normalizedCenterX: Double = 0.5,
        normalizedCenterY: Double = 0.5,
        normalizedWidth: Double = 0.8,
        normalizedHeight: Double = 0.6,
        rotationDegrees: Double = 0,
        opacity: Double = 1.0,
        zIndex: Int = 0,
        isLocked: Bool = false,
        isHidden: Bool = false,
        isAspectRatioLocked: Bool = true,
        showBackground: Bool = true,
        imageRelativePath: String? = nil,
        textContent: String? = nil,
        subtextContent: String? = nil,
        textFontSize: Double? = 24,
        textColorHex: String? = "#e5e0ed",
        textFontFamily: String? = nil,
        cornerRadius: Double? = 16,
        shadowRadius: Double? = 10,
        deviceFrameModelRaw: String? = nil,
        frameStyleRaw: String? = nil,
        frameOrientationRaw: String? = nil,
        iconName: String? = nil,
        shapeTypeRaw: String? = nil,
        cardTypeRaw: String? = nil,
        fillColorHex: String? = nil,
        decorationTypeRaw: String? = nil,
        chartTypeRaw: String? = nil,
        uiComponentTypeRaw: String? = nil,
        badgeVariantRaw: String? = nil
    ) {
        self.id = id
        self.name = name
        self.elementType = elementType
        self.normalizedCenterX = normalizedCenterX
        self.normalizedCenterY = normalizedCenterY
        self.normalizedWidth = normalizedWidth
        self.normalizedHeight = normalizedHeight
        self.rotationDegrees = rotationDegrees
        self.opacity = opacity
        self.zIndex = zIndex
        self.isLocked = isLocked
        self.isHidden = isHidden
        self.isAspectRatioLocked = isAspectRatioLocked
        self.showBackground = showBackground
        self.imageRelativePath = imageRelativePath
        self.textContent = textContent
        self.subtextContent = subtextContent
        self.textFontSize = textFontSize
        self.textColorHex = textColorHex
        self.textFontFamily = textFontFamily
        self.cornerRadius = cornerRadius
        self.shadowRadius = shadowRadius
        self.deviceFrameModelRaw = deviceFrameModelRaw
        self.frameStyleRaw = frameStyleRaw
        self.frameOrientationRaw = frameOrientationRaw
        self.iconName = iconName
        self.shapeTypeRaw = shapeTypeRaw
        self.cardTypeRaw = cardTypeRaw
        self.fillColorHex = fillColorHex
        self.decorationTypeRaw = decorationTypeRaw
        self.chartTypeRaw = chartTypeRaw
        self.uiComponentTypeRaw = uiComponentTypeRaw
        self.badgeVariantRaw = badgeVariantRaw
    }
}
