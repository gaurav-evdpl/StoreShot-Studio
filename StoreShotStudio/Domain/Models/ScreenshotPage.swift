import Foundation
import SwiftUI

// MARK: - Background Definition

public enum BackgroundStyle: String, Codable, Hashable, Sendable {
    case solid
    case linearGradient

    /// Older projects may contain `radialGradient` or `pattern`, which were never reachable from
    /// the UI and were only ever drawn as a linear gradient. Decode them as `linearGradient` so
    /// those files keep loading and render the same way they always did.
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        switch raw {
        case BackgroundStyle.solid.rawValue:
            self = .solid
        default:
            self = .linearGradient
        }
    }
}

public struct BackgroundDefinition: Codable, Equatable, Hashable, Sendable {
    public var style: BackgroundStyle
    public var primaryColorHex: String
    public var secondaryColorHex: String?
    public var gradientAngleDegrees: Double
    
    public init(
        style: BackgroundStyle = .solid,
        primaryColorHex: String = "#13121b",
        secondaryColorHex: String? = nil,
        gradientAngleDegrees: Double = 135
    ) {
        self.style = style
        self.primaryColorHex = primaryColorHex
        self.secondaryColorHex = secondaryColorHex
        self.gradientAngleDegrees = gradientAngleDegrees
    }
    
    public static let defaultDark = BackgroundDefinition(style: .solid, primaryColorHex: "#13121b")
    public static let purpleCyanGradient = BackgroundDefinition(
        style: .linearGradient,
        primaryColorHex: "#6c5ce7",
        secondaryColorHex: "#00d2ff",
        gradientAngleDegrees: 135
    )
}

// MARK: - Screenshot Page Domain Model

public struct ScreenshotPage: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var pageName: String
    public var orderIndex: Int
    public var background: BackgroundDefinition
    public var elements: [CanvasElement]
    
    public init(
        id: UUID = UUID(),
        pageName: String,
        orderIndex: Int,
        background: BackgroundDefinition = .defaultDark,
        elements: [CanvasElement] = []
    ) {
        self.id = id
        self.pageName = pageName
        self.orderIndex = orderIndex
        self.background = background
        self.elements = elements
    }
}
