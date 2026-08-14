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

    @Environment(\.glassRenderMode) private var renderMode
    @Environment(\.colorScheme) private var colorScheme

    private var isLight: Bool { colorScheme == .light }

    public init(style: GlassStyle = .regular, cornerRadius: CGFloat = DesignTokens.Radii.xl) {
        self.style = style
        self.cornerRadius = cornerRadius
    }

    /// Draws the blur layer, substituting an opaque approximation when rasterizing.
    ///
    /// `ImageRenderer` cannot rasterize SwiftUI `Material`, so an exported image would lose the
    /// backdrop entirely. In `.rasterized` mode the material is replaced with a flat fill tuned
    /// to match how the blur reads on screen.
    @ViewBuilder
    private func backdrop(_ material: Material, rasterFallback: Color) -> some View {
        switch renderMode {
        case .interactive:
            Rectangle().fill(material)
        case .rasterized:
            Rectangle().fill(rasterFallback)
        }
    }

    public func body(content: Content) -> some View {
        switch style {
        case .regular:
            content
                .background(
                    backdrop(
                        .ultraThinMaterial,
                        rasterFallback: DesignTokens.Colors.surfaceContainer.opacity(0.72)
                    )
                )
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            isLight
                                ? DesignTokens.Colors.surfaceContainerLow.opacity(0.94)
                                : DesignTokens.Colors.surfaceContainer.opacity(0.45)
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [DesignTokens.Colors.specular(0.35), DesignTokens.Colors.specular(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                )
                .shadow(
                    color: DesignTokens.dynamicShadow(darkAlpha: 0.25, lightAlpha: 0.08),
                    radius: 8,
                    x: 0,
                    y: 4
                )
            
        case .prominent:
            content
                .background(
                    backdrop(
                        .regularMaterial,
                        rasterFallback: DesignTokens.Colors.surfaceContainerHigh.opacity(0.88)
                    )
                )
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            isLight
                                ? DesignTokens.Colors.surfaceContainerLowest.opacity(0.94)
                                : DesignTokens.Colors.surfaceContainerHigh.opacity(0.75)
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [DesignTokens.Colors.primary.opacity(0.7), DesignTokens.Colors.specular(0.2)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )
                .shadow(
                    color: isLight
                        ? DesignTokens.dynamicShadow(darkAlpha: 0.2, lightAlpha: 0.12)
                        : DesignTokens.Colors.primaryContainer.opacity(0.35),
                    radius: 14,
                    x: 0,
                    y: 6
                )
            
        case .input:
            content
                .background(DesignTokens.Colors.surfaceContainerLowest.opacity(isLight ? 0.98 : 0.85))
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [DesignTokens.Colors.specular(0.2), DesignTokens.Colors.specular(0.05)],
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
                        colors: isLight
                            ? [DesignTokens.Colors.surfaceContainerLow.opacity(0.96), DesignTokens.Colors.surfaceContainer.opacity(0.9)]
                            : [DesignTokens.Colors.specular(0.09), DesignTokens.Colors.specular(0.03)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .background(
                    backdrop(
                        .ultraThinMaterial,
                        rasterFallback: DesignTokens.Colors.surfaceContainer.opacity(0.72)
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [DesignTokens.Colors.specular(0.25), DesignTokens.Colors.specular(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                )
                .shadow(
                    color: DesignTokens.dynamicShadow(darkAlpha: 0.2, lightAlpha: 0.07),
                    radius: 6,
                    x: 0,
                    y: 3
                )
            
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
                .background(
                    backdrop(
                        .ultraThinMaterial,
                        rasterFallback: DesignTokens.Colors.surfaceContainerHigh.opacity(0.7)
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [DesignTokens.Colors.specular(0.6), DesignTokens.Colors.specular(0.15)],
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

// MARK: - Glass Render Mode

/// Controls how translucent surfaces are drawn.
///
/// SwiftUI `Material` is a live backdrop-blur effect that `ImageRenderer` cannot rasterize —
/// a material drawn into an exported bitmap comes out empty. Views that need to render both
/// on screen and into an image read this from the environment and swap in an opaque
/// approximation when rasterizing, so one view tree serves both paths.
public enum GlassRenderMode: Sendable {
    /// On-screen rendering. Uses real `Material` blur.
    case interactive
    /// Offscreen rasterization via `ImageRenderer`. Substitutes opaque fills for materials.
    case rasterized
}

private struct GlassRenderModeKey: EnvironmentKey {
    static let defaultValue: GlassRenderMode = .interactive
}

extension EnvironmentValues {
    /// How translucent surfaces should be drawn in the current view tree.
    public var glassRenderMode: GlassRenderMode {
        get { self[GlassRenderModeKey.self] }
        set { self[GlassRenderModeKey.self] = newValue }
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

    /// Gives native Liquid Glass a stable neutral base in light mode. Without this underlay,
    /// glass over a nearly white backdrop loses its boundary and appears disabled or washed out.
    public func lightModeGlassUnderlay(
        cornerRadius: CGFloat,
        opacity: Double = 0.88
    ) -> some View {
        modifier(
            LightModeGlassUnderlayModifier(
                cornerRadius: cornerRadius,
                opacity: opacity
            )
        )
    }
}

private struct LightModeGlassUnderlayModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let cornerRadius: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content.background {
            if colorScheme == .light {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(DesignTokens.Colors.surfaceContainerLowest.opacity(opacity))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .strokeBorder(DesignTokens.Colors.outlineVariant.opacity(0.48), lineWidth: 0.8)
                    }
            }
        }
    }
}
