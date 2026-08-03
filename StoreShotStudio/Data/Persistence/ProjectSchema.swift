import Foundation
import SwiftData

// MARK: - SwiftData Project Metadata Schema

@Model
public final class SDStoreProject {
    @Attribute(.unique) public var id: UUID
    public var name: String
    public var platformRaw: String
    public var presetId: String
    public var createdDate: Date
    public var updatedDate: Date
    public var thumbnailFilename: String?
    public var relativeDirectoryPath: String
    
    @Relationship(deleteRule: .cascade) public var pages: [SDScreenshotPage]
    
    public init(
        id: UUID = UUID(),
        name: String,
        platformRaw: String,
        presetId: String,
        createdDate: Date = Date(),
        updatedDate: Date = Date(),
        thumbnailFilename: String? = nil,
        relativeDirectoryPath: String,
        pages: [SDScreenshotPage] = []
    ) {
        self.id = id
        self.name = name
        self.platformRaw = platformRaw
        self.presetId = presetId
        self.createdDate = createdDate
        self.updatedDate = updatedDate
        self.thumbnailFilename = thumbnailFilename
        self.relativeDirectoryPath = relativeDirectoryPath
        self.pages = pages
    }
}

@Model
public final class SDScreenshotPage {
    @Attribute(.unique) public var id: UUID
    public var pageName: String
    public var orderIndex: Int
    public var backgroundJSON: String
    
    @Relationship(deleteRule: .cascade) public var elements: [SDCanvasElement]
    
    public init(
        id: UUID = UUID(),
        pageName: String,
        orderIndex: Int,
        backgroundJSON: String,
        elements: [SDCanvasElement] = []
    ) {
        self.id = id
        self.pageName = pageName
        self.orderIndex = orderIndex
        self.backgroundJSON = backgroundJSON
        self.elements = elements
    }
}

@Model
public final class SDCanvasElement {
    @Attribute(.unique) public var id: UUID
    public var name: String
    public var elementTypeRaw: String
    public var normalizedCenterX: Double
    public var normalizedCenterY: Double
    public var normalizedWidth: Double
    public var normalizedHeight: Double
    public var rotationDegrees: Double
    public var opacity: Double
    public var zIndex: Int
    public var isLocked: Bool
    public var isHidden: Bool
    public var isAspectRatioLocked: Bool
    public var showBackground: Bool
    public var imageRelativePath: String?
    public var textContent: String?
    public var subtextContent: String?
    public var textFontSize: Double?
    public var textColorHex: String?
    public var fillColorHex: String?
    public var cardTypeRaw: String?
    public var cornerRadius: Double?
    public var shadowRadius: Double?
    
    public init(
        id: UUID = UUID(),
        name: String,
        elementTypeRaw: String,
        normalizedCenterX: Double,
        normalizedCenterY: Double,
        normalizedWidth: Double,
        normalizedHeight: Double,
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
        textFontSize: Double? = nil,
        textColorHex: String? = nil,
        fillColorHex: String? = nil,
        cardTypeRaw: String? = nil,
        cornerRadius: Double? = nil,
        shadowRadius: Double? = nil
    ) {
        self.id = id
        self.name = name
        self.elementTypeRaw = elementTypeRaw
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
        self.fillColorHex = fillColorHex
        self.cardTypeRaw = cardTypeRaw
        self.cornerRadius = cornerRadius
        self.shadowRadius = shadowRadius
    }
}
