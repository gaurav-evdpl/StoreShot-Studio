import Foundation
import SwiftUI

// MARK: - Modular Element Architecture Models

public enum ElementCategoryType: String, CaseIterable, Identifiable, Sendable {
    case text = "Text"
    case cards = "Cards"
    case badges = "Badges"
    case icons = "Icons"
    case shapes = "Shapes"
    case decorations = "Decorations"
    case charts = "Charts"
    case uiComponents = "UI Components"
    case stickers = "Stickers"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .text: return "textformat"
        case .cards: return "rectangle.portrait.on.rectangle.portrait"
        case .badges: return "star.circle.fill"
        case .icons: return "app.dashed"
        case .shapes: return "square.on.circle"
        case .decorations: return "sparkles"
        case .charts: return "chart.bar.fill"
        case .uiComponents: return "macwindow"
        case .stickers: return "flame.fill"
        }
    }
    
    public var description: String {
        switch self {
        case .text: return "Headlines, subheadlines, numbers & captions"
        case .cards: return "Feature cards, glass, gradient & stats containers"
        case .badges: return "PRO, NEW, AI & Premium status pills"
        case .icons: return "Categorized SF Symbol icons with search"
        case .shapes: return "Rectangles, circles, stars, blobs & arrows"
        case .decorations: return "Glows, mesh blobs, sparkles & patterns"
        case .charts: return "Bar, line, pie charts & progress rings"
        case .uiComponents: return "Search bars, alerts, popups & navigation"
        case .stickers: return "Decorative stickers, fire, rockets & hearts"
        }
    }
}

public struct ElementItem: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let category: ElementCategoryType
    public let iconName: String
    public let previewText: String?
    public let subcategory: String?
    
    public init(
        id: String,
        title: String,
        category: ElementCategoryType,
        iconName: String,
        previewText: String? = nil,
        subcategory: String? = nil
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.iconName = iconName
        self.previewText = previewText
        self.subcategory = subcategory
    }
}
