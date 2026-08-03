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

// MARK: - Pre-bundled Templates Catalog

public enum BundledTemplates {
    private static func headline(
        _ text: String,
        y: Double = 0.16,
        size: Double = 34,
        color: String = "#f7f5ff",
        width: Double = 0.82
    ) -> CanvasElement {
        CanvasElement(
            name: "Headline",
            elementType: .text,
            normalizedCenterX: 0.5,
            normalizedCenterY: y,
            normalizedWidth: width,
            normalizedHeight: 0.12,
            zIndex: 10,
            textContent: text,
            textFontSize: size,
            textColorHex: color,
            textFontFamily: "Outfit"
        )
    }
    
    private static func subheadline(
        _ text: String,
        y: Double = 0.25,
        color: String = "#c9c4d8"
    ) -> CanvasElement {
        CanvasElement(
            name: "Supporting Text",
            elementType: .text,
            normalizedCenterX: 0.5,
            normalizedCenterY: y,
            normalizedWidth: 0.78,
            normalizedHeight: 0.08,
            zIndex: 11,
            textContent: text,
            textFontSize: 18,
            textColorHex: color,
            textFontFamily: "Inter"
        )
    }
    
    private static func screenshot(
        x: Double = 0.5,
        y: Double = 0.63,
        width: Double = 0.7,
        height: Double = 0.58,
        frameStyle: String = "Real 3D",
        orientation: String = "Portrait"
    ) -> CanvasElement {
        CanvasElement(
            name: "Replaceable App Screenshot",
            elementType: .screenshot,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: width,
            normalizedHeight: height,
            zIndex: 20,
            cornerRadius: 24,
            frameStyleRaw: frameStyle,
            frameOrientationRaw: orientation
        )
    }
    
    private static func badge(_ text: String, x: Double, y: Double, color: String) -> CanvasElement {
        CanvasElement(
            name: "\(text) Badge",
            elementType: .badge,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: 0.28,
            normalizedHeight: 0.065,
            zIndex: 30,
            textContent: text,
            fillColorHex: color,
            badgeVariantRaw: "premium"
        )
    }
    
    private static func card(
        title: String,
        detail: String,
        x: Double,
        y: Double,
        width: Double = 0.72,
        height: Double = 0.16,
        color: String,
        type: String = "feature_card"
    ) -> CanvasElement {
        CanvasElement(
            name: title,
            elementType: .card,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: width,
            normalizedHeight: height,
            zIndex: 25,
            textContent: title,
            subtextContent: detail,
            cornerRadius: 22,
            shadowRadius: 16,
            cardTypeRaw: type,
            fillColorHex: color
        )
    }
    
    private static func chart(_ title: String, type: String, x: Double, y: Double, color: String) -> CanvasElement {
        CanvasElement(
            name: title,
            elementType: .chart,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: 0.72,
            normalizedHeight: 0.2,
            zIndex: 24,
            textContent: title,
            fillColorHex: color,
            chartTypeRaw: type
        )
    }
    
    private static func glow(_ color: String, x: Double, y: Double, width: Double = 0.5) -> CanvasElement {
        CanvasElement(
            name: "Soft Glow Accent",
            elementType: .decoration,
            normalizedCenterX: x,
            normalizedCenterY: y,
            normalizedWidth: width,
            normalizedHeight: width,
            opacity: 0.55,
            zIndex: 1,
            fillColorHex: color,
            decorationTypeRaw: "glow"
        )
    }
    
    public static let neoBank = ScreenshotTemplate(
        id: "neo_bank",
        name: "Neo Bank",
        category: "Finance",
        supportedSizes: "iPhone & iPad",
        defaultPaletteHexes: ["#5b7cfa", "#22d3ee", "#10121f"],
        pages: [
            ScreenshotPage(
                pageName: "Overview",
                orderIndex: 0,
                background: BackgroundDefinition(style: .linearGradient, primaryColorHex: "#15203a", secondaryColorHex: "#5b7cfa"),
                elements: [
                    glow("#22d3ee", x: 0.18, y: 0.17),
                    headline("Smart banking for growing teams"),
                    subheadline("Replace the screen, update the copy, and export a polished launch set."),
                    badge("NEW DASHBOARD", x: 0.5, y: 0.34, color: "#22d3ee"),
                    screenshot(y: 0.66, width: 0.68, height: 0.56),
                    card(title: "Live cash flow", detail: "+18.4% this month", x: 0.5, y: 0.91, width: 0.66, height: 0.12, color: "#5b7cfa", type: "stat_card")
                ]
            ),
            ScreenshotPage(
                pageName: "Analytics",
                orderIndex: 1,
                background: BackgroundDefinition(style: .solid, primaryColorHex: "#10121f"),
                elements: [
                    headline("Understand every expense"),
                    subheadline("Charts, alerts, and cards are separate editable layers."),
                    screenshot(x: 0.52, y: 0.6, width: 0.58, height: 0.5),
                    chart("Weekly spend", type: "line_chart", x: 0.5, y: 0.85, color: "#22d3ee"),
                    badge("AI INSIGHTS", x: 0.26, y: 0.38, color: "#5b7cfa")
                ]
            ),
            ScreenshotPage(
                pageName: "Cards",
                orderIndex: 2,
                background: BackgroundDefinition(style: .linearGradient, primaryColorHex: "#0f172a", secondaryColorHex: "#312e81"),
                elements: [
                    headline("Cards, limits, and approvals in one place", size: 30),
                    screenshot(y: 0.62, width: 0.64, height: 0.52),
                    card(title: "Secure approvals", detail: "Confirm spends before they happen", x: 0.5, y: 0.88, color: "#22d3ee", type: "glass_card")
                ]
            )
        ]
    )
    
    public static let pulseFit = ScreenshotTemplate(
        id: "pulse_fit",
        name: "Pulse Fit",
        category: "Fitness",
        supportedSizes: "iPhone",
        defaultPaletteHexes: ["#14f195", "#ff4d8d", "#111827"],
        pages: [
            ScreenshotPage(
                pageName: "Dashboard",
                orderIndex: 0,
                background: BackgroundDefinition(style: .linearGradient, primaryColorHex: "#0f172a", secondaryColorHex: "#064e3b"),
                elements: [
                    glow("#14f195", x: 0.82, y: 0.2),
                    headline("Crush your goals daily"),
                    subheadline("Workout streaks, coaching, and progress in one clean screen."),
                    screenshot(y: 0.62, width: 0.66, height: 0.55),
                    badge("7 DAY STREAK", x: 0.5, y: 0.91, color: "#14f195")
                ]
            ),
            ScreenshotPage(
                pageName: "Live Graph",
                orderIndex: 1,
                background: BackgroundDefinition(style: .solid, primaryColorHex: "#111827"),
                elements: [
                    headline("See progress in motion", size: 32),
                    subheadline("Swap in your analytics screen and tune each callout."),
                    screenshot(x: 0.5, y: 0.58, width: 0.58, height: 0.48),
                    chart("Training load", type: "progress_ring", x: 0.5, y: 0.84, color: "#ff4d8d")
                ]
            )
        ]
    )
    
    public static let zenTasks = ScreenshotTemplate(
        id: "zen_tasks",
        name: "Zen Tasks",
        category: "Minimal",
        supportedSizes: "Universal",
        defaultPaletteHexes: ["#f8fafc", "#94a3b8", "#0f172a"],
        pages: [
            ScreenshotPage(
                pageName: "Focus Mode",
                orderIndex: 0,
                background: BackgroundDefinition(style: .solid, primaryColorHex: "#0f172a"),
                elements: [
                    headline("Focus on what matters", y: 0.18, size: 34, color: "#f8fafc"),
                    subheadline("A calm template for productivity and planner apps.", y: 0.27, color: "#cbd5e1"),
                    screenshot(y: 0.62, width: 0.68, height: 0.56, frameStyle: "Minimal"),
                    card(title: "Deep work session", detail: "42 minutes remaining", x: 0.5, y: 0.9, color: "#334155", type: "glass_card")
                ]
            )
        ]
    )
    
    public static let shopFlow = ScreenshotTemplate(
        id: "shop_flow",
        name: "Shop Flow",
        category: "Commerce",
        supportedSizes: "iPhone & Android",
        defaultPaletteHexes: ["#fb7185", "#fbbf24", "#111827"],
        pages: [
            ScreenshotPage(
                pageName: "Storefront",
                orderIndex: 0,
                background: BackgroundDefinition(style: .linearGradient, primaryColorHex: "#111827", secondaryColorHex: "#7f1d1d"),
                elements: [
                    headline("Launch your store beautifully"),
                    subheadline("Perfect for shopping, marketplace, and delivery apps."),
                    screenshot(y: 0.63, width: 0.64, height: 0.54),
                    badge("FAST CHECKOUT", x: 0.5, y: 0.91, color: "#fb7185")
                ]
            ),
            ScreenshotPage(
                pageName: "Checkout",
                orderIndex: 1,
                background: BackgroundDefinition(style: .solid, primaryColorHex: "#18181b"),
                elements: [
                    headline("Checkout that converts", size: 32),
                    screenshot(y: 0.58, width: 0.58, height: 0.5),
                    card(title: "One-tap payments", detail: "Cards, wallets, and rewards ready", x: 0.5, y: 0.86, color: "#fbbf24", type: "feature_card")
                ]
            )
        ]
    )
    
    public static let roamGuide = ScreenshotTemplate(
        id: "roam_guide",
        name: "Roam Guide",
        category: "Travel",
        supportedSizes: "Universal",
        defaultPaletteHexes: ["#38bdf8", "#a7f3d0", "#0f172a"],
        pages: [
            ScreenshotPage(
                pageName: "Explore",
                orderIndex: 0,
                background: BackgroundDefinition(style: .linearGradient, primaryColorHex: "#0f172a", secondaryColorHex: "#075985"),
                elements: [
                    glow("#38bdf8", x: 0.2, y: 0.2),
                    headline("Plan trips without the tab chaos"),
                    subheadline("Maps, saved places, and smart itineraries in one template."),
                    screenshot(y: 0.64, width: 0.66, height: 0.55),
                    badge("OFFLINE MAPS", x: 0.5, y: 0.91, color: "#38bdf8")
                ]
            ),
            ScreenshotPage(
                pageName: "Itinerary",
                orderIndex: 1,
                background: BackgroundDefinition(style: .solid, primaryColorHex: "#0b1120"),
                elements: [
                    headline("Every day, already organized", size: 32),
                    screenshot(x: 0.5, y: 0.59, width: 0.58, height: 0.5),
                    card(title: "Smart itinerary", detail: "Flights, hotels, and local picks", x: 0.5, y: 0.86, color: "#a7f3d0", type: "glass_card")
                ]
            )
        ]
    )
    
    public static let creatorStudio = ScreenshotTemplate(
        id: "creator_studio",
        name: "Creator Studio",
        category: "Creator",
        supportedSizes: "iPhone",
        defaultPaletteHexes: ["#c084fc", "#f472b6", "#111827"],
        pages: [
            ScreenshotPage(
                pageName: "Content Calendar",
                orderIndex: 0,
                background: BackgroundDefinition(style: .linearGradient, primaryColorHex: "#1f1235", secondaryColorHex: "#831843"),
                elements: [
                    headline("Plan, publish, and grow"),
                    subheadline("A bold set for creator, social, and analytics apps."),
                    screenshot(y: 0.62, width: 0.66, height: 0.55),
                    chart("Audience growth", type: "bar_chart", x: 0.5, y: 0.9, color: "#f472b6")
                ]
            ),
            ScreenshotPage(
                pageName: "Analytics",
                orderIndex: 1,
                background: BackgroundDefinition(style: .solid, primaryColorHex: "#111827"),
                elements: [
                    headline("Know what is working", size: 32),
                    screenshot(y: 0.58, width: 0.58, height: 0.5),
                    card(title: "Campaign score", detail: "+32% engagement", x: 0.5, y: 0.86, color: "#c084fc", type: "stat_card")
                ]
            )
        ]
    )
    
    public static let all: [ScreenshotTemplate] = [neoBank, pulseFit, zenTasks, shopFlow, roamGuide, creatorStudio]
}
