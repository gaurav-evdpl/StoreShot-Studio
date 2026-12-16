import SwiftUI

// MARK: - Redesigned 9-Category Elements Inspector View

public struct ElementsInspectorView: View {
    @Binding public var page: ScreenshotPage
    @Binding public var selectedElementId: UUID?
    public let onMutation: () -> Void
    public let onElementInserted: () -> Void

    @State private var activeCategory: ElementCategoryType? = nil
    @State private var inspectorTab: Int

    public init(
        page: Binding<ScreenshotPage>,
        selectedElementId: Binding<UUID?>,
        onMutation: @escaping () -> Void,
        onElementInserted: @escaping () -> Void = {},
        initialTab: InspectorTab = .library
    ) {
        self._page = page
        self._selectedElementId = selectedElementId
        self.onMutation = onMutation
        self.onElementInserted = onElementInserted
        self._inspectorTab = State(initialValue: initialTab.rawValue)
    }

    /// Which pane the sheet opens on.
    ///
    /// Tapping "Elements" in the dock means "add something", so it opens the library. Tapping
    /// "Edit" on a selected element means "change this one", so it opens the editor directly —
    /// landing on the library there made the button look broken.
    public enum InspectorTab: Int, Sendable {
        case library = 0
        case editor = 1
    }
    
    private var selectedElementIndex: Int? {
        guard let selId = selectedElementId else { return nil }
        return page.elements.firstIndex(where: { $0.id == selId })
    }
    
    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                if let elemIndex = selectedElementIndex {
                    // Segmented Tab Picker when an element is selected
                    Picker("Mode", selection: $inspectorTab) {
                        Text("Elements Library").tag(0)
                        Text("Edit Element").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, DesignTokens.Spacing.lg)
                    .padding(.top, DesignTokens.Spacing.md)
                    
                    if inspectorTab == 1 {
                        ElementInspectorView(
                            element: $page.elements[elemIndex],
                            onMutation: onMutation
                        )
                    } else {
                        libraryGridView
                    }
                } else {
                    Text("Elements Library")
                        .font(DesignTokens.Typography.headlineSm)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .padding(.horizontal, DesignTokens.Spacing.lg)
                        .padding(.top, DesignTokens.Spacing.md)
                    
                    libraryGridView
                }
            }
            .sheet(item: $activeCategory) { category in
                CategoryItemsBrowserView(
                    category: category,
                    page: $page,
                    selectedElementId: $selectedElementId,
                    onMutation: onMutation,
                    onElementInserted: onElementInserted
                )
            }
        }
    }
    
    private var libraryGridView: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: DesignTokens.Spacing.md), GridItem(.flexible(), spacing: DesignTokens.Spacing.md)], spacing: DesignTokens.Spacing.md) {
                ForEach(ElementCategoryType.allCases) { cat in
                    Button {
                        activeCategory = cat
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                ZStack {
                                    Circle()
                                        .fill(DesignTokens.Colors.primaryContainer)
                                        .frame(width: 38, height: 38)
                                    Image(systemName: cat.iconName)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(DesignTokens.Colors.primary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                            }
                            
                            Text(cat.rawValue)
                                .font(DesignTokens.Typography.headlineSm)
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                                .lineLimit(1)
                            
                            Text(cat.description)
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: 34, alignment: .topLeading)
                        }
                        .padding(DesignTokens.Spacing.md)
                        .frame(maxWidth: .infinity, minHeight: 150, maxHeight: 150, alignment: .topLeading)
                        .glassSurface(.regular, cornerRadius: DesignTokens.Radii.xl)
                    }
                    .buttonStyle(ElementCategoryButtonStyle())
                }
            }
            .padding(.horizontal, DesignTokens.Spacing.lg)
            .padding(.bottom, DesignTokens.Spacing.xl)
        }
    }
}

// MARK: - Category Items Browser Sheet View

private struct CategoryItemsBrowserView: View {
    let category: ElementCategoryType
    @Binding var page: ScreenshotPage
    @Binding var selectedElementId: UUID?
    let onMutation: () -> Void
    let onElementInserted: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var searchText: String = ""
    
    var body: some View {
        NavigationStack {
            VStack(spacing: DesignTokens.Spacing.md) {
                // Search Bar Inside Category
                HStack(spacing: DesignTokens.Spacing.sm) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    TextField("Search \(category.rawValue)...", text: $searchText)
                        .font(DesignTokens.Typography.bodyMd)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        }
                    }
                }
                .padding(DesignTokens.Spacing.md)
                .glassSurface(.input, cornerRadius: DesignTokens.Radii.lg)
                .padding(.horizontal, DesignTokens.Spacing.lg)
                .padding(.top, DesignTokens.Spacing.sm)
                
                // Item Cards Grid
                ScrollView {
                    let items = catalogItems(for: category, search: searchText)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: DesignTokens.Spacing.md), GridItem(.flexible(), spacing: DesignTokens.Spacing.md)], spacing: DesignTokens.Spacing.md) {
                        ForEach(items) { item in
                            Button {
                                insertElement(item: item)
                                onElementInserted()
                            } label: {
                                VStack(alignment: .center, spacing: 10) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(DesignTokens.Colors.surfaceContainerHigh)
                                            .frame(height: 78)
                                        
                                        if let previewText = item.previewText {
                                            Text(previewText)
                                                .font(DesignTokens.Typography.labelMd)
                                                .foregroundStyle(DesignTokens.Colors.onBackground)
                                                .multilineTextAlignment(.center)
                                                .lineLimit(2)
                                                .minimumScaleFactor(0.75)
                                                .padding(.horizontal, 8)
                                        } else {
                                            Image(systemName: item.iconName)
                                                .font(.system(size: 28))
                                                .foregroundStyle(DesignTokens.Colors.primary)
                                        }
                                    }
                                    
                                    Text(item.title)
                                        .font(DesignTokens.Typography.labelMd)
                                        .foregroundStyle(DesignTokens.Colors.onBackground)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, minHeight: 36, alignment: .top)
                                }
                                .padding(DesignTokens.Spacing.md)
                                .frame(maxWidth: .infinity, minHeight: 150, maxHeight: 150)
                                .glassSurface(.regular, cornerRadius: DesignTokens.Radii.lg)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, DesignTokens.Spacing.lg)
                    .padding(.bottom, DesignTokens.Spacing.xl)
                }
            }
            .navigationTitle(category.rawValue)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.primary)
                }
            }
        }
    }
    
    private func insertElement(item: ElementItem) {
        var newElem: CanvasElement
        
        switch category {
        case .text:
            let fontSize: Double
            switch item.id {
            case "headline": fontSize = 36
            case "body": fontSize = 16
            case "caption": fontSize = 12
            default: fontSize = 24
            }
            newElem = CanvasElement(
                name: item.title,
                elementType: .text,
                normalizedCenterX: 0.5,
                normalizedCenterY: 0.25,
                normalizedWidth: 0.7,
                normalizedHeight: 0.15,
                zIndex: page.elements.count,
                textContent: item.title,
                textFontSize: fontSize
            )
        case .cards:
            newElem = CanvasElement(
                name: item.title,
                elementType: .card,
                normalizedCenterX: 0.5,
                normalizedCenterY: 0.5,
                normalizedWidth: 0.82,
                normalizedHeight: 0.38,
                zIndex: page.elements.count,
                textContent: item.title,
                cardTypeRaw: item.id,
                fillColorHex: "#6c5ce7"
            )
        case .badges:
            let label = item.previewText ?? item.title
            newElem = CanvasElement(
                name: "\(item.title) Badge",
                elementType: .badge,
                normalizedCenterX: 0.72,
                normalizedCenterY: 0.12,
                normalizedWidth: BadgeLayout.recommendedNormalizedWidth(for: label),
                normalizedHeight: 0.065,
                zIndex: page.elements.count,
                isAspectRatioLocked: false,
                textContent: label,
                fillColorHex: "#6c5ce7",
                badgeVariantRaw: item.id
            )
        case .icons:
            newElem = CanvasElement(
                name: item.title,
                elementType: .icon,
                normalizedCenterX: 0.5,
                normalizedCenterY: 0.5,
                normalizedWidth: 0.15,
                normalizedHeight: 0.15,
                zIndex: page.elements.count,
                isAspectRatioLocked: true,
                textColorHex: "#6c5ce7",
                iconName: item.iconName
            )
        case .shapes:
            newElem = CanvasElement(
                name: item.title,
                elementType: .shape,
                normalizedCenterX: 0.5,
                normalizedCenterY: 0.5,
                normalizedWidth: 0.25,
                normalizedHeight: 0.25,
                zIndex: page.elements.count,
                isAspectRatioLocked: (item.id == "circle" || item.id == "star" || item.id == "square"),
                textColorHex: "#6c5ce7",
                shapeTypeRaw: item.id,
                fillColorHex: "#6c5ce7"
            )
        case .decorations:
            newElem = CanvasElement(
                name: item.title,
                elementType: .decoration,
                normalizedCenterX: 0.5,
                normalizedCenterY: 0.5,
                normalizedWidth: 0.35,
                normalizedHeight: 0.35,
                zIndex: page.elements.count,
                fillColorHex: "#6c5ce7",
                decorationTypeRaw: item.id
            )
        case .charts:
            newElem = CanvasElement(
                name: item.title,
                elementType: .chart,
                normalizedCenterX: 0.5,
                normalizedCenterY: 0.7,
                normalizedWidth: 0.75,
                normalizedHeight: 0.25,
                zIndex: page.elements.count,
                fillColorHex: "#6c5ce7",
                chartTypeRaw: item.id
            )
        case .uiComponents:
            newElem = CanvasElement(
                name: item.title,
                elementType: .uiComponent,
                normalizedCenterX: 0.5,
                normalizedCenterY: 0.8,
                normalizedWidth: 0.85,
                normalizedHeight: 0.18,
                zIndex: page.elements.count,
                fillColorHex: "#6c5ce7",
                uiComponentTypeRaw: item.id
            )
        case .stickers:
            newElem = CanvasElement(
                name: item.title,
                elementType: .sticker,
                normalizedCenterX: 0.5,
                normalizedCenterY: 0.5,
                normalizedWidth: 0.18,
                normalizedHeight: 0.18,
                zIndex: page.elements.count,
                isAspectRatioLocked: true,
                textContent: item.previewText
            )
        }

        applyDefaultText(to: &newElem, item: item)
        
        page.elements.append(newElem)
        selectedElementId = newElem.id
        onMutation()
    }

    /// Seeds every string the renderer displays. This makes the inspector show actual values
    /// immediately instead of empty fields backed by unrelated hard-coded preview copy.
    private func applyDefaultText(to element: inout CanvasElement, item: ElementItem) {
        switch item.id {
        case "feature_card":
            element.textContent = "Fast & Efficient Execution"
            element.subtextContent = "Cloud Sync Enabled"
        case "glass_card":
            element.textContent = "Glassmorphism backdrop container"
        case "gradient_card":
            element.textContent = "Stunning gradient highlight container"
        case "stat_card":
            element.name = "Weekly Active Users"
            element.textContent = "45.2k"
            element.subtextContent = "+12.4%"
        case "floating_card":
            element.textContent = "Elevated card shadow container"
        case "pie_chart":
            element.textContent = "75%"
        case "progress_ring":
            element.textContent = "78%"
        case "progress_bar":
            element.textContent = "Storage Used"
            element.subtextContent = "64GB / 128GB"
        case "stats_widget":
            element.textContent = "$45,290"
        case "search_bar":
            element.textContent = "Search features & screens..."
        case "nav_bar":
            element.name = "Dashboard"
        case "alert":
            element.name = "Discard Changes?"
            element.textContent = "Your current canvas edits will be lost."
            element.subtextContent = "Cancel"
            element.tertiaryTextContent = "Confirm"
        case "popup":
            element.name = "Select Action"
        case "notification":
            element.name = "StoreShot"
            element.textContent = "Export completed successfully"
            element.subtextContent = "now"
        case "dynamic_island":
            element.name = "Live Call"
        default:
            break
        }
    }
    
    private func catalogItems(for category: ElementCategoryType, search: String) -> [ElementItem] {
        let all: [ElementItem]
        
        switch category {
        case .text:
            all = [
                ElementItem(id: "headline", title: "Headline", category: .text, iconName: "textformat.size", previewText: "Headline"),
                ElementItem(id: "subheadline", title: "Subheadline", category: .text, iconName: "textformat", previewText: "Subheadline"),
                ElementItem(id: "body", title: "Body Text", category: .text, iconName: "align.left", previewText: "Body Text"),
                ElementItem(id: "caption", title: "Caption", category: .text, iconName: "text.quote", previewText: "Caption"),
                ElementItem(id: "number_badge", title: "Number Badge", category: .text, iconName: "number.circle.fill", previewText: "Number Badge"),
                ElementItem(id: "gradient_text", title: "Gradient Text", category: .text, iconName: "sparkles", previewText: "Gradient Text"),
                ElementItem(id: "outline_text", title: "Outline Text", category: .text, iconName: "square.dashed", previewText: "Outline Text")
            ]
        case .cards:
            all = [
                ElementItem(id: "feature_card", title: "Feature Card", category: .cards, iconName: "rectangle.portrait.on.rectangle.portrait"),
                ElementItem(id: "glass_card", title: "Glass Card", category: .cards, iconName: "square.on.square"),
                ElementItem(id: "gradient_card", title: "Gradient Card", category: .cards, iconName: "swatchpalette.fill"),
                ElementItem(id: "stat_card", title: "Statistic Card", category: .cards, iconName: "chart.xyaxis.line"),
                ElementItem(id: "floating_card", title: "Floating Card", category: .cards, iconName: "square.stack.3d.up.fill"),
                ElementItem(id: "container", title: "Rounded Container", category: .cards, iconName: "square.dashed")
            ]
        case .badges:
            all = [
                ElementItem(id: "new", title: "NEW", category: .badges, iconName: "sparkles", previewText: "NEW"),
                ElementItem(id: "pro", title: "PRO", category: .badges, iconName: "star.fill", previewText: "PRO"),
                ElementItem(id: "ai", title: "AI", category: .badges, iconName: "cpu.fill", previewText: "AI MENTOR"),
                ElementItem(id: "premium", title: "Premium", category: .badges, iconName: "crown.fill", previewText: "PREMIUM"),
                ElementItem(id: "fast", title: "Fast", category: .badges, iconName: "bolt.fill", previewText: "FAST ⚡"),
                ElementItem(id: "secure", title: "Secure", category: .badges, iconName: "shield.fill", previewText: "SECURE"),
                ElementItem(id: "bestseller", title: "Best Seller", category: .badges, iconName: "hand.thumbsup.fill", previewText: "BEST SELLER"),
                ElementItem(id: "toprated", title: "Top Rated", category: .badges, iconName: "star.leadinghalf.filled", previewText: "4.9 ★ TOP RATED"),
                ElementItem(id: "unlimited", title: "Unlimited", category: .badges, iconName: "infinity", previewText: "UNLIMITED")
            ]
        case .icons:
            all = [
                ElementItem(id: "banknote", title: "Banknote", category: .icons, iconName: "banknote.fill", subcategory: "Finance"),
                ElementItem(id: "creditcard", title: "Credit Card", category: .icons, iconName: "creditcard.fill", subcategory: "Finance"),
                ElementItem(id: "chart_pie", title: "Analytics", category: .icons, iconName: "chart.pie.fill", subcategory: "Finance"),
                ElementItem(id: "checkmark", title: "Checkmark", category: .icons, iconName: "checkmark.seal.fill", subcategory: "Productivity"),
                ElementItem(id: "calendar", title: "Calendar", category: .icons, iconName: "calendar", subcategory: "Productivity"),
                ElementItem(id: "heart", title: "Heart", category: .icons, iconName: "heart.fill", subcategory: "Health"),
                ElementItem(id: "flame", title: "Flame", category: .icons, iconName: "flame.fill", subcategory: "Health"),
                ElementItem(id: "shopping_bag", title: "Shopping Bag", category: .icons, iconName: "bag.fill", subcategory: "Shopping"),
                ElementItem(id: "airplane", title: "Airplane", category: .icons, iconName: "airplane", subcategory: "Travel"),
                ElementItem(id: "bell", title: "Bell", category: .icons, iconName: "bell.fill", subcategory: "Social")
            ]
        case .shapes:
            all = [
                ElementItem(id: "rectangle", title: "Rectangle", category: .shapes, iconName: "rectangle"),
                ElementItem(id: "rounded_rect", title: "Rounded Rectangle", category: .shapes, iconName: "rectangle.roundedtop.fill"),
                ElementItem(id: "circle", title: "Circle", category: .shapes, iconName: "circle.fill"),
                ElementItem(id: "capsule", title: "Capsule", category: .shapes, iconName: "capsule.fill"),
                ElementItem(id: "triangle", title: "Triangle", category: .shapes, iconName: "triangle.fill"),
                ElementItem(id: "star", title: "Star", category: .shapes, iconName: "star.fill"),
                ElementItem(id: "diamond", title: "Diamond", category: .shapes, iconName: "rhombus.fill"),
                ElementItem(id: "hexagon", title: "Hexagon", category: .shapes, iconName: "hexagon.fill"),
                ElementItem(id: "blob", title: "Blob", category: .shapes, iconName: "drop.fill"),
                ElementItem(id: "arrow", title: "Arrow", category: .shapes, iconName: "arrow.up.right.square.fill")
            ]
        case .decorations:
            all = [
                ElementItem(id: "gradient_blob", title: "Gradient Blob", category: .decorations, iconName: "drop.circle.fill"),
                ElementItem(id: "mesh_blob", title: "Mesh Blob", category: .decorations, iconName: "paintpalette.fill"),
                ElementItem(id: "glow", title: "Glow", category: .decorations, iconName: "sun.max.fill"),
                ElementItem(id: "sparkle", title: "Sparkle", category: .decorations, iconName: "sparkles"),
                ElementItem(id: "waves", title: "Waves", category: .decorations, iconName: "wave.3.forward"),
                ElementItem(id: "grid", title: "Grid Pattern", category: .decorations, iconName: "square.grid.3x3.fill"),
                ElementItem(id: "dotted", title: "Dotted Pattern", category: .decorations, iconName: "circle.grid.3x3.fill")
            ]
        case .charts:
            all = [
                ElementItem(id: "bar_chart", title: "Bar Chart", category: .charts, iconName: "chart.bar.fill"),
                ElementItem(id: "line_chart", title: "Line Chart", category: .charts, iconName: "chart.xyaxis.line"),
                ElementItem(id: "pie_chart", title: "Pie Chart", category: .charts, iconName: "chart.pie.fill"),
                ElementItem(id: "progress_ring", title: "Progress Ring", category: .charts, iconName: "gauge.with.dots.needle.bottom.50percent"),
                ElementItem(id: "progress_bar", title: "Progress Bar", category: .charts, iconName: "chart.bar.doc.horizontal"),
                ElementItem(id: "stats_widget", title: "Statistics Widget", category: .charts, iconName: "square.stack.fill")
            ]
        case .uiComponents:
            all = [
                ElementItem(id: "search_bar", title: "Search Bar", category: .uiComponents, iconName: "magnifyingglass"),
                ElementItem(id: "nav_bar", title: "Navigation Bar", category: .uiComponents, iconName: "macwindow"),
                ElementItem(id: "tab_bar", title: "Tab Bar", category: .uiComponents, iconName: "rectangle.split.3x1.fill"),
                ElementItem(id: "alert", title: "Alert Box", category: .uiComponents, iconName: "exclamationmark.triangle.fill"),
                ElementItem(id: "popup", title: "Popup Modal", category: .uiComponents, iconName: "rectangle.portrait.and.arrow.right"),
                ElementItem(id: "notification", title: "Notification Banner", category: .uiComponents, iconName: "bell.badge.fill"),
                ElementItem(id: "fab", title: "Action Button", category: .uiComponents, iconName: "plus.circle.fill"),
                ElementItem(id: "dynamic_island", title: "Dynamic Island", category: .uiComponents, iconName: "capsule.fill")
            ]
        case .stickers:
            all = [
                ElementItem(id: "fire", title: "Fire", category: .stickers, iconName: "flame.fill", previewText: "🔥"),
                ElementItem(id: "rocket", title: "Rocket", category: .stickers, iconName: "paperplane.fill", previewText: "🚀"),
                ElementItem(id: "star", title: "Star", category: .stickers, iconName: "star.fill", previewText: "⭐"),
                ElementItem(id: "sparkles", title: "Sparkles", category: .stickers, iconName: "sparkles", previewText: "✨"),
                ElementItem(id: "heart", title: "Heart", category: .stickers, iconName: "heart.fill", previewText: "❤️"),
                ElementItem(id: "crown", title: "Crown", category: .stickers, iconName: "crown.fill", previewText: "👑"),
                ElementItem(id: "party", title: "Confetti", category: .stickers, iconName: "party.popper.fill", previewText: "🎉"),
                ElementItem(id: "lightning", title: "Lightning", category: .stickers, iconName: "bolt.fill", previewText: "⚡"),
                ElementItem(id: "checkmark", title: "Checkmark", category: .stickers, iconName: "checkmark.circle.fill", previewText: "✅")
            ]
        }
        
        if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return all
        }
        let q = search.lowercased()
        return all.filter { $0.title.lowercased().contains(q) || ($0.previewText?.lowercased().contains(q) ?? false) }
    }
}

// MARK: - Category Button Press Style

private struct ElementCategoryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .animation(.spring(response: 0.2, dampingFraction: 0.7)) { content in
                content.scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            }
    }
}
