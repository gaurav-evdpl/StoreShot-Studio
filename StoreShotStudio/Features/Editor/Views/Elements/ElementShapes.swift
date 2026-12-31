import SwiftUI

// MARK: - Shape Catalog

/// Every shape the Shapes section can draw. Raw values are stored in projects.
public enum ElementShapeKind: String, CaseIterable, Sendable {
    case rectangle, roundedRect = "rounded_rect", circle, capsule, triangle, star, diamond, hexagon
    case blob, arrow, ring, heart, shield, plus, pentagon, octagon, parallelogram, semicircle, arch
    case burst, sparkle, crescent, line, dashedLine = "dashed_line"

    init(storedValue: String?) {
        self = storedValue.flatMap(ElementShapeKind.init(rawValue:)) ?? .rectangle
    }

    var isLine: Bool { self == .line || self == .dashedLine }
    var usesCornerRadius: Bool { self == .rectangle || self == .roundedRect }
}

/// Draws an `ElementShapeKind` stretched to the element's box.
struct ElementShape: Shape {
    let kind: ElementShapeKind
    var cornerRadius: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        switch kind {
        case .rectangle, .roundedRect, .line, .dashedLine:
            let radius = min(cornerRadius, min(rect.width, rect.height) / 2)
            return RoundedRectangle(cornerRadius: max(0, radius), style: .continuous).path(in: rect)
        case .circle, .ring:
            return Circle().path(in: rect)
        case .capsule:
            return Capsule().path(in: rect)
        case .triangle:
            return polygon([(0.5, 0), (1, 1), (0, 1)], in: rect)
        case .diamond:
            return polygon([(0.5, 0), (1, 0.5), (0.5, 1), (0, 0.5)], in: rect)
        case .hexagon:
            return polygon([(0.25, 0), (0.75, 0), (1, 0.5), (0.75, 1), (0.25, 1), (0, 0.5)], in: rect)
        case .pentagon:
            return polygon([(0.5, 0), (1, 0.38), (0.81, 1), (0.19, 1), (0, 0.38)], in: rect)
        case .octagon:
            return polygon(
                [(0.29, 0), (0.71, 0), (1, 0.29), (1, 0.71), (0.71, 1), (0.29, 1), (0, 0.71), (0, 0.29)],
                in: rect
            )
        case .parallelogram:
            return polygon([(0.24, 0), (1, 0), (0.76, 1), (0, 1)], in: rect)
        case .plus:
            return polygon(
                [(0.34, 0), (0.66, 0), (0.66, 0.34), (1, 0.34), (1, 0.66), (0.66, 0.66),
                 (0.66, 1), (0.34, 1), (0.34, 0.66), (0, 0.66), (0, 0.34), (0.34, 0.34)],
                in: rect
            )
        case .arrow:
            return polygon(
                [(0, 0.3), (0.56, 0.3), (0.56, 0), (1, 0.5), (0.56, 1), (0.56, 0.7), (0, 0.7)],
                in: rect
            )
        case .star:
            return radial(points: 5, innerRatio: 0.42, in: rect)
        case .burst:
            return radial(points: 16, innerRatio: 0.84, in: rect)
        case .sparkle:
            return sparkle(in: rect)
        case .blob:
            return blob(in: rect)
        case .heart:
            return heart(in: rect)
        case .shield:
            return shield(in: rect)
        case .semicircle:
            return semicircle(in: rect)
        case .arch:
            return arch(in: rect)
        case .crescent:
            return crescent(in: rect)
        }
    }

    private func polygon(_ points: [(CGFloat, CGFloat)], in rect: CGRect) -> Path {
        var path = Path()
        path.addLines(points.map { point($0.0, $0.1, in: rect) })
        path.closeSubpath()
        return path
    }

    private func point(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
    }

    private func radial(points: Int, innerRatio: CGFloat, in rect: CGRect) -> Path {
        let outer = min(rect.width, rect.height) / 2
        var path = Path()
        path.addLines((0..<points * 2).map { index in
            let angle = CGFloat(index) * .pi / CGFloat(points) - .pi / 2
            let radius = index.isMultiple(of: 2) ? outer : outer * innerRatio
            return CGPoint(x: rect.midX + radius * cos(angle), y: rect.midY + radius * sin(angle))
        })
        path.closeSubpath()
        return path
    }

    private func sparkle(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let tips = [point(0.5, 0, in: rect), point(1, 0.5, in: rect), point(0.5, 1, in: rect), point(0, 0.5, in: rect)]
        var path = Path()
        path.move(to: tips[3])
        for tip in tips {
            path.addQuadCurve(to: tip, control: center)
        }
        path.closeSubpath()
        return path
    }

    /// A smooth closed curve through uneven radii, so it looks organic instead of like an oval.
    private func blob(in rect: CGRect) -> Path {
        let radii: [CGFloat] = [0.98, 0.8, 0.96, 0.82, 1, 0.76, 0.92, 0.84]
        let points = radii.enumerated().map { index, radius in
            let angle = CGFloat(index) / CGFloat(radii.count) * 2 * .pi - .pi / 3
            return CGPoint(
                x: rect.midX + cos(angle) * radius * rect.width / 2,
                y: rect.midY + sin(angle) * radius * rect.height / 2
            )
        }
        func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        }
        var path = Path()
        path.move(to: midpoint(points[points.count - 1], points[0]))
        for index in points.indices {
            let next = points[(index + 1) % points.count]
            path.addQuadCurve(to: midpoint(points[index], next), control: points[index])
        }
        path.closeSubpath()
        return path
    }

    private func heart(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: point(0.5, 1, in: rect))
        path.addCurve(
            to: point(0, 0.3, in: rect),
            control1: point(0.36, 0.84, in: rect), control2: point(0, 0.62, in: rect)
        )
        path.addCurve(
            to: point(0.5, 0.2, in: rect),
            control1: point(0, -0.06, in: rect), control2: point(0.38, -0.1, in: rect)
        )
        path.addCurve(
            to: point(1, 0.3, in: rect),
            control1: point(0.62, -0.1, in: rect), control2: point(1, -0.06, in: rect)
        )
        path.addCurve(
            to: point(0.5, 1, in: rect),
            control1: point(1, 0.62, in: rect), control2: point(0.64, 0.84, in: rect)
        )
        path.closeSubpath()
        return path
    }

    private func shield(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: point(0.5, 0, in: rect))
        path.addQuadCurve(to: point(1, 0.14, in: rect), control: point(0.74, 0.13, in: rect))
        path.addCurve(
            to: point(0.5, 1, in: rect),
            control1: point(1.02, 0.6, in: rect), control2: point(0.84, 0.86, in: rect)
        )
        path.addCurve(
            to: point(0, 0.14, in: rect),
            control1: point(0.16, 0.86, in: rect), control2: point(-0.02, 0.6, in: rect)
        )
        path.addQuadCurve(to: point(0.5, 0, in: rect), control: point(0.26, 0.13, in: rect))
        path.closeSubpath()
        return path
    }

    private func semicircle(in rect: CGRect) -> Path {
        // Handle length that makes a cubic curve follow a quarter ellipse.
        let k: CGFloat = 0.5523
        var path = Path()
        path.move(to: point(0, 1, in: rect))
        path.addCurve(
            to: point(0.5, 0, in: rect),
            control1: point(0, 1 - k, in: rect), control2: point(0.5 - k / 2, 0, in: rect)
        )
        path.addCurve(
            to: point(1, 1, in: rect),
            control1: point(0.5 + k / 2, 0, in: rect), control2: point(1, 1 - k, in: rect)
        )
        path.closeSubpath()
        return path
    }

    private func arch(in rect: CGRect) -> Path {
        let top = min(rect.width / 2, rect.height)
        let cap = semicircle(in: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: top))
        let base = CGRect(x: rect.minX, y: rect.minY + top, width: rect.width, height: rect.height - top)
        return cap.union(Path(base))
    }

    private func crescent(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let disc = CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
        let cutout = disc.offsetBy(dx: side * 0.3, dy: -side * 0.12)
        return Path(ellipseIn: disc).subtracting(Path(ellipseIn: cutout))
    }
}

// MARK: - Hand-Drawn Lines

/// Open strokes used by callouts. Arrow heads are computed from the curve's end direction in real
/// coordinates, so they keep their shape when the element is stretched.
struct CalloutStroke: Shape {
    enum Kind { case curvedArrow, straightArrow, loopArrow, circle, underline, squiggle, brackets }

    let kind: Kind

    func path(in rect: CGRect) -> Path {
        switch kind {
        case .curvedArrow:
            return arrow(
                from: p(0.02, 0.86, rect),
                curves: [(p(0.12, 0.2, rect), p(0.6, 0.02, rect), p(0.96, 0.4, rect))],
                in: rect
            )
        case .straightArrow:
            let start = p(0, 0.5, rect)
            let end = p(1, 0.5, rect)
            return arrow(from: start, curves: [(p(0.33, 0.5, rect), p(0.66, 0.5, rect), end)], in: rect)
        case .loopArrow:
            return arrow(
                from: p(0.02, 0.16, rect),
                curves: [
                    (p(0.3, 0.12, rect), p(0.66, 0.3, rect), p(0.58, 0.6, rect)),
                    (p(0.52, 0.82, rect), p(0.26, 0.72, rect), p(0.34, 0.5, rect)),
                    (p(0.44, 0.24, rect), p(0.86, 0.42, rect), p(0.95, 0.92, rect))
                ],
                in: rect
            )
        case .circle:
            // Slightly more than one turn with a drifting radius, like a quick pen stroke.
            return sampled(count: 90) { t in
                let angle = (-115 + 400 * t) * .pi / 180
                let radius = 0.44 + 0.06 * t - 0.025 * sin(t * .pi * 3)
                return p(0.5 + cos(angle) * radius, 0.5 + sin(angle) * radius * 0.98, rect)
            }
        case .underline:
            var path = Path()
            path.move(to: p(0, 0.5, rect))
            path.addQuadCurve(to: p(1, 0.24, rect), control: p(0.5, 0, rect))
            path.addQuadCurve(to: p(0.2, 0.92, rect), control: p(0.52, 0.42, rect))
            return path
        case .squiggle:
            return sampled(count: 120) { t in
                p(t, 0.5 + 0.42 * sin(t * .pi * 12), rect)
            }
        case .brackets:
            let arm = min(rect.width, rect.height) * 0.26
            var path = Path()
            for (x, y) in [(rect.minX, rect.minY), (rect.maxX, rect.minY), (rect.maxX, rect.maxY), (rect.minX, rect.maxY)] {
                let dx = x == rect.minX ? arm : -arm
                let dy = y == rect.minY ? arm : -arm
                path.move(to: CGPoint(x: x + dx, y: y))
                path.addArc(
                    tangent1End: CGPoint(x: x, y: y),
                    tangent2End: CGPoint(x: x, y: y + dy),
                    radius: arm * 0.45
                )
                path.addLine(to: CGPoint(x: x, y: y + dy))
            }
            return path
        }
    }

    private func p(_ x: CGFloat, _ y: CGFloat, _ rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
    }

    private func sampled(count: Int, _ point: (CGFloat) -> CGPoint) -> Path {
        var path = Path()
        path.addLines((0...count).map { point(CGFloat($0) / CGFloat(count)) })
        return path
    }

    private func arrow(
        from start: CGPoint,
        curves: [(CGPoint, CGPoint, CGPoint)],
        in rect: CGRect
    ) -> Path {
        var path = Path()
        path.move(to: start)
        for (control1, control2, end) in curves {
            path.addCurve(to: end, control1: control1, control2: control2)
        }
        guard let last = curves.last else { return path }

        let tip = last.2
        let direction = atan2(tip.y - last.1.y, tip.x - last.1.x)
        let length = max(min(rect.width, rect.height) * 0.3, max(rect.width, rect.height) * 0.14)
        for side in [CGFloat.pi * 0.8, -CGFloat.pi * 0.8] {
            path.move(to: tip)
            path.addLine(
                to: CGPoint(
                    x: tip.x + cos(direction + side) * length,
                    y: tip.y + sin(direction + side) * length
                )
            )
        }
        return path
    }
}

/// A rounded bubble with a pointer on its lower edge.
struct SpeechBubbleShape: Shape {
    var tail: CGSize
    /// Horizontal position of the tail, 0...1.
    var tailPosition: CGFloat
    /// How far the tail leans to the left, as a share of its width.
    var tailLean: CGFloat = 0
    var cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - tail.height)
        let radius = min(cornerRadius, min(body.width, body.height) / 2)
        let x = body.minX + body.width * tailPosition
        var pointer = Path()
        // Starts inside the body so no seam shows between the two parts.
        pointer.move(to: CGPoint(x: x - tail.width / 2, y: body.maxY - radius * 0.2))
        pointer.addLine(to: CGPoint(x: x - tail.width * tailLean, y: rect.maxY))
        pointer.addLine(to: CGPoint(x: x + tail.width / 2, y: body.maxY - radius * 0.2))
        pointer.closeSubpath()
        return RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: body).union(pointer)
    }
}

/// A banner with notched ends.
struct RibbonShape: Shape {
    func path(in rect: CGRect) -> Path {
        let notch = min(rect.height * 0.36, rect.width * 0.12)
        var path = Path()
        path.addLines([
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX - notch, y: rect.midY),
            CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY),
            CGPoint(x: rect.minX + notch, y: rect.midY)
        ])
        path.closeSubpath()
        return path
    }
}

/// A label with a pointed left end and a punched hole.
struct TagShape: Shape {
    func path(in rect: CGRect) -> Path {
        let point = min(rect.height * 0.45, rect.width * 0.25)
        let radius = rect.height * 0.16
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX + point, y: rect.minY))
        path.addArc(
            tangent1End: CGPoint(x: rect.maxX, y: rect.minY),
            tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: radius
        )
        path.addArc(
            tangent1End: CGPoint(x: rect.maxX, y: rect.maxY),
            tangent2End: CGPoint(x: rect.minX + point, y: rect.maxY), radius: radius
        )
        path.addLine(to: CGPoint(x: rect.minX + point, y: rect.maxY))
        path.closeSubpath()
        let hole = rect.height * 0.16
        return path.subtracting(
            Path(ellipseIn: CGRect(x: rect.minX + point * 0.75, y: rect.midY - hole / 2, width: hole, height: hole))
        )
    }
}
