import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

// MARK: - Imported Screenshot Model

public struct ImportedScreenshotItem: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var filename: String
    public var relativePath: String
    public var pixelWidth: Int
    public var pixelHeight: Int
    public var isLowRes: Bool
    
    public init(
        id: UUID = UUID(),
        filename: String,
        relativePath: String,
        pixelWidth: Int,
        pixelHeight: Int,
        isLowRes: Bool = false
    ) {
        self.id = id
        self.filename = filename
        self.relativePath = relativePath
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.isLowRes = isLowRes
    }
}

// MARK: - Screenshot Import View

/// Import Screenshots view matching Stitch export 11_screenshot_import.html
public struct ScreenshotImportView: View {
    @Environment(\.appEnvironment) private var env
    public let project: StoreProject
    
    @State private var importedItems: [ImportedScreenshotItem] = [
        ImportedScreenshotItem(filename: "01_Dashboard_Main.png", relativePath: "working/01.png", pixelWidth: 1290, pixelHeight: 2796),
        ImportedScreenshotItem(filename: "02_Live_Tracking_Map.png", relativePath: "working/02.png", pixelWidth: 1290, pixelHeight: 2796),
        ImportedScreenshotItem(filename: "03_Progress_Charts.png", relativePath: "working/03.png", pixelWidth: 1290, pixelHeight: 2796)
    ]
    
    @State private var selectedPhotosItems: [PhotosPickerItem] = []
    @State private var isImportingFiles = false
    @State private var isProcessing = false
    
    public init(project: StoreProject) {
        self.project = project
    }
    
    public var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.Colors.background
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                        // Dashed Import Zone Box
                        PhotosPicker(
                            selection: $selectedPhotosItems,
                            matching: .images,
                            photoLibrary: .shared()
                        ) {
                            VStack(spacing: DesignTokens.Spacing.sm) {
                                Image(systemName: "photo.badge.plus")
                                    .font(.system(size: 40))
                                    .foregroundColor(DesignTokens.Colors.primary)
                                
                                Text("Tap to add app screenshots")
                                    .font(DesignTokens.Typography.headlineSm)
                                    .foregroundColor(DesignTokens.Colors.onBackground)
                                
                                Text("Select multiple images from Photos or Files (PNG, JPEG)")
                                    .font(DesignTokens.Typography.labelSm)
                                    .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(DesignTokens.Spacing.xl)
                            .background(DesignTokens.Colors.surfaceContainerLow.opacity(0.4))
                            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.xl))
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                                    .strokeBorder(
                                        DesignTokens.Colors.onSurfaceVariant.opacity(0.3),
                                        style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .onChange(of: selectedPhotosItems) { _, items in
                            Task {
                                await processPhotosPickerItems(items)
                            }
                        }
                        
                        // Imported Items Reorder List
                        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                            HStack {
                                Text("Imported (\(importedItems.count))")
                                    .font(DesignTokens.Typography.headlineSm)
                                    .foregroundColor(DesignTokens.Colors.onBackground)
                                
                                Spacer()
                                
                                if isProcessing {
                                    ProgressView()
                                        .tint(DesignTokens.Colors.primary)
                                }
                            }
                            
                            VStack(spacing: DesignTokens.Spacing.sm) {
                                ForEach(Array(importedItems.enumerated()), id: \.element.id) { index, item in
                                    ImportedItemRow(
                                        index: index + 1,
                                        item: item,
                                        onDelete: {
                                            withAnimation {
                                                importedItems.removeAll(where: { $0.id == item.id })
                                            }
                                        }
                                    )
                                }
                            }
                        }
                        
                        // Bottom CTA
                        Button {
                            // Map imported screenshots into project pages and enter editor
                            var updatedPages: [ScreenshotPage] = []
                            for (idx, item) in importedItems.enumerated() {
                                let page = ScreenshotPage(
                                    pageName: "Page \(idx + 1)",
                                    orderIndex: idx,
                                    background: .defaultDark,
                                    elements: [
                                        CanvasElement(
                                            name: "Imported Screenshot",
                                            elementType: .screenshot,
                                            normalizedCenterX: 0.5,
                                            normalizedCenterY: 0.5,
                                            normalizedWidth: 0.8,
                                            normalizedHeight: 0.7,
                                            imageRelativePath: item.relativePath
                                        )
                                    ]
                                )
                                updatedPages.append(page)
                            }
                            
                            var updatedProject = project
                            if !updatedPages.isEmpty {
                                updatedProject.pages = updatedPages
                            }
                            
                            env.router.dismissSheet()
                            env.router.openEditor(for: updatedProject)
                        } label: {
                            HStack {
                                Text("Continue to Editor")
                                    .font(DesignTokens.Typography.headlineSm)
                                Image(systemName: "arrow.right")
                            }
                            .foregroundColor(DesignTokens.Colors.onBackground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(importedItems.isEmpty ? DesignTokens.Colors.surfaceContainerHigh : DesignTokens.Colors.primaryContainer)
                            .clipShape(Capsule())
                            .appShadow(DesignTokens.Shadows.cardShadow)
                        }
                        .disabled(importedItems.isEmpty)
                        .padding(.top, DesignTokens.Spacing.md)
                        .padding(.bottom, DesignTokens.Spacing.xl)
                    }
                    .padding(.horizontal, DesignTokens.Spacing.lg)
                    .padding(.top, DesignTokens.Spacing.md)
                }
            }
            .navigationTitle("Add App Screenshots")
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
        }
    }
    
    private func processPhotosPickerItems(_ items: [PhotosPickerItem]) async {
        isProcessing = true
        defer { isProcessing = false }
        
        let importService = ImageImportService()
        
        for (idx, item) in items.enumerated() {
            if let data = try? await item.loadTransferable(type: Data.self) {
                if let payload = try? await importService.processAndSaveImageData(
                    data,
                    originalFilename: "Imported_\(idx + 1).png",
                    for: project
                ) {
                    let newItem = ImportedScreenshotItem(
                        filename: payload.originalFilename,
                        relativePath: payload.relativeWorkingPath,
                        pixelWidth: payload.pixelWidth,
                        pixelHeight: payload.pixelHeight,
                        isLowRes: payload.isLowResolution
                    )
                    await MainActor.run {
                        importedItems.append(newItem)
                    }
                }
            }
        }
    }
}

// MARK: - Imported Item Row

private struct ImportedItemRow: View {
    let index: Int
    let item: ImportedScreenshotItem
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: DesignTokens.Spacing.md) {
            Image(systemName: "line.3.horizontal")
                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
            
            Text(String(format: "%02d", index))
                .font(DesignTokens.Typography.labelSm)
                .foregroundColor(DesignTokens.Colors.primary)
                .padding(6)
                .background(DesignTokens.Colors.primaryContainer.opacity(0.3))
                .clipShape(Circle())
            
            RoundedRectangle(cornerRadius: DesignTokens.Radii.md)
                .fill(DesignTokens.Colors.surfaceContainerLowest)
                .frame(width: 44, height: 60)
                .overlay(
                    Image(systemName: "photo")
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                )
            
            VStack(alignment: .leading, spacing: 2) {
                Text(item.filename)
                    .font(DesignTokens.Typography.labelMd)
                    .foregroundColor(DesignTokens.Colors.onBackground)
                    .lineLimit(1)
                
                Text("\(item.pixelWidth) x \(item.pixelHeight) px")
                    .font(DesignTokens.Typography.labelSm)
                    .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                
                if item.isLowRes {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                        Text("Low Resolution")
                            .font(DesignTokens.Typography.labelSm)
                    }
                    .foregroundColor(DesignTokens.Colors.error)
                }
            }
            
            Spacer()
            
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .foregroundColor(DesignTokens.Colors.error)
                    .padding(8)
            }
            .buttonStyle(.plain)
        }
        .padding(DesignTokens.Spacing.md)
        .glassSurface(.regular, cornerRadius: DesignTokens.Radii.xl)
    }
}
