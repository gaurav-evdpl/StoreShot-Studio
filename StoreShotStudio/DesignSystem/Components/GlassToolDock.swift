import SwiftUI

// MARK: - Editor Tool Enum

public enum EditorTool: String, CaseIterable, Identifiable, Hashable {
    case templates = "Templates"
    case screenshot = "Screenshot"
    case device = "Device"
    case text = "Text"
    case elements = "Elements"
    case background = "Background"
    case layers = "Layers"
    case pages = "Pages"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .templates: return "paintpalette"
        case .screenshot: return "photo.badge.plus"
        case .device: return "iphone.gen3"
        case .text: return "textformat"
        case .elements: return "square.grid.2x2"
        case .background: return "circle.lefthalf.filled"
        case .layers: return "square.3.layers.3d"
        case .pages: return "rectangle.stack"
        }
    }
}

// MARK: - Editor Bottom Liquid Glass Tool Dock

public struct GlassToolDock: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding public var activeTool: EditorTool?
    public let selectedElement: CanvasElement?
    public let onToolSelected: (EditorTool) -> Void
    public let onEditSelection: () -> Void
    public let onDuplicateSelection: () -> Void
    public let onArrangeSelection: () -> Void
    public let onToggleSelectionLock: () -> Void
    public let onDeleteSelection: () -> Void

    private let primaryTools: [EditorTool] = [
        .screenshot,
        .device,
        .text,
        .background,
        .elements
    ]

    public init(
        activeTool: Binding<EditorTool?>,
        selectedElement: CanvasElement?,
        onToolSelected: @escaping (EditorTool) -> Void,
        onEditSelection: @escaping () -> Void,
        onDuplicateSelection: @escaping () -> Void,
        onArrangeSelection: @escaping () -> Void,
        onToggleSelectionLock: @escaping () -> Void,
        onDeleteSelection: @escaping () -> Void
    ) {
        self._activeTool = activeTool
        self.selectedElement = selectedElement
        self.onToolSelected = onToolSelected
        self.onEditSelection = onEditSelection
        self.onDuplicateSelection = onDuplicateSelection
        self.onArrangeSelection = onArrangeSelection
        self.onToggleSelectionLock = onToggleSelectionLock
        self.onDeleteSelection = onDeleteSelection
    }
    
    public var body: some View {
        Group {
            if let selectedElement {
                selectionDock(for: selectedElement)
            } else {
                creationDock
            }
        }
        .padding(4)
        .background(.ultraThinMaterial)
        .background(
            DesignTokens.Colors.surfaceContainerHigh.opacity(
                colorScheme == .light ? 0.96 : 0.72
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(DesignTokens.Colors.specular(0.1), lineWidth: 1)
        }
        .shadow(
            color: DesignTokens.dynamicShadow(darkAlpha: 0.3, lightAlpha: 0.11),
            radius: 12,
            x: 0,
            y: 6
        )
        .padding(.horizontal, DesignTokens.Spacing.sm)
        .padding(.bottom, 4)
    }

    private var creationDock: some View {
        HStack(spacing: 2) {
            ForEach(primaryTools) { tool in
                toolButton(tool)
            }

            Menu {
                Button {
                    select(.templates)
                } label: {
                    Label("Templates", systemImage: EditorTool.templates.iconName)
                }

                Button {
                    select(.layers)
                } label: {
                    Label("Layers", systemImage: EditorTool.layers.iconName)
                }

                Button {
                    select(.pages)
                } label: {
                    Label("Pages", systemImage: EditorTool.pages.iconName)
                }
            } label: {
                dockLabel(title: "More", iconName: "ellipsis")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More editor tools")
        }
        .frame(height: 52)
    }

    private func selectionDock(for element: CanvasElement) -> some View {
        HStack(spacing: 2) {
            contextButton(
                title: "Edit",
                iconName: editIcon(for: element),
                action: onEditSelection
            )
            contextButton(
                title: "Copy",
                iconName: "plus.square.on.square",
                action: onDuplicateSelection
            )
            contextButton(
                title: "Arrange",
                iconName: "square.3.layers.3d",
                action: onArrangeSelection
            )
            contextButton(
                title: element.isLocked ? "Unlock" : "Lock",
                iconName: element.isLocked ? "lock.open" : "lock",
                action: onToggleSelectionLock
            )
            contextButton(
                title: "Delete",
                iconName: "trash",
                role: .destructive,
                action: onDeleteSelection
            )
        }
        .frame(height: 52)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityLabel("Actions for \(element.name)")
    }

    private func toolButton(_ tool: EditorTool) -> some View {
        let isSelected = activeTool == tool

        return Button {
            select(tool)
        } label: {
            dockLabel(title: compactTitle(for: tool), iconName: tool.iconName)
                .foregroundStyle(
                    isSelected
                        ? DesignTokens.Colors.onPrimaryContainer
                        : DesignTokens.Colors.onSurfaceVariant
                )
                .background(
                    isSelected
                        ? DesignTokens.Colors.primaryContainer.opacity(0.88)
                        : Color.clear,
                    in: RoundedRectangle(cornerRadius: 14)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(compactTitle(for: tool))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func contextButton(
        title: String,
        iconName: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            dockLabel(title: title, iconName: iconName)
                .foregroundStyle(
                    role == .destructive
                        ? DesignTokens.Colors.error
                        : DesignTokens.Colors.onSurfaceVariant
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func dockLabel(title: String, iconName: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: iconName)
                .font(.system(size: 17, weight: .medium))

            Text(title)
                .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.68)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }

    private func select(_ tool: EditorTool) {
        withAnimation(.snappy) {
            if tool == .device {
                activeTool = nil
                onToolSelected(tool)
            } else if activeTool == tool {
                activeTool = nil
            } else {
                activeTool = tool
                onToolSelected(tool)
            }
        }
    }

    private func compactTitle(for tool: EditorTool) -> String {
        switch tool {
        case .elements: return "Elements"
        case .screenshot: return "Import"
        case .device: return "Frame"
        case .background: return "Background"
        default: return tool.rawValue
        }
    }

    private func editIcon(for element: CanvasElement) -> String {
        switch element.elementType {
        case .text: return "textformat"
        case .screenshot: return "photo"
        case .deviceFrame: return "iphone"
        default: return "slider.horizontal.3"
        }
    }
}
