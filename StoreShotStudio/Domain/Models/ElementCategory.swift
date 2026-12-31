import Foundation
import SwiftUI

// MARK: - Modular Element Architecture Models

/// Sections of the elements library, in the order they are shown: what most store screenshots
/// need comes first.
public enum ElementCategoryType: String, CaseIterable, Identifiable, Sendable {
    case text = "Text"
    case socialProof = "Social Proof"
    case callouts = "Callouts"
    case badges = "Badges"
    case cards = "Cards"
    case decorations = "Decorations"
    case shapes = "Shapes"
    case icons = "Icons"
    case stickers = "Stickers"
    case charts = "Charts"
    case uiComponents = "UI Components"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .text: return "textformat"
        case .socialProof: return "star.bubble.fill"
        case .callouts: return "arrow.turn.right.down"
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
        case .text: return "Headlines, highlights, neon and big numbers"
        case .socialProof: return "Ratings, reviews, laurels and user counts"
        case .callouts: return "Arrows, speech bubbles, steps and focus rings"
        case .cards: return "Feature, checklist, comparison and stats cards"
        case .badges: return "Pills, ribbons, tags and burst seals"
        case .icons: return "Plain icons, gradients and app-style tiles"
        case .shapes: return "Solid, gradient, soft or outlined shapes"
        case .decorations: return "Backdrops, glows, confetti and patterns"
        case .charts: return "Trends, rings, gauges and comparisons"
        case .uiComponents: return "Buttons, chats, alerts and controls"
        case .stickers: return "Emoji, plain or with a die-cut outline"
        }
    }

    /// Shown above the section when its content needs care before publishing.
    public var note: String? {
        switch self {
        case .socialProof:
            return "Replace the sample numbers and quotes with real ones. Google Play rejects rankings, awards and prices in screenshots."
        default:
            return nil
        }
    }
}

/// One entry of the elements library.
public struct ElementItem: Identifiable, Sendable {
    /// Unique within its category.
    public let kind: String
    public let title: String
    public let category: ElementCategoryType
    public let subcategory: String?
    public let keywords: [String]
    /// Size on a 390-point-wide phone page.
    public let size: CGSize
    public let center: CGPoint
    /// Backdrops go behind everything already on the page.
    public let isBackdrop: Bool
    /// Styling and sample content. Its position and size are filled in by `makeElement`.
    let prototype: CanvasElement

    public var id: String { "\(category.rawValue)/\(kind)" }

    /// The element as it should land on a page with the given width-to-height ratio.
    ///
    /// Sizes are authored for a phone. Wider pages scale them down the way templates do, so an
    /// element covers a similar share of the page's height on an iPad or a Mac canvas.
    public func makeElement(canvasAspectRatio: Double) -> CanvasElement {
        let aspectRatio = max(0.01, canvasAspectRatio)
        let factor = min(1, BundledTemplates.referenceAspectRatio / aspectRatio)
        let pageWidth = Double(ElementContentScale.referenceCanvasWidth)
        let pageHeight = pageWidth / aspectRatio

        var element = prototype.duplicated()
        element.normalizedWidth = Double(size.width) * factor / pageWidth
        element.normalizedHeight = Double(size.height) * factor / pageHeight
        element.normalizedCenterX = Double(center.x)
        element.normalizedCenterY = Double(center.y)
        element.textFontSize = element.textFontSize.map { $0 * factor }
        element.cornerRadius = element.cornerRadius.map { $0 * factor }
        if isBackdrop {
            // Backdrops cover the same share of the page on every canvas instead of shrinking.
            element.normalizedWidth = Double(size.width) / pageWidth
            element.normalizedHeight = Double(size.height) * BundledTemplates.referenceAspectRatio / pageWidth
        }
        return element
    }

    func matches(_ query: String) -> Bool {
        let words = query.lowercased().split(separator: " ")
        let haystack = ([title, category.rawValue, subcategory ?? "", prototype.textContent ?? ""]
            + (isBackdrop ? ["backdrop background"] : [])
            + keywords)
            .joined(separator: " ")
            .lowercased()
        return words.allSatisfy { haystack.contains($0) }
    }
}
