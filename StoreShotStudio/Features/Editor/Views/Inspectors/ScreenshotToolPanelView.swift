import SwiftUI
import PhotosUI

// MARK: - Screenshot Tool Panel View

/// Screenshot inspector matching Stitch export 07_screenshot_tool_panel.html
public struct ScreenshotToolPanelView: View {
    @Binding public var element: CanvasElement
    public let onMutation: () -> Void
    
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    
    public init(element: Binding<CanvasElement>, onMutation: @escaping () -> Void) {
        self._element = element
        self.onMutation = onMutation
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
            Text("Screenshot")
                .font(DesignTokens.Typography.headlineSm)
                .foregroundStyle(DesignTokens.Colors.onBackground)
            
            // Action Tools Bar
            HStack(spacing: DesignTokens.Spacing.sm) {
                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack(spacing: 4) {
                        Image(systemName: "photo.on.rectangle")
                        Text("Replace Image")
                    }
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 14)
                    .background(DesignTokens.Colors.primaryContainer)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .onChange(of: selectedPhotoItem) { _, item in
                    guard let item = item else { return }
                    Task {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            let fileStore = ProjectFileStore()
                            let filename = "replaced_\(Int(Date().timeIntervalSince1970)).png"
                            let targetURL = fileStore.baseDocumentsDirectory.appendingPathComponent("working/\(filename)")
                            try? FileManager.default.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                            try? data.write(to: targetURL, options: .atomic)
                            let relative = fileStore.relativePath(for: targetURL)
                            await MainActor.run {
                                element.imageRelativePath = relative
                                onMutation()
                            }
                        }
                    }
                }
                
                Button {
                    element.normalizedWidth = 0.8
                    element.normalizedHeight = 0.7
                    onMutation()
                } label: {
                    Text("Fill")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(DesignTokens.Colors.surfaceContainerHighest)
                        .clipShape(Capsule())
                }
                
                Button {
                    element.normalizedWidth = 0.65
                    element.normalizedHeight = 0.55
                    onMutation()
                } label: {
                    Text("Fit")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(DesignTokens.Colors.surfaceContainerHighest)
                        .clipShape(Capsule())
                }
            }
            
            // Corner Radius Control
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Corner Radius")
                        .font(DesignTokens.Typography.labelMd)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Text("\(Int(element.cornerRadius ?? 20)) pt")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundStyle(DesignTokens.Colors.primary)
                }
                
                Slider(
                    value: Binding(
                        get: { element.cornerRadius ?? 20 },
                        set: {
                            element.cornerRadius = $0
                            onMutation()
                        }
                    ),
                    in: 0...40,
                    step: 1
                )
                .tint(DesignTokens.Colors.primary)
            }
            
            // Opacity Control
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
            
            // Lock Aspect Ratio Toggle
            Toggle(isOn: Binding(
                get: { element.isAspectRatioLocked },
                set: {
                    element.isAspectRatioLocked = $0
                    onMutation()
                }
            )) {
                Text("Lock Aspect Ratio")
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundStyle(DesignTokens.Colors.onBackground)
            }
            .tint(DesignTokens.Colors.primary)
            
            Spacer()
        }
        .padding(DesignTokens.Spacing.lg)
    }
}
