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
                
                ScrollView {
                    VStack(spacing: DesignTokens.Spacing.lg) {
                        // Horizontally Swipeable Page Cards Carousel
                        TabView(selection: $selectedPageIndex) {
                            ForEach(Array(template.pages.enumerated()), id: \.offset) { index, page in
                                ZStack {
                                    RoundedRectangle(cornerRadius: DesignTokens.Radii.xl2)
                                        .fill(DesignTokens.Colors.surfaceContainerLowest)
                                        .glassSurface(.regular, cornerRadius: DesignTokens.Radii.xl2)
                                        .appShadow(DesignTokens.Shadows.canvasShadow)
                                        .overlay(
                                            ExportCanvasView(page: page, preset: .iphone15Pro)
                                                .aspectRatio(CanvasPreset.iphone15Pro.aspectRatio, contentMode: .fit)
                                                .frame(width: 238, height: 430)
                                                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl))
                                        )
                                        .overlay(
                                            VStack {
                                                Spacer()
                                                HStack {
                                                    VStack(alignment: .leading, spacing: 2) {
                                                        Text(page.pageName)
                                                            .font(DesignTokens.Typography.labelMd)
                                                            .foregroundColor(DesignTokens.Colors.onBackground)
                                                        Text("Page \(index + 1) of \(template.pages.count)")
                                                            .font(DesignTokens.Typography.labelSm)
                                                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                                                    }
                                                    Spacer()
                                                }
                                                .padding(10)
                                                .background(DesignTokens.Colors.surfaceContainerHighest.opacity(0.82))
                                                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.lg))
                                                .padding(DesignTokens.Spacing.md)
                                            }
                                        )
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 460)
                                .tag(index)
                                .padding(.horizontal, DesignTokens.Spacing.lg)
                            }
                        }
                        #if os(iOS)
                        .tabViewStyle(.page(indexDisplayMode: .always))
                        #endif
                        .frame(height: 480)
                        
                        // Metadata & Category Panel
                        VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(template.name)
                                        .font(DesignTokens.Typography.headlineMd)
                                        .foregroundColor(DesignTokens.Colors.onBackground)
                                    
                                    Text("\(template.category) • \(template.supportedSizes)")
                                        .font(DesignTokens.Typography.bodyMd)
                                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                                }
                                
                                Spacer()
                                
                                Button {
                                    isFavorite.toggle()
                                } label: {
                                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                                        .font(.system(size: 24))
                                        .foregroundColor(isFavorite ? DesignTokens.Colors.tertiary : DesignTokens.Colors.onSurfaceVariant)
                                }
                            }
                            
                            // Palette Swatches
                            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                                Text("Default Palette")
                                    .font(DesignTokens.Typography.labelSm)
                                    .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                                
                                HStack(spacing: DesignTokens.Spacing.sm) {
                                    ForEach(template.defaultPaletteHexes, id: \.self) { hex in
                                        Circle()
                                            .fill(Color(hex: UInt(hex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x6c5ce7))
                                            .frame(width: 28, height: 28)
                                            .overlay(
                                                Circle()
                                                    .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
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
                            .foregroundColor(DesignTokens.Colors.onBackground)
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
            .navigationTitle(template.name)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        env.router.dismissSheet()
                    }
                    .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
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
