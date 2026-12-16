import SwiftUI

// MARK: - Launch Screen View

/// Launch Splash Screen matching Stitch export 04_launch_screen.html
public struct LaunchScreenView: View {
    @State private var opacity: Double = 0.0
    @State private var translateY: CGFloat = 20.0
    @State private var activePulseDot = 0
    
    public init() {}
    
    public var body: some View {
        ZStack {
            DesignTokens.Colors.background
                .ignoresSafeArea()
            
            LiquidBackdrop()
            
            VStack(spacing: DesignTokens.Spacing.lg) {
                Image("SplashIcon")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 128, height: 128)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(DesignTokens.Colors.specular(0.12), lineWidth: 1)
                    }
                    .appShadow(DesignTokens.Shadows.cardShadow)
                    .accessibilityHidden(true)
                    .padding(.bottom, DesignTokens.Spacing.md)
                
                // Branding Typography
                VStack(spacing: DesignTokens.Spacing.xs) {
                    Text("StoreShot Studio")
                        .font(DesignTokens.Typography.displayLgMobile)
                        .foregroundStyle(DesignTokens.Colors.onBackground)
                    
                    Text("Create store screenshots that stand out")
                        .font(DesignTokens.Typography.bodyLg)
                        .foregroundStyle(DesignTokens.Colors.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 280)
                }
                
                // Loading Pulse Dots
                HStack(spacing: DesignTokens.Spacing.xs) {
                    ForEach(0..<3) { index in
                        Circle()
                            .fill(DesignTokens.Colors.primary)
                            .frame(width: 6, height: 6)
                            .opacity(activePulseDot == index ? 1.0 : 0.3)
                            .scaleEffect(activePulseDot == index ? 1.2 : 1.0)
                    }
                }
                .padding(.top, DesignTokens.Spacing.xl)
            }
            .opacity(opacity)
            .offset(y: translateY)
            .onAppear {
                withAnimation(.easeOut(duration: 0.8)) {
                    opacity = 1.0
                    translateY = 0
                }
                
                Task { @MainActor in
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(0.4))
                        activePulseDot = (activePulseDot + 1) % 3
                    }
                }
            }
        }
    }
}
