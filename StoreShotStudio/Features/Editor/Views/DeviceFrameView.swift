import SwiftUI

// MARK: - Device Frame Geometry

public struct DeviceFrameProfile: Hashable, Sendable {
    public enum Cutout: String, Hashable, Sendable {
        case dynamicIsland
        case punchHole
        case none
    }

    public let id: String
    public let displayName: String
    public let chassisWidthMillimeters: Double
    public let chassisHeightMillimeters: Double
    public let displayWidthPixels: Double
    public let displayHeightPixels: Double
    public let pixelsPerInch: Double
    public let shellCornerRadiusFraction: Double
    public let screenCornerRadiusFraction: Double
    public let cutout: Cutout

    public var portraitChassisAspectRatio: Double {
        chassisWidthMillimeters / chassisHeightMillimeters
    }

    public var portraitDisplayAspectRatio: Double {
        displayWidthPixels / displayHeightPixels
    }

    public var portraitScreenWidthFraction: Double {
        Self.clamp(
            (displayWidthPixels / pixelsPerInch * 25.4) / chassisWidthMillimeters,
            lower: 0.82,
            upper: 0.985
        )
    }

    public var portraitScreenHeightFraction: Double {
        Self.clamp(
            (displayHeightPixels / pixelsPerInch * 25.4) / chassisHeightMillimeters,
            lower: 0.82,
            upper: 0.985
        )
    }

    public static let iPhone15ProMax = DeviceFrameProfile(
        id: "iphone15ProMax",
        displayName: "iPhone 15 Pro Max",
        chassisWidthMillimeters: 76.7,
        chassisHeightMillimeters: 159.9,
        displayWidthPixels: 1290,
        displayHeightPixels: 2796,
        pixelsPerInch: 460,
        shellCornerRadiusFraction: 0.145,
        screenCornerRadiusFraction: 0.125,
        cutout: .dynamicIsland
    )

    public static let iPhone15Pro = DeviceFrameProfile(
        id: "iphone15Pro",
        displayName: "iPhone 15 Pro",
        chassisWidthMillimeters: 70.6,
        chassisHeightMillimeters: 146.6,
        displayWidthPixels: 1179,
        displayHeightPixels: 2556,
        pixelsPerInch: 460,
        shellCornerRadiusFraction: 0.145,
        screenCornerRadiusFraction: 0.125,
        cutout: .dynamicIsland
    )

    public static let iPhone14ProMax = DeviceFrameProfile(
        id: "iphone14ProMax",
        displayName: "iPhone 14 Pro Max",
        chassisWidthMillimeters: 77.6,
        chassisHeightMillimeters: 160.7,
        displayWidthPixels: 1290,
        displayHeightPixels: 2796,
        pixelsPerInch: 460,
        shellCornerRadiusFraction: 0.14,
        screenCornerRadiusFraction: 0.12,
        cutout: .dynamicIsland
    )

    public static let iPhone14Pro = DeviceFrameProfile(
        id: "iphone14Pro",
        displayName: "iPhone 14 Pro",
        chassisWidthMillimeters: 71.5,
        chassisHeightMillimeters: 147.5,
        displayWidthPixels: 1179,
        displayHeightPixels: 2556,
        pixelsPerInch: 460,
        shellCornerRadiusFraction: 0.14,
        screenCornerRadiusFraction: 0.12,
        cutout: .dynamicIsland
    )

    public static let pixel8 = DeviceFrameProfile(
        id: "pixel8",
        displayName: "Google Pixel 8",
        chassisWidthMillimeters: 70.8,
        chassisHeightMillimeters: 150.5,
        displayWidthPixels: 1080,
        displayHeightPixels: 2400,
        pixelsPerInch: 428,
        shellCornerRadiusFraction: 0.13,
        screenCornerRadiusFraction: 0.105,
        cutout: .punchHole
    )

    public static let iPadPro11 = DeviceFrameProfile(
        id: "ipadPro11",
        displayName: "iPad Pro 11-inch",
        chassisWidthMillimeters: 178.5,
        chassisHeightMillimeters: 247.6,
        displayWidthPixels: 1668,
        displayHeightPixels: 2388,
        pixelsPerInch: 264,
        shellCornerRadiusFraction: 0.055,
        screenCornerRadiusFraction: 0.04,
        cutout: .none
    )

    public static let fallbackPhone = DeviceFrameProfile(
        id: "genericPhone",
        displayName: "Phone",
        chassisWidthMillimeters: 72,
        chassisHeightMillimeters: 150,
        displayWidthPixels: 1179,
        displayHeightPixels: 2556,
        pixelsPerInch: 460,
        shellCornerRadiusFraction: 0.14,
        screenCornerRadiusFraction: 0.12,
        cutout: .dynamicIsland
    )

    public static func profile(for id: String?) -> DeviceFrameProfile {
        switch id {
        case "iphone15ProMax":
            return .iPhone15ProMax
        case "iphone15Pro":
            return .iPhone15Pro
        case "iphone14ProMax":
            return .iPhone14ProMax
        case "iphone14Pro":
            return .iPhone14Pro
        case "pixel8":
            return .pixel8
        case "ipadPro11":
            return .iPadPro11
        default:
            return .fallbackPhone
        }
    }

    private static func clamp(
        _ value: Double,
        lower: Double,
        upper: Double
    ) -> Double {
        min(max(value, lower), upper)
    }
}

enum DeviceFrameSizing {
    static func normalizedSize(
        profile: DeviceFrameProfile,
        orientationRaw: String?,
        canvasAspectRatio: Double,
        currentWidth: Double? = nil,
        currentHeight: Double? = nil
    ) -> (width: Double, height: Double) {
        let isLandscape = orientationRaw == "Landscape"
        let safeCanvasAspect = max(0.01, canvasAspectRatio)
        let targetAspect = isLandscape
            ? 1 / profile.portraitChassisAspectRatio
            : profile.portraitChassisAspectRatio

        if isLandscape {
            var width = clamp(currentWidth ?? 0.82, lower: 0.4, upper: 0.9)
            var height = width * safeCanvasAspect / targetAspect
            if height > 0.78 {
                height = 0.78
                width = height * targetAspect / safeCanvasAspect
            }
            return (width, height)
        }

        var height = clamp(currentHeight ?? 0.62, lower: 0.3, upper: 0.82)
        var width = height * targetAspect / safeCanvasAspect
        if width > 0.9 {
            width = 0.9
            height = width * safeCanvasAspect / targetAspect
        }
        return (width, height)
    }

    private static func clamp(
        _ value: Double,
        lower: Double,
        upper: Double
    ) -> Double {
        min(max(value, lower), upper)
    }
}

enum DeviceFrameOrientationTransform {
    static func rotationDegrees(for orientationRaw: String?) -> Double {
        switch orientationRaw {
        case "Angled Left":
            return -12
        case "Angled Right":
            return 12
        default:
            return 0
        }
    }
}

// MARK: - Device Frame View

/// Renders a native device frame shell wrapping app screenshot content matching selected frame style and orientation
public struct DeviceFrameView<Content: View>: View {
    public let platform: TargetPlatform
    public let cornerRadius: CGFloat
    public let deviceModelRaw: String?
    public let styleRaw: String?
    public let orientationRaw: String?
    public let renderScale: CGFloat
    public let appliesOrientationRotation: Bool
    public let content: Content
    
    public init(
        platform: TargetPlatform = .appStore,
        cornerRadius: CGFloat = 24,
        deviceModelRaw: String? = nil,
        styleRaw: String? = nil,
        orientationRaw: String? = nil,
        renderScale: CGFloat = 1,
        appliesOrientationRotation: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.platform = platform
        self.cornerRadius = cornerRadius
        self.deviceModelRaw = deviceModelRaw
        self.styleRaw = styleRaw
        self.orientationRaw = orientationRaw
        self.renderScale = renderScale
        self.appliesOrientationRotation = appliesOrientationRotation
        self.content = content()
    }
    
    public var body: some View {
        let isGlass = styleRaw == "Liquid Glass"
        let isMinimal = styleRaw == "Minimal"
        let isLandscape = orientationRaw == "Landscape"
        let profile = DeviceFrameProfile.profile(for: deviceModelRaw)
        
        let rotationAngle = appliesOrientationRotation
            ? DeviceFrameOrientationTransform.rotationDegrees(for: orientationRaw)
            : 0
        let scale = max(0.08, renderScale)

        GeometryReader { geometry in
            let shortestSide = min(geometry.size.width, geometry.size.height)
            let profileShellRadius = shortestSide
                * CGFloat(profile.shellCornerRadiusFraction)
            let profileScreenRadius = shortestSide
                * CGFloat(profile.screenCornerRadiusFraction)
            let fallbackShellRadius = min(
                cornerRadius * scale,
                shortestSide * 0.2
            )
            let shellRadius = deviceModelRaw == nil
                ? fallbackShellRadius
                : profileShellRadius
            let innerRadius = deviceModelRaw == nil
                ? max(
                    1,
                    min(
                        (cornerRadius - 4) * scale,
                        shortestSide * 0.16
                    )
                )
                : profileScreenRadius
            // Proportional to the device, so the bezel thickens as the frame is enlarged.
            let borderWidth = shortestSide * (isGlass ? 0.012 : (isMinimal ? 0.008 : 0.013))
            let portraitScreenWidthFraction = CGFloat(
                profile.portraitScreenWidthFraction
            )
            let portraitScreenHeightFraction = CGFloat(
                profile.portraitScreenHeightFraction
            )
            let screenWidthFraction = isLandscape
                ? portraitScreenHeightFraction
                : portraitScreenWidthFraction
            let screenHeightFraction = isLandscape
                ? portraitScreenWidthFraction
                : portraitScreenHeightFraction
            let contentWidth = max(
                1,
                geometry.size.width * screenWidthFraction
            )
            let contentHeight = max(
                1,
                geometry.size.height * screenHeightFraction
            )

            ZStack {
                // 1. Outer Frame Shell & Border
                if isGlass {
                    RoundedRectangle(cornerRadius: shellRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [DesignTokens.Colors.primary.opacity(0.8), Color.white.opacity(0.3)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: borderWidth
                        )
                        .background(
                            RoundedRectangle(cornerRadius: shellRadius)
                                .fill(DesignTokens.Colors.surfaceContainerHigh.opacity(0.6))
                        )
                        .glassSurface(.regular, cornerRadius: shellRadius)
                } else if isMinimal {
                    RoundedRectangle(cornerRadius: shellRadius)
                        .strokeBorder(Color.white.opacity(0.25), lineWidth: borderWidth)
                        .background(
                            RoundedRectangle(cornerRadius: shellRadius)
                                .fill(Color.black.opacity(0.9))
                        )
                } else {
                    RoundedRectangle(cornerRadius: shellRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0xB9BBC6), Color(hex: 0x4B4D58),
                                    Color(hex: 0x8D8F9B), Color(hex: 0x33353E)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: borderWidth
                        )
                        .background(
                            RoundedRectangle(cornerRadius: shellRadius)
                                .fill(Color(hex: 0x08080C))
                        )
                        .shadow(
                            color: Color.black.opacity(0.45),
                            radius: shortestSide * 0.07,
                            x: 0,
                            y: shortestSide * 0.045
                        )
                }

                // 2. Screenshot Display Area
                content
                    .frame(width: contentWidth, height: contentHeight)
                    .clipShape(RoundedRectangle(cornerRadius: innerRadius))

                // 3. Model-specific display cutout
                if !isGlass {
                    switch profile.cutout {
                    case .dynamicIsland:
                        if isLandscape {
                            HStack {
                                Capsule()
                                    .fill(Color.black)
                                    .frame(
                                        width: max(3, contentHeight * 0.035),
                                        height: contentHeight * 0.29
                                    )
                                    .padding(
                                        .leading,
                                        max(
                                            1,
                                            (geometry.size.width - contentWidth)
                                                / 2
                                                + contentWidth * 0.008
                                        )
                                    )
                                Spacer()
                            }
                        } else {
                            VStack {
                                Capsule()
                                    .fill(Color.black)
                                    .frame(
                                        width: contentWidth * 0.29,
                                        height: max(3, contentHeight * 0.035)
                                    )
                                    .padding(
                                        .top,
                                        max(
                                            1,
                                            (geometry.size.height - contentHeight)
                                                / 2
                                                + contentHeight * 0.008
                                        )
                                    )
                                Spacer()
                            }
                        }

                    case .punchHole:
                        VStack {
                            Circle()
                                .fill(Color.black)
                                .frame(
                                    width: max(3, contentWidth * 0.035),
                                    height: max(3, contentWidth * 0.035)
                                )
                                .padding(
                                    .top,
                                    max(
                                        1,
                                        (geometry.size.height - contentHeight)
                                            / 2
                                            + contentHeight * 0.012
                                    )
                                )
                            Spacer()
                        }

                    case .none:
                        EmptyView()
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .rotationEffect(.degrees(rotationAngle))
        }
    }
}
