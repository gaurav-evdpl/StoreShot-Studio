import SwiftUI

private enum ExportPageSelectionMode: String, CaseIterable, Identifiable {
    case all
    case selected
    case current

    var id: String { rawValue }
}

private enum ExportScalePreset: String, CaseIterable, Identifiable {
    case one
    case two
    case three
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .one: return "1×"
        case .two: return "2×"
        case .three: return "3×"
        case .custom: return "Custom"
        }
    }

    var fixedMultiplier: CGFloat? {
        switch self {
        case .one: return 1
        case .two: return 2
        case .three: return 3
        case .custom: return nil
        }
    }
}

// MARK: - Export Settings View

/// Export configuration and page-selection screen based on the supplied Liquid Studio design.
public struct ExportSettingsView: View {
    @Environment(\.appEnvironment) private var env
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    public let project: StoreProject
    public let currentPageID: UUID?

    @State private var selectionMode: ExportPageSelectionMode = .all
    @State private var selectedPageIDs: Set<UUID>
    @State private var selectedFormat: RenderFormat
    @State private var selectedScalePreset: ExportScalePreset = .one
    @State private var customScale: CGFloat = 1.5
    @State private var transparentBackground = false
    @State private var numberFilesAutomatically = true
    @State private var isExporting = false
    @State private var exportResult: ExportBatchResult?
    @State private var isShowingExportCelebration = false
    @State private var exportErrorMessage: String?

    public init(project: StoreProject, currentPageID: UUID? = nil) {
        self.project = project
        self.currentPageID = currentPageID
            ?? project.pages.sorted(by: { $0.orderIndex < $1.orderIndex }).first?.id
        self._selectedPageIDs = State(initialValue: Set(project.pages.map(\.id)))

        let preference = UserDefaults.standard.string(
            forKey: AppPreferenceKeys.defaultExportFormat
        ) ?? "PNG"
        self._selectedFormat = State(
            initialValue: RenderFormat(preferenceValue: preference)
        )
    }

    private var orderedPages: [ScreenshotPage] {
        project.pages.sorted { $0.orderIndex < $1.orderIndex }
    }

    private var selectedPages: [ScreenshotPage] {
        orderedPages.filter { selectedPageIDs.contains($0.id) }
    }

    private var scaleMultiplier: CGFloat {
        selectedScalePreset.fixedMultiplier ?? customScale
    }

    private var outputWidth: Int {
        Int((CGFloat(project.preset.pixelWidth) * scaleMultiplier).rounded())
    }

    private var outputHeight: Int {
        Int((CGFloat(project.preset.pixelHeight) * scaleMultiplier).rounded())
    }

    private var canExport: Bool {
        !selectedPageIDs.isEmpty && !isExporting
    }

    private func handleDone() {
        env.router.returnToProjectsHome()
        dismiss()
    }

    public var body: some View {
        NavigationStack {
            Group {
                if let result = exportResult {
                    if isShowingExportCelebration {
                        ExportConfettiView {
                            withAnimation(.easeInOut(duration: 0.28)) {
                                isShowingExportCelebration = false
                            }
                        }
                        .transition(.opacity)
                    } else {
                        ExportSuccessView(result: result, onDone: handleDone)
                            .transition(.move(edge: .trailing))
                    }
                } else {
                    exportConfiguration
                }
            }
            .background(DesignTokens.Colors.background.ignoresSafeArea())
            .navigationTitle(exportResult == nil ? "Export" : "")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(
                exportResult == nil ? .visible : .hidden,
                for: .navigationBar
            )
            #endif
            .toolbar {
                if exportResult == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            dismiss()
                        }
                        .foregroundStyle(DesignTokens.Colors.primary)
                    }

                    ToolbarItem(placement: .confirmationAction) {
                        Button("Select All") {
                            selectAllPages()
                        }
                        .foregroundStyle(DesignTokens.Colors.primary)
                    }
                }
            }
            .alert(
                "Export Failed",
                isPresented: Binding(
                    get: { exportErrorMessage != nil },
                    set: { isPresented in
                        if !isPresented {
                            exportErrorMessage = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(exportErrorMessage ?? "Please try again.")
            }
        }
    }

    private var exportConfiguration: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                previewPagesSection
                pageSelectionPanel

                if horizontalSizeClass == .regular {
                    HStack(alignment: .top, spacing: DesignTokens.Spacing.md) {
                        formatPanel
                        dimensionsPanel
                    }
                } else {
                    VStack(spacing: DesignTokens.Spacing.md) {
                        formatPanel
                        dimensionsPanel
                    }
                }

                additionalOptionsPanel
            }
            .padding(.horizontal, DesignTokens.Spacing.md)
            .padding(.top, DesignTokens.Spacing.md)
            .padding(.bottom, DesignTokens.Spacing.xl)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            pinnedExportActionBar
        }
    }

    private var previewPagesSection: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Text("PREVIEW PAGES")
                .font(DesignTokens.Typography.labelSm)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                .tracking(1.1)
                .padding(.horizontal, 4)

            if orderedPages.isEmpty {
                ContentUnavailableView(
                    "No Pages",
                    systemImage: "rectangle.stack.badge.minus",
                    description: Text("Add a page to this project before exporting.")
                )
                .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: DesignTokens.Spacing.md) {
                        ForEach(Array(orderedPages.enumerated()), id: \.element.id) { index, page in
                            pageThumbnail(page: page, index: index)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func pageThumbnail(page: ScreenshotPage, index: Int) -> some View {
        let isSelected = selectedPageIDs.contains(page.id)
        let thumbnailHeight: CGFloat = 190
        let aspectRatio = CGFloat(project.preset.pixelWidth)
            / CGFloat(max(1, project.preset.pixelHeight))
        let thumbnailWidth = min(148, max(88, thumbnailHeight * aspectRatio))

        return Button {
            selectionMode = .selected
            if isSelected {
                selectedPageIDs.remove(page.id)
            } else {
                selectedPageIDs.insert(page.id)
            }
        } label: {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                ZStack(alignment: .topTrailing) {
                    PageThumbnailView(
                        page: page,
                        preset: project.preset,
                        size: CGSize(width: thumbnailWidth, height: thumbnailHeight)
                    )
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .allowsHitTesting(false)

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(
                                DesignTokens.Colors.onPrimaryContainer,
                                DesignTokens.Colors.primaryContainer
                            )
                            .padding(8)
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(
                            isSelected
                                ? DesignTokens.Colors.primary
                                : DesignTokens.Colors.outlineVariant,
                            lineWidth: isSelected ? 2 : 1
                        )
                }
                .opacity(isSelected ? 1 : 0.58)
                .appShadow(DesignTokens.Shadows.cardShadow)

                HStack(spacing: 5) {
                    Text("\(index + 1). \(page.pageName)")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(
                            isSelected
                                ? DesignTokens.Colors.onBackground
                                : DesignTokens.Colors.onSurfaceVariant
                        )
                        .lineLimit(1)

                    Spacer(minLength: 2)

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 14))
                        .foregroundStyle(
                            isSelected
                                ? DesignTokens.Colors.primary
                                : DesignTokens.Colors.outline
                        )
                }
            }
            .frame(width: thumbnailWidth)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(page.pageName), page \(index + 1)")
        .accessibilityValue(isSelected ? "Selected for export" : "Not selected")
    }

    private var pageSelectionPanel: some View {
        exportPanel {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                HStack {
                    Text("Pages to Export")
                        .font(DesignTokens.Typography.headlineSm)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    Spacer()
                    Text("\(selectedPageIDs.count) of \(orderedPages.count)")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.primary)
                }

                HStack(spacing: 4) {
                    selectionModeButton(
                        mode: .all,
                        title: "All (\(orderedPages.count))"
                    )
                    selectionModeButton(
                        mode: .selected,
                        title: "Selected (\(selectedPageIDs.count))"
                    )
                    selectionModeButton(mode: .current, title: "Current")
                }
                .padding(4)
                .background(DesignTokens.Colors.surfaceContainerHighest.opacity(0.5))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(DesignTokens.Colors.specular(0.06), lineWidth: 1)
                }
            }
        }
    }

    private func selectionModeButton(
        mode: ExportPageSelectionMode,
        title: String
    ) -> some View {
        Button {
            selectionMode = mode
            switch mode {
            case .all:
                selectAllPages()
            case .selected:
                break
            case .current:
                selectCurrentPage()
            }
        } label: {
            Text(title)
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(
                    selectionMode == mode
                        ? DesignTokens.Colors.primary
                        : DesignTokens.Colors.onSurfaceVariant
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    selectionMode == mode
                        ? DesignTokens.Colors.surfaceBright.opacity(0.75)
                        : Color.clear
                )
                .clipShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
    }

    private var formatPanel: some View {
        exportPanel {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                panelTitle("Format", icon: "photo")

                formatOption(
                    .png,
                    title: "PNG",
                    subtitle: "Best quality, transparency support"
                )
                formatOption(
                    .jpeg,
                    title: "JPEG",
                    subtitle: "Smaller file size"
                )

                Text("Each image is compressed to 5 MB or less.")
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func formatOption(
        _ format: RenderFormat,
        title: String,
        subtitle: String
    ) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) {
                selectedFormat = format
                if format == .jpeg {
                    transparentBackground = false
                }
            }
        } label: {
            HStack(spacing: DesignTokens.Spacing.sm) {
                Image(systemName: selectedFormat == format ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(
                        selectedFormat == format
                            ? DesignTokens.Colors.primary
                            : DesignTokens.Colors.outline
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(DesignTokens.Typography.bodyMd)
                        .foregroundStyle(
                            selectedFormat == format
                                ? DesignTokens.Colors.primary
                                : DesignTokens.Colors.onBackground
                        )
                    Text(subtitle)
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }
                Spacer()
            }
            .padding(12)
            .background(
                selectedFormat == format
                    ? DesignTokens.Colors.primary.opacity(0.07)
                    : Color.clear
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        selectedFormat == format
                            ? DesignTokens.Colors.primary.opacity(0.5)
                            : DesignTokens.Colors.specular(0.06),
                        lineWidth: 1
                    )
            }
        }
        .buttonStyle(.plain)
    }

    private var dimensionsPanel: some View {
        exportPanel {
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                panelTitle("Dimensions", icon: "aspectratio")

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8)
                    ],
                    spacing: 8
                ) {
                    ForEach(ExportScalePreset.allCases) { preset in
                        Button {
                            withAnimation(.snappy(duration: 0.2)) {
                                selectedScalePreset = preset
                            }
                        } label: {
                            Text(preset.title)
                                .font(DesignTokens.Typography.labelMd)
                                .foregroundStyle(
                                    selectedScalePreset == preset
                                        ? DesignTokens.Colors.primary
                                        : DesignTokens.Colors.onBackground
                                )
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    selectedScalePreset == preset
                                        ? DesignTokens.Colors.primary.opacity(0.1)
                                        : Color.clear
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 9))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 9)
                                        .strokeBorder(
                                            selectedScalePreset == preset
                                                ? DesignTokens.Colors.primary
                                                : DesignTokens.Colors.specular(0.08),
                                            lineWidth: 1
                                        )
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }

                if selectedScalePreset == .custom {
                    VStack(spacing: 4) {
                        Slider(value: $customScale, in: 0.5...4, step: 0.25)
                            .tint(DesignTokens.Colors.primary)
                        Text(String(format: "%.2f×", customScale))
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.primary)
                    }
                }

                Divider().background(DesignTokens.Colors.specular(0.08))

                HStack {
                    Text("Output Size")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Text("\(outputWidth) × \(outputHeight)")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var additionalOptionsPanel: some View {
        exportPanel {
            VStack(spacing: 0) {
                Toggle(isOn: $transparentBackground) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Transparent Background")
                            .font(DesignTokens.Typography.bodyMd)
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                        Text(
                            selectedFormat == .png
                                ? "Remove the canvas background"
                                : "Available for PNG exports"
                        )
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    }
                }
                .tint(DesignTokens.Colors.primaryAction)
                .disabled(selectedFormat != .png)
                .padding(.vertical, 8)

                Divider().background(DesignTokens.Colors.specular(0.08))

                Toggle(isOn: $numberFilesAutomatically) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Number files automatically")
                            .font(DesignTokens.Typography.bodyMd)
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                        Text("Example: 01_Home.png, 02_Stats.png")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    }
                }
                .tint(DesignTokens.Colors.primaryAction)
                .padding(.vertical, 8)
            }
        }
    }

    private var exportActionPanel: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            HStack(spacing: 6) {
                Image(
                    systemName: selectedPageIDs.isEmpty
                        ? "exclamationmark.triangle.fill"
                        : "checkmark.seal.fill"
                )
                .foregroundStyle(
                    selectedPageIDs.isEmpty
                        ? DesignTokens.Colors.error
                        : DesignTokens.Colors.secondary
                )

                Text(
                    selectedPageIDs.isEmpty
                        ? "Select at least one page to export"
                        : "Ready to export \(selectedPageIDs.count) \(selectedPageIDs.count == 1 ? "page" : "pages")"
                )
                .font(DesignTokens.Typography.labelMd)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityIdentifier("export-ready-status")

            Button {
                exportSelectedPages()
            } label: {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    if isExporting {
                        ProgressView()
                            .tint(DesignTokens.Colors.onPrimaryContainer)
                    } else {
                        Image(systemName: "square.and.arrow.down")
                        Text("Export Selection")
                            .font(DesignTokens.Typography.headlineSm)
                    }
                }
                .foregroundStyle(DesignTokens.Colors.onPrimaryContainer)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 54)
                .background(
                    RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                        .fill(
                            canExport
                                ? DesignTokens.Colors.primaryContainer
                                : DesignTokens.Colors.surfaceContainerHighest
                        )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                        .strokeBorder(
                            canExport
                                ? DesignTokens.Colors.specular(0.24)
                                : DesignTokens.Colors.outlineVariant,
                            lineWidth: 1
                        )
                }
                .clipShape(
                    RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                )
                .shadow(
                    color: canExport
                        ? DesignTokens.Colors.primaryContainer.opacity(0.4)
                        : Color.clear,
                    radius: 12,
                    y: 5
                )
            }
            .buttonStyle(.plain)
            .disabled(!canExport)
            .accessibilityIdentifier("export-selection-button")
        }
        .padding(DesignTokens.Spacing.gutter)
    }

    private var pinnedExportActionBar: some View {
        exportActionPanel
            .glassSurface(.prominent, cornerRadius: DesignTokens.Radii.xl2)
            .appShadow(DesignTokens.Shadows.floatingDockShadow)
            .padding(.horizontal, DesignTokens.Spacing.gutter)
            .padding(.top, DesignTokens.Spacing.xs)
            #if os(iOS)
            .offset(y: 20)
            #else
            .padding(.bottom, DesignTokens.Spacing.xs)
            #endif
    }

    private func panelTitle(_ title: String, icon: String) -> some View {
        HStack {
            Text(title)
                .font(DesignTokens.Typography.headlineSm)
                .foregroundStyle(DesignTokens.Colors.onBackground)
            Spacer()
            Image(systemName: icon)
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
        }
    }

    private func exportPanel<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .padding(DesignTokens.Spacing.md)
            .background(DesignTokens.Colors.surfaceContainerLow.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2))
            .overlay {
                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                DesignTokens.Colors.specular(0.16),
                                DesignTokens.Colors.specular(0.04)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            }
            .appShadow(DesignTokens.Shadows.cardShadow)
    }

    private func selectAllPages() {
        selectionMode = .all
        selectedPageIDs = Set(orderedPages.map(\.id))
    }

    private func selectCurrentPage() {
        guard let currentPageID else {
            selectedPageIDs = []
            return
        }
        selectedPageIDs = [currentPageID]
    }

    private func exportSelectedPages() {
        guard canExport else { return }

        isExporting = true
        exportErrorMessage = nil
        var projectSnapshot = project
        projectSnapshot.updatedDate = Date()
        env.updateProject(projectSnapshot)

        Task {
            do {
                let result = try await MultiPageExporter().exportProject(
                    projectSnapshot,
                    format: selectedFormat,
                    scaleMultiplier: scaleMultiplier,
                    pageIDs: selectedPageIDs,
                    transparentBackground: transparentBackground,
                    numberFilesAutomatically: numberFilesAutomatically
                )

                env.persistProject(projectSnapshot)
                isExporting = false
                withAnimation(.snappy(duration: 0.28)) {
                    exportResult = result
                    isShowingExportCelebration = true
                }
            } catch is CancellationError {
                isExporting = false
            } catch {
                isExporting = false
                exportErrorMessage = error.localizedDescription
            }
        }
    }
}
