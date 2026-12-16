import SwiftUI

// MARK: - Smart Alignment Guide Overlay Component

/// Renders thin dashed blue/purple alignment guide lines, distance pills, and equal-spacing indicators
public struct AlignmentGuideView: View {
    public let guides: [AlignmentGuide]
    public let canvasSize: CGSize
    
    public init(guides: [AlignmentGuide], canvasSize: CGSize) {
        self.guides = guides
        self.canvasSize = canvasSize
    }
    
    public var body: some View {
        ZStack {
            ForEach(guides) { guide in
                switch guide.orientation {
                case .vertical:
                    // Dashed Vertical Guide Line
                    Path { path in
                        let startY = clampedStart(for: guide, maximum: canvasSize.height)
                        let endY = clampedEnd(for: guide, maximum: canvasSize.height)
                        path.move(to: CGPoint(x: guide.position, y: startY))
                        path.addLine(to: CGPoint(x: guide.position, y: endY))
                    }
                    .stroke(
                        DesignTokens.Colors.primary,
                        style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])
                    )
                    
                    // Distance Badge Label
                    if let label = guide.distanceLabel {
                        let labelY = guide.start > 0 ? (guide.start + guide.end) / 2.0 : canvasSize.height / 2.0
                        
                        Text(label)
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                            .padding(.vertical, 3)
                            .padding(.horizontal, 8)
                            .background(DesignTokens.Colors.primaryContainer)
                            .clipShape(Capsule())
                            .appShadow(DesignTokens.Shadows.cardShadow)
                            .position(x: guide.position, y: labelY)
                    }
                    
                case .horizontal:
                    // Dashed Horizontal Guide Line
                    Path { path in
                        let startX = clampedStart(for: guide, maximum: canvasSize.width)
                        let endX = clampedEnd(for: guide, maximum: canvasSize.width)
                        path.move(to: CGPoint(x: startX, y: guide.position))
                        path.addLine(to: CGPoint(x: endX, y: guide.position))
                    }
                    .stroke(
                        DesignTokens.Colors.primary,
                        style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])
                    )
                    
                    // Distance Badge Label
                    if let label = guide.distanceLabel {
                        let labelX = guide.start > 0 ? (guide.start + guide.end) / 2.0 : canvasSize.width / 2.0
                        
                        Text(label)
                            .font(DesignTokens.Typography.labelSm)
                            .foregroundStyle(DesignTokens.Colors.onBackground)
                            .padding(.vertical, 3)
                            .padding(.horizontal, 8)
                            .background(DesignTokens.Colors.primaryContainer)
                            .clipShape(Capsule())
                            .appShadow(DesignTokens.Shadows.cardShadow)
                            .position(x: labelX, y: guide.position)
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
    
    private func clampedStart(for guide: AlignmentGuide, maximum: CGFloat) -> CGFloat {
        guard guide.start != guide.end else { return 0 }
        return min(max(min(guide.start, guide.end), 0), maximum)
    }
    
    private func clampedEnd(for guide: AlignmentGuide, maximum: CGFloat) -> CGFloat {
        guard guide.start != guide.end else { return maximum }
        return min(max(max(guide.start, guide.end), 0), maximum)
    }
}
