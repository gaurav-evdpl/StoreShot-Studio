import SwiftUI

// MARK: - Labeled Values

/// Splits chart rows typed as "Work 82%" into a label and a bar length.
enum ChartRowParser {
    struct Row: Equatable {
        let label: String
        let valueText: String
        /// 0...1
        let value: Double
    }

    static func row(from text: String) -> Row {
        let words = text.split(separator: " ").map(String.init)
        guard let last = words.last,
              let number = Double(last.filter { $0.isNumber || $0 == "." }) else {
            return Row(label: text, valueText: "", value: 0)
        }
        return Row(
            label: words.dropLast().joined(separator: " "),
            valueText: last,
            value: min(1, max(0, number / 100))
        )
    }
}

// MARK: - Charts

extension ElementContentView {
    var usesLightPanel: Bool { element.showBackground && element.fillStyle == .light }

    private var panelInk: Color { usesLightPanel ? Color(hex: 0x151722) : .white }

    private func chartValue(default fallback: Double) -> CGFloat {
        CGFloat(min(1, max(0, element.progressValue ?? fallback)))
    }

    func renderChartContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        ZStack {
            if element.showBackground {
                tintedPanel(cornerRadius: scaledCornerRadius(), accent: primaryFill, isLight: usesLightPanel)
            }
            chartBody(u: contentScale, accent: primaryFill)
                .padding(11 * contentScale)
        }
        .frame(width: elemW, height: elemH)
    }

    @ViewBuilder
    private func chartBody(u: CGFloat, accent: Color) -> some View {
        switch element.chartTypeRaw ?? "bar_chart" {
        case "line_chart":
            chartWithHeader(u: u, accent: accent) {
                GeometryReader { geometry in
                    let dot = 8 * u
                    ZStack {
                        TrendShape(values: Self.sampleTrend, isClosed: true)
                            .fill(
                                LinearGradient(
                                    colors: [accent.opacity(0.42), accent.opacity(0)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        TrendShape(values: Self.sampleTrend, isClosed: false)
                            .stroke(
                                accent,
                                style: StrokeStyle(lineWidth: 2.6 * u, lineCap: .round, lineJoin: .round)
                            )
                        Circle()
                            .fill(panelInk)
                            .overlay { Circle().strokeBorder(accent, lineWidth: 2 * u) }
                            .frame(width: dot, height: dot)
                            .position(
                                x: geometry.size.width - dot * 0.25,
                                y: geometry.size.height * (1 - (Self.sampleTrend.last ?? 0))
                            )
                    }
                }
            }
        case "pie_chart":
            ringChart(
                value: chartValue(default: 0.65), label: element.textContent ?? "75%",
                lineWidth: 15,
                track: element.secondaryColorHex == nil ? DesignTokens.Colors.tertiary : secondaryFill,
                u: u, accent: accent
            )
        case "progress_ring":
            ringChart(
                value: chartValue(default: 0.78), label: element.textContent ?? "78%",
                lineWidth: 10, track: panelInk.opacity(0.14), u: u, accent: accent
            )
        case "donut_chart":
            donutChart(u: u, accent: accent)
        case "gauge":
            gauge(u: u, accent: accent)
        case "progress_bar":
            VStack(alignment: .leading, spacing: 6 * u) {
                HStack {
                    Text(element.textContent ?? "Storage Used")
                        .foregroundStyle(panelInk)
                    Spacer(minLength: 4 * u)
                    Text(element.subtextContent ?? "64GB / 128GB")
                        .foregroundStyle(accent)
                }
                .font(.system(size: 10 * u, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)

                track(value: chartValue(default: 0.65), fill: AnyShapeStyle(accent), height: 8 * u)
            }
        case "stats_widget":
            VStack(alignment: .leading, spacing: 3 * u) {
                Text(element.name.isEmpty ? "Total Revenue" : element.name)
                    .font(.system(size: 10 * u, weight: .medium))
                    .foregroundStyle(panelInk.opacity(0.7))
                Text(element.textContent ?? "$45,290")
                    .font(.system(size: 20 * u, weight: .bold, design: .rounded))
                    .foregroundStyle(panelInk)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, alignment: .leading)
        case "sparkline":
            sparkline(u: u, accent: accent)
        case "heatmap":
            chartWithHeader(u: u, accent: accent) { heatmap(u: u, accent: accent) }
        case "ranked_bars":
            rankedBars(u: u, accent: accent)
        case "compare_bars":
            compareBars(u: u, accent: accent)
        case "weekly_bars":
            chartWithHeader(u: u, accent: accent) { weeklyBars(u: u, accent: accent) }
        default:
            chartWithHeader(u: u, accent: accent) {
                GeometryReader { geometry in
                    HStack(alignment: .bottom, spacing: geometry.size.width * 0.035) {
                        ForEach(Array(Self.sampleBars.enumerated()), id: \.offset) { _, value in
                            RoundedRectangle(
                                cornerRadius: geometry.size.width * 0.022,
                                style: .continuous
                            )
                            .fill(accent.opacity(value == 1 ? 1 : 0.42))
                            .frame(height: geometry.size.height * value)
                        }
                    }
                    .frame(height: geometry.size.height, alignment: .bottom)
                }
            }
        }
    }

    private static let sampleTrend: [CGFloat] = [0.18, 0.34, 0.28, 0.52, 0.46, 0.74, 0.92]
    private static let sampleBars: [CGFloat] = [0.38, 0.56, 0.46, 0.7, 0.62, 0.84, 1]
    private static let sampleWeek: [CGFloat] = [0.45, 0.62, 0.38, 0.8, 1, 0.7, 0.52]

    /// Bar and line charts only gain a header once they have a title.
    private func chartWithHeader<Plot: View>(
        u: CGFloat,
        accent: Color,
        @ViewBuilder plot: () -> Plot
    ) -> some View {
        VStack(alignment: .leading, spacing: 8 * u) {
            if let title = element.textContent, !title.isEmpty {
                HStack {
                    Text(title)
                        .foregroundStyle(panelInk)
                    Spacer(minLength: 4 * u)
                    if let value = element.subtextContent, !value.isEmpty {
                        Text(value)
                            .foregroundStyle(accent)
                    }
                }
                .font(.system(size: 11 * u, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            }
            plot()
        }
    }

    private func track(value: CGFloat, fill: AnyShapeStyle, height: CGFloat) -> some View {
        Capsule()
            .fill(panelInk.opacity(0.14))
            .overlay(alignment: .leading) {
                GeometryReader { geometry in
                    Capsule()
                        .fill(fill)
                        .frame(width: value <= 0 ? 0 : max(height, geometry.size.width * value))
                }
            }
            .frame(height: height)
    }

    private func ringChart(
        value: CGFloat,
        label: String,
        lineWidth: CGFloat,
        track: Color,
        u: CGFloat,
        accent: Color
    ) -> some View {
        ZStack {
            Circle()
                .stroke(track, lineWidth: lineWidth * u)
            Circle()
                .trim(from: 0, to: value)
                .stroke(
                    accent,
                    style: StrokeStyle(lineWidth: lineWidth * u, lineCap: lineWidth > 12 ? .butt : .round)
                )
                .rotationEffect(.degrees(-90))
            Text(label)
                .font(.system(size: 17 * u, weight: .bold, design: .rounded))
                .foregroundStyle(panelInk)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(lineWidth * u)
        }
        .padding(lineWidth * u / 2)
    }

    private func donutChart(u: CGFloat, accent: Color) -> some View {
        let main = chartValue(default: 0.55)
        let gap: CGFloat = 0.045
        let second = (1 - main) * 0.62
        let segments: [(CGFloat, CGFloat, Color)] = [
            (0, main, accent),
            (main, main + second, secondaryFill),
            (main + second, 1, panelInk.opacity(0.28))
        ]
        return ZStack {
            ForEach(segments.indices, id: \.self) { index in
                let segment = segments[index]
                Circle()
                    .trim(from: min(segment.0 + gap / 2, segment.1), to: max(segment.0 + gap / 2, segment.1 - gap / 2))
                    .stroke(segment.2, style: StrokeStyle(lineWidth: 11 * u, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text(element.textContent ?? "")
                    .font(.system(size: 17 * u, weight: .bold, design: .rounded))
                    .foregroundStyle(panelInk)
                Text(element.subtextContent ?? "")
                    .font(.system(size: 7.5 * u, weight: .semibold))
                    .foregroundStyle(panelInk.opacity(0.65))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(12 * u)
        }
        .padding(5.5 * u)
    }

    private func gauge(u: CGFloat, accent: Color) -> some View {
        let value = chartValue(default: 0.72)
        let lineWidth = 11 * u
        let diameter = 104 * u
        return ZStack(alignment: .bottom) {
            ZStack {
                Circle()
                    .trim(from: 0, to: 0.5)
                    .stroke(panelInk.opacity(0.14), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                Circle()
                    .trim(from: 0, to: 0.5 * value)
                    .stroke(accentGradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            }
            .rotationEffect(.degrees(180))
            .frame(width: diameter, height: diameter)
            .frame(height: diameter / 2, alignment: .top)

            VStack(spacing: 0) {
                Text(element.textContent ?? "72%")
                    .font(.system(size: 21 * u, weight: .heavy, design: .rounded))
                    .foregroundStyle(panelInk)
                Text(element.subtextContent ?? "")
                    .font(.system(size: 8.5 * u, weight: .semibold))
                    .foregroundStyle(panelInk.opacity(0.65))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: 74 * u)
            .offset(y: 5 * u)
        }
        .offset(y: 1 * u)
    }

    private func sparkline(u: CGFloat, accent: Color) -> some View {
        HStack(spacing: 10 * u) {
            VStack(alignment: .leading, spacing: 1 * u) {
                Text(element.name)
                    .font(.system(size: 9.5 * u, weight: .semibold))
                    .foregroundStyle(panelInk.opacity(0.68))
                Text(element.textContent ?? "")
                    .font(.system(size: 19 * u, weight: .heavy, design: .rounded))
                    .foregroundStyle(panelInk)
                Text(element.subtextContent ?? "")
                    .font(.system(size: 9 * u, weight: .bold))
                    .foregroundStyle(accent)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .layoutPriority(1)

            ZStack {
                TrendShape(values: Self.sampleTrend, isClosed: true)
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.35), accent.opacity(0)], startPoint: .top, endPoint: .bottom
                        )
                    )
                TrendShape(values: Self.sampleTrend, isClosed: false)
                    .stroke(accent, style: StrokeStyle(lineWidth: 2.4 * u, lineCap: .round, lineJoin: .round))
            }
            .frame(minWidth: 50 * u)
        }
    }

    /// A streak calendar: later weeks are more active, as they would be for a building habit.
    private func heatmap(u: CGFloat, accent: Color) -> some View {
        let columns = 14
        let rows = 5
        return VStack(spacing: 2.6 * u) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 2.6 * u) {
                    ForEach(0..<columns, id: \.self) { column in
                        // Small typed steps: as one expression, this is slow for the compiler to type-check.
                        let mix: Int = (row * 7 + column * 5 + row * column * 3) % 11
                        let noise: Double = Double(mix) / 10
                        let progress: Double = Double(column) / Double(columns)
                        let activity: Double = 0.45 + progress * 0.75
                        let level: Double = min(1, noise * activity)
                        let fill: Color = level < 0.18 ? panelInk.opacity(0.1) : accent.opacity(0.25 + level * 0.75)
                        RoundedRectangle(cornerRadius: 2.2 * u, style: .continuous)
                            .fill(fill)
                    }
                }
            }
        }
    }

    private func rankedBars(u: CGFloat, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 8 * u) {
            ForEach(Array(filledLines.enumerated()), id: \.offset) { index, line in
                let row = ChartRowParser.row(from: line)
                VStack(alignment: .leading, spacing: 3 * u) {
                    HStack {
                        Text(row.label).foregroundStyle(panelInk)
                        Spacer(minLength: 4 * u)
                        Text(row.valueText).foregroundStyle(panelInk.opacity(0.65))
                    }
                    .font(.system(size: 9.5 * u, weight: .semibold))
                    track(
                        value: row.value,
                        fill: AnyShapeStyle(index == 1 ? secondaryFill : accent.opacity(index == 0 ? 1 : 0.6)),
                        height: 7 * u
                    )
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func compareBars(u: CGFloat, accent: Color) -> some View {
        HStack(alignment: .bottom, spacing: 18 * u) {
            ForEach(Array(filledLines.prefix(2).enumerated()), id: \.offset) { index, line in
                let row = ChartRowParser.row(from: line)
                VStack(spacing: 4 * u) {
                    GeometryReader { geometry in
                        VStack(spacing: 3 * u) {
                            Spacer(minLength: 0)
                            Text(row.valueText)
                                .font(.system(size: 11 * u, weight: .heavy, design: .rounded))
                                .foregroundStyle(panelInk)
                            RoundedRectangle(cornerRadius: 6 * u, style: .continuous)
                                .fill(index == 0 ? AnyShapeStyle(panelInk.opacity(0.22)) : AnyShapeStyle(accentGradient))
                                .frame(height: max(4 * u, (geometry.size.height - 17 * u) * row.value))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    Text(row.label)
                        .font(.system(size: 9.5 * u, weight: .semibold))
                        .foregroundStyle(panelInk.opacity(0.72))
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 14 * u)
    }

    private func weeklyBars(u: CGFloat, accent: Color) -> some View {
        HStack(alignment: .bottom, spacing: 8 * u) {
            ForEach(Array(zip(["M", "T", "W", "T", "F", "S", "S"], Self.sampleWeek).enumerated()), id: \.offset) { _, day in
                VStack(spacing: 4 * u) {
                    GeometryReader { geometry in
                        Capsule()
                            .fill(panelInk.opacity(0.1))
                            .overlay(alignment: .bottom) {
                                Capsule()
                                    .fill(day.1 == 1 ? AnyShapeStyle(accentGradient) : AnyShapeStyle(accent.opacity(0.6)))
                                    .frame(height: geometry.size.height * day.1)
                            }
                    }
                    Text(day.0)
                        .font(.system(size: 8 * u, weight: .bold))
                        .foregroundStyle(panelInk.opacity(day.1 == 1 ? 1 : 0.55))
                }
            }
        }
    }
}
