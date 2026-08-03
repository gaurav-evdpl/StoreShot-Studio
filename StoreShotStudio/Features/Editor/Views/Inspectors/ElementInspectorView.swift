import SwiftUI

// MARK: - Element Inspector View (Color, Rotation, Styling)

public struct ElementInspectorView: View {
    @Binding public var element: CanvasElement
    public let onMutation: () -> Void
    
    private let presetHexes = [
        "#6c5ce7", "#3b82f6", "#00d2ff", "#2ed573",
        "#ffb1c8", "#ff4757", "#ffa502", "#eccc68",
        "#70a1ff", "#a55eea", "#ff6b81", "#7bed9f",
        "#ffffff", "#e5e0ed", "#343a40", "#13121b"
    ]
    
    public init(element: Binding<CanvasElement>, onMutation: @escaping () -> Void) {
        self._element = element
        self.onMutation = onMutation
    }
    
    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                // Header Title
                HStack {
                    Text(element.name)
                        .font(DesignTokens.Typography.headlineSm)
                        .foregroundColor(DesignTokens.Colors.onBackground)
                    Spacer()
                    Text(element.elementType.rawValue.capitalized)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundColor(DesignTokens.Colors.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(DesignTokens.Colors.primaryContainer)
                        .clipShape(Capsule())
                }
                
                // Background Container Toggle (For Cards, Charts, UI Components)
                if element.elementType == .chart || element.elementType == .card || element.elementType == .uiComponent {
                    Toggle(isOn: Binding(
                        get: { element.showBackground },
                        set: {
                            element.showBackground = $0
                            onMutation()
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Show Background Container")
                                .font(DesignTokens.Typography.labelMd)
                                .foregroundColor(DesignTokens.Colors.onBackground)
                            Text("Remove or show element backdrop card")
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        }
                    }
                    .tint(DesignTokens.Colors.primary)
                    
                    Divider()
                        .background(Color.white.opacity(0.1))
                }
                
                // Color Palette Selector (Fill Color for shapes/cards/decorations/icons/charts)
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text("Element Color Palette")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                        ForEach(presetHexes, id: \.self) { hex in
                            let activeHex = element.fillColorHex ?? element.textColorHex ?? "#6c5ce7"
                            let isSelected = activeHex.lowercased() == hex.lowercased()
                            
                            Circle()
                                .fill(Color(hex: UInt(hex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x6c5ce7))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .strokeBorder(isSelected ? DesignTokens.Colors.primary : Color.white.opacity(0.2), lineWidth: isSelected ? 2.5 : 1)
                                )
                                .onTapGesture {
                                    element.fillColorHex = hex
                                    element.textColorHex = hex
                                    onMutation()
                                }
                        }
                    }
                }
                
                Divider()
                    .background(Color.white.opacity(0.1))
                
                // Rotation Angle Control
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    HStack {
                        Text("Rotation Angle")
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        Spacer()
                        Text("\(Int(element.rotationDegrees))°")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.primary)
                    }
                    
                    Slider(
                        value: Binding(
                            get: { element.rotationDegrees },
                            set: {
                                element.rotationDegrees = $0
                                onMutation()
                            }
                        ),
                        in: -180...180,
                        step: 1
                    )
                    .tint(DesignTokens.Colors.primary)
                    
                    // Quick Rotation Tilt Buttons
                    HStack(spacing: 8) {
                        Button("-90°") {
                            element.rotationDegrees = (element.rotationDegrees - 90).truncatingRemainder(dividingBy: 360)
                            onMutation()
                        }
                        .buttonStyle(PresetTiltButtonStyle())
                        
                        Button("0° Reset") {
                            element.rotationDegrees = 0
                            onMutation()
                        }
                        .buttonStyle(PresetTiltButtonStyle())
                        
                        Button("+90°") {
                            element.rotationDegrees = (element.rotationDegrees + 90).truncatingRemainder(dividingBy: 360)
                            onMutation()
                        }
                        .buttonStyle(PresetTiltButtonStyle())
                        
                        Button("180°") {
                            element.rotationDegrees = 180
                            onMutation()
                        }
                        .buttonStyle(PresetTiltButtonStyle())
                    }
                }
                
                Divider()
                    .background(Color.white.opacity(0.1))
                
                // Corner Radius (For cards & rectangle shapes)
                if element.elementType == .card || element.elementType == .shape || element.elementType == .screenshot {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Corner Radius")
                                .font(DesignTokens.Typography.labelMd)
                                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                            Spacer()
                            Text("\(Int(element.cornerRadius ?? 16)) pt")
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundColor(DesignTokens.Colors.primary)
                        }
                        
                        Slider(
                            value: Binding(
                                get: { element.cornerRadius ?? 16 },
                                set: {
                                    element.cornerRadius = $0
                                    onMutation()
                                }
                            ),
                            in: 0...48,
                            step: 1
                        )
                        .tint(DesignTokens.Colors.primary)
                    }
                }
                
                // Opacity Slider
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Opacity")
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        Spacer()
                        Text("\(Int(element.opacity * 100))%")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.primary)
                    }
                    
                    Slider(
                        value: Binding(
                            get: { element.opacity },
                            set: {
                                element.opacity = $0
                                onMutation()
                            }
                        ),
                        in: 0.1...1.0,
                        step: 0.05
                    )
                    .tint(DesignTokens.Colors.primary)
                }
            }
            .padding(DesignTokens.Spacing.lg)
        }
    }
}

private struct PresetTiltButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DesignTokens.Typography.labelSm)
            .foregroundColor(DesignTokens.Colors.onBackground)
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(DesignTokens.Colors.surfaceContainerHigh)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.md))
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
    }
}
