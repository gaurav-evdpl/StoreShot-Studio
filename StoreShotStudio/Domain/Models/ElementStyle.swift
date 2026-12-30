import Foundation

// MARK: - Fill Style

/// How an element's surface is painted. Stored as `CanvasElement.fillStyleRaw`; the first option
/// an element type offers is the one drawn when nothing is stored.
public enum ElementFillStyle: String, CaseIterable, Identifiable, Sendable {
    case solid
    case gradient
    case soft
    case outline
    case light
    case dark
    case tile
    case circle
    case sticker

    public var id: String { rawValue }

    /// The styles the renderer supports for an element, default first. Empty when it has only one.
    public static func options(for element: CanvasElement) -> [ElementFillStyle] {
        switch element.elementType {
        case .shape:
            return ElementShapeKind(storedValue: element.shapeTypeRaw).isLine
                ? []
                : [.solid, .gradient, .soft, .outline]
        case .badge:
            return ["burst", "ribbon", "tag"].contains(element.badgeVariantRaw)
                ? [.solid, .gradient]
                : [.solid, .gradient, .soft, .outline, .light]
        case .card:
            return element.cardTypeRaw == "glass_card" ? [] : [.solid, .gradient, .light, .dark]
        case .chart:
            return [.dark, .light]
        case .uiComponent:
            return ["fab", "dynamic_island", "cta_button"].contains(element.uiComponentTypeRaw)
                ? []
                : [.dark, .light]
        case .icon:
            return [.solid, .gradient, .tile, .circle]
        case .sticker, .emoji:
            return [.solid, .sticker]
        case .socialProof:
            return element.variantRaw == "review_card" ? [.light, .dark, .solid, .gradient] : []
        case .callout:
            return ["speech_bubble", "tooltip", "step_number", "step_label"].contains(element.variantRaw)
                ? [.solid, .gradient, .light]
                : []
        case .text, .screenshot, .deviceFrame, .decoration:
            return []
        }
    }

    public func title(for type: ElementType) -> String {
        switch (self, type) {
        case (.solid, .sticker), (.solid, .emoji), (.solid, .icon): return "Plain"
        case (.sticker, _): return "White Outline"
        case (.tile, _): return "App Tile"
        default: return rawValue.capitalized
        }
    }
}

// MARK: - Text Style

public enum ElementTextStyle: String, CaseIterable, Identifiable, Sendable {
    case plain
    case gradient
    case outline
    case highlight
    case glow
    case pop

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .plain: return "Plain"
        case .gradient: return "Gradient"
        case .outline: return "Outline"
        case .highlight: return "Highlight"
        case .glow: return "Neon Glow"
        case .pop: return "Pop Shadow"
        }
    }

    /// Whether the style is painted with a second color next to the text color.
    public var usesAccentColor: Bool { self != .plain && self != .glow }
}

public extension CanvasElement {
    var fillStyle: ElementFillStyle? {
        let options = ElementFillStyle.options(for: self)
        guard let stored = fillStyleRaw.flatMap(ElementFillStyle.init(rawValue:)),
              options.contains(stored) else {
            return options.first
        }
        return stored
    }

    /// Gradient and outline text used to be recognised by layer name, so projects saved back then
    /// still are.
    var textStyle: ElementTextStyle {
        if let stored = textStyleRaw.flatMap(ElementTextStyle.init(rawValue:)) { return stored }
        if name.hasPrefix("Gradient Text") { return .gradient }
        if name.hasPrefix("Outline Text") { return .outline }
        return .plain
    }
}

// MARK: - Editing Options

/// Which inspector controls have an effect on an element. Kept next to the styles so a control is
/// never offered for an element whose renderer ignores it.
extension CanvasElement {
    private static let twoToneDecorations: Set<String> = [
        "gradient_blob", "mesh_blob", "aurora", "waves", "hill", "podium", "sparkle", "confetti", "bokeh"
    ]
    private static let lineDecorations: Set<String> = [
        "rings", "grid", "dotted", "plus_pattern", "stripes", "stars", "confetti"
    ]
    private static let twoToneCharts: Set<String> = [
        "pie_chart", "donut_chart", "gauge", "weekly_bars", "compare_bars", "ranked_bars"
    ]
    private static let lineCallouts: Set<String> = [
        "arrow_curved", "arrow_loop", "arrow_straight", "circle_sketch", "underline_sketch", "squiggle",
        "focus_brackets", "focus_ring", "label_line"
    ]

    var usesSecondaryColor: Bool {
        if fillStyle == .gradient || fillStyle == .tile { return true }
        switch elementType {
        case .text: return textStyle.usesAccentColor
        case .decoration: return Self.twoToneDecorations.contains(decorationTypeRaw ?? "")
        case .chart: return Self.twoToneCharts.contains(chartTypeRaw ?? "")
        case .uiComponent: return ["cta_button", "music_player"].contains(uiComponentTypeRaw)
        case .socialProof: return ["big_number", "award_seal"].contains(variantRaw)
        default: return false
        }
    }

    var usesLineThickness: Bool {
        switch elementType {
        case .shape:
            let kind = ElementShapeKind(storedValue: shapeTypeRaw)
            return kind.isLine || kind == .ring || fillStyle == .outline || fillStyle == .soft
        case .callout: return Self.lineCallouts.contains(variantRaw ?? "")
        case .decoration: return Self.lineDecorations.contains(decorationTypeRaw ?? "")
        case .sticker, .emoji: return fillStyle == .sticker
        default: return false
        }
    }

    /// Whether `progressValue` is drawn as stars.
    var usesStarRating: Bool {
        elementType == .socialProof
            && ["laurel_rating", "rating_row", "stars", "review_card"].contains(variantRaw)
    }

    /// The value an untouched progress element is drawn with, or `nil` when it has no progress.
    var defaultProgress: Double? {
        switch elementType {
        case .chart:
            switch chartTypeRaw {
            case "pie_chart", "progress_bar": return 0.65
            case "progress_ring": return 0.78
            case "donut_chart": return 0.55
            case "gauge": return 0.72
            default: return nil
            }
        case .uiComponent:
            switch uiComponentTypeRaw {
            case "slider_row": return 0.6
            case "music_player": return 0.4
            default: return nil
            }
        case .socialProof:
            return usesStarRating ? 1 : nil
        default:
            return nil
        }
    }

    /// Changes the progress together with a label that merely repeats it, such as "78%" or "4.9".
    mutating func setProgress(_ value: Double) {
        progressValue = value
        let label = textContent ?? ""
        if usesStarRating {
            if let shown = Double(label), (0...5).contains(shown) {
                textContent = String(format: "%.1f", value * 5)
            }
        } else if label.hasSuffix("%"), Double(label.dropLast()) != nil {
            textContent = "\(Int((value * 100).rounded()))%"
        }
    }

    /// The symbol shown when none was picked, or `nil` when the element has no replaceable icon.
    var defaultIconName: String? {
        switch elementType {
        case .icon: return "star.fill"
        case .badge:
            return ["burst", "ribbon", "tag"].contains(badgeVariantRaw)
                ? nil
                : BadgeLayout.iconName(for: badgeVariantRaw)
        case .card:
            switch cardTypeRaw {
            case "feature_card": return "checkmark.seal.fill"
            case "checklist_card", "glass_card": return "checkmark"
            case "tile_card": return "bolt.fill"
            case "gradient_card": return "sparkles"
            case "floating_card": return "square.stack.3d.up.fill"
            default: return nil
            }
        case .uiComponent:
            switch uiComponentTypeRaw {
            case "notification": return "bell.fill"
            case "toast": return "checkmark.circle.fill"
            case "fab": return "plus"
            case "dynamic_island": return "phone.fill"
            case "cta_button": return "arrow.right"
            case "toggle_row": return "moon.fill"
            case "list_row": return "bolt.fill"
            case "music_player": return "music.note"
            default: return nil
            }
        case .socialProof:
            return variantRaw == "award_seal" ? "trophy.fill" : nil
        default:
            return nil
        }
    }

    var usesCornerRadius: Bool {
        switch elementType {
        case .screenshot, .card: return true
        case .chart: return showBackground
        case .shape: return ElementShapeKind(storedValue: shapeTypeRaw).usesCornerRadius
        case .uiComponent: return showBackground && hasPanel && uiComponentTypeRaw != "toast"
        case .socialProof: return variantRaw == "review_card"
        default: return false
        }
    }

    /// Whether the element has a panel that can be hidden.
    var hasPanel: Bool {
        switch elementType {
        case .chart: return true
        case .card: return cardTypeRaw != "glass_card"
        case .uiComponent:
            return !["fab", "dynamic_island", "cta_button", "chat"].contains(uiComponentTypeRaw)
        default: return false
        }
    }

    /// Social proof without its own card is written straight onto the page, so its text color is
    /// chosen separately from the accent.
    var usesSeparateTextColor: Bool {
        elementType == .socialProof && !["review_card", "award_seal", "stars"].contains(variantRaw)
    }
}
