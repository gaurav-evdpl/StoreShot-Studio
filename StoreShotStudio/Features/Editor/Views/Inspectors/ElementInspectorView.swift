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
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Spacer()
                    Text(element.elementType.rawValue.capitalized)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(DesignTokens.Colors.primaryContainer)
                        .clipShape(Capsule())
                }

                contentSection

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
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                            Text("Remove or show element backdrop card")
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        }
                    }
                    .tint(DesignTokens.Colors.primary)
                    
                    Divider()
                        .background(DesignTokens.Colors.specular(0.1))
                }
                
                // Color Palette Selector (Fill Color for shapes/cards/decorations/icons/charts)
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    Text("Element Color Palette")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                        ForEach(presetHexes, id: \.self) { hex in
                            let activeHex = element.fillColorHex ?? element.textColorHex ?? "#6c5ce7"
                            let isSelected = activeHex.lowercased() == hex.lowercased()
                            
                            Circle()
                                .fill(Color(appHex: hex, fallback: 0x6C5CE7))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .strokeBorder(isSelected ? DesignTokens.Colors.primary : DesignTokens.Colors.specular(0.2), lineWidth: isSelected ? 2.5 : 1)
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
                    .background(DesignTokens.Colors.specular(0.1))
                
                // Rotation Angle Control
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                    HStack {
                        Text("Rotation Angle")
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        Spacer()
                        Text("\(Int(element.rotationDegrees))°")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.primary)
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
                    .background(DesignTokens.Colors.specular(0.1))
                
                // Corner Radius (For cards & rectangle shapes)
                if element.elementType == .card || element.elementType == .shape || element.elementType == .screenshot {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Corner Radius")
                                .font(DesignTokens.Typography.labelMd)
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                            Spacer()
                            Text("\(Int(element.cornerRadius ?? 16)) pt")
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundStyle(DesignTokens.Colors.primary)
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
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        Spacer()
                        Text("\(Int(element.opacity * 100))%")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.primary)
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

    // MARK: - Editable Content

    /// The text this element type actually draws.
    ///
    /// Kept deliberately in sync with `ElementContentView`: a field is listed here only when the
    /// renderer reads that property for this element type. Cards, badges, charts and UI components
    /// all paint text but store it in different slots, so before this existed the only way to
    /// change a card's title was to delete it and insert a new one from the library.
    @ViewBuilder
    private var contentSection: some View {
        let fields = contentFields

        if !fields.isEmpty {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                Text("Content")
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)

                ForEach(fields) { field in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(field.label)
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)

                        TextField(field.placeholder, text: binding(for: field))
                            .font(DesignTokens.Typography.bodyMd)
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                            .padding(DesignTokens.Spacing.sm)
                            .glassSurface(.input, cornerRadius: DesignTokens.Radii.md)
                        #if os(iOS)
                            .textInputAutocapitalization(.sentences)
                        #endif
                    }
                }
            }

            Divider()
                .background(DesignTokens.Colors.specular(0.1))
        }
    }

    /// Which stored property a content field writes to.
    private enum ContentSlot {
        case name
        case primary
        case secondary
        case tertiary
    }

    private struct ContentField: Identifiable {
        let id: String
        let label: String
        let placeholder: String
        let slot: ContentSlot
    }

    private var contentFields: [ContentField] {
        switch element.elementType {
        case .card:
            if element.cardTypeRaw == "feature_card" || element.cardTypeRaw == "stat_card" {
                return element.cardTypeRaw == "stat_card"
                    ? [field("name", "Title", "Weekly Active Users", .name),
                       field("primary", "Metric Value", "45.2k", .primary),
                       field("secondary", "Change Label", "+12.4%", .secondary)]
                    : [field("name", "Card Title", "Feature Highlight", .name),
                       field("primary", "Primary Line", "Fast & Efficient Execution", .primary),
                       field("secondary", "Secondary Line", "Cloud Sync Enabled", .secondary)]
            }
            return [
                field("name", "Card Title", cardTitleFallback, .name),
                field("primary", "Description", cardDescriptionFallback, .primary)
            ]
        case .badge:
            return [field("primary", "Badge Label", "PRO", .primary)]
        case .chart:
            switch element.chartTypeRaw {
            case "pie_chart":
                return [field("primary", "Center Label", "75%", .primary)]
            case "progress_ring":
                return [field("primary", "Progress Label", "78%", .primary)]
            case "progress_bar":
                return [field("primary", "Title", "Storage Used", .primary),
                        field("secondary", "Value Label", "64GB / 128GB", .secondary)]
            case "stats_widget":
                return [field("name", "Widget Title", "Total Revenue", .name),
                        field("primary", "Metric Value", "$45,290", .primary)]
            default:
                return [field("primary", "Title", "", .primary),
                        field("secondary", "Value Label", "", .secondary)]
            }
        case .uiComponent:
            switch element.uiComponentTypeRaw {
            case "search_bar", nil:
                return [field("primary", "Placeholder", "Search features & screens...", .primary)]
            case "nav_bar":
                return [field("name", "Navigation Title", "Dashboard", .name)]
            case "alert":
                return [field("name", "Alert Title", "Discard Changes?", .name),
                        field("primary", "Message", "Your current canvas edits will be lost.", .primary),
                        field("secondary", "Cancel Button", "Cancel", .secondary),
                        field("tertiary", "Confirm Button", "Confirm", .tertiary)]
            case "popup":
                return [field("name", "Popup Title", "Select Action", .name)]
            case "notification":
                return [field("name", "App Name", "StoreShot", .name),
                        field("primary", "Message", "Export completed successfully", .primary),
                        field("secondary", "Time Label", "now", .secondary)]
            case "dynamic_island":
                return [field("name", "Activity Label", "Live Call", .name)]
            default:
                return []
            }
        case .emoji, .sticker:
            return [field("primary", "Symbol", "🔥", .primary)]
        case .text:
            return [field("primary", "Text", "Heading text…", .primary)]
        case .icon, .shape, .decoration, .screenshot, .deviceFrame:
            return []
        }
    }

    private func field(
        _ id: String,
        _ label: String,
        _ placeholder: String,
        _ slot: ContentSlot
    ) -> ContentField {
        ContentField(id: id, label: label, placeholder: placeholder, slot: slot)
    }

    private var cardTitleFallback: String {
        switch element.cardTypeRaw {
        case "gradient_card": return "Gradient Card"
        case "glass_card": return "Glassmorphism Card"
        case "floating_card": return "Floating Card"
        default: return "Rounded Container"
        }
    }

    private var cardDescriptionFallback: String {
        switch element.cardTypeRaw {
        case "gradient_card": return "Stunning gradient highlight container"
        case "glass_card": return "Glassmorphism backdrop container"
        case "floating_card": return "Elevated card shadow container"
        default: return "Container description"
        }
    }

    /// Empty strings are stored as-is rather than as `nil` so clearing a field genuinely blanks the
    /// text. Writing `nil` would make the renderer fall back to its built-in sample copy, which
    /// reads as the app ignoring the edit.
    private func binding(for field: ContentField) -> Binding<String> {
        switch field.slot {
        case .name:
            return Binding(
                get: {
                    if isCatalogName(element.name, for: element.uiComponentTypeRaw) {
                        return field.placeholder
                    }
                    return element.name.isEmpty ? field.placeholder : element.name
                },
                set: {
                    element.name = $0
                    onMutation()
                }
            )
        case .primary:
            return Binding(
                get: { element.resolvedTextContent ?? field.placeholder },
                set: {
                    element.textContent = $0
                    onMutation()
                }
            )
        case .secondary:
            return Binding(
                get: { element.subtextContent ?? field.placeholder },
                set: {
                    element.subtextContent = $0
                    onMutation()
                }
            )
        case .tertiary:
            return Binding(
                get: { element.tertiaryTextContent ?? field.placeholder },
                set: {
                    element.tertiaryTextContent = $0
                    onMutation()
                }
            )
        }
    }

    private func isCatalogName(_ name: String, for componentType: String?) -> Bool {
        switch componentType {
        case "nav_bar": return name == "Navigation Bar"
        case "alert": return name == "Alert Box"
        case "popup": return name == "Popup Modal"
        case "notification": return name == "Notification Banner"
        case "dynamic_island": return name == "Dynamic Island"
        default: return false
        }
    }
}

private struct PresetTiltButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DesignTokens.Typography.labelSm)
            .foregroundStyle(DesignTokens.Colors.onBackground)
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(DesignTokens.Colors.surfaceContainerHigh)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.md))
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
    }
}
