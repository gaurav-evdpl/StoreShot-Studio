import SwiftUI

// MARK: - Pages Inspector View

/// Workable screenshot page manager list matching Stitch specifications
public struct PagesInspectorView: View {
    @Binding public var project: StoreProject
    @Binding public var activePageIndex: Int
    public let onMutation: () -> Void

    @State private var pageIDBeingRenamed: UUID?
    @State private var renameDraft = ""
    
    public init(
        project: Binding<StoreProject>,
        activePageIndex: Binding<Int>,
        onMutation: @escaping () -> Void
    ) {
        self._project = project
        self._activePageIndex = activePageIndex
        self.onMutation = onMutation
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            HStack {
                Text("Pages (\(project.pages.count))")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                
                Spacer()
                
                Button {
                    addStyledPage()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                        Text("Add Page")
                    }
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.primary)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .background(DesignTokens.Colors.primaryContainer.opacity(0.3))
                    .clipShape(Capsule())
                }
            }

            Text("Drag to reorder, or use the page menu to rename and organize your set.")
                .font(.system(size: 10, weight: .regular))
                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)

            List {
                ForEach(project.pages) { page in
                    if let index = project.pages.firstIndex(where: { $0.id == page.id }) {
                        pageRow(page, at: index)
                            .listRowInsets(
                                EdgeInsets(
                                    top: 4,
                                    leading: 0,
                                    bottom: 4,
                                    trailing: DesignTokens.Spacing.md
                                )
                            )
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
                .onMove(perform: movePages)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.editMode, .constant(.active))
            .environment(\.defaultMinListRowHeight, 1)
        }
        .padding(DesignTokens.Spacing.lg)
        .alert("Rename Page", isPresented: renameAlertIsPresented) {
            TextField("Page name", text: $renameDraft)
                .textInputAutocapitalization(.words)

            Button("Cancel", role: .cancel) {
                cancelRename()
            }

            Button("Rename") {
                commitRename()
            }
            .disabled(cleanedRenameDraft.isEmpty)
        } message: {
            Text("Choose a clear name that describes this screenshot. Up to 60 characters.")
        }
    }

    private func pageRow(_ page: ScreenshotPage, at index: Int) -> some View {
        let isSelected = activePageIndex == index

        return HStack(spacing: DesignTokens.Spacing.sm) {
            Button {
                withAnimation(.snappy) {
                    activePageIndex = index
                }
            } label: {
                PageThumbnailView(
                    page: page,
                    preset: project.preset,
                    size: CGSize(width: 36, height: 54)
                )
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(
                                isSelected
                                    ? DesignTokens.Colors.primary
                                    : DesignTokens.Colors.specular(0.1),
                                lineWidth: isSelected ? 2 : 1
                            )
                    }
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy) {
                    activePageIndex = index
                }
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(page.pageName)
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .lineLimit(1)

                    Text("Page \(index + 1)  •  \(page.elements.count) elements")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(DesignTokens.Colors.primary)
                    .accessibilityHidden(true)
            }

            Menu {
                Button {
                    beginRename(page)
                } label: {
                    Label("Rename", systemImage: "pencil")
                }

                Button {
                    movePage(from: index, to: index - 1)
                } label: {
                    Label("Move Earlier", systemImage: "arrow.up")
                }
                .disabled(index == 0)

                Button {
                    movePage(from: index, to: index + 1)
                } label: {
                    Label("Move Later", systemImage: "arrow.down")
                }
                .disabled(index >= project.pages.count - 1)

                Button {
                    duplicatePage(at: index)
                } label: {
                    Label("Duplicate", systemImage: "plus.square.on.square")
                }

                Button(role: .destructive) {
                    deletePage(at: index)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .disabled(project.pages.count <= 1)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    .frame(width: 34, height: 44)
            }
            .accessibilityLabel("Options for \(page.pageName)")
        }
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.vertical, 7)
        .background(
            isSelected
                ? DesignTokens.Colors.primaryContainer.opacity(0.16)
                : DesignTokens.Colors.surfaceContainerHigh.opacity(0.54),
            in: RoundedRectangle(cornerRadius: DesignTokens.Radii.lg)
        )
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radii.lg)
                .strokeBorder(
                    isSelected
                        ? DesignTokens.Colors.primary.opacity(0.46)
                        : DesignTokens.Colors.specular(0.06),
                    lineWidth: 1
                )
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(page.pageName), page \(index + 1)")
        .accessibilityAction(named: Text("Rename page")) {
            beginRename(page)
        }
    }

    private var renameAlertIsPresented: Binding<Bool> {
        Binding(
            get: { pageIDBeingRenamed != nil },
            set: { isPresented in
                if !isPresented {
                    cancelRename()
                }
            }
        )
    }

    private var cleanedRenameDraft: String {
        renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func beginRename(_ page: ScreenshotPage) {
        renameDraft = page.pageName
        pageIDBeingRenamed = page.id
    }

    private func cancelRename() {
        pageIDBeingRenamed = nil
        renameDraft = ""
    }

    private func commitRename() {
        guard let pageIDBeingRenamed,
              let pageIndex = project.pages.firstIndex(where: { $0.id == pageIDBeingRenamed })
        else {
            cancelRename()
            return
        }

        let newName = String(cleanedRenameDraft.prefix(60))
        guard !newName.isEmpty else { return }

        if project.pages[pageIndex].pageName != newName {
            onMutation()
            project.pages[pageIndex].pageName = newName
        }
        cancelRename()
    }

    private func addStyledPage() {
        onMutation()
        let source = project.pages.indices.contains(activePageIndex)
            ? project.pages[activePageIndex]
            : nil
        let newPage = ScreenshotPage(
            pageName: "Page \(project.pages.count + 1)",
            orderIndex: project.pages.count,
            background: source?.background ?? .defaultDark,
            elements: source?.elements.map { copiedElement($0, clearScreenshot: true) } ?? []
        )
        project.pages.append(newPage)
        activePageIndex = project.pages.count - 1
    }

    private func duplicatePage(at index: Int) {
        guard project.pages.indices.contains(index) else { return }
        onMutation()
        let source = project.pages[index]
        let duplicate = ScreenshotPage(
            pageName: "\(source.pageName) Copy",
            orderIndex: index + 1,
            background: source.background,
            elements: source.elements.map { copiedElement($0, clearScreenshot: false) }
        )
        project.pages.insert(duplicate, at: index + 1)
        normalizeOrder()
        activePageIndex = index + 1
    }

    private func deletePage(at index: Int) {
        guard project.pages.count > 1, project.pages.indices.contains(index) else { return }
        onMutation()
        project.pages.remove(at: index)
        normalizeOrder()
        activePageIndex = min(activePageIndex, project.pages.count - 1)
    }

    private func movePages(from offsets: IndexSet, to destination: Int) {
        guard !offsets.isEmpty else { return }
        onMutation()
        let activeID = project.pages.indices.contains(activePageIndex)
            ? project.pages[activePageIndex].id
            : nil

        withAnimation(.snappy) {
            project.pages.move(fromOffsets: offsets, toOffset: destination)
        }
        normalizeOrder()
        if let activeID,
           let updatedIndex = project.pages.firstIndex(where: { $0.id == activeID }) {
            activePageIndex = updatedIndex
        }
    }

    private func movePage(from sourceIndex: Int, to destinationIndex: Int) {
        guard project.pages.indices.contains(sourceIndex),
              project.pages.indices.contains(destinationIndex),
              sourceIndex != destinationIndex
        else {
            return
        }

        onMutation()
        let activeID = project.pages.indices.contains(activePageIndex)
            ? project.pages[activePageIndex].id
            : nil

        withAnimation(.snappy) {
            let moving = project.pages.remove(at: sourceIndex)
            project.pages.insert(moving, at: destinationIndex)
        }
        normalizeOrder()
        if let activeID,
           let updatedIndex = project.pages.firstIndex(where: { $0.id == activeID }) {
            activePageIndex = updatedIndex
        }
    }

    private func normalizeOrder() {
        for index in project.pages.indices {
            project.pages[index].orderIndex = index
        }
    }

    private func copiedElement(_ element: CanvasElement, clearScreenshot: Bool) -> CanvasElement {
        CanvasElement(
            name: clearScreenshot && element.elementType == .screenshot
                ? "Screenshot Placeholder"
                : element.name,
            elementType: element.elementType,
            normalizedCenterX: element.normalizedCenterX,
            normalizedCenterY: element.normalizedCenterY,
            normalizedWidth: element.normalizedWidth,
            normalizedHeight: element.normalizedHeight,
            rotationDegrees: element.rotationDegrees,
            opacity: element.opacity,
            zIndex: element.zIndex,
            isLocked: element.isLocked,
            isHidden: element.isHidden,
            isAspectRatioLocked: element.isAspectRatioLocked,
            showBackground: element.showBackground,
            imageRelativePath: clearScreenshot && element.elementType == .screenshot
                ? nil
                : element.imageRelativePath,
            textContent: element.textContent,
            subtextContent: element.subtextContent,
            tertiaryTextContent: element.tertiaryTextContent,
            textFontSize: element.textFontSize,
            textColorHex: element.textColorHex,
            textFontFamily: element.textFontFamily,
            cornerRadius: element.cornerRadius,
            shadowRadius: element.shadowRadius,
            deviceFrameModelRaw: element.deviceFrameModelRaw,
            frameStyleRaw: element.frameStyleRaw,
            frameOrientationRaw: element.frameOrientationRaw,
            iconName: element.iconName,
            shapeTypeRaw: element.shapeTypeRaw,
            cardTypeRaw: element.cardTypeRaw,
            fillColorHex: element.fillColorHex,
            decorationTypeRaw: element.decorationTypeRaw,
            chartTypeRaw: element.chartTypeRaw,
            uiComponentTypeRaw: element.uiComponentTypeRaw,
            badgeVariantRaw: element.badgeVariantRaw,
            placeholderStyleRaw: element.placeholderStyleRaw
        )
    }
}
