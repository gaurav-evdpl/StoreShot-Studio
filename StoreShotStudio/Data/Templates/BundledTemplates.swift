import Foundation
import SwiftUI

// MARK: - Screenshot Template Definition

public struct ScreenshotTemplate: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let category: String
    public let supportedSizes: String
    public let defaultPaletteHexes: [String]
    public let pages: [ScreenshotPage]
    
    public init(
        id: String,
        name: String,
        category: String,
        supportedSizes: String,
        defaultPaletteHexes: [String],
        pages: [ScreenshotPage]
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.supportedSizes = supportedSizes
        self.defaultPaletteHexes = defaultPaletteHexes
        self.pages = pages
    }
}

// MARK: - Fitting Templates To A Canvas

public extension ScreenshotTemplate {
    /// Returns the template's pages laid out for a canvas with the given width-to-height ratio.
    ///
    /// Templates are authored on a tall phone canvas and positions are stored as fractions of the
    /// page. Applied unchanged to a tablet or Mac canvas, those fractions stretch every phone and
    /// card sideways and make the text overflow, so widths, horizontal offsets and font sizes are
    /// scaled to keep the authored proportions.
    func pages(fittingAspectRatio aspectRatio: CGFloat) -> [ScreenshotPage] {
        let factor = min(1, BundledTemplates.referenceAspectRatio / Double(max(0.01, aspectRatio)))
        // Close enough to a phone canvas that adjusting would only introduce rounding noise.
        guard factor < 0.985 else { return pages }

        return pages.map { page in
            var page = page
            page.elements = page.elements.map { element in
                var element = element
                if let fontSize = element.textFontSize {
                    element.textFontSize = fontSize * factor
                }
                if let cornerRadius = element.cornerRadius {
                    element.cornerRadius = cornerRadius * factor
                }
                // Text keeps its share of the page width; wider pages simply need fewer lines.
                if element.elementType != .text {
                    element.normalizedWidth *= factor
                    element.normalizedCenterX = 0.5 + (element.normalizedCenterX - 0.5) * factor
                }
                return element
            }
            return page
        }
    }
}

// MARK: - Pre-bundled Templates Catalog

public enum BundledTemplates {
    /// Width-to-height ratio of the canvas the catalog is authored on (1179 × 2556).
    static let referenceAspectRatio = 1179.0 / 2556.0

    /// Page size in the units used below, matching the renderer's font-size reference.
    private static let pageWidth = 390.0
    private static let pageHeight = pageWidth / referenceAspectRatio

    private static func headline(
        _ text: String,
        y: Double = 0.16,
        size: Double = 36,
        color: String = "#ffffff"
    ) -> CanvasElement {
        CanvasElement(
            name: "Headline",
            elementType: .text,
            normalizedCenterX: 0.5,
            normalizedCenterY: y,
            normalizedWidth: 0.88,
            normalizedHeight: 0.115,
            zIndex: 40,
            textContent: text,
            textFontSize: size,
            textColorHex: color,
            textFontFamily: "System"
        )
    }

    private static func subheadline(
        _ text: String,
        y: Double = 0.256,
        color: String = "#d5d9ee"
    ) -> CanvasElement {
        CanvasElement(
            name: "Supporting Text",
            elementType: .text,
            normalizedCenterX: 0.5,
            normalizedCenterY: y,
            normalizedWidth: 0.78,
            normalizedHeight: 0.055,
            zIndex: 41,
            textContent: text,
            textFontSize: 16,
            textColorHex: color,
            textFontFamily: "System Medium"
        )
    }

    /// A phone at its real proportions, sized by the share of the page height it covers.
    private static func phone(
        _ screen: MockScreenStyle,
        accent: String,
        x: Double = 0.5,
        y: Double = 0.71,
        height: Double = 0.76,
        rotation: Double = 0,
        zIndex: Int = 20,
        frameStyle: String = "Real 3D"
    ) -> CanvasElement {
        let profile = DeviceFrameProfile.iPhone15Pro
        return CanvasElement(
            name: "Replaceable App Screenshot",
            elementType: .screenshot,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: height * profile.portraitChassisAspectRatio / referenceAspectRatio,
            normalizedHeight: height,
            rotationDegrees: rotation,
            zIndex: zIndex,
            cornerRadius: 40,
            deviceFrameModelRaw: profile.id,
            frameStyleRaw: frameStyle,
            frameOrientationRaw: "Portrait",
            fillColorHex: accent,
            placeholderStyleRaw: screen.rawValue
        )
    }

    private static func badge(
        _ text: String,
        color: String,
        variant: String,
        x: Double = 0.5,
        y: Double = 0.07
    ) -> CanvasElement {
        let height = 30.0
        return CanvasElement(
            name: "\(text) Badge",
            elementType: .badge,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: height * Double(BadgeLayout.aspectRatio(for: text)) / pageWidth,
            normalizedHeight: height / pageHeight,
            zIndex: 42,
            isAspectRatioLocked: false,
            textContent: text,
            fillColorHex: color,
            badgeVariantRaw: variant
        )
    }

    /// `width` is a share of the page; the height follows from the proportions of the card type.
    private static func card(
        type: String,
        title: String,
        primary: String,
        secondary: String? = nil,
        x: Double,
        y: Double,
        width: Double,
        color: String
    ) -> CanvasElement {
        let heightRatio: Double
        switch type {
        case "stat_card": heightRatio = 0.35
        case "feature_card": heightRatio = 0.44
        default: heightRatio = 0.31
        }

        return CanvasElement(
            name: title,
            elementType: .card,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: width,
            normalizedHeight: width * heightRatio * referenceAspectRatio,
            zIndex: 30,
            textContent: primary,
            subtextContent: secondary,
            cornerRadius: 22,
            cardTypeRaw: type,
            fillColorHex: color
        )
    }

    private static func chart(
        type: String,
        title: String,
        value: String? = nil,
        x: Double,
        y: Double,
        width: Double,
        color: String
    ) -> CanvasElement {
        let heightRatio = type == "progress_ring" ? 1 : 0.54
        return CanvasElement(
            name: type == "progress_ring" ? "Progress Ring" : title,
            elementType: .chart,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: width,
            normalizedHeight: width * heightRatio * referenceAspectRatio,
            zIndex: 30,
            textContent: title,
            subtextContent: value,
            cornerRadius: 22,
            fillColorHex: color,
            chartTypeRaw: type
        )
    }

    private static func glow(
        _ color: String,
        x: Double,
        y: Double,
        width: Double = 1.1,
        opacity: Double = 0.6
    ) -> CanvasElement {
        CanvasElement(
            name: "Soft Glow Accent",
            elementType: .decoration,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: width,
            normalizedHeight: width * referenceAspectRatio,
            opacity: opacity,
            zIndex: 1,
            fillColorHex: color,
            decorationTypeRaw: "glow"
        )
    }

    private static func page(
        _ name: String,
        _ index: Int,
        from start: String,
        to end: String,
        elements: [CanvasElement]
    ) -> ScreenshotPage {
        ScreenshotPage(
            pageName: name,
            orderIndex: index,
            background: BackgroundDefinition(
                style: .linearGradient,
                primaryColorHex: start,
                secondaryColorHex: end,
                gradientAngleDegrees: 160
            ),
            elements: elements
        )
    }

    public static let neoBank = ScreenshotTemplate(
        id: "neo_bank",
        name: "Neo Bank",
        category: "Finance",
        supportedSizes: "iPhone & iPad",
        defaultPaletteHexes: ["#5b7cfa", "#22d3ee", "#10121f"],
        pages: [
            page("Overview", 0, from: "#0b1033", to: "#3a55e0", elements: [
                glow("#22d3ee", x: 0.1, y: 0.3),
                glow("#8b5cf6", x: 0.95, y: 0.62),
                badge("NEW DASHBOARD", color: "#22d3ee", variant: "new"),
                headline("Smart banking for growing teams"),
                subheadline("Balances, transfers and insights in one clear view."),
                phone(.finance, accent: "#5b7cfa"),
                card(type: "stat_card", title: "Monthly cash flow", primary: "$12,480", secondary: "+18.4%", x: 0.35, y: 0.88, width: 0.58, color: "#ffffff")
            ]),
            page("Analytics", 1, from: "#07131f", to: "#0c4a6e", elements: [
                glow("#22d3ee", x: 0.85, y: 0.5),
                badge("AI INSIGHTS", color: "#5b7cfa", variant: "ai"),
                headline("Understand every expense"),
                subheadline("See where the money goes before the month ends."),
                phone(.spending, accent: "#22d3ee", x: 0.53, y: 0.73, rotation: -7),
                chart(type: "line_chart", title: "Weekly spend", value: "$1,284", x: 0.34, y: 0.875, width: 0.58, color: "#22d3ee")
            ]),
            page("Cards", 2, from: "#312e81", to: "#0b0f24", elements: [
                glow("#8b7cff", x: 0.5, y: 0.35, width: 1.4),
                phone(.paymentCards, accent: "#8b7cff", y: 0.29),
                card(type: "glass_card", title: "Secure approvals", primary: "Confirm spending before it happens", x: 0.5, y: 0.645, width: 0.74, color: "#22d3ee"),
                headline("Cards, limits and approvals together", y: 0.79),
                subheadline("Issue a card in seconds and stay in control.", y: 0.89)
            ])
        ]
    )

    public static let pulseFit = ScreenshotTemplate(
        id: "pulse_fit",
        name: "Pulse Fit",
        category: "Fitness",
        supportedSizes: "iPhone",
        defaultPaletteHexes: ["#14f195", "#ff4d8d", "#111827"],
        pages: [
            page("Dashboard", 0, from: "#03130e", to: "#0b6b4c", elements: [
                glow("#14f195", x: 0.9, y: 0.34),
                badge("7 DAY STREAK", color: "#14f195", variant: "fast"),
                headline("Crush your goals daily"),
                subheadline("Workouts, streaks and coaching on one screen."),
                phone(.fitness, accent: "#14f195"),
                card(type: "stat_card", title: "Calories burned", primary: "642", secondary: "+12%", x: 0.66, y: 0.88, width: 0.54, color: "#14f195")
            ]),
            page("Live Graph", 1, from: "#2a0a1e", to: "#a3174f", elements: [
                glow("#ff4d8d", x: 0.2, y: 0.5),
                headline("See progress in motion", y: 0.13),
                subheadline("Every session counts towards your next best.", y: 0.226),
                phone(.training, accent: "#ff4d8d", x: 0.62, y: 0.66, height: 0.66, rotation: 6, zIndex: 21),
                phone(.fitness, accent: "#ff4d8d", x: 0.24, y: 0.72, height: 0.6, rotation: -9, zIndex: 19),
                chart(type: "progress_ring", title: "78%", x: 0.25, y: 0.885, width: 0.34, color: "#ff4d8d")
            ])
        ]
    )

    public static let zenTasks = ScreenshotTemplate(
        id: "zen_tasks",
        name: "Zen Tasks",
        category: "Minimal",
        supportedSizes: "Universal",
        defaultPaletteHexes: ["#f8fafc", "#94a3b8", "#0f172a"],
        pages: [
            page("Focus Mode", 0, from: "#fbfcfe", to: "#d3dcf0", elements: [
                headline("Focus on what matters", y: 0.13, color: "#0f172a"),
                subheadline("A calm place for the work that counts.", y: 0.226, color: "#55617a"),
                phone(.focus, accent: "#4f6bed", y: 0.69, frameStyle: "Minimal"),
                card(type: "floating_card", title: "Deep work session", primary: "42 minutes remaining", x: 0.5, y: 0.905, width: 0.7, color: "#0f172a")
            ]),
            page("Daily Plan", 1, from: "#111a30", to: "#33415f", elements: [
                glow("#7c93ff", x: 0.5, y: 0.4, width: 1.4, opacity: 0.4),
                phone(.focus, accent: "#7c93ff", x: 0.5, y: 0.3, rotation: 7, frameStyle: "Minimal"),
                headline("A clear plan for every day", y: 0.79),
                subheadline("Capture it once, then let it go.", y: 0.88)
            ])
        ]
    )

    public static let shopFlow = ScreenshotTemplate(
        id: "shop_flow",
        name: "Shop Flow",
        category: "Commerce",
        supportedSizes: "iPhone & Android",
        defaultPaletteHexes: ["#fb7185", "#fbbf24", "#111827"],
        pages: [
            page("Storefront", 0, from: "#fff4ee", to: "#ffc2b8", elements: [
                glow("#ffffff", x: 0.15, y: 0.35),
                badge("NEW ARRIVALS", color: "#e8445a", variant: "new"),
                headline("Launch your store beautifully", color: "#2a1018"),
                subheadline("Collections people want to keep browsing.", color: "#7d4a50"),
                phone(.storefront, accent: "#e8445a"),
                card(type: "stat_card", title: "Sales today", primary: "$8,240", secondary: "+24%", x: 0.66, y: 0.88, width: 0.56, color: "#e8445a")
            ]),
            page("Checkout", 1, from: "#e8445a", to: "#7a1636", elements: [
                glow("#fbbf24", x: 0.95, y: 0.3),
                badge("FAST CHECKOUT", color: "#fbbf24", variant: "fast"),
                headline("Checkout that converts"),
                subheadline("From cart to paid in a couple of taps.", color: "#ffe1e4"),
                phone(.checkout, accent: "#e8445a", x: 0.48, y: 0.73, rotation: 6),
                card(type: "feature_card", title: "One-tap payments", primary: "Cards and wallets", secondary: "Rewards applied for you", x: 0.6, y: 0.885, width: 0.66, color: "#fbbf24")
            ])
        ]
    )

    public static let roamGuide = ScreenshotTemplate(
        id: "roam_guide",
        name: "Roam Guide",
        category: "Travel",
        supportedSizes: "Universal",
        defaultPaletteHexes: ["#38bdf8", "#a7f3d0", "#0f172a"],
        pages: [
            page("Explore", 0, from: "#06223f", to: "#0c87c9", elements: [
                glow("#7dd3fc", x: 0.1, y: 0.36),
                badge("OFFLINE MAPS", color: "#a7f3d0", variant: "unlimited"),
                headline("Plan trips without the tab chaos"),
                subheadline("Maps, saved places and tickets in one place."),
                phone(.explore, accent: "#38bdf8"),
                card(type: "glass_card", title: "Works offline", primary: "Lisbon map saved to your phone", x: 0.5, y: 0.9, width: 0.74, color: "#38bdf8")
            ]),
            page("Itinerary", 1, from: "#04302b", to: "#12806a", elements: [
                glow("#a7f3d0", x: 0.9, y: 0.45, opacity: 0.45),
                headline("Every day, already organized", y: 0.13),
                subheadline("Flights, hotels and local picks, in order.", y: 0.226),
                phone(.itinerary, accent: "#5eead4", x: 0.62, y: 0.66, height: 0.66, rotation: 6, zIndex: 21),
                phone(.explore, accent: "#5eead4", x: 0.24, y: 0.72, height: 0.6, rotation: -9, zIndex: 19),
                card(type: "feature_card", title: "Smart itinerary", primary: "4 stops planned", secondary: "Tickets saved", x: 0.38, y: 0.895, width: 0.62, color: "#a7f3d0")
            ])
        ]
    )

    public static let creatorStudio = ScreenshotTemplate(
        id: "creator_studio",
        name: "Creator Studio",
        category: "Creator",
        supportedSizes: "iPhone",
        defaultPaletteHexes: ["#c084fc", "#f472b6", "#111827"],
        pages: [
            page("Content Calendar", 0, from: "#210a45", to: "#b0249a", elements: [
                glow("#f472b6", x: 0.92, y: 0.36),
                badge("CREATOR TOOLS", color: "#f9a8d4", variant: "pro"),
                headline("Plan, publish and grow"),
                subheadline("Your whole content week, on one calendar."),
                phone(.contentCalendar, accent: "#f472b6"),
                chart(type: "bar_chart", title: "Audience growth", value: "+32%", x: 0.36, y: 0.87, width: 0.58, color: "#f472b6")
            ]),
            page("Analytics", 1, from: "#3b0f6b", to: "#12081f", elements: [
                glow("#c084fc", x: 0.5, y: 0.35, width: 1.4),
                phone(.audience, accent: "#c084fc", x: 0.5, y: 0.3, rotation: -7),
                card(type: "stat_card", title: "Campaign score", primary: "92 / 100", secondary: "+32%", x: 0.6, y: 0.64, width: 0.6, color: "#c084fc"),
                headline("Know what is working", y: 0.79),
                subheadline("Clear numbers for every post and campaign.", y: 0.885)
            ])
        ]
    )

    public static let all: [ScreenshotTemplate] = [neoBank, pulseFit, zenTasks, shopFlow, roamGuide, creatorStudio]
}
