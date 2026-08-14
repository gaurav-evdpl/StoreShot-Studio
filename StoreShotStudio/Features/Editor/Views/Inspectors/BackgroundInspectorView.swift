import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Background Inspector View

public enum BackgroundColorTarget: Sendable {
    case primary
    case secondary
}

public struct BackgroundInspectorView: View {
    @Binding public var background: BackgroundDefinition
    public let onApplyToAll: () -> Void
    public let onPickColorFromCanvas: (BackgroundColorTarget) -> Void
    
    @State private var selectedHue: Double = 0.7 // Default ~purple
    @State private var selectedSat: Double = 0.6
    @State private var selectedBright: Double = 0.9
    @State private var selectedOpacity: Double = 1.0
    @State private var activeColorTarget: ColorTarget = .primary
    
    private enum ColorTarget {
        case primary, secondary
    }
    
    private let presetHexes = [
        "#13121b", "#6c5ce7", "#00d2ff", "#ffb1c8",
        "#201f27", "#0e0d15", "#4cd964", "#ffffff",
        "#ff4757", "#ffa502", "#eccc68", "#70a1ff"
    ]
    
    public init(
        background: Binding<BackgroundDefinition>,
        onApplyToAll: @escaping () -> Void,
        onPickColorFromCanvas: @escaping (BackgroundColorTarget) -> Void = { _ in }
    ) {
        self._background = background
        self.onApplyToAll = onApplyToAll
        self.onPickColorFromCanvas = onPickColorFromCanvas
    }
    
    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                Text("Background Style")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundColor(DesignTokens.Colors.onBackground)
                
                // Solid vs Gradient Style Pills
                HStack(spacing: DesignTokens.Spacing.sm) {
                    Button {
                        background.style = .solid
                        activeColorTarget = .primary
                        synchronizePickerWithActiveColor()
                    } label: {
                        Text("Solid")
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundColor(background.style == .solid ? DesignTokens.Colors.onBackground : DesignTokens.Colors.onSurfaceVariant)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 16)
                            .background(background.style == .solid ? DesignTokens.Colors.primaryContainer : DesignTokens.Colors.surfaceContainerLow)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        background.style = .linearGradient
                        if background.secondaryColorHex == nil {
                            background.secondaryColorHex = "#00d2ff"
                        }
                    } label: {
                        Text("Linear Gradient")
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundColor(background.style == .linearGradient ? DesignTokens.Colors.onBackground : DesignTokens.Colors.onSurfaceVariant)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 16)
                            .background(background.style == .linearGradient ? DesignTokens.Colors.primaryContainer : DesignTokens.Colors.surfaceContainerLow)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                
                // Color Target Toggle for Gradients
                if background.style == .linearGradient {
                    HStack(spacing: DesignTokens.Spacing.md) {
                        Button {
                            activeColorTarget = .primary
                            synchronizePickerWithActiveColor()
                        } label: {
                            HStack {
                                Circle()
                                    .fill(background.primaryColor)
                                    .frame(width: 18, height: 18)
                                Text("Primary")
                                    .font(DesignTokens.Typography.labelMd)
                            }
                            .foregroundColor(activeColorTarget == .primary ? DesignTokens.Colors.onBackground : DesignTokens.Colors.onSurfaceVariant)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 12)
                            .background(activeColorTarget == .primary ? DesignTokens.Colors.surfaceContainerHighest : Color.clear)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            activeColorTarget = .secondary
                            synchronizePickerWithActiveColor()
                        } label: {
                            HStack {
                                Circle()
                                    .fill(background.secondaryColor)
                                    .frame(width: 18, height: 18)
                                Text("Secondary")
                                    .font(DesignTokens.Typography.labelMd)
                            }
                            .foregroundColor(activeColorTarget == .secondary ? DesignTokens.Colors.onBackground : DesignTokens.Colors.onSurfaceVariant)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 12)
                            .background(activeColorTarget == .secondary ? DesignTokens.Colors.surfaceContainerHighest : Color.clear)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    gradientAngleControl
                }

                Button {
                    onPickColorFromCanvas(
                        activeColorTarget == .secondary && background.style == .linearGradient
                            ? .secondary
                            : .primary
                    )
                } label: {
                    HStack(spacing: DesignTokens.Spacing.sm) {
                        Image(systemName: "eyedropper.halffull")
                            .font(.system(size: 15, weight: .semibold))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Pick from Canvas")
                                .font(DesignTokens.Typography.labelMd)
                            Text("Move the eyedropper over any canvas color")
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        }

                        Spacer()

                        Circle()
                            .fill(
                                activeColorTarget == .secondary && background.style == .linearGradient
                                    ? background.secondaryColor
                                    : background.primaryColor
                            )
                            .frame(width: 28, height: 28)
                            .overlay {
                                Circle()
                                    .strokeBorder(DesignTokens.Colors.specular(0.42), lineWidth: 1)
                            }
                    }
                    .foregroundColor(DesignTokens.Colors.onBackground)
                    .padding(.horizontal, DesignTokens.Spacing.md)
                    .frame(minHeight: 56)
                    .glassSurface(.regular, cornerRadius: DesignTokens.Radii.lg)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Pick color from canvas")
                .accessibilityHint("Closes this inspector and opens an eyedropper over the canvas")
                
                // 1. Large 2D Saturation & Brightness Color Area
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text("Custom Color (2D Saturation & Brightness)")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    
                    GeometryReader { geo in
                        let w = geo.size.width
                        let h = geo.size.height
                        let thumbX = selectedSat * w
                        let thumbY = (1.0 - selectedBright) * h
                        
                        ZStack {
                            // Base Hue Fill
                            Rectangle()
                                .fill(Color(hue: selectedHue, saturation: 1.0, brightness: 1.0))
                            
                            // Horizontal White Overlay (Saturation)
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white, Color.white.opacity(0)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                            
                            // Vertical Black Overlay (Brightness)
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.black.opacity(0), Color.black],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                            
                            // Draggable Thumb Indicator
                            Circle()
                                .strokeBorder(Color.white, lineWidth: 2.5)
                                .background(Circle().fill(Color(hue: selectedHue, saturation: selectedSat, brightness: selectedBright)))
                                .frame(width: 24, height: 24)
                                .shadow(radius: 4)
                                .position(x: thumbX, y: thumbY)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.lg))
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { val in
                                    let newSat = min(1.0, max(0.0, Double(val.location.x / w)))
                                    let newBright = min(1.0, max(0.0, Double(1.0 - (val.location.y / h))))
                                    selectedSat = newSat
                                    selectedBright = newBright
                                    applyCurrentColor()
                                }
                        )
                    }
                    .frame(height: 160)
                }
                
                // 2. Horizontal Hue Spectrum Slider
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text("Hue Spectrum")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    
                    GeometryReader { geo in
                        let w = geo.size.width
                        let thumbX = selectedHue * w
                        
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color(hue: 0.0, saturation: 1, brightness: 1),
                                            Color(hue: 0.17, saturation: 1, brightness: 1),
                                            Color(hue: 0.33, saturation: 1, brightness: 1),
                                            Color(hue: 0.50, saturation: 1, brightness: 1),
                                            Color(hue: 0.67, saturation: 1, brightness: 1),
                                            Color(hue: 0.83, saturation: 1, brightness: 1),
                                            Color(hue: 1.0, saturation: 1, brightness: 1)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                            
                            Circle()
                                .strokeBorder(Color.white, lineWidth: 2)
                                .background(Circle().fill(Color(hue: selectedHue, saturation: 1.0, brightness: 1.0)))
                                .frame(width: 22, height: 22)
                                .shadow(radius: 2)
                                .position(x: thumbX, y: geo.size.height / 2.0)
                        }
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { val in
                                    let newHue = min(1.0, max(0.0, Double(val.location.x / w)))
                                    selectedHue = newHue
                                    applyCurrentColor()
                                }
                        )
                    }
                    .frame(height: 24)
                }
                
                // 3. Opacity Slider with Checkerboard Pattern
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    HStack {
                        Text("Opacity")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        Spacer()
                        Text("\(Int(selectedOpacity * 100))%")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.primary)
                    }
                    
                    ZStack {
                        // Checkerboard Grid Background
                        RoundedRectangle(cornerRadius: 8)
                            .fill(DesignTokens.Colors.specular(0.1))
                            .overlay(
                                Image(systemName: "square.grid.2x2")
                                    .font(.system(size: 14))
                                    .foregroundColor(DesignTokens.Colors.specular(0.3))
                            )
                        
                        Slider(
                            value: $selectedOpacity,
                            in: 0.0...1.0,
                            step: 0.02
                        )
                        .tint(DesignTokens.Colors.primary)
                        .onChange(of: selectedOpacity) {
                            applyCurrentColor()
                        }
                    }
                    .frame(height: 32)
                }
                
                // 4. Quick Palette Preset Swatches
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text("Palette Presets")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                        ForEach(presetHexes, id: \.self) { hex in
                            Circle()
                                .fill(Color(appHex: hex))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .strokeBorder(DesignTokens.Colors.specular(0.3), lineWidth: 1)
                                )
                                .onTapGesture {
                                    if activeColorTarget == .primary || background.style == .solid {
                                        background.primaryColorHex = hex
                                    } else {
                                        background.secondaryColorHex = hex
                                    }
                                    synchronizePickerWithActiveColor()
                                }
                        }
                    }
                }
                
                Spacer(minLength: 20)
                
                Button("Apply to All Pages", action: onApplyToAll)
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundColor(DesignTokens.Colors.onBackground)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(DesignTokens.Colors.primaryContainer)
                    .clipShape(Capsule())
                    .appShadow(DesignTokens.Shadows.primaryGlow)
            }
            .padding(DesignTokens.Spacing.lg)
        }
        .onAppear {
            synchronizePickerWithActiveColor()
        }
        .onChange(of: background) {
            synchronizePickerWithActiveColor()
        }
    }

    /// Angle control for linear gradients, with quick presets for the common directions.
    private var gradientAngleControl: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            HStack {
                Text("Gradient Angle")
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                Spacer()
                Text("\(Int(background.gradientAngleDegrees.rounded()))°")
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundColor(DesignTokens.Colors.primary)
                    .monospacedDigit()
            }

            HStack(spacing: DesignTokens.Spacing.gutter) {
                // Live preview of the current angle.
                RoundedRectangle(cornerRadius: DesignTokens.Radii.md)
                    .fill(Color.clear)
                    .overlay(PageBackgroundView(background: background))
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.md))
                    .overlay {
                        RoundedRectangle(cornerRadius: DesignTokens.Radii.md)
                            .strokeBorder(DesignTokens.Colors.glassBorder, lineWidth: 1)
                    }
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)

                Slider(
                    value: $background.gradientAngleDegrees,
                    in: 0...360,
                    step: 1
                )
                .tint(DesignTokens.Colors.primary)
                .accessibilityLabel("Gradient angle")
                .accessibilityValue("\(Int(background.gradientAngleDegrees.rounded())) degrees")
            }

            HStack(spacing: DesignTokens.Spacing.sm) {
                ForEach(Self.anglePresets) { preset in
                    Button {
                        background.gradientAngleDegrees = preset.degrees
                    } label: {
                        Text(preset.symbol)
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(
                                isAngleSelected(preset.degrees)
                                ? DesignTokens.Colors.onBackground
                                : DesignTokens.Colors.onSurfaceVariant
                            )
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity)
                            .background(
                                isAngleSelected(preset.degrees)
                                ? DesignTokens.Colors.surfaceContainerHighest
                                : DesignTokens.Colors.surfaceContainerLow
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(preset.accessibilityLabel)
                }
            }
        }
    }

    /// A quick-pick gradient direction. A named type is used because SwiftUI key paths
    /// cannot address tuple elements.
    private struct AnglePreset: Identifiable {
        let symbol: String
        let accessibilityLabel: String
        let degrees: Double

        var id: Double { degrees }
    }

    private static let anglePresets: [AnglePreset] = [
        AnglePreset(symbol: "↓", accessibilityLabel: "Top to bottom", degrees: 180),
        AnglePreset(symbol: "→", accessibilityLabel: "Left to right", degrees: 90),
        AnglePreset(symbol: "↘", accessibilityLabel: "Top leading to bottom trailing", degrees: 135),
        AnglePreset(symbol: "↗", accessibilityLabel: "Bottom leading to top trailing", degrees: 45)
    ]

    private func isAngleSelected(_ degrees: Double) -> Bool {
        abs(background.gradientAngleDegrees - degrees) < 0.5
    }

    private func synchronizePickerWithActiveColor() {
        let hex: String
        if activeColorTarget == .secondary, background.style == .linearGradient {
            hex = background.secondaryColorHex ?? "#00d2ff"
        } else {
            hex = background.primaryColorHex
        }

        guard let components = hsbComponents(from: hex) else { return }
        selectedHue = components.hue
        selectedSat = components.saturation
        selectedBright = components.brightness
        selectedOpacity = components.opacity
    }

    private func hsbComponents(
        from hex: String
    ) -> (hue: Double, saturation: Double, brightness: Double, opacity: Double)? {
        // Parsing is delegated to the one shared hex parser so this picker accepts exactly the
        // same strings the renderer does — including the `RRGGBBAA` form.
        guard let parsed = Color.parseHexComponents(hex) else { return nil }

        let red = Double((parsed.value >> 16) & 0xFF) / 255
        let green = Double((parsed.value >> 8) & 0xFF) / 255
        let blue = Double(parsed.value & 0xFF) / 255
        let opacity = parsed.alpha

        let maximum = max(red, green, blue)
        let minimum = min(red, green, blue)
        let delta = maximum - minimum
        let saturation = maximum == 0 ? 0 : delta / maximum
        let hue: Double

        if delta == 0 {
            hue = 0
        } else if maximum == red {
            let rawHue = ((green - blue) / delta).truncatingRemainder(dividingBy: 6) / 6
            hue = rawHue < 0 ? rawHue + 1 : rawHue
        } else if maximum == green {
            hue = (((blue - red) / delta) + 2) / 6
        } else {
            hue = (((red - green) / delta) + 4) / 6
        }

        return (hue, saturation, maximum, opacity)
    }
    
    private func applyCurrentColor() {
        let hex = hexFromHSB(hue: selectedHue, saturation: selectedSat, brightness: selectedBright)
        if activeColorTarget == .primary || background.style == .solid {
            background.primaryColorHex = hex
        } else {
            background.secondaryColorHex = hex
        }
    }
    
    private func hexFromHSB(hue: Double, saturation: Double, brightness: Double) -> String {
        let color = Color(hue: hue, saturation: saturation, brightness: brightness)
        #if os(iOS)
        let uiColor = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        #elseif os(macOS)
        let nsColor = NSColor(color).usingColorSpace(.sRGB) ?? NSColor.black
        return String(format: "#%02X%02X%02X", Int(nsColor.redComponent * 255), Int(nsColor.greenComponent * 255), Int(nsColor.blueComponent * 255))
        #else
        return "#6c5ce7"
        #endif
    }
}
