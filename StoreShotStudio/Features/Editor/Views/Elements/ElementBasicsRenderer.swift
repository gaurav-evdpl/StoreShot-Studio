import SwiftUI

// MARK: - Styled Text

/// Draws a text element in its `ElementTextStyle`.
struct StyledElementText: View {
    let text: String
    let font: Font
    let fontSize: CGFloat
    let color: Color
    /// Gradient end, outline inside, highlight box or pop shadow, depending on the style.
    let secondary: Color?
    let style: ElementTextStyle

    var body: some View {
        switch style {
        case .plain:
            label(color)
        case .gradient:
            label(
                LinearGradient(
                    colors: secondary.map { [color, $0] }
                        ?? [color, DesignTokens.Colors.primary, DesignTokens.Colors.tertiary],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        case .outline:
            ZStack {
                ForEach(Self.outlineOffsets, id: \.self) { label(color).offset($0) }
                label(secondary ?? Color.black.opacity(0.82))
            }
        case .highlight:
            label(color)
                .padding(.horizontal, fontSize * 0.32)
                .padding(.vertical, fontSize * 0.12)
                .background(
                    secondary ?? Color(hex: 0xFFD54A),
                    in: RoundedRectangle(cornerRadius: fontSize * 0.24, style: .continuous)
                )
        case .glow:
            ZStack {
                label(color).blur(radius: fontSize * 0.42).opacity(0.9)
                label(color).blur(radius: fontSize * 0.16)
                label(Color.white)
            }
        case .pop:
            ZStack {
                ForEach(1..<5, id: \.self) { step in
                    label(secondary ?? Color(hex: 0x6C5CE7))
                        .offset(x: fontSize * 0.022 * CGFloat(step), y: fontSize * 0.022 * CGFloat(step))
                }
                label(color)
            }
        }
    }

    private func label(_ fill: some ShapeStyle) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(fill)
            .multilineTextAlignment(.center)
    }

    private static let outlineOffsets: [CGSize] = [
        CGSize(width: -1, height: -1), CGSize(width: 0, height: -1), CGSize(width: 1, height: -1),
        CGSize(width: -1, height: 0), CGSize(width: 1, height: 0),
        CGSize(width: -1, height: 1), CGSize(width: 0, height: 1), CGSize(width: 1, height: 1)
    ]
}

// MARK: - Shapes, Icons, Stickers

extension ElementContentView {
    @ViewBuilder
    func renderShapeContent() -> some View {
        let kind = ElementShapeKind(storedValue: element.shapeTypeRaw)
        let side = min(elementWidth, elementHeight)

        if kind.isLine {
            lineShape(isDashed: kind == .dashedLine)
        } else {
            let radius = scaledCornerRadius(default: kind == .rectangle ? 12 : 16)
            let shape = ElementShape(kind: kind, cornerRadius: radius)
            let outlineWidth = side * 0.05 * lineThickness

            switch (kind, element.fillStyle) {
            case (.ring, .gradient):
                outline(shape, accentGradient, width: side * 0.12 * lineThickness)
            case (.ring, _):
                outline(shape, primaryFill, width: side * 0.12 * lineThickness)
            case (_, .gradient):
                shape.fill(accentGradient)
            case (_, .soft):
                shape
                    .fill(primaryFill.opacity(0.22))
                    .overlay { outline(shape, primaryFill.opacity(0.7), width: outlineWidth * 0.5) }
            case (_, .outline):
                outline(shape, primaryFill, width: outlineWidth)
            default:
                shape.fill(primaryFill)
            }
        }
    }

    /// Strokes inside the box so thick outlines are not cut off by the selection frame.
    private func outline(_ shape: ElementShape, _ style: some ShapeStyle, width: CGFloat) -> some View {
        shape
            .stroke(style, style: StrokeStyle(lineWidth: width, lineJoin: .round))
            .padding(width / 2)
    }

    private func lineShape(isDashed: Bool) -> some View {
        let width = min(5 * canvasScale * lineThickness, elementHeight)
        return Path { path in
            path.move(to: CGPoint(x: width / 2, y: elementHeight / 2))
            path.addLine(to: CGPoint(x: elementWidth - width / 2, y: elementHeight / 2))
        }
        .stroke(
            primaryFill,
            style: StrokeStyle(lineWidth: width, lineCap: .round, dash: isDashed ? [width * 2, width * 2.4] : [])
        )
    }

    @ViewBuilder
    func renderIconContent() -> some View {
        let color = Color(appHex: element.textColorHex, fallback: 0x6C5CE7)
        let glyph = Image(systemName: element.iconName ?? "star.fill").resizable().scaledToFit()
        let side = min(elementWidth, elementHeight)
        let gradient = LinearGradient(
            colors: [color, secondaryFill], startPoint: .topLeading, endPoint: .bottomTrailing
        )

        switch element.fillStyle {
        case .gradient:
            glyph.foregroundStyle(gradient)
        case .tile:
            iconPlate(
                RoundedRectangle(cornerRadius: side * 0.24, style: .continuous),
                fill: gradient, glyph: glyph, side: side, ink: color.readableForeground
            )
        case .circle:
            iconPlate(
                Circle(), fill: color, glyph: glyph, side: side, ink: color.readableForeground
            )
        default:
            glyph.foregroundStyle(color)
        }
    }

    private func iconPlate(
        _ shape: some InsettableShape,
        fill: some ShapeStyle,
        glyph: some View,
        side: CGFloat,
        ink: Color
    ) -> some View {
        shape
            .fill(fill)
            .overlay {
                shape.fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.22), .clear], startPoint: .top, endPoint: .center
                    )
                )
            }
            .overlay {
                glyph.foregroundStyle(ink).frame(width: side * 0.52, height: side * 0.52)
            }
            .frame(width: side, height: side)
            .shadow(color: Color.black.opacity(0.24), radius: side * 0.08, y: side * 0.05)
    }

    @ViewBuilder
    func renderStickerContent() -> some View {
        let side = min(elementWidth, elementHeight)
        let emoji = Text(element.textContent ?? "🔥")
            .font(.system(size: side * 0.75))
            .minimumScaleFactor(0.01)
            .lineLimit(1)

        if element.fillStyle == .sticker {
            // White silhouettes placed around a circle merge into a smooth die-cut border.
            let edge = side * 0.045 * lineThickness
            ZStack {
                Color.white.mask {
                    // Emoji bitmaps carry stray, nearly transparent pixels. Raising the contrast
                    // of the silhouette drops them, or each would leave a ring of specks.
                    ZStack {
                        Color.black
                        ForEach(0..<20, id: \.self) { step in
                            let angle = CGFloat(step) / 20 * 2 * .pi
                            emoji
                                .brightness(1)
                                .offset(x: cos(angle) * edge, y: sin(angle) * edge)
                        }
                    }
                    .compositingGroup()
                    .contrast(3)
                    .luminanceToAlpha()
                }
                .shadow(color: Color.black.opacity(0.35), radius: side * 0.035, y: side * 0.025)
                emoji
            }
        } else {
            emoji.shadow(radius: side * 0.04)
        }
    }

    // MARK: Badges

    @ViewBuilder
    func renderBadgeContent() -> some View {
        switch element.badgeVariantRaw {
        case "burst":
            burstBadge
        case "ribbon":
            bannerBadge(RibbonShape(), leadingInset: 0.42, trailingInset: 0.42)
        case "tag":
            bannerBadge(TagShape(), leadingInset: 0.66, trailingInset: 0.24)
        default:
            pillBadge
        }
    }

    private var badgeFill: AnyShapeStyle {
        element.fillStyle == .gradient
            ? AnyShapeStyle(accentGradient)
            : AnyShapeStyle(
                LinearGradient(
                    colors: [primaryFill, primaryFill.opacity(0.82)], startPoint: .top, endPoint: .bottom
                )
            )
    }

    private var pillBadge: some View {
        let accent = primaryFill
        let label = element.textContent ?? "PRO"
        // Fit to whichever side is tighter so the label grows with the badge without truncating.
        let height = max(1, min(elementHeight, elementWidth / BadgeLayout.aspectRatio(for: label)))

        let ink: Color
        let fill: AnyShapeStyle
        let border: Color
        var borderWidth = height * 0.025
        switch element.fillStyle {
        case .soft:
            (ink, fill, border) = (.white, AnyShapeStyle(accent.opacity(0.26)), accent.opacity(0.75))
        case .outline:
            (ink, fill, border) = (accent, AnyShapeStyle(Color.clear), accent)
            borderWidth = height * 0.06
        case .light:
            (ink, fill, border) = (Color(hex: 0x151722), AnyShapeStyle(Color.white), .clear)
        default:
            (ink, fill, border) = (accent.readableForeground, badgeFill, Color.white.opacity(0.3))
        }

        return HStack(spacing: height * 0.14) {
            Image(systemName: element.iconName ?? BadgeLayout.iconName(for: element.badgeVariantRaw))
                .font(.system(size: height * 0.32, weight: .bold))
                .foregroundStyle(element.fillStyle == .light ? accent : ink)

            Text(label)
                .font(.system(size: height * 0.34, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.35)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, height * 0.3)
        .frame(width: elementWidth, height: elementHeight)
        .background {
            Capsule()
                .fill(fill)
                .overlay(Capsule().strokeBorder(border, lineWidth: borderWidth))
                .shadow(
                    color: Color.black.opacity(element.fillStyle == .outline ? 0 : 0.22),
                    radius: height * 0.2,
                    y: height * 0.1
                )
        }
    }

    private var burstBadge: some View {
        let side = min(elementWidth, elementHeight)
        let ink = primaryFill.readableForeground
        return ElementShape(kind: .burst)
            .fill(badgeFill)
            .overlay {
                Circle()
                    .strokeBorder(ink.opacity(0.45), style: StrokeStyle(lineWidth: side * 0.012, dash: [side * 0.03]))
                    .frame(width: side * 0.72, height: side * 0.72)
            }
            .overlay {
                VStack(spacing: 0) {
                    Text(element.textContent ?? "NEW")
                        .font(.system(size: side * 0.24, weight: .black, design: .rounded))
                    if let detail = element.subtextContent, !detail.isEmpty {
                        Text(detail)
                            .font(.system(size: side * 0.095, weight: .bold, design: .rounded))
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .foregroundStyle(ink)
                .frame(width: side * 0.62)
            }
            .shadow(color: Color.black.opacity(0.26), radius: side * 0.05, y: side * 0.03)
    }

    private func bannerBadge(
        _ shape: some Shape,
        leadingInset: CGFloat,
        trailingInset: CGFloat
    ) -> some View {
        let height = elementHeight
        return shape
            .fill(badgeFill)
            .overlay {
                Text(element.textContent ?? "NEW")
                    .font(.system(size: height * 0.42, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
                    .foregroundStyle(primaryFill.readableForeground)
                    .padding(.leading, height * leadingInset)
                    .padding(.trailing, height * trailingInset)
            }
            .shadow(color: Color.black.opacity(0.24), radius: height * 0.12, y: height * 0.07)
    }

    // MARK: Card Bodies

    func checklistCardBody(u: CGFloat, palette: CardPalette) -> some View {
        VStack(alignment: .leading, spacing: 7 * u) {
            Text(element.name)
                .font(.system(size: 13 * u, weight: .bold))
                .foregroundStyle(palette.ink)
            ForEach(Array(filledLines.enumerated()), id: \.offset) { _, line in
                HStack(spacing: 7 * u) {
                    Image(systemName: element.iconName ?? "checkmark")
                        .font(.system(size: 8 * u, weight: .heavy))
                        .foregroundStyle(palette.chipInk)
                        .frame(width: 16 * u, height: 16 * u)
                        .background(palette.chip, in: Circle())
                    Text(line)
                        .font(.system(size: 11 * u, weight: .medium))
                        .foregroundStyle(palette.ink.opacity(0.86))
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    func tileCardBody(u: CGFloat, palette: CardPalette) -> some View {
        VStack(alignment: .leading, spacing: 4 * u) {
            cardChip(element.iconName ?? "bolt.fill", u: u * 1.15, fill: palette.chip, ink: palette.chipInk)
            Spacer(minLength: 0)
            Text(element.name)
                .font(.system(size: 14 * u, weight: .bold))
                .foregroundStyle(palette.ink)
                .lineLimit(1)
            if let detail = element.textContent, !detail.isEmpty {
                StableText(text: detail, size: 10, width: elementWidth / u - 24, scale: u)
                    .foregroundStyle(palette.ink.opacity(0.74))
            }
        }
        .minimumScaleFactor(0.6)
    }

    func stepCardBody(u: CGFloat, palette: CardPalette) -> some View {
        HStack(spacing: 11 * u) {
            Text(element.subtextContent ?? "1")
                .font(.system(size: 17 * u, weight: .heavy, design: .rounded))
                .foregroundStyle(palette.chipInk)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: 36 * u, height: 36 * u)
                .background(palette.chip, in: Circle())
            VStack(alignment: .leading, spacing: 2 * u) {
                Text(element.name)
                    .font(.system(size: 13 * u, weight: .bold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                if let detail = element.textContent, !detail.isEmpty {
                    StableText(text: detail, size: 10, width: elementWidth / u - 71, scale: u)
                        .foregroundStyle(palette.ink.opacity(0.76))
                }
            }
            .minimumScaleFactor(0.7)
        }
    }

    func compareCardBody(u: CGFloat, palette: CardPalette) -> some View {
        VStack(alignment: .leading, spacing: 7 * u) {
            Text(element.name)
                .font(.system(size: 12 * u, weight: .bold))
                .foregroundStyle(palette.ink)
            compareRow(
                "xmark", element.textContent ?? "", fill: palette.ink.opacity(0.1),
                chip: Color(hex: 0xFF4757), ink: palette.ink.opacity(0.62), u: u
            )
            compareRow(
                "checkmark", element.subtextContent ?? "", fill: palette.ink.opacity(0.18),
                chip: Color(hex: 0x1FB864), ink: palette.ink, u: u
            )
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func compareRow(
        _ icon: String, _ text: String, fill: Color, chip: Color, ink: Color, u: CGFloat
    ) -> some View {
        HStack(spacing: 7 * u) {
            Image(systemName: icon)
                .font(.system(size: 7.5 * u, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 15 * u, height: 15 * u)
                .background(chip, in: Circle())
            Text(text)
                .font(.system(size: 10.5 * u, weight: .semibold))
                .foregroundStyle(ink)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7 * u)
        .padding(.vertical, 4 * u)
        .background(fill, in: RoundedRectangle(cornerRadius: 7 * u, style: .continuous))
    }

    func metricsCardBody(u: CGFloat, palette: CardPalette) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(filledLines.enumerated()), id: \.offset) { index, line in
                if index > 0 {
                    Rectangle()
                        .fill(palette.ink.opacity(0.2))
                        .frame(width: max(0.5, u), height: 28 * u)
                }
                // "120K Downloads": the first word is the number, the rest its label.
                let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
                VStack(spacing: 1 * u) {
                    Text(parts.first ?? "")
                        .font(.system(size: 17 * u, weight: .heavy, design: .rounded))
                        .foregroundStyle(palette.ink)
                    Text(parts.count > 1 ? parts[1] : "")
                        .font(.system(size: 9 * u, weight: .semibold))
                        .foregroundStyle(palette.ink.opacity(0.72))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }

    /// The three text slots, skipping the ones that were cleared.
    var filledLines: [String] {
        [element.textContent, element.subtextContent, element.tertiaryTextContent]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
    }
}
