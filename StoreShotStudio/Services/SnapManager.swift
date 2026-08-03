import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Snap Manager

/// Engine responsible for calculating smart alignment guides, edge/center snapping, and equal spacing indicators
public final class SnapManager: Sendable {
    public let snapThresholdPoints: CGFloat
    
    public init(snapThresholdPoints: CGFloat = 6.0) {
        self.snapThresholdPoints = snapThresholdPoints
    }
    
    /// Trigger light haptic feedback on iOS when snap occurs
    public func triggerSnapHaptic() {
        #if os(iOS)
        Task { @MainActor in
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.prepare()
            generator.impactOccurred()
        }
        #endif
    }
    
    /// Evaluates candidate center coordinates for a moving element against canvas bounds and other elements
    public func calculateSnapForMove(
        elementId: UUID,
        candidateCenterX: Double,
        candidateCenterY: Double,
        elementWidth: CGFloat,
        elementHeight: CGFloat,
        canvasWidth: CGFloat,
        canvasHeight: CGFloat,
        zoomScale: CGFloat = 1.0,
        otherElements: [ElementFrame]
    ) -> SnapResult {
        let threshold = snapThresholdPoints / max(0.2, zoomScale)
        
        let initialMidX = CGFloat(candidateCenterX) * canvasWidth
        let initialMidY = CGFloat(candidateCenterY) * canvasHeight
        let minX = initialMidX - elementWidth / 2.0
        let maxX = initialMidX + elementWidth / 2.0
        let minY = initialMidY - elementHeight / 2.0
        let maxY = initialMidY + elementHeight / 2.0
        
        var bestXDelta: CGFloat? = nil
        var bestYDelta: CGFloat? = nil
        var guides: [AlignmentGuide] = []
        var didSnap = false
        
        // 1. Canvas Center Guides
        let canvasMidX = canvasWidth / 2.0
        let canvasMidY = canvasHeight / 2.0
        
        // Canvas Horizontal Center (X)
        if abs(initialMidX - canvasMidX) <= threshold {
            bestXDelta = canvasMidX - initialMidX
            guides.append(
                AlignmentGuide(
                    orientation: .vertical,
                    position: canvasMidX,
                    start: 0,
                    end: canvasHeight,
                    type: .canvasCenter,
                    distanceLabel: "Center"
                )
            )
        }
        
        // Canvas Vertical Center (Y)
        if abs(initialMidY - canvasMidY) <= threshold {
            bestYDelta = canvasMidY - initialMidY
            guides.append(
                AlignmentGuide(
                    orientation: .horizontal,
                    position: canvasMidY,
                    start: 0,
                    end: canvasWidth,
                    type: .canvasCenter,
                    distanceLabel: "Center"
                )
            )
        }
        
        // 2. Element-to-Element Alignments
        let activeOthers = otherElements.filter { $0.id != elementId && !$0.isLocked }
        
        for other in activeOthers {
            // --- Vertical Alignment Lines (X Axis) ---
            // Center to Center
            if bestXDelta == nil && abs(initialMidX - other.midX) <= threshold {
                bestXDelta = other.midX - initialMidX
                guides.append(
                    AlignmentGuide(
                        orientation: .vertical,
                        position: other.midX,
                        start: min(minY, other.minY),
                        end: max(maxY, other.maxY),
                        type: .elementCenter
                    )
                )
            }
            // Left to Left
            if bestXDelta == nil && abs(minX - other.minX) <= threshold {
                bestXDelta = other.minX - minX
                guides.append(
                    AlignmentGuide(
                        orientation: .vertical,
                        position: other.minX,
                        start: min(minY, other.minY),
                        end: max(maxY, other.maxY),
                        type: .elementEdge
                    )
                )
            }
            // Right to Right
            if bestXDelta == nil && abs(maxX - other.maxX) <= threshold {
                bestXDelta = other.maxX - maxX
                guides.append(
                    AlignmentGuide(
                        orientation: .vertical,
                        position: other.maxX,
                        start: min(minY, other.minY),
                        end: max(maxY, other.maxY),
                        type: .elementEdge
                    )
                )
            }
            // Left to Right
            if bestXDelta == nil && abs(minX - other.maxX) <= threshold {
                bestXDelta = other.maxX - minX
                let distLabel = String(format: "%.0f pt", abs(minX - other.maxX))
                guides.append(
                    AlignmentGuide(
                        orientation: .vertical,
                        position: other.maxX,
                        start: min(minY, other.minY),
                        end: max(maxY, other.maxY),
                        type: .elementEdge,
                        distanceLabel: distLabel
                    )
                )
            }
            // Right to Left
            if bestXDelta == nil && abs(maxX - other.minX) <= threshold {
                bestXDelta = other.minX - maxX
                let distLabel = String(format: "%.0f pt", abs(maxX - other.minX))
                guides.append(
                    AlignmentGuide(
                        orientation: .vertical,
                        position: other.minX,
                        start: min(minY, other.minY),
                        end: max(maxY, other.maxY),
                        type: .elementEdge,
                        distanceLabel: distLabel
                    )
                )
            }
            
            // --- Horizontal Alignment Lines (Y Axis) ---
            // Center to Center
            if bestYDelta == nil && abs(initialMidY - other.midY) <= threshold {
                bestYDelta = other.midY - initialMidY
                guides.append(
                    AlignmentGuide(
                        orientation: .horizontal,
                        position: other.midY,
                        start: min(minX, other.minX),
                        end: max(maxX, other.maxX),
                        type: .elementCenter
                    )
                )
            }
            // Top to Top
            if bestYDelta == nil && abs(minY - other.minY) <= threshold {
                bestYDelta = other.minY - minY
                guides.append(
                    AlignmentGuide(
                        orientation: .horizontal,
                        position: other.minY,
                        start: min(minX, other.minX),
                        end: max(maxX, other.maxX),
                        type: .elementEdge
                    )
                )
            }
            // Bottom to Bottom
            if bestYDelta == nil && abs(maxY - other.maxY) <= threshold {
                bestYDelta = other.maxY - maxY
                guides.append(
                    AlignmentGuide(
                        orientation: .horizontal,
                        position: other.maxY,
                        start: min(minX, other.minX),
                        end: max(maxX, other.maxX),
                        type: .elementEdge
                    )
                )
            }
            // Top to Bottom
            if bestYDelta == nil && abs(minY - other.maxY) <= threshold {
                bestYDelta = other.maxY - minY
                let distLabel = String(format: "%.0f pt", abs(minY - other.maxY))
                guides.append(
                    AlignmentGuide(
                        orientation: .horizontal,
                        position: other.maxY,
                        start: min(minX, other.minX),
                        end: max(maxX, other.maxX),
                        type: .elementEdge,
                        distanceLabel: distLabel
                    )
                )
            }
            // Bottom to Top
            if bestYDelta == nil && abs(maxY - other.minY) <= threshold {
                bestYDelta = other.minY - maxY
                let distLabel = String(format: "%.0f pt", abs(maxY - other.minY))
                guides.append(
                    AlignmentGuide(
                        orientation: .horizontal,
                        position: other.minY,
                        start: min(minX, other.minX),
                        end: max(maxX, other.maxX),
                        type: .elementEdge,
                        distanceLabel: distLabel
                    )
                )
            }
        }
        
        // 3. Equal Spacing Detection
        if activeOthers.count >= 2 {
            let sortedX = activeOthers.sorted(by: { $0.minX < $1.minX })
            for i in 0..<(sortedX.count - 1) {
                let first = sortedX[i]
                let second = sortedX[i + 1]
                let distance = second.minX - first.maxX
                if distance > 10 {
                    // Check if candidate element can fit to the right of second with equal gap
                    let targetMinXRight = second.maxX + distance
                    if bestXDelta == nil && abs(minX - targetMinXRight) <= threshold {
                        bestXDelta = targetMinXRight - minX
                        let label = String(format: "%.0f pt", distance)
                        guides.append(
                            AlignmentGuide(
                                orientation: .vertical,
                                position: targetMinXRight,
                                start: min(minY, second.minY),
                                end: max(maxY, second.maxY),
                                type: .equalSpacing(distance: distance),
                                distanceLabel: label
                            )
                        )
                    }
                    // Check if candidate element can fit to the left of first with equal gap
                    let targetMaxXLeft = first.minX - distance
                    if bestXDelta == nil && abs(maxX - targetMaxXLeft) <= threshold {
                        bestXDelta = targetMaxXLeft - maxX
                        let label = String(format: "%.0f pt", distance)
                        guides.append(
                            AlignmentGuide(
                                orientation: .vertical,
                                position: targetMaxXLeft,
                                start: min(minY, first.minY),
                                end: max(maxY, first.maxY),
                                type: .equalSpacing(distance: distance),
                                distanceLabel: label
                            )
                        )
                    }
                }
            }
        }
        
        let finalMidX = initialMidX + (bestXDelta ?? 0)
        let finalMidY = initialMidY + (bestYDelta ?? 0)
        
        if bestXDelta != nil || bestYDelta != nil {
            didSnap = true
        }
        
        let snappedNormalizedX = min(0.98, max(0.02, Double(finalMidX / canvasWidth)))
        let snappedNormalizedY = min(0.98, max(0.02, Double(finalMidY / canvasHeight)))
        
        return SnapResult(
            snappedCenterX: snappedNormalizedX,
            snappedCenterY: snappedNormalizedY,
            activeGuides: guides,
            didSnap: didSnap
        )
    }
}
