import SwiftUI

// MARK: - Color To Hex

extension Color {
    /// `#rrggbb` for storing a picked color in a project.
    var appHexString: String {
        let components = resolve(in: EnvironmentValues())
        func byte(_ value: Float) -> Int { Int((min(1, max(0, value)) * 255).rounded()) }
        return String(
            format: "#%02x%02x%02x",
            byte(components.red), byte(components.green), byte(components.blue)
        )
    }
}

// MARK: - Shared Inspector Controls

/// A row of preset swatches followed by the system color picker for anything else.
struct ElementColorRow: View {
    let title: String
    let hex: String
    let onChange: (String) -> Void

    private static let presets = [
        "#6c5ce7", "#a55eea", "#ff5fa2", "#ffb1c8", "#ff4757", "#ff8a3d",
        "#ffc83d", "#eccc68", "#1fb864", "#7bed9f", "#00d2ff", "#70a1ff",
        "#3b82f6", "#ffffff", "#e5e0ed", "#343a40", "#13121b"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            Text(title)
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 9), spacing: 8) {
                ColorPicker(
                    "Custom \(title.lowercased())",
                    selection: Binding(
                        get: { Color(appHex: hex, fallback: 0x6C5CE7) },
                        set: { onChange($0.appHexString) }
                    ),
                    supportsOpacity: false
                )
                .labelsHidden()
                .frame(width: 32, height: 32)

                ForEach(Self.presets, id: \.self) { preset in
                    let isSelected = preset == hex.lowercased()
                    Button { onChange(preset) } label: {
                        Circle()
                            .fill(Color(appHex: preset, fallback: 0x6C5CE7))
                            .frame(width: 30, height: 30)
                            .overlay {
                                Circle().strokeBorder(
                                    isSelected ? DesignTokens.Colors.primary : DesignTokens.Colors.specular(0.2),
                                    lineWidth: isSelected ? 3 : 1
                                )
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(title) \(preset)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

/// A labeled slider that reports the start of a drag, so one drag is one undo step.
struct ElementSliderRow: View {
    let title: String
    let valueText: String
    let value: Binding<Double>
    let range: ClosedRange<Double>
    let step: Double
    let onEditingBegan: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                Spacer()
                Text(valueText)
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.primary)
            }
            Slider(value: value, in: range, step: step) { isEditing in
                if isEditing { onEditingBegan() }
            }
            .tint(DesignTokens.Colors.primary)
            .accessibilityLabel(title)
        }
    }
}

struct ElementOptionRow<Option: Identifiable & Equatable>: View {
    let title: String
    let options: [Option]
    let selection: Option?
    let label: (Option) -> String
    let onSelect: (Option) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            Text(title)
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    ForEach(options) { option in
                        let isSelected = option == selection
                        Button { onSelect(option) } label: {
                            Text(label(option))
                                .font(DesignTokens.Typography.labelMd)
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 36)
                                .background(
                                    isSelected
                                        ? DesignTokens.Colors.primaryContainer
                                        : DesignTokens.Colors.surfaceContainerHigh,
                                    in: Capsule()
                                )
                                .overlay {
                                    Capsule().strokeBorder(
                                        isSelected ? DesignTokens.Colors.primary : .clear, lineWidth: 1
                                    )
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
        }
    }
}

struct ElementIconRow: View {
    let selection: String
    let onSelect: (String) -> Void

    private static let icons: [(symbol: String, title: String)] =
        [("checkmark", "Check"), ("checkmark.circle.fill", "Check Circle"), ("plus", "Plus"), ("arrow.right", "Arrow Right")]
        + ElementCatalog.items(in: .icons).map { ($0.kind, $0.title) }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            Text("Icon")
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: DesignTokens.Spacing.sm) {
                    ForEach(Self.icons, id: \.symbol) { icon in
                        let isSelected = icon.symbol == selection
                        Button { onSelect(icon.symbol) } label: {
                            Image(systemName: icon.symbol)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(
                                    isSelected ? DesignTokens.Colors.primary : DesignTokens.Colors.onBackground
                                )
                                .frame(width: 42, height: 42)
                                .background(
                                    isSelected
                                        ? DesignTokens.Colors.primaryContainer
                                        : DesignTokens.Colors.surfaceContainerHigh,
                                    in: RoundedRectangle(cornerRadius: DesignTokens.Radii.lg, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(icon.title)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
            .frame(height: 42)
        }
    }
}

// MARK: - Text Style

/// Style chips plus the second color some styles need. Shared by both text inspectors.
struct ElementTextStyleSection: View {
    @Binding var element: CanvasElement
    let onMutation: () -> Void

    var body: some View {
        ElementOptionRow(
            title: "Text Style",
            options: ElementTextStyle.allCases,
            selection: element.textStyle,
            label: \.title
        ) { style in
            onMutation()
            element.textStyleRaw = style.rawValue
        }

        if element.textStyle.usesAccentColor {
            ElementColorRow(title: accentTitle, hex: element.secondaryColorHex ?? accentFallback) { hex in
                onMutation()
                element.secondaryColorHex = hex
            }
        }
    }

    private var accentTitle: String {
        switch element.textStyle {
        case .highlight: return "Highlight Color"
        case .outline: return "Inside Color"
        case .pop: return "Shadow Color"
        default: return "Gradient End Color"
        }
    }

    private var accentFallback: String {
        switch element.textStyle {
        case .highlight: return "#ffd54a"
        case .outline: return "#13121b"
        case .pop: return "#6c5ce7"
        default: return "#ffb1c8"
        }
    }
}
