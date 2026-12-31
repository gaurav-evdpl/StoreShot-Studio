import SwiftUI

// MARK: - Social Proof

extension ElementContentView {
    /// Text color of elements that sit straight on the page.
    private var pageInk: Color { Color(appHex: element.textColorHex, fallback: 0xFFFFFF) }

    @ViewBuilder
    func renderSocialProofContent() -> some View {
        let u = contentScale

        Group {
            switch element.variantRaw {
            case "laurel_award":
                laurel(u: u) {
                    if let caption = element.subtextContent, !caption.isEmpty {
                        Text(caption)
                            .font(.system(size: 10 * u, weight: .semibold))
                            .foregroundStyle(pageInk.opacity(0.78))
                            .lineLimit(1)
                    }
                    Text(element.textContent ?? "")
                        .font(.system(size: 18 * u, weight: .bold))
                        .foregroundStyle(pageInk)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
            case "laurel_rating":
                laurel(u: u) {
                    Text(element.textContent ?? "4.9")
                        .font(.system(size: 30 * u, weight: .heavy, design: .rounded))
                        .foregroundStyle(pageInk)
                        .lineLimit(1)
                    StarRow(value: ratingValue, color: primaryFill, track: pageInk.opacity(0.25), size: 11 * u)
                    if let caption = element.subtextContent, !caption.isEmpty {
                        Text(caption)
                            .font(.system(size: 10 * u, weight: .semibold))
                            .foregroundStyle(pageInk.opacity(0.78))
                            .lineLimit(1)
                    }
                }
            case "rating_row":
                HStack(spacing: 10 * u) {
                    Text(element.textContent ?? "4.9")
                        .font(.system(size: 36 * u, weight: .heavy, design: .rounded))
                        .foregroundStyle(pageInk)
                        .lineLimit(1)
                    VStack(alignment: .leading, spacing: 3 * u) {
                        StarRow(value: ratingValue, color: primaryFill, track: pageInk.opacity(0.25), size: 15 * u)
                        Text(element.subtextContent ?? "")
                            .font(.system(size: 11 * u, weight: .semibold))
                            .foregroundStyle(pageInk.opacity(0.8))
                            .lineLimit(1)
                    }
                }
            case "stars":
                StarRow(value: ratingValue, color: primaryFill, track: pageInk.opacity(0.25), size: 22 * u)
            case "review_card":
                reviewCard(u: u)
            case "quote":
                VStack(spacing: 7 * u) {
                    Image(systemName: "quote.opening")
                        .font(.system(size: 26 * u, weight: .black))
                        .foregroundStyle(primaryFill)
                    StableText(
                        text: element.textContent ?? "", size: 18, weight: .bold, design: .serif,
                        width: elementWidth / u, maxLines: 3, scale: u
                    )
                    .foregroundStyle(pageInk)
                    .multilineTextAlignment(.center)
                    Text(element.subtextContent ?? "")
                        .font(.system(size: 11 * u, weight: .semibold))
                        .foregroundStyle(pageInk.opacity(0.72))
                        .lineLimit(1)
                }
            case "avatars":
                HStack(spacing: 10 * u) {
                    avatarStack(size: 34 * u)
                    VStack(alignment: .leading, spacing: 1 * u) {
                        Text(element.textContent ?? "")
                            .font(.system(size: 14 * u, weight: .heavy))
                            .foregroundStyle(pageInk)
                        Text(element.subtextContent ?? "")
                            .font(.system(size: 10.5 * u, weight: .medium))
                            .foregroundStyle(pageInk.opacity(0.76))
                    }
                    .lineLimit(1)
                }
            case "big_number":
                VStack(spacing: 0) {
                    Text(element.textContent ?? "")
                        .font(.system(size: 52 * u, weight: .black, design: .rounded))
                        .foregroundStyle(accentGradient)
                    Text(element.subtextContent ?? "")
                        .font(.system(size: 14 * u, weight: .semibold))
                        .foregroundStyle(pageInk)
                }
                .lineLimit(1)
            case "press":
                pressRow(u: u)
            default:
                awardSeal
            }
        }
        .minimumScaleFactor(0.5)
        .frame(width: elementWidth, height: elementHeight)
    }

    private var ratingValue: CGFloat {
        CGFloat(min(1, max(0, element.progressValue ?? 1)))
    }

    private func laurel<Content: View>(u: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 6 * u) {
            Image(systemName: "laurel.leading")
                .font(.system(size: 62 * u))
                .foregroundStyle(primaryFill)
            VStack(spacing: 2 * u, content: content)
                .frame(maxWidth: 122 * u)
            Image(systemName: "laurel.trailing")
                .font(.system(size: 62 * u))
                .foregroundStyle(primaryFill)
        }
    }

    private func reviewCard(u: CGFloat) -> some View {
        let style = element.fillStyle
        let ink: Color = style == .light
            ? Color(hex: 0x151722)
            : (style == .dark ? .white : primaryFill.readableForeground)
        let starColor: Color = style == .light || style == .dark ? Color(hex: 0xFFB800) : ink
        let author = element.subtextContent ?? ""

        return VStack(alignment: .leading, spacing: 8 * u) {
            StarRow(value: ratingValue, color: starColor, track: ink.opacity(0.18), size: 14 * u)
            StableText(
                text: element.textContent ?? "", size: 13.5, weight: .semibold,
                width: elementWidth / u - 28, maxLines: 3, scale: u
            )
            .foregroundStyle(ink)
            Spacer(minLength: 0)
            if !author.isEmpty {
                HStack(spacing: 7 * u) {
                    Text(String(author.prefix(1)).uppercased())
                        .font(.system(size: 10 * u, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 22 * u, height: 22 * u)
                        .background(avatarFill(0), in: Circle())
                    Text(author)
                        .font(.system(size: 11 * u, weight: .semibold))
                        .foregroundStyle(ink.opacity(0.7))
                        .lineLimit(1)
                }
            }
        }
        .padding(14 * u)
        .frame(width: elementWidth, height: elementHeight, alignment: .topLeading)
        .background { styledCardSurface(cornerRadius: scaledCornerRadius()) }
    }

    private func avatarFill(_ index: Int) -> LinearGradient {
        let palettes: [(UInt, UInt)] = [
            (0x7C5CFF, 0xC04CFD), (0xFF7A59, 0xFF3D77), (0x12B886, 0x2ED9C3), (0x339AF0, 0x5C7CFA)
        ]
        let pair = palettes[index % palettes.count]
        return LinearGradient(
            colors: [Color(hex: pair.0), Color(hex: pair.1)], startPoint: .top, endPoint: .bottom
        )
    }

    private func avatarStack(size: CGFloat) -> some View {
        HStack(spacing: -size * 0.32) {
            ForEach(0..<4, id: \.self) { index in
                Circle()
                    .fill(avatarFill(index))
                    .overlay {
                        Image(systemName: "person.fill")
                            .font(.system(size: size * 0.5))
                            .foregroundStyle(.white.opacity(0.92))
                            .offset(y: size * 0.06)
                    }
                    .clipShape(Circle())
                    .overlay { Circle().strokeBorder(.white, lineWidth: size * 0.06) }
                    .frame(width: size, height: size)
            }
        }
    }

    private func pressRow(u: CGFloat) -> some View {
        let names = (element.textContent ?? "")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let designs: [Font.Design] = [.serif, .default, .rounded, .monospaced]
        return VStack(spacing: 7 * u) {
            Text(element.subtextContent ?? "")
                .font(.system(size: 9.5 * u, weight: .bold))
                .tracking(1.6 * u)
                .foregroundStyle(pageInk.opacity(0.62))
            HStack(spacing: 16 * u) {
                ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                    Text(name)
                        .font(.system(size: 16 * u, weight: .heavy, design: designs[index % designs.count]))
                        .foregroundStyle(pageInk.opacity(0.9))
                }
            }
        }
        .lineLimit(1)
    }

    private var awardSeal: some View {
        let side = min(elementWidth, elementHeight)
        let ink = primaryFill.readableForeground
        return ElementShape(kind: .burst)
            .fill(accentGradient)
            .overlay {
                Circle().strokeBorder(ink.opacity(0.4), lineWidth: side * 0.012).padding(side * 0.12)
            }
            .overlay {
                VStack(spacing: side * 0.02) {
                    Image(systemName: element.iconName ?? "trophy.fill")
                        .font(.system(size: side * 0.2, weight: .bold))
                    Text(element.textContent ?? "")
                        .font(.system(size: side * 0.115, weight: .heavy, design: .rounded))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    if let detail = element.subtextContent, !detail.isEmpty {
                        Text(detail)
                            .font(.system(size: side * 0.08, weight: .semibold))
                            .opacity(0.8)
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(ink)
                .frame(width: side * 0.62)
            }
            .frame(width: side, height: side)
            .shadow(color: Color.black.opacity(0.26), radius: side * 0.05, y: side * 0.03)
    }
}

/// Five stars filled up to `value`, including partial stars.
struct StarRow: View {
    let value: CGFloat
    let color: Color
    let track: Color
    let size: CGFloat

    var body: some View {
        stars(track)
            .overlay {
                stars(color).mask(alignment: .leading) {
                    GeometryReader { geometry in
                        Rectangle().frame(width: geometry.size.width * value)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Double(value * 5).formatted(.number.precision(.fractionLength(0...1)))) out of 5 stars")
    }

    private func stars(_ fill: Color) -> some View {
        HStack(spacing: size * 0.14) {
            ForEach(0..<5, id: \.self) { _ in
                Image(systemName: "star.fill").font(.system(size: size))
            }
        }
        .foregroundStyle(fill)
        .fixedSize()
    }
}

// MARK: - Callouts

extension ElementContentView {
    @ViewBuilder
    func renderCalloutContent() -> some View {
        let u = contentScale
        let ink = calloutInk

        switch element.variantRaw {
        case "arrow_curved": sketch(.curvedArrow)
        case "arrow_straight": sketch(.straightArrow)
        case "arrow_loop": sketch(.loopArrow)
        case "circle_sketch": sketch(.circle, weight: 0.7)
        case "underline_sketch": sketch(.underline)
        case "squiggle": sketch(.squiggle)
        case "focus_brackets": sketch(.brackets, weight: 0.8)
        case "highlight_marker":
            RoundedRectangle(cornerRadius: elementHeight * 0.2, style: .continuous)
                .fill(primaryFill.opacity(0.55))
                .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.12, d: 1, tx: elementHeight * 0.06, ty: 0))
        case "focus_ring":
            focusRing
        case "tap":
            tapIndicator
        case "speech_bubble":
            bubble(
                SpeechBubbleShape(
                    tail: CGSize(width: 22 * u, height: 14 * u), tailPosition: 0.24, tailLean: 0.5,
                    cornerRadius: 20 * u
                ),
                tailHeight: 14, fontSize: 15, padding: 14, ink: ink, u: u
            )
        case "tooltip":
            bubble(
                SpeechBubbleShape(
                    tail: CGSize(width: 18 * u, height: 10 * u), tailPosition: 0.5, cornerRadius: 12 * u
                ),
                tailHeight: 10, fontSize: 13, padding: 10, ink: ink, u: u
            )
        case "step_number":
            numberDisc(element.textContent ?? "1", size: min(elementWidth, elementHeight), ink: ink)
        case "step_label":
            HStack(spacing: 9 * u) {
                Text(element.subtextContent ?? "1")
                    .font(.system(size: 15 * u, weight: .heavy, design: .rounded))
                    .foregroundStyle(ink)
                    .frame(width: 32 * u, height: 32 * u)
                    .background(ink.opacity(0.18), in: Circle())
                Text(element.textContent ?? "")
                    .font(.system(size: 14 * u, weight: .bold))
                    .foregroundStyle(ink)
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 7 * u)
            .frame(width: elementWidth, height: elementHeight)
            .background { calloutSurface(Capsule()) }
        case "label_line":
            labelLine(u: u)
        default:
            sketch(.curvedArrow)
        }
    }

    private var calloutInk: Color {
        element.fillStyle == .light ? Color(hex: 0x151722) : primaryFill.readableForeground
    }

    private func sketch(_ kind: CalloutStroke.Kind, weight: CGFloat = 1) -> some View {
        let lineWidth = 5.5 * canvasScale * weight * lineThickness
        return CalloutStroke(kind: kind)
            .stroke(primaryFill, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            .padding(min(lineWidth / 2, min(elementWidth, elementHeight) * 0.25))
    }

    private func calloutSurface(_ shape: some Shape) -> some View {
        let fill: AnyShapeStyle
        switch element.fillStyle {
        case .gradient: fill = AnyShapeStyle(accentGradient)
        case .light: fill = AnyShapeStyle(Color.white)
        default: fill = AnyShapeStyle(primaryFill)
        }
        return shape
            .fill(fill)
            .shadow(color: Color.black.opacity(0.24), radius: 10 * canvasScale, y: 5 * canvasScale)
    }

    private func bubble(
        _ shape: SpeechBubbleShape,
        tailHeight: CGFloat,
        fontSize: CGFloat,
        padding: CGFloat,
        ink: Color,
        u: CGFloat
    ) -> some View {
        StableText(
            text: element.textContent ?? "", size: fontSize, weight: .bold, design: .rounded,
            width: elementWidth / u - padding * 2, maxLines: 3, scale: u
        )
            .foregroundStyle(ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, padding * u)
            .padding(.bottom, tailHeight * u)
            .frame(width: elementWidth, height: elementHeight)
            .background { calloutSurface(shape) }
    }

    private func numberDisc(_ text: String, size: CGFloat, ink: Color) -> some View {
        Text(text)
            .font(.system(size: size * 0.52, weight: .heavy, design: .rounded))
            .foregroundStyle(ink)
            .lineLimit(1)
            .minimumScaleFactor(0.3)
            .padding(size * 0.12)
            .frame(width: size, height: size)
            .background { calloutSurface(Circle()) }
            .overlay { Circle().strokeBorder(Color.white.opacity(0.85), lineWidth: size * 0.05) }
    }

    /// A bright ring that points at a detail without covering it.
    private var focusRing: some View {
        let width = 5 * canvasScale * lineThickness
        return ZStack {
            Ellipse().strokeBorder(primaryFill.opacity(0.28), lineWidth: width * 2.6)
            Ellipse().strokeBorder(primaryFill, lineWidth: width).padding(width * 0.8)
            Ellipse().strokeBorder(Color.white.opacity(0.7), lineWidth: width * 0.24).padding(width * 0.8)
        }
    }

    private var tapIndicator: some View {
        let side = min(elementWidth, elementHeight)
        return ZStack {
            Circle().fill(primaryFill.opacity(0.18)).frame(width: side, height: side)
            Circle().fill(primaryFill.opacity(0.32)).frame(width: side * 0.68, height: side * 0.68)
            Circle()
                .fill(primaryFill)
                .overlay { Circle().strokeBorder(.white, lineWidth: side * 0.03) }
                .frame(width: side * 0.36, height: side * 0.36)
            Image(systemName: "hand.point.up.left.fill")
                .font(.system(size: side * 0.42))
                .foregroundStyle(.white)
                .shadow(color: Color.black.opacity(0.4), radius: side * 0.04, y: side * 0.02)
                .offset(x: side * 0.2, y: side * 0.24)
        }
    }

    private func labelLine(u: CGFloat) -> some View {
        HStack(spacing: 0) {
            Circle()
                .fill(primaryFill)
                .overlay { Circle().strokeBorder(.white, lineWidth: 2.4 * u) }
                .frame(width: 14 * u, height: 14 * u)
            Rectangle()
                .fill(primaryFill)
                .frame(minWidth: 24 * u, maxWidth: .infinity)
                .frame(height: 2.6 * u * lineThickness)
            Text(element.textContent ?? "")
                .font(.system(size: 13 * u, weight: .bold))
                .foregroundStyle(primaryFill.readableForeground)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 13 * u)
                .frame(height: 32 * u)
                .background(primaryFill, in: Capsule())
                .layoutPriority(1)
        }
        .frame(width: elementWidth, height: elementHeight)
    }
}
