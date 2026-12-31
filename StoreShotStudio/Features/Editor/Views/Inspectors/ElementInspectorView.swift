import SwiftUI

// MARK: - Element Inspector View (Color, Rotation, Styling)

public struct ElementInspectorView: View {
    @Binding public var element: CanvasElement
    public let onMutation: () -> Void
    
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
                    Text(typeTitle)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(DesignTokens.Colors.primaryContainer)
                        .clipShape(Capsule())
                }

                contentSection

                if element.defaultIconName != nil {
                    ElementIconRow(selection: element.iconName ?? element.defaultIconName ?? "") { symbol in
                        onMutation()
                        element.iconName = symbol
                    }
                }

                styleSection

                Divider()
                    .background(DesignTokens.Colors.specular(0.1))

                adjustmentsSection
            }
            .padding(DesignTokens.Spacing.lg)
        }
    }

    private var typeTitle: String {
        switch element.elementType {
        case .uiComponent: return "UI Component"
        case .socialProof: return "Social Proof"
        case .deviceFrame: return "Device Frame"
        default: return element.elementType.rawValue.capitalized
        }
    }

    // MARK: - Style

    @ViewBuilder
    private var styleSection: some View {
        let styles = ElementFillStyle.options(for: element)
        let showsStyles = styles.count > 1 && (element.showBackground || !element.hasPanel)

        if element.elementType == .text {
            ElementTextStyleSection(element: $element, onMutation: onMutation)
        }

        if showsStyles {
            ElementOptionRow(
                title: "Style",
                options: styles,
                selection: element.fillStyle,
                label: { $0.title(for: element.elementType) }
            ) { style in
                onMutation()
                element.fillStyleRaw = style.rawValue
            }
        }

        if element.hasPanel {
            Toggle(isOn: Binding(
                get: { element.showBackground },
                set: {
                    onMutation()
                    element.showBackground = $0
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
        }

        // Emoji bring their own colors.
        if element.elementType != .sticker && element.elementType != .emoji {
            ElementColorRow(title: element.usesSecondaryColor ? "First Color" : "Color", hex: primaryHex) { hex in
                onMutation()
                setPrimaryColor(hex)
            }
        }

        if element.usesSecondaryColor && element.elementType != .text {
            ElementColorRow(title: "Second Color", hex: element.secondaryColorHex ?? "#ff6fb5") { hex in
                onMutation()
                element.secondaryColorHex = hex
            }
        }

        if element.usesSeparateTextColor {
            ElementColorRow(title: "Text Color", hex: element.textColorHex ?? "#ffffff") { hex in
                onMutation()
                element.textColorHex = hex
            }
        }
    }

    private var primaryHex: String {
        let stored = element.elementType == .text || element.elementType == .icon
            ? element.textColorHex ?? element.fillColorHex
            : element.fillColorHex ?? element.textColorHex
        return stored ?? "#6c5ce7"
    }

    private func setPrimaryColor(_ hex: String) {
        element.fillColorHex = hex
        // Elsewhere this slot is either unused or the same color; here it is the text on the page.
        if !element.usesSeparateTextColor {
            element.textColorHex = hex
        }
    }

    // MARK: - Adjustments

    @ViewBuilder
    private var adjustmentsSection: some View {
        if let fallback = element.defaultProgress {
            let progress = element.progressValue ?? fallback
            ElementSliderRow(
                title: element.usesStarRating ? "Rating" : "Value",
                valueText: element.usesStarRating
                    ? String(format: "%.1f ★", progress * 5)
                    : "\(Int((progress * 100).rounded()))%",
                value: Binding(get: { progress }, set: { element.setProgress($0) }),
                range: 0...1,
                step: element.usesStarRating ? 0.02 : 0.01,
                onEditingBegan: onMutation
            )
        }

        if element.usesLineThickness {
            let thickness = element.lineThickness ?? 1
            ElementSliderRow(
                title: "Line Thickness",
                valueText: String(format: "%.1fx", thickness),
                value: Binding(get: { thickness }, set: { element.lineThickness = $0 }),
                range: 0.4...3,
                step: 0.1,
                onEditingBegan: onMutation
            )
        }

        if element.usesCornerRadius {
            let radius = element.cornerRadius ?? 16
            ElementSliderRow(
                title: "Corner Radius",
                valueText: "\(Int(radius)) pt",
                value: Binding(get: { radius }, set: { element.cornerRadius = $0 }),
                range: 0...max(48, radius),
                step: 1,
                onEditingBegan: onMutation
            )
        }

        ElementSliderRow(
            title: "Opacity",
            valueText: "\(Int((element.opacity * 100).rounded()))%",
            value: Binding(get: { element.opacity }, set: { element.opacity = $0 }),
            range: 0.05...1,
            step: 0.05,
            onEditingBegan: onMutation
        )

        ElementSliderRow(
            title: "Rotation Angle",
            valueText: "\(Int(signedRotation.rounded()))°",
            value: Binding(get: { signedRotation }, set: { element.rotationDegrees = $0 }),
            range: -180...180,
            step: 1,
            onEditingBegan: onMutation
        )

        HStack(spacing: 8) {
            rotationButton("-90°") { signedRotation - 90 }
            rotationButton("0° Reset") { 0 }
            rotationButton("+90°") { signedRotation + 90 }
            rotationButton("180°") { 180 }
        }
    }

    /// The canvas handle stores 0...360, which the slider would show as its maximum.
    private var signedRotation: Double {
        element.rotationDegrees.remainder(dividingBy: 360)
    }

    private func rotationButton(_ title: String, degrees: @escaping () -> Double) -> some View {
        Button(title) {
            onMutation()
            element.rotationDegrees = degrees()
        }
        .buttonStyle(PresetTiltButtonStyle())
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

                        TextField(field.placeholder, text: binding(for: field), axis: .vertical)
                            .lineLimit(1...4)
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
        case .card: return cardFields
        case .badge: return badgeFields
        case .chart: return chartFields
        case .uiComponent: return componentFields
        case .socialProof: return socialProofFields
        case .callout: return calloutFields
        case .emoji, .sticker:
            return [field("primary", "Symbol", "🔥", .primary)]
        case .text:
            return [field("primary", "Text", "Heading text…", .primary)]
        case .icon, .shape, .decoration, .screenshot, .deviceFrame:
            return []
        }
    }

    private var cardFields: [ContentField] {
        switch element.cardTypeRaw {
        case "stat_card":
            return [field("name", "Title", "Weekly Active Users", .name),
                    field("primary", "Metric Value", "45.2k", .primary),
                    field("secondary", "Change Label", "+12.4%", .secondary)]
        case "feature_card":
            return [field("name", "Card Title", "Feature Highlight", .name),
                    field("primary", "Primary Line", "Fast & Efficient Execution", .primary),
                    field("secondary", "Secondary Line", "Cloud Sync Enabled", .secondary)]
        case "checklist_card":
            return [field("name", "Card Title", "Why you'll love it", .name),
                    field("primary", "First Item", "", .primary),
                    field("secondary", "Second Item", "", .secondary),
                    field("tertiary", "Third Item", "", .tertiary)]
        case "step_card":
            return [field("secondary", "Step", "1", .secondary),
                    field("name", "Title", "Choose your goal", .name),
                    field("primary", "Description", "", .primary)]
        case "compare_card":
            return [field("name", "Title", "", .name),
                    field("primary", "Before", "", .primary),
                    field("secondary", "After", "", .secondary)]
        case "metrics_card":
            return [field("primary", "First Metric (number, then label)", "", .primary),
                    field("secondary", "Second Metric", "", .secondary),
                    field("tertiary", "Third Metric", "", .tertiary)]
        default:
            return [field("name", "Card Title", cardTitleFallback, .name),
                    field("primary", "Description", cardDescriptionFallback, .primary)]
        }
    }

    private var badgeFields: [ContentField] {
        let label = field("primary", "Badge Label", "PRO", .primary)
        return element.badgeVariantRaw == "burst"
            ? [label, field("secondary", "Small Label", "", .secondary)]
            : [label]
    }

    private var chartFields: [ContentField] {
        switch element.chartTypeRaw {
        case "pie_chart":
            return [field("primary", "Center Label", "75%", .primary)]
        case "progress_ring":
            return [field("primary", "Progress Label", "78%", .primary)]
        case "donut_chart", "gauge":
            return [field("primary", "Center Label", "72%", .primary),
                    field("secondary", "Caption", "", .secondary)]
        case "progress_bar":
            return [field("primary", "Title", "Storage Used", .primary),
                    field("secondary", "Value Label", "64GB / 128GB", .secondary)]
        case "stats_widget":
            return [field("name", "Widget Title", "Total Revenue", .name),
                    field("primary", "Metric Value", "$45,290", .primary)]
        case "sparkline":
            return [field("name", "Title", "Portfolio", .name),
                    field("primary", "Value", "", .primary),
                    field("secondary", "Change", "", .secondary)]
        case "ranked_bars":
            return [field("primary", "First Row (label, then percent)", "", .primary),
                    field("secondary", "Second Row", "", .secondary),
                    field("tertiary", "Third Row", "", .tertiary)]
        case "compare_bars":
            return [field("primary", "First Bar (label, then percent)", "", .primary),
                    field("secondary", "Second Bar", "", .secondary)]
        default:
            return [field("primary", "Title", "", .primary),
                    field("secondary", "Value Label", "", .secondary)]
        }
    }

    private var componentFields: [ContentField] {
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
            return [field("name", "Popup Title", "Select Action", .name),
                    field("primary", "First Action", "Share", .primary),
                    field("secondary", "Second Action", "Duplicate", .secondary),
                    field("tertiary", "Third Action", "Add to Favorites", .tertiary)]
        case "notification":
            return [field("name", "App Name", "StoreShot", .name),
                    field("primary", "Message", "Export completed successfully", .primary),
                    field("secondary", "Time Label", "now", .secondary)]
        case "dynamic_island":
            return [field("name", "Activity Label", "Live Call", .name)]
        case "cta_button":
            return [field("primary", "Button Title", "Get Started", .primary)]
        case "chat":
            return [field("primary", "Received Message", "", .primary),
                    field("secondary", "Sent Message", "", .secondary)]
        case "toast":
            return [field("primary", "Message", "Saved to Photos", .primary)]
        case "toggle_row":
            return [field("primary", "Label", "Dark Mode", .primary)]
        case "slider_row":
            return [field("primary", "Label", "Brightness", .primary)]
        case "calendar_strip":
            return [field("primary", "Title", "This Week", .primary)]
        case "segmented":
            return [field("primary", "Selected Tab", "", .primary),
                    field("secondary", "Second Tab", "", .secondary),
                    field("tertiary", "Third Tab", "", .tertiary)]
        case "list_row":
            return [field("name", "Title", "", .name),
                    field("primary", "Subtitle", "", .primary),
                    field("secondary", "Value", "", .secondary)]
        case "music_player":
            return [field("name", "Track", "", .name),
                    field("primary", "Artist", "", .primary)]
        default:
            return []
        }
    }

    private var socialProofFields: [ContentField] {
        switch element.variantRaw {
        case "stars": return []
        case "laurel_award", "award_seal":
            return [field("primary", "Award", "", .primary),
                    field("secondary", "Small Label", "", .secondary)]
        case "laurel_rating", "rating_row":
            return [field("primary", "Score", "4.9", .primary),
                    field("secondary", "Caption", "", .secondary)]
        case "review_card", "quote":
            return [field("primary", "Review", "", .primary),
                    field("secondary", "Author", "", .secondary)]
        case "press":
            return [field("secondary", "Heading", "AS SEEN IN", .secondary),
                    field("primary", "Names, separated by commas", "", .primary)]
        default:
            return [field("primary", "Headline", "", .primary),
                    field("secondary", "Caption", "", .secondary)]
        }
    }

    private var calloutFields: [ContentField] {
        switch element.variantRaw {
        case "speech_bubble", "tooltip", "label_line":
            return [field("primary", "Text", "", .primary)]
        case "step_number":
            return [field("primary", "Number", "1", .primary)]
        case "step_label":
            return [field("secondary", "Number", "1", .secondary),
                    field("primary", "Text", "", .primary)]
        default:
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
                    onMutation()
                    element.name = $0
                }
            )
        case .primary:
            return Binding(
                get: { element.resolvedTextContent ?? field.placeholder },
                set: {
                    onMutation()
                    element.textContent = $0
                }
            )
        case .secondary:
            return Binding(
                get: { element.subtextContent ?? field.placeholder },
                set: {
                    onMutation()
                    element.subtextContent = $0
                }
            )
        case .tertiary:
            return Binding(
                get: { element.tertiaryTextContent ?? field.placeholder },
                set: {
                    onMutation()
                    element.tertiaryTextContent = $0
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
