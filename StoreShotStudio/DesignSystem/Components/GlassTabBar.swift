import SwiftUI

#if os(iOS)
import ImageIO
import UIKit
#endif

private enum GlassTabBarMetrics {
    static let iconSide: CGFloat = 24
    static let iconCornerRadius: CGFloat = 7
    static let decodedIconPixelSize = 84
}

// MARK: - App Main Tab Enum

public enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case projects = "Projects"
    case templates = "Templates"
    case settings = "Settings"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .projects: return "folder"
        case .templates: return "square.grid.2x2"
        case .settings: return "slider.horizontal.3"
        }
    }
    
    public var activeIconName: String {
        switch self {
        case .projects: return "folder.fill"
        case .templates: return "square.grid.2x2.fill"
        case .settings: return "slider.horizontal.3"
        }
    }

    var animatedIconResourceName: String {
        rawValue.lowercased()
    }
}

// MARK: - Floating Liquid Glass Tab Bar

public struct GlassTabBar: View {
    @Binding public var selectedTab: AppTab
    
    public init(selectedTab: Binding<AppTab>) {
        self._selectedTab = selectedTab
    }
    
    @ViewBuilder
    public var body: some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            tabBarContent
                .padding(4)
                .glassEffect(
                    .regular
                        .tint(DesignTokens.Colors.primaryContainer.opacity(0.12))
                        .interactive(),
                    in: .rect(cornerRadius: 22)
                )
                .appShadow(DesignTokens.Shadows.floatingDockShadow)
                .padding(.horizontal, DesignTokens.Spacing.containerMargin)
                .padding(.top, 4)
                .padding(.bottom, 2)
        } else {
            fallbackTabBar
        }
        #else
        fallbackTabBar
        #endif
    }

    private var tabBarContent: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = selectedTab == tab
                
                Button {
                    guard selectedTab != tab else { return }
                    selectedTab = tab
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: isSelected ? tab.activeIconName : tab.iconName)
                            .font(.system(size: 18, weight: .semibold))
                            .symbolRenderingMode(.monochrome)
                            .foregroundColor(
                                isSelected
                                    ? DesignTokens.Colors.primary
                                    : DesignTokens.Colors.onSurfaceVariant.opacity(0.72)
                            )
                            .frame(width: 24, height: 22)

                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(
                                isSelected
                                    ? DesignTokens.Colors.primary
                                    : DesignTokens.Colors.onSurfaceVariant.opacity(0.68)
                            )
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background {
                        RoundedRectangle(cornerRadius: 15)
                            .fill(
                                isSelected
                                    ? DesignTokens.Colors.primaryContainer.opacity(0.22)
                                    : Color.clear
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 15)
                                    .strokeBorder(
                                        isSelected
                                            ? DesignTokens.Colors.primary.opacity(0.2)
                                            : Color.clear,
                                        lineWidth: 0.8
                                    )
                            }
                            .padding(.horizontal, 3)
                    }
                    .contentShape(
                        RoundedRectangle(cornerRadius: DesignTokens.Radii.xl)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.rawValue)
                .accessibilityValue(isSelected ? "Selected" : "Not selected")
                .accessibilityIdentifier(
                    "main-tab-\(tab.rawValue.lowercased())"
                )
            }
        }
    }

    private var fallbackTabBar: some View {
        tabBarContent
        .padding(4)
        .glassSurface(.prominent, cornerRadius: 24)
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.28),
                            DesignTokens.Colors.primary.opacity(0.12),
                            Color.white.opacity(0.05)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        }
        .appShadow(DesignTokens.Shadows.floatingDockShadow)
        .padding(.horizontal, DesignTokens.Spacing.containerMargin)
        .padding(.top, 4)
        .padding(.bottom, 2)
    }
}

private struct AnimatedTabIcon: View {
    let tab: AppTab
    let isSelected: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPlaying = false
    @State private var playbackID = 0

    var body: some View {
        #if os(iOS)
        ZStack {
            if isSelected && !reduceMotion {
                if isPlaying {
                    OneShotGIFIcon(
                        resourceName: tab.animatedIconResourceName,
                        fallbackIconName: tab.activeIconName,
                        isSelected: true,
                        reduceMotion: false
                    )
                    .id(playbackID)
                } else {
                    StaticTabPosterIcon(
                        resourceName: tab.animatedIconResourceName,
                        fallbackIconName: tab.activeIconName
                    )
                }
            } else {
                StaticTabPosterIcon(
                    resourceName: tab.animatedIconResourceName,
                    fallbackIconName:
                        isSelected ? tab.activeIconName : tab.iconName
                )
            }
        }
        .frame(
            width: GlassTabBarMetrics.iconSide,
            height: GlassTabBarMetrics.iconSide
        )
        .clipShape(
            RoundedRectangle(
                cornerRadius: GlassTabBarMetrics.iconCornerRadius
            )
        )
        .overlay {
            RoundedRectangle(
                cornerRadius: GlassTabBarMetrics.iconCornerRadius
            )
                .strokeBorder(
                    isSelected
                        ? Color.white.opacity(0.45)
                        : Color.white.opacity(0.12),
                    lineWidth: 0.8
                )
        }
        .saturation(1)
        .opacity(isSelected ? 1 : 0.84)
        .shadow(
            color: isSelected
                ? DesignTokens.Colors.primaryContainer.opacity(0.45)
                : Color.clear,
            radius: 2,
            y: 1
        )
        .onAppear {
            if isSelected {
                startPlayback()
            }
        }
        .onChange(of: isSelected) { _, selected in
            if selected {
                startPlayback()
            } else {
                stopPlayback()
            }
        }
        .onChange(of: reduceMotion) { _, shouldReduceMotion in
            if shouldReduceMotion {
                stopPlayback()
            }
        }
        .task(id: playbackID) {
            guard isPlaying else { return }

            let duration = TabGIFAnimationStore.duration(
                named: tab.animatedIconResourceName
            )
            let nanoseconds = UInt64(duration * 1_000_000_000)

            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled else { return }
            isPlaying = false
        }
        #else
        Image(systemName: isSelected ? tab.activeIconName : tab.iconName)
            .font(.system(size: 17, weight: isSelected ? .bold : .medium))
            .foregroundColor(
                isSelected
                    ? DesignTokens.Colors.onBackground
                    : DesignTokens.Colors.onSurfaceVariant.opacity(0.68)
            )
            .frame(
                width: GlassTabBarMetrics.iconSide,
                height: GlassTabBarMetrics.iconSide
            )
        #endif
    }

    private func startPlayback() {
        guard !reduceMotion else {
            isPlaying = false
            return
        }

        playbackID &+= 1
        isPlaying = true
    }

    private func stopPlayback() {
        playbackID &+= 1
        isPlaying = false
    }
}

#if os(iOS)
private struct StaticTabPosterIcon: View {
    let resourceName: String
    let fallbackIconName: String

    var body: some View {
        if let poster = TabGIFAnimationStore.poster(named: resourceName) {
            Image(uiImage: poster)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: fallbackIconName)
                .resizable()
                .scaledToFit()
                .foregroundStyle(DesignTokens.Colors.onBackground)
                .padding(1)
        }
    }
}

private final class TabGIFImageView: UIImageView {
    override var intrinsicContentSize: CGSize {
        .zero
    }
}

private struct OneShotGIFIcon: UIViewRepresentable {
    let fallbackIconName: String
    let isSelected: Bool
    let reduceMotion: Bool

    private let animation: TabGIFAnimation?

    init(
        resourceName: String,
        fallbackIconName: String,
        isSelected: Bool,
        reduceMotion: Bool
    ) {
        self.fallbackIconName = fallbackIconName
        self.isSelected = isSelected
        self.reduceMotion = reduceMotion
        self.animation = TabGIFAnimationStore.animation(named: resourceName)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> TabGIFImageView {
        let imageView = TabGIFImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        imageView.setContentHuggingPriority(.defaultLow, for: .vertical)
        imageView.setContentCompressionResistancePriority(
            .defaultLow,
            for: .horizontal
        )
        imageView.setContentCompressionResistancePriority(
            .defaultLow,
            for: .vertical
        )

        if let animation {
            imageView.image = animation.firstFrame
        }

        return imageView
    }

    func updateUIView(_ imageView: TabGIFImageView, context: Context) {
        guard let animation else {
            imageView.image = UIImage(systemName: fallbackIconName)
            imageView.tintColor = UIColor(DesignTokens.Colors.onBackground)
            context.coordinator.wasSelected = isSelected
            context.coordinator.wasReduceMotionEnabled = reduceMotion
            return
        }

        let shouldStartAnimation = isSelected
            && !reduceMotion
            && (
                !context.coordinator.wasSelected
                    || context.coordinator.wasReduceMotionEnabled
            )

        if shouldStartAnimation {
            play(animation, in: imageView, coordinator: context.coordinator)
        } else if !isSelected {
            context.coordinator.cancelCompletion()
            imageView.stopAnimating()
            imageView.animationImages = nil
            imageView.image = animation.firstFrame
        } else if reduceMotion {
            context.coordinator.cancelCompletion()
            imageView.stopAnimating()
            imageView.animationImages = nil
            imageView.image = animation.lastFrame
        }

        context.coordinator.wasSelected = isSelected
        context.coordinator.wasReduceMotionEnabled = reduceMotion
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiView: TabGIFImageView,
        context: Context
    ) -> CGSize? {
        CGSize(
            width: proposal.width ?? GlassTabBarMetrics.iconSide,
            height: proposal.height ?? GlassTabBarMetrics.iconSide
        )
    }

    static func dismantleUIView(
        _ imageView: TabGIFImageView,
        coordinator: Coordinator
    ) {
        coordinator.cancelCompletion()
        imageView.stopAnimating()
    }

    private func play(
        _ animation: TabGIFAnimation,
        in imageView: TabGIFImageView,
        coordinator: Coordinator
    ) {
        coordinator.cancelCompletion()
        let playbackGeneration = coordinator.playbackGeneration
        imageView.stopAnimating()
        imageView.image = animation.firstFrame
        imageView.animationImages = animation.frames
        imageView.animationDuration = animation.duration
        imageView.animationRepeatCount = 1
        imageView.startAnimating()

        let completion = DispatchWorkItem {
            [weak imageView, weak coordinator] in
            guard
                coordinator?.playbackGeneration == playbackGeneration
            else {
                return
            }

            imageView?.stopAnimating()
            imageView?.animationImages = nil
            imageView?.image = animation.lastFrame
        }
        coordinator.completionWorkItem = completion
        DispatchQueue.main.asyncAfter(
            deadline: .now() + animation.duration,
            execute: completion
        )
    }

    final class Coordinator {
        var wasSelected = false
        var wasReduceMotionEnabled = false
        var completionWorkItem: DispatchWorkItem?
        var playbackGeneration = 0

        func cancelCompletion() {
            playbackGeneration += 1
            completionWorkItem?.cancel()
            completionWorkItem = nil
        }

        deinit {
            cancelCompletion()
        }
    }
}

private struct TabGIFAnimation {
    let frames: [UIImage]
    let duration: TimeInterval
    let posterFrame: UIImage

    var firstFrame: UIImage? { posterFrame }
    var lastFrame: UIImage? { frames.last }
}

private enum TabGIFAnimationStore {
    private static let iconNames = ["projects", "templates", "settings"]

    private static let animations: [String: TabGIFAnimation] = {
        Dictionary(
            uniqueKeysWithValues: iconNames.compactMap { name in
                guard let animation = loadAnimation(named: name) else {
                    return nil
                }
                return (name, animation)
            }
        )
    }()

    static func animation(named name: String) -> TabGIFAnimation? {
        animations[name]
    }

    static func poster(named name: String) -> UIImage? {
        animations[name]?.posterFrame
    }

    static func duration(named name: String) -> TimeInterval {
        animations[name]?.duration ?? 0
    }

    private static func loadAnimation(named name: String) -> TabGIFAnimation? {
        guard
            let url = resourceURL(named: name, fileExtension: "gif"),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else {
            return nil
        }

        let frameCount = CGImageSourceGetCount(source)
        guard frameCount > 0 else { return nil }

        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize:
                GlassTabBarMetrics.decodedIconPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]

        var frames: [UIImage] = []
        var duration: TimeInterval = 0
        var compositor: CGContext?
        frames.reserveCapacity(frameCount)

        for index in 0..<frameCount {
            guard let deltaFrame = CGImageSourceCreateThumbnailAtIndex(
                source,
                index,
                thumbnailOptions as CFDictionary
            ) else {
                continue
            }

            if compositor == nil {
                compositor = makeCompositor(for: deltaFrame)
            }

            guard let compositor else { continue }

            let canvas = CGRect(
                x: 0,
                y: 0,
                width: compositor.width,
                height: compositor.height
            )
            compositor.draw(deltaFrame, in: canvas)

            guard let compositedFrame = compositor.makeImage() else {
                continue
            }

            frames.append(UIImage(cgImage: compositedFrame))
            duration += frameDuration(source: source, index: index)
        }

        guard !frames.isEmpty else { return nil }
        let posterFrame = resourceURL(
            named: "\(name)-poster",
            fileExtension: "png"
        ).flatMap { UIImage(contentsOfFile: $0.path) } ?? frames[0]

        return TabGIFAnimation(
            frames: frames,
            duration: max(duration, 0.1),
            posterFrame: posterFrame
        )
    }

    private static func makeCompositor(for frame: CGImage) -> CGContext? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

        guard let context = CGContext(
            data: nil,
            width: frame.width,
            height: frame.height,
            bitsPerComponent: 8,
            bytesPerRow: frame.width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        context.interpolationQuality = .high
        context.clear(
            CGRect(x: 0, y: 0, width: frame.width, height: frame.height)
        )
        return context
    }

    private static func frameDuration(
        source: CGImageSource,
        index: Int
    ) -> TimeInterval {
        guard
            let properties = CGImageSourceCopyPropertiesAtIndex(
                source,
                index,
                nil
            ) as? [CFString: Any],
            let gifProperties = properties[kCGImagePropertyGIFDictionary]
                as? [CFString: Any]
        else {
            return 0.1
        }

        let unclampedDelay = (
            gifProperties[kCGImagePropertyGIFUnclampedDelayTime] as? NSNumber
        )?.doubleValue
        let clampedDelay = (
            gifProperties[kCGImagePropertyGIFDelayTime] as? NSNumber
        )?.doubleValue
        let delay = unclampedDelay ?? clampedDelay ?? 0.1

        return max(delay, 0.02)
    }

    private static func resourceURL(
        named name: String,
        fileExtension: String
    ) -> URL? {
        #if SWIFT_PACKAGE
        Bundle.module.url(
            forResource: name,
            withExtension: fileExtension,
            subdirectory: "TabIcons"
        ) ?? Bundle.module.url(
            forResource: name,
            withExtension: fileExtension
        )
        #else
        Bundle.main.url(
            forResource: name,
            withExtension: fileExtension,
            subdirectory: "TabIcons"
        ) ?? Bundle.main.url(
            forResource: name,
            withExtension: fileExtension
        )
        #endif
    }
}
#endif
