import Foundation
import SwiftUI

// MARK: - Target Platform

public enum TargetPlatform: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case appStore = "Apple App Store"
    case googlePlay = "Google Play"
    case custom = "Custom Marketplace"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .appStore: return "apple.logo"
        case .googlePlay: return "play.fill"
        case .custom: return "square.grid.2x2"
        }
    }
}

// MARK: - Canvas Preset Definition

public struct CanvasPreset: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let platform: TargetPlatform
    public let pixelWidth: Int
    public let pixelHeight: Int
    public let descriptionText: String
    
    public var aspectRatio: CGFloat {
        CGFloat(pixelWidth) / CGFloat(pixelHeight)
    }
    
    public init(id: String, name: String, platform: TargetPlatform, pixelWidth: Int, pixelHeight: Int, descriptionText: String) {
        self.id = id
        self.name = name
        self.platform = platform
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.descriptionText = descriptionText
    }
    
    // Official Apple App Store Connect Specifications
    public static let iphone69 = CanvasPreset(
        id: "iphone_6_9",
        name: "iPhone 6.9\" (iPhone 16 Pro Max)",
        platform: .appStore,
        pixelWidth: 1320,
        pixelHeight: 2868,
        descriptionText: "Official Apple App Store 6.9\" Display (1320 x 2868 px)"
    )
    
    public static let iphone67 = CanvasPreset(
        id: "iphone_6_7",
        name: "iPhone 6.7\" (iPhone 16 Plus / 15 Pro Max)",
        platform: .appStore,
        pixelWidth: 1290,
        pixelHeight: 2796,
        descriptionText: "Official Apple App Store 6.7\" Display (1290 x 2796 px)"
    )
    
    public static let iphone65 = CanvasPreset(
        id: "iphone_6_5",
        name: "iPhone 6.5\" (iPhone 14 Plus / 13 Pro Max)",
        platform: .appStore,
        pixelWidth: 1242,
        pixelHeight: 2688,
        descriptionText: "Official Apple App Store 6.5\" Display (1242 x 2688 px)"
    )
    
    public static let iphone63 = CanvasPreset(
        id: "iphone_6_3",
        name: "iPhone 6.3\" (iPhone 16 Pro)",
        platform: .appStore,
        pixelWidth: 1206,
        pixelHeight: 2622,
        descriptionText: "Official Apple App Store 6.3\" Display (1206 x 2622 px)"
    )
    
    public static let iphone61 = CanvasPreset(
        id: "iphone_6_1",
        name: "iPhone 6.1\" (iPhone 16 / 15 Pro / 15)",
        platform: .appStore,
        pixelWidth: 1179,
        pixelHeight: 2556,
        descriptionText: "Official Apple App Store 6.1\" Display (1179 x 2556 px)"
    )
    
    public static let iphone55 = CanvasPreset(
        id: "iphone_5_5",
        name: "iPhone 5.5\" (iPhone 8 Plus / 7 Plus)",
        platform: .appStore,
        pixelWidth: 1242,
        pixelHeight: 2208,
        descriptionText: "Official Apple App Store 5.5\" Display (1242 x 2208 px)"
    )
    
    public static let ipadPro13 = CanvasPreset(
        id: "ipad_pro_13",
        name: "iPad Pro 13\" (M4)",
        platform: .appStore,
        pixelWidth: 2064,
        pixelHeight: 2752,
        descriptionText: "Official Apple App Store 13\" iPad Display (2064 x 2752 px)"
    )
    
    public static let ipadPro129 = CanvasPreset(
        id: "ipad_pro_12_9",
        name: "iPad Pro 12.9\" (6th Gen)",
        platform: .appStore,
        pixelWidth: 2048,
        pixelHeight: 2732,
        descriptionText: "Official Apple App Store 12.9\" iPad Display (2048 x 2732 px)"
    )
    
    public static let ipadPro11 = CanvasPreset(
        id: "ipad_pro_11",
        name: "iPad Pro 11\" Landscape",
        platform: .appStore,
        pixelWidth: 2388,
        pixelHeight: 1668,
        descriptionText: "Official Apple App Store 11\" iPad Landscape (2388 x 1668 px)"
    )
    
    public static let macAppStore = CanvasPreset(
        id: "mac_app_store",
        name: "Mac App Store (16:10)",
        platform: .appStore,
        pixelWidth: 2880,
        pixelHeight: 1800,
        descriptionText: "Official Mac App Store Display (2880 x 1800 px)"
    )
    
    public static let appleWatchUltra = CanvasPreset(
        id: "apple_watch_ultra",
        name: "Apple Watch Ultra (49mm)",
        platform: .appStore,
        pixelWidth: 410,
        pixelHeight: 502,
        descriptionText: "Official Apple Watch Ultra Display (410 x 502 px)"
    )
    
    // Backwards-compatibility Aliases
    public static let iphone15Pro = iphone61
    public static let iphone15ProMax = iphone67
    
    public static let androidPhone = CanvasPreset(
        id: "android_phone",
        name: "Android Phone",
        platform: .googlePlay,
        pixelWidth: 1080,
        pixelHeight: 1920,
        descriptionText: "Google Play Phone preset (1080 x 1920)"
    )
    
    public static let androidTablet10 = CanvasPreset(
        id: "android_tablet_10",
        name: "Android 10\" Tablet",
        platform: .googlePlay,
        pixelWidth: 1600,
        pixelHeight: 2560,
        descriptionText: "Google Play 10\" Tablet preset (1600 x 2560)"
    )
    
    public static let allPresets: [CanvasPreset] = [
        .iphone69,
        .iphone67,
        .iphone65,
        .iphone63,
        .iphone61,
        .iphone55,
        .ipadPro13,
        .ipadPro129,
        .ipadPro11,
        .macAppStore,
        .appleWatchUltra,
        .androidPhone,
        .androidTablet10
    ]
}

// MARK: - Store Project Domain Model

public struct StoreProject: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var platform: TargetPlatform
    public var preset: CanvasPreset
    public var pages: [ScreenshotPage]
    public var createdDate: Date
    public var updatedDate: Date
    public var thumbnailFilename: String?
    
    public init(
        id: UUID = UUID(),
        name: String,
        platform: TargetPlatform = .appStore,
        preset: CanvasPreset = .iphone15Pro,
        pages: [ScreenshotPage] = [],
        createdDate: Date = Date(),
        updatedDate: Date = Date(),
        thumbnailFilename: String? = nil
    ) {
        self.id = id
        self.name = name
        self.platform = platform
        self.preset = preset
        self.pages = pages
        self.createdDate = createdDate
        self.updatedDate = updatedDate
        self.thumbnailFilename = thumbnailFilename
    }
}
