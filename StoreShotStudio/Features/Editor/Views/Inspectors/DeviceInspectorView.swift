import SwiftUI
import PhotosUI

// MARK: - Device Frame Mockup Definition

public struct DeviceFrameModel: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let category: String // "Apple", "Android", "Tablets"
    public let device: DeviceFrameProfile
    public let style: FrameStyle // .real, .minimal, .glass
    public let orientation: FrameOrientation // .portrait, .angledLeft, .angledRight, .landscape
    public let isPro: Bool
    
    public enum FrameStyle: String, Sendable {
        case real = "Real 3D"
        case minimal = "Minimal"
        case glass = "Liquid Glass"
    }
    
    public enum FrameOrientation: String, Sendable {
        case portrait = "Portrait"
        case angledLeft = "Angled Left"
        case angledRight = "Angled Right"
        case landscape = "Landscape"
    }
}

// MARK: - Device Inspector View

/// Device Frame Picker & Screenshot Customizer matching Stitch export design (Screenshot 4)
public struct DeviceInspectorView: View {
    @Binding public var project: StoreProject
    @Binding public var page: ScreenshotPage
    @Binding public var selectedElementId: UUID?
    public let onMutation: () -> Void
    @Environment(\.dismiss) private var dismiss
    
    @State private var searchText: String = ""
    @State private var selectedCategory: String = "All Devices"
    @State private var selectedFrameId: String = "iphone15promax_portrait"
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var importedImageRelativePath: String? = nil
    @State private var expandedSection: String? = "IPHONE 15 PRO MAX REAL"
    
    public init(
        project: Binding<StoreProject>,
        page: Binding<ScreenshotPage>,
        selectedElementId: Binding<UUID?>,
        onMutation: @escaping () -> Void
    ) {
        self._project = project
        self._page = page
        self._selectedElementId = selectedElementId
        self.onMutation = onMutation
    }
    
    private let categories = ["All Devices", "Apple", "Android", "Tablets"]
    
    private let sampleFrames: [String: [DeviceFrameModel]] = [
        "IPHONE 15 PRO MAX REAL": [
            DeviceFrameModel(id: "iphone15promax_angled_left", name: "Angled Left 3D", category: "Apple", device: .iPhone15ProMax, style: .real, orientation: .angledLeft, isPro: false),
            DeviceFrameModel(id: "iphone15promax_portrait", name: "Portrait Real 3D", category: "Apple", device: .iPhone15ProMax, style: .real, orientation: .portrait, isPro: false),
            DeviceFrameModel(id: "iphone15promax_angled_right", name: "Angled Right 3D", category: "Apple", device: .iPhone15ProMax, style: .real, orientation: .angledRight, isPro: false),
            DeviceFrameModel(id: "iphone15promax_minimal", name: "Minimal Flat", category: "Apple", device: .iPhone15ProMax, style: .minimal, orientation: .portrait, isPro: false),
            DeviceFrameModel(id: "iphone15promax_landscape", name: "Landscape 3D", category: "Apple", device: .iPhone15ProMax, style: .real, orientation: .landscape, isPro: false)
        ],
        "IPHONE 15 PRO REAL": [
            DeviceFrameModel(id: "iphone15pro_portrait", name: "Portrait Real 3D", category: "Apple", device: .iPhone15Pro, style: .real, orientation: .portrait, isPro: false),
            DeviceFrameModel(id: "iphone15pro_angled_left", name: "Angled Left 3D", category: "Apple", device: .iPhone15Pro, style: .real, orientation: .angledLeft, isPro: false),
            DeviceFrameModel(id: "iphone15pro_landscape", name: "Landscape 3D", category: "Apple", device: .iPhone15Pro, style: .real, orientation: .landscape, isPro: false)
        ],
        "IPHONE 14 PRO MAX MINIMAL": [
            DeviceFrameModel(id: "iphone14promax_minimal_portrait", name: "Minimal Portrait", category: "Apple", device: .iPhone14ProMax, style: .minimal, orientation: .portrait, isPro: false),
            DeviceFrameModel(id: "iphone14promax_minimal_landscape", name: "Minimal Landscape", category: "Apple", device: .iPhone14ProMax, style: .minimal, orientation: .landscape, isPro: false)
        ],
        "IPHONE 14 PRO MINIMAL": [
            DeviceFrameModel(id: "iphone14pro_minimal_portrait", name: "Minimal Portrait", category: "Apple", device: .iPhone14Pro, style: .minimal, orientation: .portrait, isPro: false),
            DeviceFrameModel(id: "iphone14pro_minimal_landscape", name: "Minimal Landscape", category: "Apple", device: .iPhone14Pro, style: .minimal, orientation: .landscape, isPro: false)
        ],
        "GOOGLE PIXEL 8 REAL": [
            DeviceFrameModel(id: "pixel8_real_portrait", name: "Pixel 8 Portrait", category: "Android", device: .pixel8, style: .real, orientation: .portrait, isPro: false),
            DeviceFrameModel(id: "pixel8_real_angled", name: "Pixel 8 Angled", category: "Android", device: .pixel8, style: .real, orientation: .angledLeft, isPro: false)
        ],
        "IPAD PRO 11\" GLASS": [
            DeviceFrameModel(id: "ipadpro11_glass_portrait", name: "iPad Pro Portrait", category: "Tablets", device: .iPadPro11, style: .glass, orientation: .portrait, isPro: false),
            DeviceFrameModel(id: "ipadpro11_glass_landscape", name: "iPad Pro Landscape", category: "Tablets", device: .iPadPro11, style: .glass, orientation: .landscape, isPro: false)
        ]
    ]
    
    public var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                DesignTokens.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Top Search Bar & Filter Row
                    VStack(spacing: DesignTokens.Spacing.sm) {
                        // Search Field Box
                        HStack(spacing: DesignTokens.Spacing.sm) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                            
                            TextField("Search devices (e.g. iPhone 15 Pro...)", text: $searchText)
                                .font(DesignTokens.Typography.bodyMd)
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                            
                            if !searchText.isEmpty {
                                Button {
                                    searchText = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                }
                            }
                            
                            Image(systemName: "slider.horizontal.3")
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        }
                        .padding(DesignTokens.Spacing.md)
                        .glassSurface(.input, cornerRadius: DesignTokens.Radii.lg)
                        
                        // Category Filter Chips
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: DesignTokens.Spacing.xs) {
                                ForEach(categories, id: \.self) { cat in
                                    let isSelected = (selectedCategory == cat)
                                    
                                    Button {
                                        withAnimation {
                                            selectedCategory = cat
                                        }
                                    } label: {
                                        Text(cat)
                                            .font(DesignTokens.Typography.labelMd)
                                            .foregroundStyle(isSelected ? DesignTokens.Colors.onBackground : DesignTokens.Colors.onSurfaceVariant)
                                            .padding(.vertical, 8)
                                            .padding(.horizontal, 16)
                                            .background(isSelected ? DesignTokens.Colors.primaryContainer : DesignTokens.Colors.surfaceContainerHigh)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, DesignTokens.Spacing.md)
                    .padding(.top, DesignTokens.Spacing.sm)
                    .padding(.bottom, DesignTokens.Spacing.md)
                    
                    // Device Frame Catalog List
                    ScrollView {
                        VStack(spacing: DesignTokens.Spacing.md) {
                            ForEach(sampleFrames.keys.sorted(), id: \.self) { sectionTitle in
                                if shouldShowSection(sectionTitle) {
                                    VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                                        // Section Header Button
                                        Button {
                                            withAnimation {
                                                if expandedSection == sectionTitle {
                                                    expandedSection = nil
                                                } else {
                                                    expandedSection = sectionTitle
                                                }
                                            }
                                        } label: {
                                            HStack {
                                                Text(sectionTitle)
                                                    .font(DesignTokens.Typography.labelSm)
                                                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                                    .tracking(1)
                                                Spacer()
                                                Image(systemName: expandedSection == sectionTitle ? "chevron.up" : "chevron.down")
                                                    .font(.system(size: 12, weight: .bold))
                                                    .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                        
                                        // 2-Column Grid of Frame Cards
                                        if expandedSection == sectionTitle, let frames = sampleFrames[sectionTitle] {
                                            DeviceFrameGrid(
                                                frames: frames,
                                                selectedFrameId: selectedFrameId,
                                                onSelect: { frame in
                                                    selectedFrameId = frame.id
                                                }
                                            )
                                        }
                                    }
                                    .padding(.horizontal, DesignTokens.Spacing.md)
                                }
                            }
                        }
                        .padding(.bottom, 160) // Clearance for floating bottom bar
                    }
                }
                
                // Floating Bottom Action Bar
                VStack(spacing: DesignTokens.Spacing.sm) {
                    // Attach Screenshot Card
                    HStack(spacing: DesignTokens.Spacing.md) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(DesignTokens.Colors.surfaceContainerHighest)
                                .frame(width: 42, height: 42)
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.system(size: 20))
                                .foregroundStyle(DesignTokens.Colors.primary)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Attach Screenshot")
                                .font(DesignTokens.Typography.labelMd)
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                            Text(importedImageRelativePath != nil ? "Image attached" : "Upload image for selected frame")
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        }
                        
                        Spacer()
                        
                        let pickerTitle = importedImageRelativePath != nil ? "Change" : "Browse"
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Text(pickerTitle)
                                .font(DesignTokens.Typography.labelMd)
                                .foregroundStyle(DesignTokens.Colors.onBackground)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 16)
                                .background(DesignTokens.Colors.surfaceContainerHighest)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding(DesignTokens.Spacing.md)
                    .glassSurface(.regular, cornerRadius: DesignTokens.Radii.xl)
                    .onChange(of: selectedPhotoItem) {
                        let item = selectedPhotoItem
                        let projectId = project.id
                        guard let item = item else { return }
                        Task {
                            if let data = try? await item.loadTransferable(type: Data.self) {
                                let fileStore = ProjectFileStore()
                                let filename = "device_frame_\(UUID().uuidString).png"
                                try? fileStore.prepareProjectDirectories(for: projectId)
                                let targetURL = fileStore
                                    .projectDirectory(for: projectId)
                                    .appendingPathComponent("working", isDirectory: true)
                                    .appendingPathComponent(filename)
                                try? data.write(to: targetURL, options: .atomic)
                                let relative = fileStore.relativePath(for: targetURL)
                                await MainActor.run {
                                    self.importedImageRelativePath = relative
                                }
                            }
                        }
                    }
                    
                    // Apply to Canvas Purple CTA Button
                    Button {
                        applySelectedFrameToCanvas()
                        dismiss()
                    } label: {
                        Text("Apply to Canvas")
                            .font(DesignTokens.Typography.headlineSm)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(DesignTokens.Colors.primaryContainer)
                            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radii.lg))
                            .appShadow(DesignTokens.Shadows.primaryGlow)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, DesignTokens.Spacing.md)
                .padding(.bottom, DesignTokens.Spacing.md)
                .background(
                    LinearGradient(
                        colors: [DesignTokens.Colors.background.opacity(0.0), DesignTokens.Colors.background],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            .navigationTitle("Device Frames")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                    }
                }
            }
        }
    }
    
    private func shouldShowSection(_ title: String) -> Bool {
        if !searchText.isEmpty {
            return title.localizedCaseInsensitiveContains(searchText)
        }
        if selectedCategory == "All Devices" {
            return true
        }
        if selectedCategory == "Apple" && title.contains("IPHONE") {
            return true
        }
        if selectedCategory == "Android" && title.contains("PIXEL") {
            return true
        }
        if selectedCategory == "Tablets" && title.contains("IPAD") {
            return true
        }
        return false
    }
    
    private func applySelectedFrameToCanvas() {
        var foundModel: DeviceFrameModel? = nil
        for (_, frames) in sampleFrames {
            if let match = frames.first(where: { $0.id == selectedFrameId }) {
                foundModel = match
                break
            }
        }
        
        let profile = foundModel?.device ?? .fallbackPhone
        let frameName = foundModel.map {
            "\($0.device.displayName) · \($0.name)"
        } ?? "Device Frame"
        let styleRaw = foundModel?.style.rawValue ?? "Real 3D"
        let orientRaw = foundModel?.orientation.rawValue ?? "Portrait"
        
        if let selectedId = selectedElementId,
           let idx = page.elements.firstIndex(where: { $0.id == selectedId }) {
            let size = DeviceFrameSizing.normalizedSize(
                profile: profile,
                orientationRaw: orientRaw,
                canvasAspectRatio: Double(project.preset.aspectRatio),
                currentWidth: page.elements[idx].normalizedWidth,
                currentHeight: page.elements[idx].normalizedHeight
            )
            page.elements[idx].name = frameName
            page.elements[idx].elementType = .screenshot
            page.elements[idx].deviceFrameModelRaw = profile.id
            page.elements[idx].frameStyleRaw = styleRaw
            page.elements[idx].frameOrientationRaw = orientRaw
            page.elements[idx].normalizedWidth = size.width
            page.elements[idx].normalizedHeight = size.height
            page.elements[idx].isAspectRatioLocked = true
            if let imgPath = importedImageRelativePath {
                page.elements[idx].imageRelativePath = imgPath
            }
            onMutation()
        } else {
            let size = DeviceFrameSizing.normalizedSize(
                profile: profile,
                orientationRaw: orientRaw,
                canvasAspectRatio: Double(project.preset.aspectRatio)
            )
            let newElem = CanvasElement(
                name: frameName,
                elementType: .screenshot,
                normalizedCenterX: 0.5,
                normalizedCenterY: 0.6,
                normalizedWidth: size.width,
                normalizedHeight: size.height,
                zIndex: page.elements.count,
                imageRelativePath: importedImageRelativePath,
                deviceFrameModelRaw: profile.id,
                frameStyleRaw: styleRaw,
                frameOrientationRaw: orientRaw
            )
            page.elements.append(newElem)
            selectedElementId = newElem.id
            onMutation()
        }
    }
}

// MARK: - Device Frame Grid Helper

private struct DeviceFrameGrid: View {
    let frames: [DeviceFrameModel]
    let selectedFrameId: String
    let onSelect: (DeviceFrameModel) -> Void
    
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    
    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(frames, id: \.id) { frame in
                DeviceFrameCard(
                    frame: frame,
                    isSelected: (selectedFrameId == frame.id),
                    onSelect: { onSelect(frame) }
                )
            }
        }
    }
}

// MARK: - Device Frame Card

private struct DeviceFrameCard: View {
    let frame: DeviceFrameModel
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        let portraitAspect = CGFloat(frame.device.portraitChassisAspectRatio)
        let targetAspect = frame.orientation == .landscape
            ? 1 / portraitAspect
            : portraitAspect
        let maximumWidth: CGFloat = 130
        let maximumHeight: CGFloat = 120
        let outerWidth = targetAspect >= 1
            ? maximumWidth
            : maximumHeight * targetAspect
        let outerHeight = targetAspect >= 1
            ? maximumWidth / targetAspect
            : maximumHeight
        let portraitScreenWidthFraction = CGFloat(
            frame.device.portraitScreenWidthFraction
        )
        let portraitScreenHeightFraction = CGFloat(
            frame.device.portraitScreenHeightFraction
        )
        let screenWidthFraction = frame.orientation == .landscape
            ? portraitScreenHeightFraction
            : portraitScreenWidthFraction
        let screenHeightFraction = frame.orientation == .landscape
            ? portraitScreenWidthFraction
            : portraitScreenHeightFraction
        let shellRadius = min(outerWidth, outerHeight)
            * CGFloat(frame.device.shellCornerRadiusFraction)
        let screenRadius = min(outerWidth, outerHeight)
            * CGFloat(frame.device.screenCornerRadiusFraction)
        let previewRotation = frame.orientation == .angledLeft
            ? -15.0
            : (frame.orientation == .angledRight ? 15.0 : 0)

        Button(action: onSelect) {
            ZStack {
                // Card Base Container
                RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                    .fill(DesignTokens.Colors.surfaceContainerLow)
                    .frame(height: 180)
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                            .strokeBorder(isSelected ? DesignTokens.Colors.primary : DesignTokens.Colors.specular(0.08), lineWidth: isSelected ? 2 : 1)
                    )
                
                // Device Mockup Graphic Rendering
                VStack(spacing: 8) {
                    Spacer()
                    
                    ZStack {
                        // Phone Outer Shell Graphic
                        RoundedRectangle(cornerRadius: shellRadius)
                            .strokeBorder(DesignTokens.Colors.specular(0.3), lineWidth: 2)
                            .background(
                                RoundedRectangle(cornerRadius: shellRadius)
                                    .fill(Color.black.opacity(0.85))
                            )
                            .frame(width: outerWidth, height: outerHeight)
                            .rotationEffect(.degrees(previewRotation))
                        
                        // Screen Glass Placeholder
                        RoundedRectangle(cornerRadius: screenRadius)
                            .fill(
                                LinearGradient(
                                    colors: [DesignTokens.Colors.surfaceContainerHigh, DesignTokens.Colors.surfaceContainerLowest],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(
                                width: outerWidth * screenWidthFraction,
                                height: outerHeight * screenHeightFraction
                            )
                            .rotationEffect(.degrees(previewRotation))
                        
                        // Selected Overlay Text
                        if isSelected {
                            Text("Selected")
                                .font(DesignTokens.Typography.labelSm)
                                .foregroundStyle(DesignTokens.Colors.primary)
                                .padding(.vertical, 4)
                                .padding(.horizontal, 10)
                                .background(DesignTokens.Colors.primaryContainer.opacity(0.4))
                                .clipShape(Capsule())
                        }
                    }
                    
                    Spacer()
                }
            }
        }
        .buttonStyle(.plain)
    }
}
