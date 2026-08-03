import SwiftUI

// MARK: - Glass Surface Style Variants

public enum GlassStyle: Sendable {
    /// Standard glass surface for floating navigation bars, cards, and sheet panels
    case regular
    
    /// Prominent glass surface with higher blur, specular border, and purple glow for primary docks & hero cards
    case prominent
    
    /// Dark well background for interactive inputs and text fields
    case input
    
    /// Lightweight glass fill for inner list cards and container rows
    case card
    
    /// Vibrant Liquid Glass surface with translucent brand gradient reflection
    case liquidAccent
}

// MARK: - Glass Surface Modifier

public struct GlassSurfaceModifier: ViewModifier {
    public let style: GlassStyle
    public let cornerRadius: CGFloat
    
    public init(style: GlassStyle = .regular, cornerRadius: CGFloat = DesignTokens.Radii.xl) {
        self.style = style
        self.cornerRadius = cornerRadius
    }
    
    public func body(content: Content) -> some View {
        switch style {
        case .regular:
            content
                .background(.ultraThinMaterial)
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(DesignTokens.Colors.surfaceContainer.opacity(0.45))
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.35), Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                )
                .shadow(color: Color.black.opacity(0.25), radius: 8, x: 0, y: 4)
            
        case .prominent:
            content
                .background(.regularMaterial)
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(DesignTokens.Colors.surfaceContainerHigh.opacity(0.75))
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [DesignTokens.Colors.primary.opacity(0.7), Color.white.opacity(0.2)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )
                .shadow(color: DesignTokens.Colors.primaryContainer.opacity(0.35), radius: 14, x: 0, y: 6)
            
        case .input:
            content
                .background(DesignTokens.Colors.surfaceContainerLowest.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                )
            
        case .card:
            content
                .background(
                    LinearGradient(
                        colors: [Color.white.opacity(0.09), Color.white.opacity(0.03)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.25), Color.white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                )
                .shadow(color: Color.black.opacity(0.2), radius: 6, x: 0, y: 3)
            
        case .liquidAccent:
            content
                .background(
                    LinearGradient(
                        colors: [
                            DesignTokens.Colors.primaryContainer.opacity(0.65),
                            DesignTokens.Colors.secondaryContainer.opacity(0.45)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.6), Color.white.opacity(0.15)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                )
                .shadow(color: DesignTokens.Colors.primaryContainer.opacity(0.45), radius: 16, x: 0, y: 8)
        }
    }
}

// MARK: - View Extension

extension View {
    /// Applies a Stitch Liquid Glass surface background with rounded corners, specular border highlights, and soft shadow glow.
    public func glassSurface(
        _ style: GlassStyle = .regular,
        cornerRadius: CGFloat = DesignTokens.Radii.xl
    ) -> some View {
        self.modifier(GlassSurfaceModifier(style: style, cornerRadius: cornerRadius))
    }
}
