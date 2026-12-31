import SwiftUI

// MARK: - Template Preview View

public struct TemplatePreviewView: View {
    @Environment(\.appEnvironment) private var env
    public let template: ScreenshotTemplate
    
    @State private var selectedPageIndex = 0
    @State private var isFavorite = false
    @State private var projectCreationError: String?
    
    public init(template: ScreenshotTemplate) {
        self.template = template
    }
    
    public var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.Colors.background
                    .ignoresSafeArea()
                
                GeometryReader { geometry in
                    // Follows the sheet, so pulling it up to full height enlarges the artwork too.
                    let pageHeight = min(max(geometry.size.height * 0.68, 380), 760)
                    let pageSize = CGSize(
                        width: pageHeight * CanvasPreset.iphone15Pro.aspectRatio,
                        height: pageHeight
                    )

                    ScrollView {
                        VStack(spacing: DesignTokens.Spacing.lg) {
                            // Horizontally Swipeable Page Cards Carousel
                            TabView(selection: $selectedPageIndex) {
                                ForEach(Array(template.pages.enumerated()), id: \.offset) { index, page in
                                    VStack(spacing: DesignTokens.Spacing.sm) {
                                        ExportCanvasView(page: page, preset: .iphone15Pro)
                                            .frame(width: pageSize.width, height: pageSize.height)
                                            .clipShape(
                                                RoundedRectangle(
                                                    cornerRadius: DesignTokens.Radii.xl2,
                                                    style: .continuous
                                                )
                                            )
                                            .overlay {
                                                RoundedRectangle(
                                                    cornerRadius: DesignTokens.Radii.xl2,
                                                    style: .continuous
                                                )
                                                .strokeBorder(DesignTokens.Colors.specular(0.16), lineWidth: 1)
                                            }
                                            .appShadow(DesignTokens.Shadows.cardShadow)

                                        Text("\(page.pageName)  •  \(index + 1) of \(template.pages.count)")
                                            .font(DesignTokens.Typography.labelMd)
                                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                    }
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                                    .padding(.top, DesignTokens.Spacing.md)
                                    .tag(index)
                                }
                            }
                        #if os(iOS)
                            .tabViewStyle(.page(indexDisplayMode: template.pages.count > 1 ? .always : .never))
                        #endif
                            // Room for the caption and the page dots under the artwork.
                            .frame(height: pageSize.height + 86)

                            // Metadata & Category Panel
                            VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(template.name)
                                            .font(DesignTokens.Typography.headlineMd)
                                            .foregroundStyle(DesignTokens.Colors.onBackground)
                                    
                                        Text("\(template.category) • \(template.supportedSizes)")
                                            .font(DesignTokens.Typography.bodyMd)
                                            .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                    }
                                
                                    Spacer()
                                
                                    Button {
                                        isFavorite.toggle()
                                    } label: {
                                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                                            .font(.system(size: 24))
                                            .foregroundStyle(isFavorite ? DesignTokens.Colors.tertiary : DesignTokens.Colors.onSurfaceVariant)
                                    }
                                }
                            
                                // Palette Swatches
                                VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                                    Text("Default Palette")
                                        .font(DesignTokens.Typography.labelSm)
                                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                
                                    HStack(spacing: DesignTokens.Spacing.sm) {
                                        ForEach(template.defaultPaletteHexes, id: \.self) { hex in
                                            Circle()
                                                .fill(Color(appHex: hex, fallback: 0x6C5CE7))
                                                .frame(width: 28, height: 28)
                                                .overlay(
                                                    Circle()
                                                        .strokeBorder(DesignTokens.Colors.specular(0.2), lineWidth: 1)
                                                )
                                        }
                                    }
                                }
                            }
                            .padding(DesignTokens.Spacing.lg)
                            .glassSurface(.regular, cornerRadius: DesignTokens.Radii.xl)
                            .padding(.horizontal, DesignTokens.Spacing.lg)
                        
                            // Bottom CTA
                            Button {
                                let repo = TemplateRepository()
                                let projectName = env.availableProjectName(
                                    for: "\(template.name) Set"
                                )
                                let project = repo.createProject(
                                    from: template,
                                    projectName: projectName,
                                    preset: .iphone15Pro
                                )
                                guard env.addProject(project) else {
                                    projectCreationError = "A project named “\(project.name)” already exists."
                                    return
                                }
                                env.router.dismissSheet()
                                env.router.openEditor(for: project)
                            } label: {
                                HStack {
                                    Text("Use This Template")
                                        .font(DesignTokens.Typography.headlineSm)
                                    Image(systemName: "arrow.right")
                                }
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(DesignTokens.Colors.primaryContainer)
                                .clipShape(Capsule())
                                .appShadow(DesignTokens.Shadows.cardShadow)
                            }
                            .padding(.horizontal, DesignTokens.Spacing.lg)
                            .padding(.bottom, DesignTokens.Spacing.xl)
                        }
                    }
                }
            }
            .navigationTitle(template.name)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        env.router.dismissSheet()
                    }
                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                }
            }
            .alert(
                "Project Already Exists",
                isPresented: Binding(
                    get: { projectCreationError != nil },
                    set: { isPresented in
                        if !isPresented {
                            projectCreationError = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(projectCreationError ?? "Choose a different project name.")
            }
        }
    }
}
