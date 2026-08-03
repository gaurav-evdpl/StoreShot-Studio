import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Image Render Output Format

public enum RenderFormat: String, Sendable {
    case png
    case jpeg

    public init(preferenceValue: String) {
        self = preferenceValue.uppercased().hasPrefix("JPEG") ? .jpeg : .png
    }

    public var preferenceValue: String {
        switch self {
        case .png:
            return "PNG"
        case .jpeg:
            return "JPEG"
        }
    }

    public var displayName: String {
        switch self {
        case .png:
            return "PNG (Lossless)"
        case .jpeg:
            return "JPEG (Compressed)"
        }
    }
}

// MARK: - Render Service

public final class RenderService: Sendable {
    private let fileStore: ProjectFileStore
    
    public init(fileStore: ProjectFileStore = ProjectFileStore()) {
        self.fileStore = fileStore
    }
    
    /// Render a single screenshot page into PNG or JPEG image data at exact canvas pixel dimensions
    @MainActor
    public func renderPageToData(
        page: ScreenshotPage,
        preset: CanvasPreset,
        format: RenderFormat = .png,
        scaleMultiplier: CGFloat = 1.0,
        transparentBackground: Bool = false,
        quality: Double = 1.0
    ) -> Data? {
        let outputScale = max(1, scaleMultiplier)
        let pixelWidth = max(
            1,
            Int((CGFloat(preset.pixelWidth) * outputScale).rounded())
        )
        let pixelHeight = max(
            1,
            Int((CGFloat(preset.pixelHeight) * outputScale).rounded())
        )
        let canvasWidth = CGFloat(pixelWidth)
        let canvasHeight = CGFloat(pixelHeight)
        
        let renderView = ExportCanvasView(
            page: page,
            preset: preset,
            fileStore: fileStore,
            transparentBackground: transparentBackground && format == .png
        )
            .frame(width: canvasWidth, height: canvasHeight)
        
        let renderer = ImageRenderer(content: renderView)
        renderer.proposedSize = ProposedViewSize(width: canvasWidth, height: canvasHeight)
        renderer.scale = 1.0
        renderer.isOpaque = !transparentBackground || format == .jpeg
        
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
            ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(
            rawValue: CGImageAlphaInfo.premultipliedLast.rawValue
        )

        guard let bitmapContext = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else {
            return nil
        }

        var cgImage: CGImage?
        renderer.render(rasterizationScale: 1) { _, renderInContext in
            renderInContext(bitmapContext)
            cgImage = bitmapContext.makeImage()
        }

        guard let cgImage else { return nil }
        
        let mutableData = CFDataCreateMutable(nil, 0)!
        let typeIdentifier = (format == .png) ? UTType.png.identifier : UTType.jpeg.identifier
        
        guard let destination = CGImageDestinationCreateWithData(mutableData, typeIdentifier as CFString, 1, nil) else {
            return nil
        }
        
        let options: [CFString: Any]? = (format == .jpeg) ? [kCGImageDestinationLossyCompressionQuality: quality] : nil
        CGImageDestinationAddImage(destination, cgImage, options as CFDictionary?)
        
        guard CGImageDestinationFinalize(destination) else { return nil }
        return mutableData as Data
    }
}

// MARK: - Export-Safe Glass Surface

private enum ExportGlassStyle {
    case regular
    case prominent
}

private struct ExportGlassSurfaceModifier: ViewModifier {
    let style: ExportGlassStyle
    let cornerRadius: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        switch style {
        case .regular:
            content
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(DesignTokens.Colors.surfaceContainer.opacity(0.72))
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.35),
                                    Color.white.opacity(0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: Color.black.opacity(0.25), radius: 8, x: 0, y: 4)

        case .prominent:
            content
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(DesignTokens.Colors.surfaceContainerHigh.opacity(0.88))
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    DesignTokens.Colors.primary.opacity(0.7),
                                    Color.white.opacity(0.2)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                }
                .shadow(
                    color: DesignTokens.Colors.primaryContainer.opacity(0.35),
                    radius: 14,
                    x: 0,
                    y: 6
                )
        }
    }
}

private extension View {
    func exportGlassSurface(
        _ style: ExportGlassStyle,
        cornerRadius: CGFloat
    ) -> some View {
        modifier(
            ExportGlassSurfaceModifier(
                style: style,
                cornerRadius: cornerRadius
            )
        )
    }
}

// MARK: - Read-Only Export Canvas View

public struct ExportCanvasView: View {
    public let page: ScreenshotPage
    public let preset: CanvasPreset
    public let fileStore: ProjectFileStore
    public let transparentBackground: Bool
    
    public init(
        page: ScreenshotPage,
        preset: CanvasPreset,
        fileStore: ProjectFileStore = ProjectFileStore(),
        transparentBackground: Bool = false
    ) {
        self.page = page
        self.preset = preset
        self.fileStore = fileStore
        self.transparentBackground = transparentBackground
    }
    
    public var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width
            let h = geometry.size.height
            
            ZStack {
                // Render Background
                if !transparentBackground {
                    switch page.background.style {
                    case .solid:
                        Color(hex: UInt(page.background.primaryColorHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x13121b)
                    case .linearGradient, .radialGradient, .pattern:
                        LinearGradient(
                            colors: [
                                Color(hex: UInt(page.background.primaryColorHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x6c5ce7),
                                Color(hex: UInt(page.background.secondaryColorHex?.replacingOccurrences(of: "#", with: "") ?? "13121b", radix: 16) ?? 0x13121b)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                }
                
                // Render Elements in Z-Index Order
                ForEach(page.elements.sorted(by: { $0.zIndex < $1.zIndex })) { element in
                    if !element.isHidden {
                        ExportElementView(element: element, canvasWidth: w, canvasHeight: h, fileStore: fileStore)
                    }
                }
            }
        }
    }
}

// MARK: - Export Element View

private struct ExportElementView: View {
    let element: CanvasElement
    let canvasWidth: CGFloat
    let canvasHeight: CGFloat
    let fileStore: ProjectFileStore
    
    @ViewBuilder
    private func renderCardContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let cardType = element.cardTypeRaw ?? ""
        let cornerR = CGFloat(element.cornerRadius ?? 16)
        let primaryHex = element.fillColorHex ?? element.textColorHex ?? "#6c5ce7"
        let cardColor = Color(hex: UInt(primaryHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x6c5ce7)
        
        ZStack {
            if cardType == "gradient_card" {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(
                        LinearGradient(
                            colors: [cardColor.opacity(0.9), cardColor.opacity(0.4), DesignTokens.Colors.surfaceContainerHigh],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerR)
                            .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                    )
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(element.name.isEmpty ? "Gradient Card" : element.name)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Image(systemName: "sparkles")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    Text(element.subtextContent ?? element.textContent ?? "Stunning gradient highlight container")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.85))
                    Spacer()
                }
                .padding(12)
            } else if cardType == "glass_card" {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(DesignTokens.Colors.surfaceContainerHigh.opacity(0.4))
                    .exportGlassSurface(.prominent, cornerRadius: cornerR)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerR)
                            .strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
                    )
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Circle()
                            .fill(cardColor)
                            .frame(width: 8, height: 8)
                        Text(element.name.isEmpty ? "Glassmorphism Card" : element.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(DesignTokens.Colors.onBackground)
                    }
                    Text(element.subtextContent ?? element.textContent ?? "Glassmorphism backdrop container")
                        .font(.system(size: 10))
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                }
                .padding(12)
            } else if cardType == "stat_card" {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(cardColor.opacity(element.showBackground ? 0.85 : 0.0))
                    .exportGlassSurface(.regular, cornerRadius: cornerR)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(element.name.isEmpty ? "Weekly Active Users" : element.name)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    
                    HStack(alignment: .firstTextBaseline) {
                        Text(element.textContent ?? "45.2k")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(DesignTokens.Colors.onBackground)
                        
                        Spacer()
                        
                        HStack(spacing: 2) {
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9, weight: .bold))
                            Text(element.subtextContent ?? "+12.4%")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundColor(Color(hex: 0x2ed573))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color(hex: 0x2ed573).opacity(0.15))
                        .clipShape(Capsule())
                    }
                    Spacer()
                }
                .padding(12)
            } else if cardType == "feature_card" {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(cardColor.opacity(element.showBackground ? 0.85 : 0.0))
                    .exportGlassSurface(.regular, cornerRadius: cornerR)
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(cardColor.opacity(0.2))
                                .frame(width: 24, height: 24)
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 12))
                                .foregroundColor(cardColor)
                        }
                        Text(element.name.isEmpty ? "Feature Highlight" : element.name)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(DesignTokens.Colors.onBackground)
                    }
                    
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(cardColor)
                            Text(element.textContent ?? "Fast & Efficient Execution")
                                .font(.system(size: 10))
                                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        }
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(cardColor)
                            Text(element.subtextContent ?? "Cloud Sync Enabled")
                                .font(.system(size: 10))
                                .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        }
                    }
                    Spacer()
                }
                .padding(10)
            } else if cardType == "floating_card" {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(cardColor.opacity(element.showBackground ? 0.85 : 0.0))
                    .shadow(color: Color.black.opacity(0.4), radius: 10, x: 0, y: 5)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerR)
                            .strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                    )
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(element.name.isEmpty ? "Floating Card" : element.name)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(DesignTokens.Colors.onBackground)
                        Spacer()
                        Image(systemName: "square.stack.3d.up.fill")
                            .font(.system(size: 12))
                            .foregroundColor(cardColor)
                    }
                    Text(element.subtextContent ?? element.textContent ?? "Elevated card shadow container")
                        .font(.system(size: 10))
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                }
                .padding(12)
            } else {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(cardColor.opacity(element.showBackground ? 0.85 : 0.0))
                    .exportGlassSurface(.regular, cornerRadius: cornerR)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerR)
                            .strokeBorder(cardColor.opacity(0.4), lineWidth: 1)
                    )
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(element.name)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(DesignTokens.Colors.onBackground)
                    if let text = element.textContent, !text.isEmpty {
                        Text(text)
                            .font(DesignTokens.Typography.bodyMd)
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    }
                }
                .padding(8)
            }
        }
    }
    
    @ViewBuilder
    private func renderShapeContent() -> some View {
        let primaryHex = element.fillColorHex ?? element.textColorHex ?? "#6c5ce7"
        let color = Color(hex: UInt(primaryHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x6c5ce7)
        let shapeType = element.shapeTypeRaw ?? "rectangle"
        
        switch shapeType {
        case "circle":
            Circle().fill(color)
        case "capsule":
            Capsule().fill(color)
        case "triangle":
            ExportTriangleShape().fill(color)
        case "star":
            ExportStarShape().fill(color)
        case "diamond":
            ExportDiamondShape().fill(color)
        case "hexagon":
            ExportHexagonShape().fill(color)
        case "arrow":
            Image(systemName: "arrow.up.right.square.fill")
                .resizable()
                .scaledToFit()
                .foregroundColor(color)
        case "blob":
            Circle()
                .fill(color)
                .blur(radius: 4)
        case "rounded_rect":
            RoundedRectangle(cornerRadius: CGFloat(element.cornerRadius ?? 16)).fill(color)
        default:
            RoundedRectangle(cornerRadius: CGFloat(element.cornerRadius ?? 12)).fill(color)
        }
    }
    
    @ViewBuilder
    private func renderDecorationContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let decType = element.decorationTypeRaw ?? "gradient_blob"
        let primaryHex = element.fillColorHex ?? element.textColorHex ?? "#6c5ce7"
        let decColor = Color(hex: UInt(primaryHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x6c5ce7)
        
        ZStack {
            switch decType {
            case "gradient_blob":
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [decColor.opacity(0.85), decColor.opacity(0.3), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: min(elemW, elemH) * 0.5
                        )
                    )
                    .blur(radius: 8)
            case "mesh_blob":
                ZStack {
                    Circle()
                        .fill(decColor.opacity(0.7))
                        .frame(width: elemW * 0.7, height: elemH * 0.7)
                        .blur(radius: 12)
                        .offset(x: -elemW * 0.1, y: -elemH * 0.1)
                    Circle()
                        .fill(DesignTokens.Colors.tertiary.opacity(0.6))
                        .frame(width: elemW * 0.6, height: elemH * 0.6)
                        .blur(radius: 10)
                        .offset(x: elemW * 0.15, y: elemH * 0.15)
                }
            case "glow":
                Circle()
                    .fill(decColor.opacity(0.5))
                    .blur(radius: 16)
            case "sparkle":
                ZStack {
                    Image(systemName: "sparkles")
                        .font(.system(size: min(elemW, elemH) * 0.6))
                        .foregroundColor(decColor)
                }
            case "waves":
                Path { path in
                    let w = elemW
                    let h = elemH
                    path.move(to: CGPoint(x: 0, y: h * 0.5))
                    path.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.2), control1: CGPoint(x: w * 0.25, y: h * 0.8), control2: CGPoint(x: w * 0.35, y: 0))
                    path.addCurve(to: CGPoint(x: w, y: h * 0.6), control1: CGPoint(x: w * 0.65, y: h * 0.4), control2: CGPoint(x: w * 0.85, y: h))
                }
                .stroke(decColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            case "grid":
                VStack(spacing: elemH * 0.15) {
                    ForEach(0..<4, id: \.self) { _ in
                        Rectangle().fill(decColor.opacity(0.3)).frame(height: 1)
                    }
                }
                .overlay(
                    HStack(spacing: elemW * 0.15) {
                        ForEach(0..<4, id: \.self) { _ in
                            Rectangle().fill(decColor.opacity(0.3)).frame(width: 1)
                        }
                    }
                )
            case "dotted":
                VStack(spacing: elemH * 0.2) {
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: elemW * 0.2) {
                            ForEach(0..<3, id: \.self) { _ in
                                Circle().fill(decColor.opacity(0.6)).frame(width: 6, height: 6)
                            }
                        }
                    }
                }
            default:
                Circle().fill(decColor.opacity(0.6)).blur(radius: 8)
            }
        }
    }
    
    @ViewBuilder
    private func renderUIComponentContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let compType = element.uiComponentTypeRaw ?? "search_bar"
        let primaryHex = element.fillColorHex ?? element.textColorHex ?? "#6c5ce7"
        let compColor = Color(hex: UInt(primaryHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x6c5ce7)
        let cornerR: CGFloat = element.showBackground ? CGFloat(element.cornerRadius ?? 16) : 0
        
        ZStack {
            if element.showBackground {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(compColor.opacity(0.85))
                    .exportGlassSurface(.regular, cornerRadius: cornerR)
            }
            
            switch compType {
            case "search_bar":
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(compColor)
                    Text("Search features & screens...").font(.system(size: 11)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Image(systemName: "slider.horizontal.3").font(.system(size: 11)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                }
                .padding(.horizontal, 12)
            case "nav_bar":
                HStack(spacing: 8) {
                    Image(systemName: "chevron.left").font(.system(size: 13, weight: .bold)).foregroundColor(DesignTokens.Colors.onBackground)
                    Text(element.name.isEmpty ? "Dashboard" : element.name).font(.system(size: 13, weight: .bold)).foregroundColor(DesignTokens.Colors.onBackground)
                    Spacer()
                    Image(systemName: "ellipsis").font(.system(size: 13)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                }
                .padding(.horizontal, 12)
            case "tab_bar":
                HStack {
                    Spacer()
                    VStack(spacing: 2) {
                        Image(systemName: "house.fill").font(.system(size: 13)).foregroundColor(compColor)
                        Circle().fill(compColor).frame(width: 4, height: 4)
                    }
                    Spacer()
                    Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Image(systemName: "bell.fill").font(.system(size: 13)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                    Image(systemName: "person.fill").font(.system(size: 13)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    Spacer()
                }
            case "alert":
                VStack(spacing: 6) {
                    Text("Discard Changes?").font(.system(size: 12, weight: .bold)).foregroundColor(DesignTokens.Colors.onBackground)
                    Text("Your current canvas edits will be lost.").font(.system(size: 10)).foregroundColor(DesignTokens.Colors.onSurfaceVariant).multilineTextAlignment(.center)
                    HStack(spacing: 8) {
                        Text("Cancel").font(.system(size: 10, weight: .semibold)).foregroundColor(DesignTokens.Colors.onSurfaceVariant).frame(maxWidth: .infinity).padding(.vertical, 4).background(DesignTokens.Colors.surfaceContainerHigh).clipShape(Capsule())
                        Text("Confirm").font(.system(size: 10, weight: .semibold)).foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 4).background(compColor).clipShape(Capsule())
                    }
                }
                .padding(10)
            case "popup":
                VStack(spacing: 6) {
                    Capsule().fill(Color.white.opacity(0.3)).frame(width: 32, height: 4)
                    Text("Select Action").font(.system(size: 12, weight: .bold)).foregroundColor(DesignTokens.Colors.onBackground)
                    Spacer()
                }
                .padding(8)
            case "notification":
                HStack(spacing: 8) {
                    ZStack {
                        Circle().fill(compColor).frame(width: 22, height: 22)
                        Image(systemName: "bell.fill").font(.system(size: 10)).foregroundColor(.white)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        HStack {
                            Text("StoreShot").font(.system(size: 10, weight: .bold)).foregroundColor(DesignTokens.Colors.onBackground)
                            Spacer()
                            Text("now").font(.system(size: 8)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        }
                        Text("Export completed successfully").font(.system(size: 9)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    }
                }
                .padding(.horizontal, 10)
            case "fab":
                ZStack {
                    Circle().fill(compColor).shadow(color: compColor.opacity(0.5), radius: 8, x: 0, y: 4)
                    Image(systemName: "plus").font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                }
            case "dynamic_island":
                Capsule().fill(Color.black).overlay(
                    HStack(spacing: 6) {
                        Circle().fill(compColor).frame(width: 6, height: 6)
                        Text("Live Call").font(.system(size: 9, weight: .semibold)).foregroundColor(.white)
                        Spacer()
                        Image(systemName: "waveform").font(.system(size: 9)).foregroundColor(compColor)
                    }
                    .padding(.horizontal, 10)
                )
            default:
                HStack { Text(element.name).font(DesignTokens.Typography.labelSm).foregroundColor(DesignTokens.Colors.onBackground) }.padding(8)
            }
        }
    }
    
    @ViewBuilder
    private func renderChartContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let chartType = element.chartTypeRaw ?? "bar_chart"
        let primaryHex = element.fillColorHex ?? element.textColorHex ?? "#6c5ce7"
        let chartColor = Color(hex: UInt(primaryHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0x6c5ce7)
        let cornerR: CGFloat = element.showBackground ? CGFloat(element.cornerRadius ?? 16) : 0
        
        ZStack {
            if element.showBackground {
                RoundedRectangle(cornerRadius: cornerR)
                    .fill(chartColor.opacity(0.85))
                    .exportGlassSurface(.regular, cornerRadius: cornerR)
            }
            
            switch chartType {
            case "bar_chart":
                HStack(alignment: .bottom, spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).fill(chartColor.opacity(0.5)).frame(height: elemH * 0.35)
                    RoundedRectangle(cornerRadius: 4).fill(chartColor).frame(height: elemH * 0.75)
                    RoundedRectangle(cornerRadius: 4).fill(DesignTokens.Colors.tertiary).frame(height: elemH * 0.5)
                    RoundedRectangle(cornerRadius: 4).fill(chartColor).frame(height: elemH * 0.85)
                }
                .padding(10)
            case "line_chart":
                ZStack {
                    Path { path in
                        let w = elemW - 20
                        let h = elemH - 20
                        path.move(to: CGPoint(x: 10, y: h * 0.8))
                        path.addCurve(to: CGPoint(x: w * 0.35 + 10, y: h * 0.3), control1: CGPoint(x: w * 0.15 + 10, y: h * 0.8), control2: CGPoint(x: w * 0.25 + 10, y: h * 0.1))
                        path.addCurve(to: CGPoint(x: w * 0.7 + 10, y: h * 0.6), control1: CGPoint(x: w * 0.45 + 10, y: h * 0.5), control2: CGPoint(x: w * 0.6 + 10, y: h * 0.8))
                        path.addCurve(to: CGPoint(x: w + 10, y: h * 0.15), control1: CGPoint(x: w * 0.85 + 10, y: h * 0.4), control2: CGPoint(x: w * 0.95 + 10, y: h * 0.1))
                    }
                    .stroke(chartColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
                .padding(10)
            case "pie_chart":
                ZStack {
                    Circle().stroke(chartColor, lineWidth: 14)
                    Circle().trim(from: 0.0, to: 0.35).stroke(DesignTokens.Colors.tertiary, lineWidth: 14)
                    Text("75%").font(.system(size: 11, weight: .bold)).foregroundColor(DesignTokens.Colors.onBackground)
                }
                .padding(12)
            case "progress_ring":
                ZStack {
                    Circle().stroke(Color.white.opacity(0.15), lineWidth: 10)
                    Circle().trim(from: 0, to: 0.78).stroke(chartColor, style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
                    VStack(spacing: 0) { Text("78%").font(.system(size: 14, weight: .bold)).foregroundColor(DesignTokens.Colors.onBackground) }
                }
                .padding(10)
            case "progress_bar":
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Storage Used").font(.system(size: 10, weight: .medium)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                        Spacer()
                        Text("64GB / 128GB").font(.system(size: 9, weight: .bold)).foregroundColor(chartColor)
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.15)).frame(height: 8)
                            Capsule().fill(chartColor).frame(width: g.size.width * 0.65, height: 8)
                        }
                    }
                    .frame(height: 8)
                }
                .padding(10)
            case "stats_widget":
                VStack(alignment: .leading, spacing: 4) {
                    Text(element.name.isEmpty ? "Total Revenue" : element.name).font(.system(size: 10, weight: .medium)).foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    Text(element.textContent ?? "$45,290").font(.system(size: 18, weight: .bold)).foregroundColor(DesignTokens.Colors.onBackground)
                    Spacer()
                }
                .padding(10)
            default:
                HStack(alignment: .bottom, spacing: 4) {
                    RoundedRectangle(cornerRadius: 3).fill(chartColor).frame(height: 20)
                    RoundedRectangle(cornerRadius: 3).fill(chartColor).frame(height: 35)
                }
                .padding(10)
            }
        }
    }
    
    var body: some View {
        let posX = element.normalizedCenterX * canvasWidth
        let posY = element.normalizedCenterY * canvasHeight
        let elemW = element.normalizedWidth * canvasWidth
        let elemH = element.normalizedHeight * canvasHeight
        let deviceFrameRotation = element.elementType == .screenshot
            ? DeviceFrameOrientationTransform.rotationDegrees(
                for: element.frameOrientationRaw
            )
            : 0
        let effectiveRotation = element.rotationDegrees + deviceFrameRotation
        
        Group {
            switch element.elementType {
            case .text:
                if let text = element.textContent {
                    let size = (element.textFontSize ?? 28) * (canvasWidth / 390.0)
                    Text(text)
                        .font(getFontForOption(id: element.textFontFamily, size: size))
                        .foregroundColor(Color(hex: UInt(element.textColorHex?.replacingOccurrences(of: "#", with: "") ?? "e5e0ed", radix: 16) ?? 0xe5e0ed))
                        .multilineTextAlignment(.center)
                }
            case .screenshot:
                DeviceFrameView(
                    cornerRadius: CGFloat(element.cornerRadius ?? 24),
                    deviceModelRaw: element.deviceFrameModelRaw,
                    styleRaw: element.frameStyleRaw,
                    orientationRaw: element.frameOrientationRaw,
                    renderScale: canvasWidth / 390,
                    appliesOrientationRotation: false
                ) {
                    Group {
                        if let relPath = element.imageRelativePath {
                            let path = fileStore.absoluteURL(for: relPath).path
                            #if os(iOS)
                            if let uiImage = UIImage(contentsOfFile: path) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                ExportPlaceholderScreenshotBox(cornerRadius: CGFloat(element.cornerRadius ?? 20))
                            }
                            #elseif os(macOS)
                            if let nsImage = NSImage(contentsOfFile: path) {
                                Image(nsImage: nsImage)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                ExportPlaceholderScreenshotBox(cornerRadius: CGFloat(element.cornerRadius ?? 20))
                            }
                            #else
                            ExportPlaceholderScreenshotBox(cornerRadius: CGFloat(element.cornerRadius ?? 20))
                            #endif
                        } else {
                            ExportPlaceholderScreenshotBox(cornerRadius: CGFloat(element.cornerRadius ?? 20))
                        }
                    }
                }
            case .badge:
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 10))
                        .foregroundColor(DesignTokens.Colors.tertiary)
                    Text(element.textContent ?? "PRO")
                        .font(DesignTokens.Typography.labelSm)
                        .foregroundColor(DesignTokens.Colors.onBackground)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 12)
                .exportGlassSurface(
                    .prominent,
                    cornerRadius: DesignTokens.Radii.full
                )
                .overlay(
                    Capsule()
                        .strokeBorder(DesignTokens.Colors.tertiary.opacity(0.6), lineWidth: 1)
                )
            case .card:
                renderCardContent(elemW: elemW, elemH: elemH)
            case .icon:
                Image(systemName: element.iconName ?? "star.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(Color(hex: UInt(element.textColorHex?.replacingOccurrences(of: "#", with: "") ?? "6c5ce7", radix: 16) ?? 0x6c5ce7))
            case .shape:
                renderShapeContent()
            case .decoration:
                renderDecorationContent(elemW: elemW, elemH: elemH)
            case .chart:
                renderChartContent(elemW: elemW, elemH: elemH)
            case .uiComponent:
                renderUIComponentContent(elemW: elemW, elemH: elemH)
            case .sticker, .emoji:
                Text(element.textContent ?? "🔥")
                    .font(.system(size: min(elemW, elemH) * 0.75))
                    .minimumScaleFactor(0.01)
                    .lineLimit(1)
            default:
                RoundedRectangle(cornerRadius: 12)
                    .fill(DesignTokens.Colors.surfaceContainerHigh)
            }
        }
        .frame(width: elemW, height: elemH)
        .rotationEffect(.degrees(effectiveRotation))
        .opacity(element.opacity)
        .position(x: posX, y: posY)
    }
}

private struct ExportTriangleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct ExportStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outerRadius = min(rect.width, rect.height) / 2.0
        let innerRadius = outerRadius * 0.4
        let pointsOnStar = 5
        var angle: CGFloat = -.pi / 2.0
        let angleIncrement = .pi / CGFloat(pointsOnStar)
        
        path.move(to: CGPoint(x: center.x + outerRadius * cos(angle), y: center.y + outerRadius * sin(angle)))
        for index in 1..<(pointsOnStar * 2) {
            angle += angleIncrement
            let radius = index.isMultiple(of: 2) ? outerRadius : innerRadius
            path.addLine(to: CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle)))
        }
        path.closeSubpath()
        return path
    }
}

private struct ExportDiamondShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        return path
    }
}

private struct ExportHexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.75, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.75, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        return path
    }
}

private struct ExportPlaceholderScreenshotBox: View {
    let cornerRadius: CGFloat
    
    var body: some View {
        ZStack {
            DesignTokens.Colors.surfaceContainerLowest
            
            VStack(spacing: 12) {
                // Mock App Header Bar
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Dashboard")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(DesignTokens.Colors.onBackground)
                        Text("Track Wealth Effortlessly")
                            .font(.system(size: 9))
                            .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    }
                    Spacer()
                    Circle()
                        .fill(DesignTokens.Colors.primaryContainer)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Image(systemName: "person.fill")
                                .font(.system(size: 11))
                                .foregroundColor(DesignTokens.Colors.onBackground)
                        )
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)
                
                // Mock Balance Card Box
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total Portfolio")
                        .font(.system(size: 9))
                        .foregroundColor(DesignTokens.Colors.onSurfaceVariant)
                    Text("$45,392.14")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(DesignTokens.Colors.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(DesignTokens.Colors.surfaceContainerHigh)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal, 12)
                
                // Mock Chart Graph
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach([0.4, 0.7, 0.5, 0.9, 0.65, 0.85, 1.0], id: \.self) { val in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(
                                LinearGradient(
                                    colors: [DesignTokens.Colors.primary, DesignTokens.Colors.secondary],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 50 * val)
                    }
                }
                .frame(height: 50)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                
                Spacer()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}
