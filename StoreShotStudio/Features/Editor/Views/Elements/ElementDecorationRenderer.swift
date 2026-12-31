import SwiftUI

// MARK: - Repeatable Randomness

/// Scatters confetti, stars and bokeh. The same index always lands in the same place, so the
/// editor, page previews and exports agree.
private func scatter(_ index: Int, _ salt: Int) -> CGFloat {
    var value = UInt64(truncatingIfNeeded: index &* 374_761_393 &+ salt &* 668_265_263 &+ 1_274_126_177)
    value = (value ^ (value >> 13)) &* 1_103_515_245
    value ^= value >> 16
    return CGFloat(value % 10_000) / 10_000
}

// MARK: - Decorations

extension ElementContentView {
    @ViewBuilder
    func renderDecorationContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let color = primaryFill
        let side = min(elemW, elemH)

        switch element.decorationTypeRaw ?? "gradient_blob" {
        case "gradient_blob":
            ElementShape(kind: .blob)
                .fill(
                    LinearGradient(
                        colors: [color, element.secondaryColorHex == nil ? color.opacity(0.35) : secondaryFill],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .blur(radius: side * 0.045)
                .padding(side * 0.06)
        case "mesh_blob":
            ZStack {
                softDisc(color, 0.78, x: -0.14, y: -0.12)
                softDisc(secondaryFill, 0.7, x: 0.18, y: 0.12)
                softDisc(color, 0.46, x: 0.2, y: -0.2)
                softDisc(Color.white.opacity(0.5), 0.3, x: -0.1, y: 0.18)
            }
        case "glow":
            // A gradient instead of a blurred disc: a fixed blur radius left a hard-edged
            // circle in full-size exports.
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: color.opacity(0.8), location: 0),
                            .init(color: color.opacity(0.42), location: 0.4),
                            .init(color: color.opacity(0.12), location: 0.75),
                            .init(color: color.opacity(0), location: 1)
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: side * 0.5
                    )
                )
        case "aurora":
            ZStack {
                ForEach(0..<3, id: \.self) { index in
                    Ellipse()
                        .fill(index == 1 ? secondaryFill.opacity(0.75) : color.opacity(0.75))
                        .frame(width: elemW * 0.95, height: elemH * 0.24)
                        .rotationEffect(.degrees(-16 + Double(index) * 9))
                        .offset(x: elemW * (CGFloat(index) - 1) * 0.08, y: elemH * (CGFloat(index) - 1) * 0.2)
                        .blur(radius: side * 0.09)
                }
            }
        case "spotlight":
            spotlight(color)
        case "sparkle":
            ZStack {
                sparkle(0.62, x: -0.1, y: 0.08, color)
                sparkle(0.32, x: 0.3, y: -0.3, secondaryOrPrimary)
                sparkle(0.2, x: 0.32, y: 0.32, color)
            }
        case "stars":
            scattered(count: 46, seed: 3, color: color) { index, rect in
                index.isMultiple(of: 5)
                    ? ElementShape(kind: .sparkle).path(in: rect.insetBy(dx: -rect.width * 0.9, dy: -rect.width * 0.9))
                    : Path(ellipseIn: rect)
            }
        case "confetti":
            confetti
        case "bokeh":
            bokeh
        case "sunburst":
            SunburstShape(rays: 14)
                .fill(color)
                .mask {
                    RadialGradient(
                        colors: [.white, .white.opacity(0.5), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: max(elemW, elemH) * 0.56
                    )
                }
        case "rings":
            ZStack {
                ForEach(1..<6, id: \.self) { index in
                    Circle()
                        .strokeBorder(
                            color.opacity(1 - Double(index) * 0.16),
                            lineWidth: side * 0.007 * lineThickness
                        )
                        .frame(width: side * CGFloat(index) / 5, height: side * CGFloat(index) / 5)
                }
            }
        case "waves":
            ZStack {
                WaveShape(level: 0.18, amplitude: 0.16, phase: 0).fill(color.opacity(0.35))
                WaveShape(level: 0.38, amplitude: 0.14, phase: 0.45).fill(secondaryOrPrimary.opacity(0.5))
                WaveShape(level: 0.58, amplitude: 0.12, phase: 0.8).fill(color)
            }
        case "hill":
            HillShape()
                .fill(
                    LinearGradient(colors: [color, secondaryOrPrimary], startPoint: .top, endPoint: .bottom)
                )
        case "podium":
            podium(color)
        case "stripes":
            StripesShape(spacing: 22 * canvasScale)
                .stroke(color, lineWidth: 7 * canvasScale * lineThickness)
                .clipped()
                .mask { edgeFade }
        case "grid":
            GridLinesShape(spacing: 26 * canvasScale)
                .stroke(color.opacity(0.7), lineWidth: 1.1 * canvasScale * lineThickness)
                .mask { edgeFade }
        case "dotted":
            LatticeShape(spacing: 17 * canvasScale, markSize: 4.4 * canvasScale * lineThickness, isPlus: false)
                .fill(color)
                .mask { edgeFade }
        case "plus_pattern":
            LatticeShape(spacing: 28 * canvasScale, markSize: 9 * canvasScale, isPlus: true)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: 1.9 * canvasScale * lineThickness, lineCap: .round)
                )
                .mask { edgeFade }
        default:
            Circle()
                .fill(color.opacity(0.6))
                .blur(radius: side * 0.06)
        }
    }

    private var secondaryOrPrimary: Color {
        element.secondaryColorHex == nil ? primaryFill : secondaryFill
    }

    /// Lets a pattern dissolve into the page instead of ending at a visible rectangle.
    private var edgeFade: some View {
        RadialGradient(
            stops: [
                .init(color: .white, location: 0),
                .init(color: .white, location: 0.45),
                .init(color: .clear, location: 1)
            ],
            center: .center,
            startRadius: 0,
            endRadius: max(elementWidth, elementHeight) * 0.56
        )
    }

    private func softDisc(_ color: Color, _ scale: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        let width = elementWidth * scale
        let height = elementHeight * scale
        return Ellipse()
            .fill(
                EllipticalGradient(
                    colors: [color, color.opacity(0.55), color.opacity(0)],
                    center: .center
                )
            )
            .frame(width: width, height: height)
            .offset(x: elementWidth * x, y: elementHeight * y)
    }

    private func sparkle(_ scale: CGFloat, x: CGFloat, y: CGFloat, _ color: Color) -> some View {
        let side = min(elementWidth, elementHeight)
        return ElementShape(kind: .sparkle)
            .fill(color)
            .frame(width: side * scale, height: side * scale)
            .offset(x: side * x, y: side * y)
    }

    private func spotlight(_ color: Color) -> some View {
        Path { path in
            path.move(to: CGPoint(x: elementWidth * 0.42, y: 0))
            path.addLine(to: CGPoint(x: elementWidth * 0.58, y: 0))
            path.addLine(to: CGPoint(x: elementWidth, y: elementHeight))
            path.addLine(to: CGPoint(x: 0, y: elementHeight))
            path.closeSubpath()
        }
        .fill(
            LinearGradient(
                colors: [color.opacity(0.85), color.opacity(0.25), color.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .blur(radius: min(elementWidth, elementHeight) * 0.035)
    }

    private func podium(_ color: Color) -> some View {
        let height = elementHeight
        return ZStack {
            Ellipse()
                .fill(color.opacity(0.35))
                .blur(radius: height * 0.12)
                .offset(y: height * 0.08)
            Ellipse()
                .fill(color)
                .brightness(-0.18)
                .frame(width: elementWidth * 0.86, height: height * 0.62)
                .offset(y: height * 0.1)
            Ellipse()
                .fill(
                    LinearGradient(colors: [secondaryOrPrimary, color], startPoint: .top, endPoint: .bottom)
                )
                .frame(width: elementWidth * 0.86, height: height * 0.62)
                .offset(y: -height * 0.04)
        }
    }

    private func scattered(
        count: Int,
        seed: Int,
        color: Color,
        mark: @escaping (Int, CGRect) -> Path
    ) -> some View {
        let unit = canvasScale * lineThickness
        return ZStack {
            // Three brightness levels give depth without a separate view per star.
            ForEach(0..<3, id: \.self) { layer in
                Path { path in
                    for index in stride(from: layer, to: count, by: 3) {
                        let size = (2 + scatter(index, seed) * 4) * unit
                        let rect = CGRect(
                            x: scatter(index, seed + 1) * (elementWidth - size),
                            y: scatter(index, seed + 2) * (elementHeight - size),
                            width: size,
                            height: size
                        )
                        path.addPath(mark(index, rect))
                    }
                }
                .fill(color.opacity([1, 0.7, 0.4][layer]))
            }
        }
    }

    private var confetti: some View {
        let colors = [primaryFill, secondaryFill, Color(hex: 0xFFD54A), Color(hex: 0x2ED9C3), Color(hex: 0x4DA3FF)]
        let unit = canvasScale * lineThickness
        return ZStack {
            ForEach(colors.indices, id: \.self) { colorIndex in
                Path { path in
                    for index in stride(from: colorIndex, to: 70, by: colors.count) {
                        let width = (5 + scatter(index, 11) * 7) * unit
                        let height = width * (index.isMultiple(of: 3) ? 1 : 0.45)
                        let piece = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
                        let shape = index.isMultiple(of: 3)
                            ? Path(ellipseIn: piece)
                            : Path(roundedRect: piece, cornerRadius: height * 0.25)
                        path.addPath(
                            shape,
                            transform: CGAffineTransform(
                                translationX: width / 2 + scatter(index, 12) * (elementWidth - width),
                                y: width / 2 + scatter(index, 13) * (elementHeight - width)
                            )
                            .rotated(by: scatter(index, 14) * .pi)
                        )
                    }
                }
                .fill(colors[colorIndex])
            }
        }
    }

    private var bokeh: some View {
        let side = min(elementWidth, elementHeight)
        return ZStack {
            ForEach(0..<14, id: \.self) { index in
                let size = side * (0.1 + scatter(index, 21) * 0.24)
                let color = index.isMultiple(of: 2) ? primaryFill : secondaryFill
                Circle()
                    .fill(color.opacity(0.16 + Double(scatter(index, 22)) * 0.3))
                    .overlay { Circle().strokeBorder(color.opacity(0.5), lineWidth: size * 0.02) }
                    .frame(width: size, height: size)
                    .position(
                        x: size / 2 + scatter(index, 23) * (elementWidth - size),
                        y: size / 2 + scatter(index, 24) * (elementHeight - size)
                    )
            }
        }
    }
}

// MARK: - Pattern Shapes

private struct SunburstShape: Shape {
    let rays: Int

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = max(rect.width, rect.height) * 0.56
        let step = 2 * CGFloat.pi / CGFloat(rays)
        var path = Path()
        for ray in 0..<rays {
            let angle = CGFloat(ray) * step
            path.move(to: center)
            path.addLine(to: CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius))
            path.addLine(
                to: CGPoint(x: center.x + cos(angle + step / 2) * radius, y: center.y + sin(angle + step / 2) * radius)
            )
            path.closeSubpath()
        }
        return path
    }
}

private struct WaveShape: Shape {
    /// Resting height of the crest, 0 at the top.
    let level: CGFloat
    let amplitude: CGFloat
    let phase: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for step in 0...60 {
            let t = CGFloat(step) / 60
            path.addLine(
                to: CGPoint(
                    x: rect.minX + rect.width * t,
                    y: rect.minY + rect.height * (level + amplitude * sin((t + phase) * 2 * .pi))
                )
            )
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// A wide arc for the lower part of a page.
private struct HillShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.36))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.36),
            control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.36)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct StripesShape: Shape {
    let spacing: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for x in stride(from: rect.minX - rect.height, through: rect.maxX, by: max(1, spacing)) {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
        }
        return path
    }
}

private struct GridLinesShape: Shape {
    let spacing: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let columns = max(1, (rect.width / max(1, spacing)).rounded())
        let rows = max(1, (rect.height / max(1, spacing)).rounded())
        for column in 0...Int(columns) {
            let x = rect.minX + rect.width * CGFloat(column) / columns
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        for row in 0...Int(rows) {
            let y = rect.minY + rect.height * CGFloat(row) / rows
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return path
    }
}

/// Evenly spaced dots or plus signs.
private struct LatticeShape: Shape {
    let spacing: CGFloat
    let markSize: CGFloat
    let isPlus: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let columns = max(1, Int((rect.width / max(1, spacing)).rounded()))
        let rows = max(1, Int((rect.height / max(1, spacing)).rounded()))
        for row in 0..<rows {
            for column in 0..<columns {
                let center = CGPoint(
                    x: rect.minX + rect.width * (CGFloat(column) + 0.5) / CGFloat(columns),
                    y: rect.minY + rect.height * (CGFloat(row) + 0.5) / CGFloat(rows)
                )
                let half = markSize / 2
                if isPlus {
                    path.move(to: CGPoint(x: center.x - half, y: center.y))
                    path.addLine(to: CGPoint(x: center.x + half, y: center.y))
                    path.move(to: CGPoint(x: center.x, y: center.y - half))
                    path.addLine(to: CGPoint(x: center.x, y: center.y + half))
                } else {
                    path.addEllipse(in: CGRect(x: center.x - half, y: center.y - half, width: markSize, height: markSize))
                }
            }
        }
        return path
    }
}
