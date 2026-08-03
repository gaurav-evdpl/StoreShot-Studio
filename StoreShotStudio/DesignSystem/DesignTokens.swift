import SwiftUI

// MARK: - Design System Tokens

/// Centralized design tokens matching the Google Stitch design specification (Project ID 7833781685954583906).
public enum DesignTokens {
    // MARK: - Colors
    public enum Colors {
        /// Base app background (#13121b)
        public static let background = Color(hex: 0x13121B)
        
        /// Surface Container Lowest - canvas surround wells (#0E0D15)
        public static let surfaceContainerLowest = Color(hex: 0x0E0D15)
        
        /// Surface Container Low - grouped lists & secondary panels (#1C1B23)
        public static let surfaceContainerLow = Color(hex: 0x1C1B23)
        
        /// Surface Container - standard cards & inspector glass fills (#201F27)
        public static let surfaceContainer = Color(hex: 0x201F27)
        
        /// Surface Container High - tool docks & floating headers (#2A2932)
        public static let surfaceContainerHigh = Color(hex: 0x2A2932)
        
        /// Surface Container Highest - active tab highlights & sheets (#35343D)
        public static let surfaceContainerHighest = Color(hex: 0x35343D)
        
        /// Surface Bright - highlighted segmented controls (#3A3841)
        public static let surfaceBright = Color(hex: 0x3A3841)

        /// Editor Pasteboard Top - restrained neutral surround that keeps the artboard dominant (#514E5D)
        public static let editorPasteboardTop = Color(hex: 0x514E5D)

        /// Editor Pasteboard Bottom - deep lavender-gray workspace tone (#302E39)
        public static let editorPasteboardBottom = Color(hex: 0x302E39)

        /// Editor Pasteboard Mark - subtle dot-grid detail (#9691A4)
        public static let editorPasteboardMark = Color(hex: 0x9691A4)
        
        /// Primary Accent - brand purple (#C6BFFF)
        public static let primary = Color(hex: 0xC6BFFF)
        
        /// Primary Container - deep brand purple container (#6C5CE7)
        public static let primaryContainer = Color(hex: 0x6C5CE7)

        /// High-contrast content placed on the primary container (#FAF6FF)
        public static let onPrimaryContainer = Color(hex: 0xFAF6FF)
        
        /// Secondary Accent - vibrant cyan (#A5E7FF)
        public static let secondary = Color(hex: 0xA5E7FF)
        
        /// Secondary Container - deep cyan container (#00D2FF)
        public static let secondaryContainer = Color(hex: 0x00D2FF)
        
        /// Tertiary Accent - soft pink (#FFB1C8)
        public static let tertiary = Color(hex: 0xFFB1C8)
        
        /// Tertiary Container - magenta container (#BD4775)
        public static let tertiaryContainer = Color(hex: 0xBD4775)
        
        /// On Background / On Surface - primary high contrast text (#E5E0ED)
        public static let onBackground = Color(hex: 0xE5E0ED)
        
        /// On Surface Variant - secondary subtitles & placeholder text (#C8C4D7)
        public static let onSurfaceVariant = Color(hex: 0xC8C4D7)
        
        /// Outline - focused borders (#928EA0)
        public static let outline = Color(hex: 0x928EA0)
        
        /// Outline Variant - subtle glass borders (#474554)
        public static let outlineVariant = Color(hex: 0x474554)
        
        /// Glass Border Stroke (white 10%)
        public static let glassBorder = Color.white.opacity(0.10)
        
        /// Glass Border Highlight (white 15%)
        public static let glassBorderHighlight = Color.white.opacity(0.15)
        
        /// Error Accent (#FFB4AB)
        public static let error = Color(hex: 0xFFB4AB)
        
        /// Error Container (#93000A)
        public static let errorContainer = Color(hex: 0x93000A)
        
        /// Success Green (#4CD964)
        public static let success = Color(hex: 0x4CD964)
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
        public static let cardShadow = ShadowStyle(color: Color.black.opacity(0.3), radius: 10, x: 0, y: 4)
        public static let floatingDockShadow = ShadowStyle(color: Color.black.opacity(0.5), radius: 20, x: 0, y: 10)
        public static let canvasShadow = ShadowStyle(color: Color.black.opacity(0.6), radius: 30, x: 0, y: 15)
        public static let primaryGlow = ShadowStyle(color: Colors.primary.opacity(0.4), radius: 12, x: 0, y: 0)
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
