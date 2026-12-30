import SwiftUI

// MARK: - Elements Inspector View

public struct ElementsInspectorView: View {
    @Binding public var page: ScreenshotPage
    @Binding public var selectedElementId: UUID?
    /// Width-to-height ratio of the page, so round elements land round on every canvas.
    public let canvasAspectRatio: Double
    public let onMutation: () -> Void
    public let onElementInserted: () -> Void

    /// Bound rather than copied: the sheet can be built before the workspace's latest change
    /// reaches it, and a copy taken then opened "Edit" on the library.
    @Binding private var inspectorTab: InspectorTab

    public init(
        page: Binding<ScreenshotPage>,
        selectedElementId: Binding<UUID?>,
        canvasAspectRatio: Double,
        onMutation: @escaping () -> Void,
        onElementInserted: @escaping () -> Void = {},
        inspectorTab: Binding<InspectorTab>
    ) {
        self._page = page
        self._selectedElementId = selectedElementId
        self.canvasAspectRatio = canvasAspectRatio
        self.onMutation = onMutation
        self.onElementInserted = onElementInserted
        self._inspectorTab = inspectorTab
    }

    /// Which pane the sheet shows.
    ///
    /// Tapping "Elements" in the dock means "add something", so it opens the library. Tapping
    /// "Edit" on a selected element means "change this one", so it opens the editor directly —
    /// landing on the library there made the button look broken.
    public enum InspectorTab: Sendable {
        case library
        case editor
    }
    
    private var selectedElementIndex: Int? {
        guard let selId = selectedElementId else { return nil }
        return page.elements.firstIndex(where: { $0.id == selId })
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.gutter) {
            if selectedElementIndex != nil {
                Picker("Mode", selection: $inspectorTab) {
                    Text("Elements Library").tag(InspectorTab.library)
                    Text("Edit Element").tag(InspectorTab.editor)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, DesignTokens.Spacing.lg)
            } else {
                Text("Elements Library")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .padding(.horizontal, DesignTokens.Spacing.lg)
            }

            if inspectorTab == .editor, let index = selectedElementIndex {
                ElementInspectorView(
                    element: $page.elements[index],
                    onMutation: onMutation
                )
            } else {
                ElementsLibraryView(onSelect: insert)
            }
        }
        .padding(.top, DesignTokens.Spacing.lg)
    }

    private func insert(_ item: ElementItem) {
        // The undo snapshot has to be taken before the page changes.
        onMutation()
        selectedElementId = ElementCatalog.insert(
            item,
            into: &page,
            canvasAspectRatio: canvasAspectRatio
        )
        onElementInserted()
    }
}

// MARK: - Elements Library

/// Browses every element with search, category chips and previews drawn by the canvas renderer.
private struct ElementsLibraryView: View {
    let onSelect: (ElementItem) -> Void

    @State private var searchText = ""
    @State private var category: ElementCategoryType?
    @State private var subcategory: String?

    private let gridColumns = [
        GridItem(.adaptive(minimum: 100, maximum: 160), spacing: DesignTokens.Spacing.gutter)
    ]

    private var query: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var visibleItems: [ElementItem] {
        let items = query.isEmpty
            ? category.map(ElementCatalog.items(in:)) ?? []
            : ElementCatalog.search(query, in: category)
        guard let subcategory else { return items }
        return items.filter { $0.subcategory == subcategory }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.gutter) {
            searchField
            categoryChips

            if query.isEmpty && category == nil {
                overview
            } else {
                categoryGrid
            }
        }
    }

    // MARK: Header

    private var searchField: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
            TextField("Search arrows, ratings, badges…", text: $searchText)
                .font(DesignTokens.Typography.bodyMd)
                .foregroundStyle(DesignTokens.Colors.onBackground)
                .autocorrectionDisabled()
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.gutter)
        .glassSurface(.input, cornerRadius: DesignTokens.Radii.lg)
        .padding(.horizontal, DesignTokens.Spacing.lg)
    }

    private var categoryChips: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    LibraryChip(title: "All", iconName: "square.grid.2x2.fill", isSelected: category == nil) {
                        select(nil)
                    }
                    .id("All")
                    ForEach(ElementCategoryType.allCases) { item in
                        LibraryChip(title: item.rawValue, iconName: item.iconName, isSelected: category == item) {
                            select(item)
                        }
                        .id(item.id)
                    }
                }
                .padding(.horizontal, DesignTokens.Spacing.lg)
            }
            .onChange(of: category) { _, category in
                withAnimation { proxy.scrollTo(category?.id ?? "All", anchor: .center) }
            }
        }
    }

    private func select(_ newCategory: ElementCategoryType?) {
        category = newCategory
        subcategory = nil
    }

    // MARK: All Categories

    private var overview: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                ForEach(ElementCategoryType.allCases) { item in
                    overviewSection(item)
                }
            }
            .padding(.top, DesignTokens.Spacing.xs)
            .padding(.bottom, DesignTokens.Spacing.xl)
        }
    }

    private func overviewSection(_ section: ElementCategoryType) -> some View {
        let items = ElementCatalog.items(in: section)
        return VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Button { select(section) } label: {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(section.rawValue)
                            .font(DesignTokens.Typography.bodyLg.weight(.semibold))
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                        Text(section.description)
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text("See all \(items.count)")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.primary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("See all \(items.count) \(section.rawValue) elements")
            .padding(.horizontal, DesignTokens.Spacing.lg)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: DesignTokens.Spacing.gutter) {
                    ForEach(items.prefix(10)) { item in
                        ElementTile(item: item) { onSelect(item) }
                            .frame(width: 112)
                    }
                }
                .padding(.horizontal, DesignTokens.Spacing.lg)
            }
            .frame(height: ElementTile.height)
        }
    }

    // MARK: One Category Or Search Results

    private var categoryGrid: some View {
        let subcategories = category
            .map { ElementCatalog.items(in: $0).compactMap(\.subcategory) }
            .map { names in names.enumerated().filter { names.firstIndex(of: $0.element) == $0.offset }.map(\.element) }
            ?? []

        return ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                if query.isEmpty, subcategories.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: DesignTokens.Spacing.sm) {
                            LibraryChip(title: "All", isSelected: subcategory == nil) { subcategory = nil }
                            ForEach(subcategories, id: \.self) { name in
                                LibraryChip(title: name, isSelected: subcategory == name) { subcategory = name }
                            }
                        }
                        .padding(.horizontal, DesignTokens.Spacing.lg)
                    }
                }

                if let note = category?.note {
                    Label(note, systemImage: "info.circle")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        .padding(.horizontal, DesignTokens.Spacing.lg)
                }

                if visibleItems.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    LazyVGrid(columns: gridColumns, spacing: DesignTokens.Spacing.gutter) {
                        ForEach(visibleItems) { item in
                            ElementTile(item: item) { onSelect(item) }
                        }
                    }
                    .padding(.horizontal, DesignTokens.Spacing.lg)
                }
            }
            .padding(.top, DesignTokens.Spacing.xs)
            .padding(.bottom, DesignTokens.Spacing.xl)
        }
        .scrollDismissesKeyboard(.immediately)
        // A new section starts at its top instead of the previous one's scroll position.
        .id("\(category?.id ?? "")/\(subcategory ?? "")")
    }
}

private struct LibraryChip: View {
    let title: String
    var iconName: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let iconName {
                    Image(systemName: iconName).font(.system(size: 12, weight: .semibold))
                }
                Text(title).font(DesignTokens.Typography.labelMd)
            }
            .foregroundStyle(isSelected ? DesignTokens.Colors.onBackground : DesignTokens.Colors.onSurfaceVariant)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .background(
                isSelected ? DesignTokens.Colors.primaryContainer : DesignTokens.Colors.surfaceContainerHigh,
                in: Capsule()
            )
            .overlay {
                Capsule().strokeBorder(
                    isSelected ? DesignTokens.Colors.primary : DesignTokens.Colors.specular(0.1), lineWidth: 1
                )
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Element Tile

private struct ElementTile: View {
    static let height: CGFloat = 124

    let item: ElementItem
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ElementPreview(item: item)
                    .frame(height: 92)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: DesignTokens.Radii.xl, style: .continuous)
                            .strokeBorder(DesignTokens.Colors.specular(0.14), lineWidth: 1)
                    }
                Text(item.title)
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.height, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(ElementTileButtonStyle())
        .accessibilityLabel("Add \(item.title)")
    }
}

/// Draws the element with the canvas renderer, so the library shows exactly what gets added.
private struct ElementPreview: View {
    let item: ElementItem

    /// Previews never load files, so they can share one store.
    private static let fileStore = ProjectFileStore()

    var body: some View {
        GeometryReader { geometry in
            // Backdrops fill the tile like they fill a page; everything else is shown whole.
            let inset: CGFloat = item.prototype.elementType == .text ? 6 : 12
            let scale = item.isBackdrop
                ? geometry.size.width / item.size.width
                : min(
                    (geometry.size.width - inset * 2) / item.size.width,
                    (geometry.size.height - inset * 2) / item.size.height
                )
            let ratio = BundledTemplates.referenceAspectRatio
            let canvasWidth = ElementContentScale.referenceCanvasWidth * max(0.01, scale)

            ZStack {
                // Always dark: elements are designed for colorful or dark pages, and white ones
                // would vanish on a light sheet.
                LinearGradient(
                    colors: [Color(hex: 0x34364F), Color(hex: 0x1D1E2E)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                ElementContentView(
                    element: item.makeElement(canvasAspectRatio: ratio),
                    canvasWidth: canvasWidth,
                    canvasHeight: canvasWidth / ratio,
                    fileStore: Self.fileStore
                )
                .frame(width: item.size.width * scale, height: item.size.height * scale)
                .opacity(item.prototype.opacity)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
        .environment(\.glassRenderMode, .rasterized)
        .environment(\.colorScheme, .dark)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ElementTileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .animation(.spring(response: 0.2, dampingFraction: 0.7)) { content in
                content.scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            }
    }
}
