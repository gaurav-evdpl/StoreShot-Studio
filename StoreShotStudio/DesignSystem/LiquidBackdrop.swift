import SwiftUI

// MARK: - Liquid Graphic Backdrop Component

/// Animated liquid gradient background used in launch screens, empty states, and template preview headers.
public struct LiquidBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animateBlobs = false
    
    public let showGrid: Bool
    
    public init(showGrid: Bool = false) {
        self.showGrid = showGrid
    }
    
    public var body: some View {
        ZStack {
            // Base background fill
            DesignTokens.Colors.background
                .ignoresSafeArea()
            
            // Purple Liquid Gradient Blob
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            DesignTokens.Colors.primaryContainer.opacity(0.35),
                            DesignTokens.Colors.primary.opacity(0.15),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 20,
                        endRadius: 250
                    )
                )
                .frame(width: 400, height: 400)
                .blur(radius: 50)
                .offset(
                    x: animateBlobs && !reduceMotion ? -80 : -120,
                    y: animateBlobs && !reduceMotion ? -100 : -160
                )
            
            // Cyan Liquid Gradient Blob
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            DesignTokens.Colors.secondaryContainer.opacity(0.30),
                            DesignTokens.Colors.secondary.opacity(0.10),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 20,
                        endRadius: 220
                    )
                )
                .frame(width: 350, height: 350)
                .blur(radius: 45)
                .offset(
                    x: animateBlobs && !reduceMotion ? 100 : 130,
                    y: animateBlobs && !reduceMotion ? 120 : 80
                )
            
            // Soft Ambient Grid Pattern Overlay (Optional)
            if showGrid {
                GridPatternOverlay()
                    .opacity(0.05)
                    .ignoresSafeArea()
            }
        }
        .onAppear {
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 8.0).repeatForever(autoreverses: true)) {
                    animateBlobs = true
                }
            }
        }
    }
}

// MARK: - Grid Pattern Overlay

private struct GridPatternOverlay: View {
    var body: some View {
        GeometryReader { geometry in
            Path { path in
                let spacing: CGFloat = 32
                let width = geometry.size.width
                let height = geometry.size.height
                
                var x: CGFloat = 0
                while x <= width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: height))
                    x += spacing
                }
                
                var y: CGFloat = 0
                while y <= height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: width, y: y))
                    y += spacing
                }
            }
            .stroke(Color.white, lineWidth: 0.5)
        }
    }
}
