import SwiftUI

// MARK: - Template Inspector View

/// Workable template preset layout selector for the active page/project
public struct TemplateInspectorView: View {
    @Binding public var project: StoreProject
    public var activePageIndex: Int
    public let onApplyTemplate: (ScreenshotTemplate) -> Void
    
    private let templates = BundledTemplates.all
    
    public init(
        project: Binding<StoreProject>,
        activePageIndex: Int,
        onApplyTemplate: @escaping (ScreenshotTemplate) -> Void
    ) {
        self._project = project
        self.activePageIndex = activePageIndex
        self.onApplyTemplate = onApplyTemplate
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
            HStack {
                Text("Choose Template Layout")
                    .font(DesignTokens.Typography.headlineSm)
                    .foregroundStyle(DesignTokens.Colors.onBackground)
                Spacer()
            }
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DesignTokens.Spacing.md) {
                    ForEach(templates) { template in
                        Button {
                            onApplyTemplate(template)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .bottomLeading) {
                                    RoundedRectangle(cornerRadius: DesignTokens.Radii.lg)
                                        .fill(DesignTokens.Colors.surfaceContainerLowest)
                                    
                                    if let firstPage = template.pages.first {
                                        ExportCanvasView(page: firstPage, preset: project.preset)
                                            .aspectRatio(project.preset.aspectRatio, contentMode: .fit)
                                            .padding(8)
                                            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.md))
                                    }
                                    
                                    Text(template.category)
                                        .font(DesignTokens.Typography.labelSm)
                                        .foregroundStyle(DesignTokens.Colors.onBackground)
                                        .padding(.vertical, 4)
                                        .padding(.horizontal, 8)
                                        .background(DesignTokens.Colors.surfaceContainerHighest.opacity(0.86))
                                        .clipShape(Capsule())
                                        .padding(8)
                                }
                                .frame(width: 118, height: 170)
                                .glassSurface(.regular, cornerRadius: DesignTokens.Radii.lg)
                                
                                Text(template.name)
                                    .font(DesignTokens.Typography.labelMd)
                                    .foregroundStyle(DesignTokens.Colors.onBackground)
                                    .frame(width: 118, alignment: .leading)
                                    .lineLimit(2)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
            
            Spacer()
        }
        .padding(DesignTokens.Spacing.lg)
    }
}
