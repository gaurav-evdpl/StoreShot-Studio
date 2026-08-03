import SwiftUI

// MARK: - Guaranteed Distinct System & Platform Fonts

public struct FontOption: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let design: Font.Design?
    public let customFontName: String?
    
    public init(id: String, name: String, design: Font.Design? = nil, customFontName: String? = nil) {
        self.id = id
        self.name = name
        self.design = design
        self.customFontName = customFontName
    }
}

public let popularFonts: [FontOption] = [
    FontOption(id: "System", name: "SF Pro (Default)", design: .default),
    FontOption(id: "Rounded", name: "SF Rounded", design: .rounded),
    FontOption(id: "Serif", name: "NY Serif", design: .serif),
    FontOption(id: "Monospaced", name: "SF Mono", design: .monospaced),
    FontOption(id: "Avenir Next", name: "Avenir Next", customFontName: "AvenirNext-Bold"),
    FontOption(id: "Futura", name: "Futura", customFontName: "Futura-Bold"),
    FontOption(id: "Impact", name: "Impact Headline", customFontName: "Impact"),
    FontOption(id: "Georgia", name: "Georgia Bold", customFontName: "Georgia-Bold"),
    FontOption(id: "Helvetica", name: "Helvetica Neue", customFontName: "HelveticaNeue-Bold"),
    FontOption(id: "Trebuchet", name: "Trebuchet MS", customFontName: "TrebuchetMS-Bold"),
    FontOption(id: "Script", name: "Snell Script", customFontName: "SnellRoundhand-Bold")
]

public func getFontForOption(id: String?, size: CGFloat) -> Font {
    guard let id = id, let opt = popularFonts.first(where: { $0.id == id }) else {
        return .system(size: size, weight: .bold, design: .default)
    }
    
    if let design = opt.design {
        let weight: Font.Weight = (design == .rounded ? .black : (design == .serif ? .heavy : .bold))
        return .system(size: size, weight: weight, design: design)
    } else if let customName = opt.customFontName {
        return .custom(customName, size: size)
    }
    return .system(size: size, weight: .bold, design: .default)
}

// MARK: - Text Inspector View

public struct TextInspectorView: View {
    @Binding public var element: CanvasElement
    public let onMutation: () -> Void
    
    private let presetHexes = [
        "#ffffff", "#e5e0ed", "#13121b", "#6c5ce7",
        "#00d2ff", "#ffb1c8", "#ff4757", "#2ed573",
        "#ffa502", "#eccc68", "#70a1ff", "#a55eea",
        "#ff6b81", "#7bed9f", "#e84118", "#fbc531"
    ]
    
    public init(element: Binding<CanvasElement>, onMutation: @escaping () -> Void) {
        self._element = element
        self.onMutation = onMutation
    }
    
    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                Text("Text Formatting")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundColor(DesignTokens.Colors.onBackground)
                
                // Multi-Text Fields (Heading, Body/Metric, Subcaption)
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Title / Heading")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        TextField("Title / Heading...", text: Binding(
                            get: { element.name },
                            set: {
                                element.name = $0
                                onMutation()
                            }
                        ))
                        .font(DesignTokens.Typography.bodyMd)
                        .foregroundColor(DesignTokens.Colors.onBackground)
                        .padding(DesignTokens.Spacing.sm)
                        .glassSurface(.input, cornerRadius: DesignTokens.Radii.md)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Body / Metric Value")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        TextField("Body text / metric value...", text: Binding(
                            get: { element.textContent ?? "" },
                            set: {
                                element.textContent = $0
                                onMutation()
                            }
                        ))
                        .font(DesignTokens.Typography.bodyMd)
                        .foregroundColor(DesignTokens.Colors.onBackground)
                        .padding(DesignTokens.Spacing.sm)
                        .glassSurface(.input, cornerRadius: DesignTokens.Radii.md)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Subheading / Caption")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        TextField("Subheading / caption...", text: Binding(
                            get: { element.subtextContent ?? "" },
                            set: {
                                element.subtextContent = $0
                                onMutation()
                            }
                        ))
                        .font(DesignTokens.Typography.bodyMd)
                        .foregroundColor(DesignTokens.Colors.onBackground)
                        .padding(DesignTokens.Spacing.sm)
                        .glassSurface(.input, cornerRadius: DesignTokens.Radii.md)
                    }
                }
                
                Divider()
                    .background(Color.white.opacity(0.1))
                
                // Distinct Font Family Selection
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text("Font Family")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: DesignTokens.Spacing.xs) {
                            ForEach(popularFonts) { fontOpt in
                                let isSelected = (element.textFontFamily == fontOpt.id) || (element.textFontFamily == nil && fontOpt.id == "System")
                                
                                Button {
                                    element.textFontFamily = fontOpt.id
                                    onMutation()
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(fontOpt.name)
                                            .font(getFontForOption(id: fontOpt.id, size: 14))
                                            .foregroundColor(isSelected ? DesignTokens.Colors.onBackground : DesignTokens.Colors.onSurfaceVariant)
                                        Text("Aa Bb 123")
                                            .font(DesignTokens.Typography.labelSm)
                                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                                    }
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 14)
                                    .background(isSelected ? DesignTokens.Colors.primaryContainer : DesignTokens.Colors.surfaceContainerHigh)
                                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.md))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: DesignTokens.Radii.md)
                                            .strokeBorder(isSelected ? DesignTokens.Colors.primary : Color.white.opacity(0.1), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                
                // Font Size Slider
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Font Size")
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        Spacer()
                        Text("\(Int(element.textFontSize ?? 28)) pt")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundColor(DesignTokens.Colors.primary)
                    }
                    
                    Slider(
                        value: Binding(
                            get: { element.textFontSize ?? 28 },
                            set: {
                                element.textFontSize = $0
                                onMutation()
                            }
                        ),
                        in: 12...72,
                        step: 1
                    )
                    .tint(DesignTokens.Colors.primary)
                }
                
                // Expanded Font Color Swatches Grid (16 Colors)
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text("Text Color Palette (16 Colors)")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                        ForEach(presetHexes, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: UInt(hex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0xe5e0ed))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .strokeBorder(element.textColorHex == hex ? DesignTokens.Colors.primary : Color.white.opacity(0.2), lineWidth: element.textColorHex == hex ? 2.5 : 1)
                                )
                                .onTapGesture {
                                    element.textColorHex = hex
                                    onMutation()
                                }
                        }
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
