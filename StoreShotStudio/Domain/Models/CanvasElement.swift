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
    case socialProof
    case callout
}

// MARK: - Canvas Element Domain Model

public struct CanvasElement: Identifiable, Codable, Equatable, Hashable, Sendable {
    public private(set) var id: UUID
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
    /// Additional copy used by compound elements such as an alert's confirm button.
    /// Optional so projects saved before this field was introduced remain decodable.
    public var tertiaryTextContent: String?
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
    /// Which sample app screen a screenshot element shows until an image is imported.
    /// Optional so projects saved before this field was introduced remain decodable.
    public var placeholderStyleRaw: String?

    // Styling added after the first release. All optional so older projects remain decodable;
    // `nil` always means "draw it the way it looked before the option existed".

    /// Which social proof or callout design is drawn.
    public var variantRaw: String?
    /// An `ElementTextStyle`.
    public var textStyleRaw: String?
    /// An `ElementFillStyle`.
    public var fillStyleRaw: String?
    /// Second color of gradients and two-tone decorations.
    public var secondaryColorHex: String?
    /// 0...1 value shown by progress charts, sliders and star ratings.
    public var progressValue: Double?
    /// Multiplier for the line width of arrows, outlines and patterns.
    public var lineThickness: Double?
    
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
        tertiaryTextContent: String? = nil,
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
        badgeVariantRaw: String? = nil,
        placeholderStyleRaw: String? = nil,
        variantRaw: String? = nil,
        textStyleRaw: String? = nil,
        fillStyleRaw: String? = nil,
        secondaryColorHex: String? = nil,
        progressValue: Double? = nil,
        lineThickness: Double? = nil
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
        self.tertiaryTextContent = tertiaryTextContent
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
        self.placeholderStyleRaw = placeholderStyleRaw
        self.variantRaw = variantRaw
        self.textStyleRaw = textStyleRaw
        self.fillStyleRaw = fillStyleRaw
        self.secondaryColorHex = secondaryColorHex
        self.progressValue = progressValue
        self.lineThickness = lineThickness
    }
}

public extension CanvasElement {
    /// A copy with a new identity. Copying the whole value means a property added later can never
    /// be forgotten when an element, page or project is duplicated.
    func duplicated() -> CanvasElement {
        var copy = self
        copy.id = UUID()
        return copy
    }

    /// Whether the layer name is also painted on the canvas as the element's title.
    var drawsName: Bool {
        switch elementType {
        case .card, .chart, .uiComponent: return true
        default: return false
        }
    }

    /// Returns the current catalog label for untouched text presets created by older app builds.
    /// Once a person edits the string, their custom content wins unchanged.
    var resolvedTextContent: String? {
        guard let textContent else { return nil }

        switch (name, textContent) {
        case ("Headline", "Big Bold Headline"):
            return "Headline"
        case ("Subheadline", "Subheadline Description"):
            return "Subheadline"
        case ("Body Text", "Detailed feature text paragraph"):
            return "Body Text"
        case ("Caption", "* Note or footnote caption"):
            return "Caption"
        case ("Number Badge", "#1 Top App"):
            return "Number Badge"
        case ("Gradient Text", "Gradient Highlight"):
            return "Gradient Text"
        case ("Outline Text", "OUTLINE"):
            return "Outline Text"
        default:
            return textContent
        }
    }
}
