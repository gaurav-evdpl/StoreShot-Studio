import SwiftUI

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// MARK: - Design System Tokens

/// Centralized design tokens matching the Google Stitch design specification (Project ID 7833781685954583906).
public enum DesignTokens {
    // MARK: - Colors
    public enum Colors {
        /// Base app background
        public static let background = DesignTokens.dynamicColor(dark: 0x13121B, light: 0xFBF8FD)

        /// Surface Container Lowest - canvas surround wells
        public static let surfaceContainerLowest = DesignTokens.dynamicColor(dark: 0x0E0D15, light: 0xFFFFFF)

        /// Surface Container Low - grouped lists & secondary panels
        public static let surfaceContainerLow = DesignTokens.dynamicColor(dark: 0x1C1B23, light: 0xF7F2FA)

        /// Surface Container - standard cards & inspector glass fills
        public static let surfaceContainer = DesignTokens.dynamicColor(dark: 0x201F27, light: 0xF1ECF4)

        /// Surface Container High - tool docks & floating headers
        public static let surfaceContainerHigh = DesignTokens.dynamicColor(dark: 0x2A2932, light: 0xEBE6EF)

        /// Surface Container Highest - active tab highlights & sheets
        public static let surfaceContainerHighest = DesignTokens.dynamicColor(dark: 0x35343D, light: 0xE5E0EA)

        /// Surface Bright - highlighted segmented controls
        public static let surfaceBright = DesignTokens.dynamicColor(dark: 0x3A3841, light: 0xFBF8FD)

        /// Editor Pasteboard Top - restrained neutral surround that keeps the artboard dominant
        public static let editorPasteboardTop = DesignTokens.dynamicColor(dark: 0x514E5D, light: 0xE8E3ED)

        /// Editor Pasteboard Bottom - deep lavender-gray workspace tone
        public static let editorPasteboardBottom = DesignTokens.dynamicColor(dark: 0x302E39, light: 0xF5F0F9)

        /// Editor Pasteboard Mark - subtle dot-grid detail
        public static let editorPasteboardMark = DesignTokens.dynamicColor(dark: 0x9691A4, light: 0xC4C0CE)

        /// Primary Accent - brand purple
        public static let primary = DesignTokens.dynamicColor(dark: 0xC6BFFF, light: 0x6C5CE7)

        /// Opaque brand fill for primary actions. Unlike `primaryContainer`, this maintains
        /// sufficient contrast with white labels in both appearances.
        public static let primaryAction = Color(hex: 0x6757E5)

        /// Content drawn on an opaque primary action.
        public static let onPrimaryAction = Color.white

        /// Primary Container - deep brand purple container
        public static let primaryContainer = DesignTokens.dynamicColor(dark: 0x6C5CE7, light: 0xEAE6FF)

        /// High-contrast content placed on the primary container
        public static let onPrimaryContainer = DesignTokens.dynamicColor(dark: 0xFAF6FF, light: 0x21005D)

        /// Secondary Accent - vibrant cyan
        public static let secondary = DesignTokens.dynamicColor(dark: 0xA5E7FF, light: 0x006B8F)

        /// Secondary Container - deep cyan container
        public static let secondaryContainer = DesignTokens.dynamicColor(dark: 0x00D2FF, light: 0xC2E8FF)

        /// Tertiary Accent - soft pink
        public static let tertiary = DesignTokens.dynamicColor(dark: 0xFFB1C8, light: 0xBD4775)

        /// Tertiary Container - magenta container
        public static let tertiaryContainer = DesignTokens.dynamicColor(dark: 0xBD4775, light: 0xFFD8E5)

        /// On Background / On Surface - primary high contrast text
        public static let onBackground = DesignTokens.dynamicColor(dark: 0xE5E0ED, light: 0x1C1B1F)

        /// On Surface Variant - secondary subtitles & placeholder text
        public static let onSurfaceVariant = DesignTokens.dynamicColor(dark: 0xC8C4D7, light: 0x49454F)

        /// Outline - focused borders
        public static let outline = DesignTokens.dynamicColor(dark: 0x928EA0, light: 0x79747E)

        /// Outline Variant - subtle glass borders
        public static let outlineVariant = DesignTokens.dynamicColor(dark: 0x474554, light: 0xC9C5D0)

        /// Glass Border Stroke
        public static let glassBorder = DesignTokens.dynamicColor(dark: 0xFFFFFF, light: 0x000000).opacity(0.10)

        /// Glass Border Highlight
        public static let glassBorderHighlight = DesignTokens.dynamicColor(dark: 0xFFFFFF, light: 0x000000).opacity(0.15)

        /// Error Accent
        public static let error = DesignTokens.dynamicColor(dark: 0xFFB4AB, light: 0xBA1A1A)

        /// Error Container
        public static let errorContainer = DesignTokens.dynamicColor(dark: 0x93000A, light: 0xFFDAD6)

        /// Success Green
        public static let success = DesignTokens.dynamicColor(dark: 0x4CD964, light: 0x2E8B44)

        // MARK: Specular Highlights
        //
        // Glass surfaces get their lit edge from a white overlay. On a light background a white
        // edge is invisible, so the light variant flips to black at a lower alpha — a dark edge
        // reads as a subtle shadowed rim rather than a glare.
        //
        // These are for app chrome only. Highlights drawn *inside* the canvas stay literally
        // white, because those pixels are baked into the exported screenshot and must not change
        // with the editor's appearance.

        /// A specular edge/sheen at the given dark-mode alpha.
        ///
        /// The light-mode alpha is derived rather than passed in so every glass surface keeps the
        /// same relationship between its two appearances; a dark rim needs noticeably less alpha
        /// than a white glare to read at the same strength.
        public static func specular(_ darkAlpha: Double) -> Color {
            DesignTokens.dynamicSpecular(darkAlpha: darkAlpha, lightAlpha: darkAlpha * 0.45)
        }
    }
    
    // MARK: - Typography
    public enum Typography {
        /// Display Large (34pt, Bold, -0.02em tracking)
        public static let displayLg = Font.system(size: 34, weight: .bold, design: .default)
        
        /// Display Large Mobile (28pt, Bold)
        public static let displayLgMobile = Font.system(size: 28, weight: .bold, design: .default)
        
        /// Headline Medium (24pt, SemiBold, -0.01em tracking)
        public static let headlineMd = Font.system(size: 24, weight: .semibold, design: .default)
        
        /// Headline Small (20pt, SemiBold)
        public static let headlineSm = Font.system(size: 20, weight: .semibold, design: .default)
        
        /// Body Large (17pt, Regular)
        public static let bodyLg = Font.system(size: 17, weight: .regular, design: .default)
        
        /// Body Medium (15pt, Regular)
        public static let bodyMd = Font.system(size: 15, weight: .regular, design: .default)
        
        /// Label Medium (13pt, Medium)
        public static let labelMd = Font.system(size: 13, weight: .medium, design: .default)
        
        /// Label Small (11pt, SemiBold, +0.03em tracking)
        public static let labelSm = Font.system(size: 11, weight: .semibold, design: .default)
    }
    
    // MARK: - Spacing
    public enum Spacing {
        public static let xs: CGFloat = 4
        public static let sm: CGFloat = 8
        public static let gutter: CGFloat = 12
        public static let md: CGFloat = 16
        public static let lg: CGFloat = 24
        public static let xl: CGFloat = 32
        public static let containerMargin: CGFloat = 20
    }
    
    // MARK: - Radii
    public enum Radii {
        public static let sm: CGFloat = 4
        public static let md: CGFloat = 8
        public static let lg: CGFloat = 12
        public static let xl: CGFloat = 16
        public static let xl2: CGFloat = 24
        public static let full: CGFloat = 9999
    }
    
    // MARK: - Shadows
    public enum Shadows {
        public static let cardShadow = ShadowStyle(color: DesignTokens.dynamicShadow(darkAlpha: 0.3, lightAlpha: 0.1), radius: 10, x: 0, y: 4)
        public static let floatingDockShadow = ShadowStyle(color: DesignTokens.dynamicShadow(darkAlpha: 0.5, lightAlpha: 0.16), radius: 20, x: 0, y: 10)
        public static let canvasShadow = ShadowStyle(color: DesignTokens.dynamicShadow(darkAlpha: 0.6, lightAlpha: 0.2), radius: 30, x: 0, y: 15)
        public static let primaryGlow = ShadowStyle(color: Colors.primary.opacity(0.4), radius: 12, x: 0, y: 0)
    }
}

// MARK: - Appearance-Aware Token Colors

extension DesignTokens {
    /// Builds a color that resolves differently in light and dark appearance.
    ///
    /// The token palette was originally dark-only, so every call site reads a plain
    /// `DesignTokens.Colors.foo`. Resolving per-appearance inside the token itself keeps all of
    /// those call sites unchanged — no view needs to branch on `colorScheme` itself.
    ///
    /// On platforms without a dynamic color type the dark value is returned, which matches the
    /// app's original appearance.
    /// Builds a specular highlight that inverts for light appearance.
    ///
    /// White-on-light is invisible, so the light variant uses black at a lower alpha, which reads
    /// as a soft shadowed rim instead of a glare.
    static func dynamicSpecular(darkAlpha: Double, lightAlpha: Double) -> Color {
        #if os(iOS)
        return Color(
            UIColor { traits in
                traits.userInterfaceStyle == .light
                    ? UIColor.black.withAlphaComponent(lightAlpha)
                    : UIColor.white.withAlphaComponent(darkAlpha)
            }
        )
        #elseif os(macOS)
        return Color(
            NSColor(name: nil) { appearance in
                let isLight = appearance.bestMatch(from: [.aqua, .darkAqua]) != .darkAqua
                return isLight
                    ? NSColor.black.withAlphaComponent(lightAlpha)
                    : NSColor.white.withAlphaComponent(darkAlpha)
            }
        )
        #else
        return Color.white.opacity(darkAlpha)
        #endif
    }

    static func dynamicShadow(darkAlpha: Double, lightAlpha: Double) -> Color {
        #if os(iOS)
        return Color(
            UIColor { traits in
                UIColor.black.withAlphaComponent(
                    traits.userInterfaceStyle == .light ? lightAlpha : darkAlpha
                )
            }
        )
        #elseif os(macOS)
        return Color(
            NSColor(name: nil) { appearance in
                let isLight = appearance.bestMatch(from: [.aqua, .darkAqua]) != .darkAqua
                return NSColor.black.withAlphaComponent(isLight ? lightAlpha : darkAlpha)
            }
        )
        #else
        return Color.black.opacity(darkAlpha)
        #endif
    }

    static func dynamicColor(dark: UInt, light: UInt) -> Color {
        #if os(iOS)
        return Color(
            UIColor { traits in
                UIColor(Color(hex: traits.userInterfaceStyle == .light ? light : dark))
            }
        )
        #elseif os(macOS)
        return Color(
            NSColor(name: nil) { appearance in
                let isLight = appearance.bestMatch(from: [.aqua, .darkAqua]) != .darkAqua
                return NSColor(Color(hex: isLight ? light : dark))
            }
        )
        #else
        return Color(hex: dark)
        #endif
    }
}

// MARK: - Color Hex Helper
extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }

    /// Parses a user- or template-supplied hex string such as `#6C5CE7`, `6c5ce7`, or `#6C5CE7FF`.
    ///
    /// This is the single supported entry point for turning stored hex strings into colors.
    /// Parsing happens in exactly one place so a malformed value always resolves to the same
    /// documented fallback instead of silently differing between the editor and the exporter.
    public init(appHex: String?, fallback: UInt = 0x13121B) {
        guard let parsed = Color.parseHexComponents(appHex) else {
            self.init(hex: fallback)
            return
        }
        self.init(hex: parsed.value, alpha: parsed.alpha)
    }

    /// Returns the numeric RGB value and alpha for a hex string, or `nil` when the string is unusable.
    static func parseHexComponents(_ hex: String?) -> (value: UInt, alpha: Double)? {
        guard let hex else { return nil }

        let cleaned = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")

        switch cleaned.count {
        case 6:
            guard let value = UInt(cleaned, radix: 16) else { return nil }
            return (value, 1.0)
        case 8:
            // RRGGBBAA - strip the trailing alpha byte into the opacity channel.
            guard let value = UInt(cleaned, radix: 16) else { return nil }
            return (value >> 8, Double(value & 0xFF) / 255.0)
        default:
            return nil
        }
    }
}

// MARK: - Background Rendering Helpers

extension BackgroundDefinition {
    /// Fallback used when `primaryColorHex` cannot be parsed.
    static let primaryFallback: UInt = 0x13121B
    /// Fallback used when `secondaryColorHex` is absent or cannot be parsed.
    static let secondaryFallback: UInt = 0x00D2FF

    public var primaryColor: Color {
        Color(appHex: primaryColorHex, fallback: Self.primaryFallback)
    }

    public var secondaryColor: Color {
        Color(appHex: secondaryColorHex, fallback: Self.secondaryFallback)
    }

    /// Gradient stops in draw order.
    public var gradientColors: [Color] {
        [primaryColor, secondaryColor]
    }

    /// Converts `gradientAngleDegrees` into SwiftUI start/end unit points.
    ///
    /// 0° points straight up and the angle advances clockwise, matching how the value reads in
    /// the inspector. The unit points are pushed onto the corners of the unit square so a 135°
    /// angle reproduces the previous hardcoded `.topLeading` to `.bottomTrailing` sweep.
    public var gradientUnitPoints: (start: UnitPoint, end: UnitPoint) {
        let radians = (gradientAngleDegrees - 90) * .pi / 180
        let dx = cos(radians)
        let dy = sin(radians)

        // Scale so the dominant axis reaches the edge of the unit square.
        let magnitude = max(abs(dx), abs(dy))
        guard magnitude > 0 else {
            return (.top, .bottom)
        }

        let nx = dx / magnitude / 2
        let ny = dy / magnitude / 2

        return (
            start: UnitPoint(x: 0.5 - nx, y: 0.5 - ny),
            end: UnitPoint(x: 0.5 + nx, y: 0.5 + ny)
        )
    }
}

// MARK: - Shared Page Background View

/// Draws a page background identically for the on-screen canvas, every preview, and the exporter.
///
/// Both the editor and `RenderService` render through this view so a background can never look
/// one way while editing and another way once exported.
public struct PageBackgroundView: View {
    private let background: BackgroundDefinition

    public init(background: BackgroundDefinition) {
        self.background = background
    }

    public var body: some View {
        switch background.style {
        case .solid:
            background.primaryColor
        case .linearGradient:
            let points = background.gradientUnitPoints
            LinearGradient(
                colors: background.gradientColors,
                startPoint: points.start,
                endPoint: points.end
            )
        }
    }
}

// MARK: - Shadow Style Struct
public struct ShadowStyle: Sendable {
    public let color: Color
    public let radius: CGFloat
    public let x: CGFloat
    public let y: CGFloat
    
    public init(color: Color, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) {
        self.color = color
        self.radius = radius
        self.x = x
        self.y = y
    }
}

extension View {
    public func appShadow(_ shadow: ShadowStyle) -> some View {
        self.shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }
}
