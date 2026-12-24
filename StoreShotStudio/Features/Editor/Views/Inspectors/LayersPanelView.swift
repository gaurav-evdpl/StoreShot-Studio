import SwiftUI

enum LayerStacking {
    static func topFirst(_ elements: [CanvasElement]) -> [CanvasElement] {
        elements.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.zIndex == rhs.element.zIndex {
                    return lhs.offset > rhs.offset
                }
                return lhs.element.zIndex > rhs.element.zIndex
            }
            .map(\.element)
    }

    static func movingTopFirst(
        _ elements: [CanvasElement],
        from offsets: IndexSet,
        to destination: Int
    ) -> [CanvasElement] {
        var reordered = topFirst(elements)
        reordered.move(fromOffsets: offsets, toOffset: destination)

        var bottomFirst = Array(reordered.reversed())
        for index in bottomFirst.indices {
            bottomFirst[index].zIndex = index
        }
        return bottomFirst
    }

    static func normalized(_ elements: [CanvasElement]) -> [CanvasElement] {
        var bottomFirst = Array(topFirst(elements).reversed())
        for index in bottomFirst.indices {
            bottomFirst[index].zIndex = index
        }
        return bottomFirst
    }

    static func nextTopIndex(in elements: [CanvasElement]) -> Int {
        (elements.map(\.zIndex).max() ?? -1) + 1
    }
}

// MARK: - Layers Panel View

/// Layers inspector panel matching Stitch export 03_layers_panel.html with Drag-to-Reorder support
public struct LayersPanelView: View {
    @Binding public var page: ScreenshotPage
    @Binding public var selectedElementId: UUID?
    public let onMutation: () -> Void
    
    public init(
        page: Binding<ScreenshotPage>,
        selectedElementId: Binding<UUID?>,
        onMutation: @escaping () -> Void
    ) {
        self._page = page
        self._selectedElementId = selectedElementId
        self.onMutation = onMutation
    }
    
    private var sortedElements: [CanvasElement] {
        LayerStacking.topFirst(page.elements)
    }
    
    private func moveLayers(from offsets: IndexSet, to destination: Int) {
        page.elements = LayerStacking.movingTopFirst(
            page.elements,
            from: offsets,
            to: destination
        )
        onMutation()
    }

    private func addLayer(
        name: String,
        type: ElementType,
        width: Double,
        height: Double,
        text: String? = nil,
        iconName: String? = nil,
        shapeTypeRaw: String? = nil,
        cardTypeRaw: String? = nil
    ) {
        let newElement = CanvasElement(
            name: name,
            elementType: type,
            normalizedCenterX: 0.5,
            normalizedCenterY: 0.4,
            normalizedWidth: width,
            normalizedHeight: height,
            zIndex: LayerStacking.nextTopIndex(in: page.elements),
            isAspectRatioLocked: type == .icon || type == .shape,
            textContent: text,
            iconName: iconName,
            shapeTypeRaw: shapeTypeRaw,
            cardTypeRaw: cardTypeRaw,
            fillColorHex: "#6c5ce7"
        )
        page.elements.append(newElement)
        selectedElementId = newElement.id
        onMutation()
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
            HStack {
                Text("Layers")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundStyle(DesignTokens.Colors.onBackground)

                Spacer()

                Menu {
                    Button {
                        addLayer(
                            name: "Text Headline",
                            type: .text,
                            width: 0.72,
                            height: 0.12,
                            text: "New Text"
                        )
                    } label: {
                        Label("Text", systemImage: "textformat")
                    }
                    Button {
                        addLayer(
                            name: "Card",
                            type: .card,
                            width: 0.72,
                            height: 0.24,
                            cardTypeRaw: "gradient_card"
                        )
                    } label: {
                        Label("Card", systemImage: "rectangle.on.rectangle")
                    }
                    Button {
                        addLayer(
                            name: "Shape",
                            type: .shape,
                            width: 0.28,
                            height: 0.14,
                            shapeTypeRaw: "rounded_rectangle"
                        )
                    } label: {
                        Label("Shape", systemImage: "square.on.circle")
                    }
                    Button {
                        addLayer(
                            name: "Icon",
                            type: .icon,
                            width: 0.14,
                            height: 0.07,
                            iconName: "star.fill"
                        )
                    } label: {
                        Label("Icon", systemImage: "star.fill")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                        Text("Add Layer")
                    }
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundStyle(DesignTokens.Colors.primary)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .background(DesignTokens.Colors.primaryContainer.opacity(0.3))
                    .clipShape(Capsule())
                }
            }

            // Reorderable Layer List
            List {
                ForEach(sortedElements) { element in
                    let isSelected = (selectedElementId == element.id)

                    LayerRowItem(
                        element: element,
                        isSelected: isSelected,
                        onSelect: {
                            withAnimation {
                                selectedElementId = element.id
                            }
                        },
                        onToggleVisibility: {
                            if let idx = page.elements.firstIndex(where: { $0.id == element.id }) {
                                page.elements[idx].isHidden.toggle()
                                onMutation()
                            }
                        },
                        onToggleLock: {
                            if let idx = page.elements.firstIndex(where: { $0.id == element.id }) {
                                page.elements[idx].isLocked.toggle()
                                onMutation()
                            }
                        },
                        onDuplicate: {
                            if let idx = page.elements.firstIndex(where: { $0.id == element.id }) {
                                var dup = page.elements[idx]
                                dup = CanvasElement(
                                    id: UUID(),
                                    name: "\(dup.name) Copy",
                                    elementType: dup.elementType,
                                    normalizedCenterX: min(0.9, dup.normalizedCenterX + 0.05),
                                    normalizedCenterY: min(0.9, dup.normalizedCenterY + 0.05),
                                    normalizedWidth: dup.normalizedWidth,
                                    normalizedHeight: dup.normalizedHeight,
                                    rotationDegrees: dup.rotationDegrees,
                                    opacity: dup.opacity,
                                    zIndex: LayerStacking.nextTopIndex(in: page.elements),
                                    isLocked: dup.isLocked,
                                    isHidden: dup.isHidden,
                                    isAspectRatioLocked: dup.isAspectRatioLocked,
                                    showBackground: dup.showBackground,
                                    imageRelativePath: dup.imageRelativePath,
                                    textContent: dup.textContent,
                                    subtextContent: dup.subtextContent,
                                    tertiaryTextContent: dup.tertiaryTextContent,
                                    textFontSize: dup.textFontSize,
                                    textColorHex: dup.textColorHex,
                                    textFontFamily: dup.textFontFamily,
                                    cornerRadius: dup.cornerRadius,
                                    shadowRadius: dup.shadowRadius,
                                    deviceFrameModelRaw: dup.deviceFrameModelRaw,
                                    frameStyleRaw: dup.frameStyleRaw,
                                    frameOrientationRaw: dup.frameOrientationRaw,
                                    iconName: dup.iconName,
                                    shapeTypeRaw: dup.shapeTypeRaw,
                                    cardTypeRaw: dup.cardTypeRaw,
                                    fillColorHex: dup.fillColorHex,
                                    decorationTypeRaw: dup.decorationTypeRaw,
                                    chartTypeRaw: dup.chartTypeRaw,
                                    uiComponentTypeRaw: dup.uiComponentTypeRaw,
                                    badgeVariantRaw: dup.badgeVariantRaw,
                                    placeholderStyleRaw: dup.placeholderStyleRaw
                                )
                                page.elements.append(dup)
                                selectedElementId = dup.id
                                onMutation()
                            }
                        },
                        onDelete: {
                            page.elements.removeAll(where: { $0.id == element.id })
                            page.elements = LayerStacking.normalized(page.elements)
                            if selectedElementId == element.id {
                                selectedElementId = nil
                            }
                            onMutation()
                        }
                    )
                    .listRowBackground(Color.clear)
                    .listRowInsets(
                        EdgeInsets(
                            top: 4,
                            leading: 0,
                            bottom: 4,
                            trailing: DesignTokens.Spacing.md
                        )
                    )
                    .listRowSeparator(.hidden)
                }
                .onMove(perform: moveLayers)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            #if os(iOS)
            .environment(\.editMode, .constant(.active))
            #endif

            // Selected Layer Opacity Control
            if let selectedId = selectedElementId,
               let elemIndex = page.elements.firstIndex(where: { $0.id == selectedId }) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Opacity")
                            .font(DesignTokens.Typography.labelMd)
                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        Spacer()
                        Text("\(Int(page.elements[elemIndex].opacity * 100))%")
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.primary)
                    }

                    Slider(
                        value: Binding(
                            get: { page.elements[elemIndex].opacity },
                            set: {
                                page.elements[elemIndex].opacity = $0
                                onMutation()
                            }
                        ),
                        in: 0...1.0,
                        step: 0.05
                    )
                    .tint(DesignTokens.Colors.primary)
                }
                .padding(.top, 4)
            }
        }
        .padding(DesignTokens.Spacing.lg)
        .modifier(LayerGlassContainerModifier())
    }
}

// MARK: - Layer Glass Styling

private struct LayerGlassContainerModifier: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            GlassEffectContainer(spacing: DesignTokens.Spacing.xs) {
                content
            }
        } else {
            content
        }
    }
}

// MARK: - Layer Row Item

private struct LayerRowItem: View {
    let element: CanvasElement
    let isSelected: Bool
    let onSelect: () -> Void
    let onToggleVisibility: () -> Void
    let onToggleLock: () -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void
    
    var iconName: String {
        switch element.elementType {
        case .screenshot: return "photo"
        case .text: return "text.alignleft"
        case .deviceFrame: return "iphone"
        case .badge: return "star.fill"
        case .card: return "square.fill.on.square.fill"
        default: return "square"
        }
    }
    
    var body: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Button(action: onToggleVisibility) {
                Image(systemName: element.isHidden ? "eye.slash" : "eye")
                    .foregroundStyle(element.isHidden ? DesignTokens.Colors.onSurfaceVariant.opacity(0.4) : DesignTokens.Colors.onSurfaceVariant)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(element.isHidden ? "Show \(element.name)" : "Hide \(element.name)")
            
            Button(action: onToggleLock) {
                Image(systemName: element.isLocked ? "lock.fill" : "lock.open")
                    .foregroundStyle(element.isLocked ? DesignTokens.Colors.tertiary : DesignTokens.Colors.onSurfaceVariant)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(element.isLocked ? "Unlock \(element.name)" : "Lock \(element.name)")
            
            Button(action: onSelect) {
                HStack(spacing: DesignTokens.Spacing.xs) {
                    Image(systemName: iconName)
                        .foregroundStyle(isSelected ? DesignTokens.Colors.primary : DesignTokens.Colors.onSurfaceVariant)
                    
                    Text(element.name)
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .lineLimit(1)
                    
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Select \(element.name)")
            
            Button(action: onDuplicate) {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 14))
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Duplicate \(element.name)")
            
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 14))
                    .foregroundStyle(DesignTokens.Colors.error.opacity(0.8))
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete \(element.name)")
        }
        .padding(.vertical, DesignTokens.Spacing.xs)
        .padding(.leading, DesignTokens.Spacing.xs)
        .modifier(LayerRowGlassModifier(isSelected: isSelected))
    }
}

private struct LayerRowGlassModifier: ViewModifier {
    let isSelected: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            content.glassEffect(
                isSelected
                    ? .regular
                        .tint(DesignTokens.Colors.primaryContainer.opacity(0.42))
                        .interactive()
                    : .regular
                        .tint(DesignTokens.Colors.surfaceContainer.opacity(0.12))
                        .interactive(),
                in: .rect(cornerRadius: DesignTokens.Radii.lg)
            )
        } else {
            content.glassSurface(
                isSelected ? .prominent : .regular,
                cornerRadius: DesignTokens.Radii.lg
            )
        }
    }
}
