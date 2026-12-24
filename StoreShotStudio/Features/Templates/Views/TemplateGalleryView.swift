import SwiftUI

// MARK: - Template Gallery View

public struct TemplateGalleryView: View {
    @Environment(\.appEnvironment) private var env
    @AppStorage("favoriteTemplateIDs") private var favoriteTemplateIDsRaw = ""

    @State private var searchText = ""
    @State private var selectedCategory = "All"
    @State private var showsFavoritesOnly = false

    private let templates = TemplateRepository().allTemplates()
    private let columns = [
        GridItem(.flexible(), spacing: DesignTokens.Spacing.gutter),
        GridItem(.flexible(), spacing: DesignTokens.Spacing.gutter)
    ]

    public init() {}

    private var favoriteTemplateIDs: Set<String> {
        Set(
            favoriteTemplateIDsRaw
                .split(separator: ",")
                .map(String.init)
        )
    }

    private var categories: [String] {
        ["All"] + Array(Set(templates.map(\.category))).sorted()
    }

    private var visibleTemplates: [ScreenshotTemplate] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        return templates.filter { template in
            let matchesCategory = selectedCategory == "All"
                || template.category == selectedCategory
            let matchesFavorite = !showsFavoritesOnly
                || favoriteTemplateIDs.contains(template.id)
            let matchesSearch = query.isEmpty
                || template.name.localizedCaseInsensitiveContains(query)
                || template.category.localizedCaseInsensitiveContains(query)
                || template.supportedSizes.localizedCaseInsensitiveContains(query)

            return matchesCategory && matchesFavorite && matchesSearch
        }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                TemplateDashboardBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        TemplateDashboardHeader(templateCount: templates.count)

                        if let featuredTemplate = templates.first {
                            FeaturedTemplateHero(
                                template: featuredTemplate,
                                onOpen: {
                                    openTemplate(featuredTemplate)
                                }
                            )
                        }

                        TemplateSearchField(text: $searchText)

                        TemplateCategoryBar(
                            categories: categories,
                            selectedCategory: $selectedCategory
                        )

                        TemplateLibraryHeader(
                            visibleCount: visibleTemplates.count,
                            showsFavoritesOnly: $showsFavoritesOnly
                        )

                        if visibleTemplates.isEmpty {
                            TemplateEmptyState(
                                showsFavoritesOnly: showsFavoritesOnly,
                                onReset: resetFilters
                            )
                        } else {
                            LazyVGrid(columns: columns, spacing: 14) {
                                ForEach(visibleTemplates) { template in
                                    ProfessionalTemplateCard(
                                        template: template,
                                        isFavorite: favoriteTemplateIDs.contains(template.id),
                                        onTap: {
                                            openTemplate(template)
                                        },
                                        onFavorite: {
                                            toggleFavorite(template.id)
                                        }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, DesignTokens.Spacing.containerMargin)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func openTemplate(_ template: ScreenshotTemplate) {
        env.router.presentSheet(.templatePreview(templateName: template.name))
    }

    private func toggleFavorite(_ templateID: String) {
        var ids = favoriteTemplateIDs
        if ids.contains(templateID) {
            ids.remove(templateID)
        } else {
            ids.insert(templateID)
        }
        favoriteTemplateIDsRaw = ids.sorted().joined(separator: ",")
    }

    private func resetFilters() {
        searchText = ""
        selectedCategory = "All"
        showsFavoritesOnly = false
    }
}

// MARK: - Header and Discovery

private struct TemplateDashboardHeader: View {
    let templateCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Templates")
                .font(DesignTokens.Typography.displayLg)
                .foregroundStyle(DesignTokens.Colors.onBackground)

            Text("\(templateCount) professionally designed collections")
                .font(DesignTokens.Typography.bodyMd)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.78))
        }
    }
}

private struct FeaturedTemplateHero: View {
    let template: ScreenshotTemplate
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Featured collection", systemImage: "sparkles")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.primary)

                    Text("Start polished, finish faster")
                        .font(DesignTokens.Typography.headlineSm)
                        .foregroundStyle(DesignTokens.Colors.onBackground)

                    Text("Open \(template.name), then customize every page in the editor.")
                        .font(DesignTokens.Typography.bodyMd)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        Text("Preview template")
                            .font(DesignTokens.Typography.labelMd)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(DesignTokens.Colors.primary)
                }

                Spacer(minLength: 8)

                TemplateThumbnailPreview(template: template)
                    .frame(width: 70, height: 70 / CanvasPreset.iphone15Pro.aspectRatio)
                    .rotationEffect(.degrees(3))
                .accessibilityHidden(true)
            }
            .padding(18)
            .background(
                LinearGradient(
                    colors: [
                        DesignTokens.Colors.primaryContainer.opacity(0.34),
                        DesignTokens.Colors.surfaceContainerHigh.opacity(0.82)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2))
            .overlay {
                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                    .strokeBorder(
                        DesignTokens.Colors.primary.opacity(0.32),
                        lineWidth: 1
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Preview featured template, \(template.name)")
    }
}

private struct TemplateSearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.72))

            TextField("Search templates, categories, or devices", text: $text)
                .font(DesignTokens.Typography.bodyMd)
                .foregroundStyle(DesignTokens.Colors.onBackground)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.72))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear template search")
            }
        }
        .padding(.horizontal, 15)
        .frame(height: 48)
        .templateLiquidGlass(
            tint: DesignTokens.Colors.surfaceContainer.opacity(0.18),
            cornerRadius: 16,
            interactive: true
        )
    }
}

private struct TemplateCategoryBar: View {
    let categories: [String]
    @Binding var selectedCategory: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories, id: \.self) { category in
                    let isSelected = selectedCategory == category

                    Button {
                        selectedCategory = category
                    } label: {
                        Text(category)
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundStyle(
                                isSelected
                                    ? DesignTokens.Colors.onPrimaryContainer
                                    : DesignTokens.Colors.onSurfaceVariant
                            )
                            .padding(.horizontal, 15)
                            .frame(height: 38)
                            .background(
                                isSelected
                                    ? DesignTokens.Colors.primaryContainer
                                    : DesignTokens.Colors.surfaceContainerLow
                            )
                            .clipShape(Capsule())
                            .overlay {
                                Capsule()
                                    .strokeBorder(
                                        isSelected
                                            ? DesignTokens.Colors.primary.opacity(0.45)
                                            : DesignTokens.Colors.outlineVariant.opacity(0.45),
                                        lineWidth: 0.8
                                    )
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct TemplateLibraryHeader: View {
    let visibleCount: Int
    @Binding var showsFavoritesOnly: Bool

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Template Library")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Text("\(visibleCount) \(visibleCount == 1 ? "layout" : "layouts")")
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.72))
            }

            Spacer()

            Button {
                showsFavoritesOnly.toggle()
            } label: {
                Label(
                    showsFavoritesOnly ? "Favorites only" : "Favorites",
                    systemImage: showsFavoritesOnly ? "heart.fill" : "heart"
                )
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(
                    showsFavoritesOnly
                        ? DesignTokens.Colors.tertiary
                        : DesignTokens.Colors.onSurfaceVariant
                )
                .padding(.horizontal, 13)
                .frame(height: 40)
                .background(DesignTokens.Colors.surfaceContainerLow)
                .clipShape(Capsule())
                .overlay {
                    Capsule()
                        .strokeBorder(
                            showsFavoritesOnly
                                ? DesignTokens.Colors.tertiary.opacity(0.38)
                                : DesignTokens.Colors.outlineVariant.opacity(0.5),
                            lineWidth: 0.8
                        )
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                showsFavoritesOnly ? "Show all templates" : "Show favorite templates"
            )
        }
    }
}

// MARK: - Template Cards

private struct ProfessionalTemplateCard: View {
    let template: ScreenshotTemplate
    let isFavorite: Bool
    let onTap: () -> Void
    let onFavorite: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(
                            LinearGradient(
                                colors: [
                                    accentColor.opacity(0.25),
                                    DesignTokens.Colors.surfaceContainerLowest
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .aspectRatio(0.73, contentMode: .fit)
                        .overlay {
                            TemplateThumbnailPreview(template: template)
                                .padding(9)
                        }

                    Label(
                        "\(template.pages.count)",
                        systemImage: "rectangle.stack"
                    )
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .background(DesignTokens.Colors.surfaceContainerHighest.opacity(0.9))
                    .clipShape(Capsule())
                    .padding(9)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(template.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .lineLimit(1)

                    Text(template.category)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(accentColor.opacity(0.95))

                    Text(template.supportedSizes)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant.opacity(0.72))
                        .lineLimit(1)
                }
            }
            .padding(10)
            .background(DesignTokens.Colors.surfaceContainerLow)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl))
            .overlay {
                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                    .strokeBorder(
                        DesignTokens.Colors.outlineVariant.opacity(0.58),
                        lineWidth: 0.8
                    )
            }
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Button(action: onFavorite) {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(
                        isFavorite
                            ? DesignTokens.Colors.tertiary
                            : DesignTokens.Colors.onBackground
                    )
                    .frame(width: 36, height: 36)
                    .background(DesignTokens.Colors.surfaceContainerHighest.opacity(0.88))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(15)
            .accessibilityLabel(
                isFavorite ? "Remove \(template.name) from favorites" : "Favorite \(template.name)"
            )
        }
    }

    private var accentColor: Color {
        Color(
            appHex: template.defaultPaletteHexes.first,
            fallback: 0x6C5CE7
        )
    }
}

/// Shows the template's real pages, so the gallery matches what opens in the editor.
private struct TemplateThumbnailPreview: View {
    let template: ScreenshotTemplate

    var body: some View {
        GeometryReader { geometry in
            let aspectRatio = CanvasPreset.iphone15Pro.aspectRatio
            let height = min(geometry.size.height, geometry.size.width / aspectRatio)
            let size = CGSize(width: height * aspectRatio, height: height)
            let backPages = template.pages.dropFirst().prefix(1)
            // Only fan the second page out where there is width left for it.
            let showsBackPage = geometry.size.width > size.width * 1.35

            ZStack {
                if showsBackPage {
                    ForEach(backPages) { page in
                        thumbnail(page, size: size)
                            .scaleEffect(0.86)
                            .rotationEffect(.degrees(7))
                            .offset(x: size.width * 0.34)
                    }
                }

                if let firstPage = template.pages.first {
                    thumbnail(firstPage, size: size)
                        .offset(x: showsBackPage && !backPages.isEmpty ? -size.width * 0.16 : 0)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    private func thumbnail(_ page: ScreenshotPage, size: CGSize) -> some View {
        let shape = RoundedRectangle(cornerRadius: size.width * 0.09, style: .continuous)
        return PageThumbnailView(page: page, preset: .iphone15Pro, size: size)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8) }
            .shadow(color: Color.black.opacity(0.3), radius: 6, y: 3)
    }
}

private struct TemplateEmptyState: View {
    let showsFavoritesOnly: Bool
    let onReset: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: showsFavoritesOnly ? "heart.slash" : "magnifyingglass")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(DesignTokens.Colors.primary)
                .frame(width: 58, height: 58)
                .background(DesignTokens.Colors.primaryContainer.opacity(0.18))
                .clipShape(RoundedRectangle(cornerRadius: 18))

            Text(showsFavoritesOnly ? "No favorite templates yet" : "No templates found")
                .font(DesignTokens.Typography.headlineSm)
                .foregroundStyle(DesignTokens.Colors.onBackground)

            Text("Clear the current filters to see the complete template library.")
                .font(DesignTokens.Typography.bodyMd)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                .multilineTextAlignment(.center)

            Button("Clear Filters", action: onReset)
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(DesignTokens.Colors.primary)
                .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 24)
        .background(DesignTokens.Colors.surfaceContainerLow)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                .strokeBorder(
                    DesignTokens.Colors.outlineVariant.opacity(0.5),
                    lineWidth: 0.8
                )
        }
    }
}

// MARK: - Visual Foundation

private struct TemplateDashboardBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    DesignTokens.Colors.surfaceContainerLowest,
                    DesignTokens.Colors.background
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    DesignTokens.Colors.primaryContainer.opacity(0.15),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 18,
                endRadius: 350
            )
        }
        .ignoresSafeArea()
    }
}

private struct TemplateLiquidGlassModifier: ViewModifier {
    let tint: Color
    let cornerRadius: CGFloat
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    .regular.tint(tint).interactive(interactive),
                    in: .rect(cornerRadius: cornerRadius)
                )
        } else {
            content.glassSurface(.regular, cornerRadius: cornerRadius)
        }
        #else
        content.glassSurface(.regular, cornerRadius: cornerRadius)
        #endif
    }
}

private extension View {
    func templateLiquidGlass(
        tint: Color,
        cornerRadius: CGFloat,
        interactive: Bool
    ) -> some View {
        modifier(
            TemplateLiquidGlassModifier(
                tint: tint,
                cornerRadius: cornerRadius,
                interactive: interactive
            )
        )
    }
}
