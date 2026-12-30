import SwiftUI

// MARK: - UI Components

extension ElementContentView {
    /// Components that bring their own surface and would look wrong on top of a panel.
    private static let selfContainedComponents: Set<String> = ["fab", "dynamic_island", "cta_button", "chat"]

    func renderUIComponentContent(elemW: CGFloat, elemH: CGFloat) -> some View {
        let type = element.uiComponentTypeRaw ?? "search_bar"

        return ZStack {
            if element.showBackground, !Self.selfContainedComponents.contains(type) {
                tintedPanel(
                    cornerRadius: type == "toast" ? elemH / 2 : scaledCornerRadius(),
                    accent: primaryFill,
                    isLight: usesLightPanel
                )
            }
            componentBody(type, u: contentScale, accent: primaryFill, elemW: elemW, elemH: elemH)
        }
        .frame(width: elemW, height: elemH)
        // The text tokens below resolve per appearance, so a white panel gets dark text.
        .environment(\.colorScheme, usesLightPanel ? .light : .dark)
    }

    private var ink: Color { DesignTokens.Colors.onBackground }
    private var mutedInk: Color { DesignTokens.Colors.onSurfaceVariant }

    @ViewBuilder
    private func componentBody(
        _ type: String, u: CGFloat, accent: Color, elemW: CGFloat, elemH: CGFloat
    ) -> some View {
        switch type {
        case "search_bar": searchBar(u: u, accent: accent)
        case "nav_bar": navigationBar(u: u, accent: accent)
        case "tab_bar": tabBar(u: u, accent: accent)
        case "alert": alertBox(u: u, accent: accent)
        case "popup": actionSheet(u: u, accent: accent)
        case "notification": notification(u: u, accent: accent)
        case "fab": actionButton(side: min(elemW, elemH), accent: accent)
        case "dynamic_island": dynamicIsland(u: u, accent: accent)
        case "cta_button": ctaButton(u: u, accent: accent)
        case "chat": chat(u: u, accent: accent)
        case "music_player": musicPlayer(u: u, accent: accent)
        case "list_row": listRow(u: u, accent: accent)
        case "toggle_row": toggleRow(u: u, accent: accent)
        case "slider_row": sliderRow(u: u, accent: accent)
        case "segmented": segmentedControl(u: u, accent: accent)
        case "toast": toast(u: u, accent: accent)
        case "calendar_strip": calendarStrip(u: u, accent: accent)
        default:
            Text(element.name)
                .font(.system(size: 11 * u, weight: .semibold))
                .foregroundStyle(ink)
                .padding(8 * u)
        }
    }

    /// Titles live in the layer name; a name still carrying its catalog label shows sample copy.
    private func componentTitle(fallback: String, catalogName: String) -> String {
        element.name.isEmpty || element.name == catalogName ? fallback : element.name
    }

    private func iconTile(_ icon: String, size: CGFloat, accent: Color) -> some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(accent.gradient)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: icon)
                    .font(.system(size: size * 0.46, weight: .bold))
                    .foregroundStyle(accent.readableForeground)
            }
    }

    // MARK: Bars

    private func searchBar(u: CGFloat, accent: Color) -> some View {
        HStack(spacing: 8 * u) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13 * u, weight: .semibold))
                .foregroundStyle(accent)
            Text(element.textContent ?? "Search features & screens...")
                .font(.system(size: 11 * u))
                .foregroundStyle(mutedInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Image(systemName: "mic.fill")
                .font(.system(size: 11 * u))
                .foregroundStyle(mutedInk)
        }
        .padding(.horizontal, 12 * u)
    }

    private func navigationBar(u: CGFloat, accent: Color) -> some View {
        HStack(spacing: 8 * u) {
            Image(systemName: "chevron.left")
                .foregroundStyle(accent)
            Text(componentTitle(fallback: "Dashboard", catalogName: "Navigation Bar"))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Image(systemName: "ellipsis")
                .foregroundStyle(mutedInk)
        }
        .font(.system(size: 13 * u, weight: .bold))
        .padding(.horizontal, 12 * u)
    }

    private func tabBar(u: CGFloat, accent: Color) -> some View {
        HStack(spacing: 0) {
            ForEach(["house.fill", "magnifyingglass", "bell.fill", "person.fill"], id: \.self) { icon in
                let isActive = icon == "house.fill"
                VStack(spacing: 3 * u) {
                    Image(systemName: icon)
                        .font(.system(size: 14 * u, weight: .semibold))
                        .foregroundStyle(isActive ? accent : mutedInk)
                    Circle()
                        .fill(isActive ? accent : .clear)
                        .frame(width: 4 * u, height: 4 * u)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 8 * u)
    }

    private func segmentedControl(u: CGFloat, accent: Color) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(filledLines.enumerated()), id: \.offset) { index, title in
                Text(title)
                    .font(.system(size: 11 * u, weight: .bold))
                    .foregroundStyle(index == 0 ? accent.readableForeground : mutedInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background {
                        if index == 0 {
                            RoundedRectangle(cornerRadius: scaledCornerRadius() * 0.8, style: .continuous).fill(accent)
                        }
                    }
            }
        }
        .padding(4 * u)
    }

    // MARK: Dialogs

    private func alertBox(u: CGFloat, accent: Color) -> some View {
        VStack(spacing: 6 * u) {
            Text(componentTitle(fallback: "Discard Changes?", catalogName: "Alert Box"))
                .font(.system(size: 12 * u, weight: .bold))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            StableText(
                text: element.textContent ?? "Your current canvas edits will be lost.",
                size: 10, width: elementWidth / u - 20, scale: u
            )
            .foregroundStyle(mutedInk)
            .multilineTextAlignment(.center)
            HStack(spacing: 8 * u) {
                Text(element.subtextContent ?? "Cancel")
                    .foregroundStyle(mutedInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5 * u)
                    .background(DesignTokens.Colors.surfaceContainerHigh, in: Capsule())
                Text(element.tertiaryTextContent ?? "Confirm")
                    .foregroundStyle(accent.readableForeground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5 * u)
                    .background(accent, in: Capsule())
            }
            .font(.system(size: 10 * u, weight: .semibold))
            .lineLimit(1)
        }
        .padding(10 * u)
    }

    private func actionSheet(u: CGFloat, accent: Color) -> some View {
        let rows: [(String, String)] = [
            ("square.and.arrow.up", element.textContent ?? "Share"),
            ("doc.on.doc", element.subtextContent ?? "Duplicate"),
            ("heart", element.tertiaryTextContent ?? "Add to Favorites")
        ].filter { !$0.1.isEmpty }

        return VStack(spacing: 7 * u) {
            Capsule()
                .fill(mutedInk.opacity(0.45))
                .frame(width: 32 * u, height: 4 * u)
            Text(componentTitle(fallback: "Select Action", catalogName: "Popup Modal"))
                .font(.system(size: 12 * u, weight: .bold))
                .foregroundStyle(ink)
            ForEach(rows, id: \.0) { icon, title in
                HStack(spacing: 8 * u) {
                    Image(systemName: icon)
                        .foregroundStyle(accent)
                        .frame(width: 16 * u)
                    Text(title).foregroundStyle(ink)
                    Spacer(minLength: 0)
                }
                .font(.system(size: 10.5 * u, weight: .semibold))
                .padding(.horizontal, 9 * u)
                .padding(.vertical, 5.5 * u)
                .background(ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 7 * u, style: .continuous))
            }
        }
        .lineLimit(1)
        .padding(9 * u)
    }

    private func notification(u: CGFloat, accent: Color) -> some View {
        HStack(spacing: 8 * u) {
            iconTile(element.iconName ?? "bell.fill", size: 25 * u, accent: accent)
            VStack(alignment: .leading, spacing: 1 * u) {
                HStack {
                    Text(componentTitle(fallback: "StoreShot", catalogName: "Notification Banner"))
                        .font(.system(size: 10 * u, weight: .bold))
                        .foregroundStyle(ink)
                    Spacer(minLength: 4 * u)
                    Text(element.subtextContent ?? "now")
                        .font(.system(size: 8 * u))
                        .foregroundStyle(mutedInk)
                }
                Text(element.textContent ?? "Export completed successfully")
                    .font(.system(size: 9.5 * u))
                    .foregroundStyle(mutedInk)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 10 * u)
    }

    private func toast(u: CGFloat, accent: Color) -> some View {
        HStack(spacing: 8 * u) {
            Image(systemName: element.iconName ?? "checkmark.circle.fill")
                .font(.system(size: 17 * u, weight: .bold))
                .foregroundStyle(accent)
            Text(element.textContent ?? "Saved to Photos")
                .font(.system(size: 12 * u, weight: .bold))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 12 * u)
    }

    // MARK: Controls

    private func actionButton(side: CGFloat, accent: Color) -> some View {
        Circle()
            .fill(accent.gradient)
            .overlay {
                Image(systemName: element.iconName ?? "plus")
                    .font(.system(size: side * 0.4, weight: .bold))
                    .foregroundStyle(accent.readableForeground)
            }
            .shadow(color: accent.opacity(0.5), radius: side * 0.12, y: side * 0.06)
            .frame(width: side, height: side)
    }

    private func dynamicIsland(u: CGFloat, accent: Color) -> some View {
        Capsule()
            .fill(Color.black)
            .overlay {
                HStack(spacing: 6 * u) {
                    Image(systemName: element.iconName ?? "phone.fill")
                        .font(.system(size: 10 * u, weight: .bold))
                        .foregroundStyle(accent)
                    Text(componentTitle(fallback: "Live Call", catalogName: "Dynamic Island"))
                        .font(.system(size: 10 * u, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    Image(systemName: "waveform")
                        .font(.system(size: 11 * u, weight: .bold))
                        .foregroundStyle(accent)
                }
                .padding(.horizontal, 13 * u)
            }
    }

    private func ctaButton(u: CGFloat, accent: Color) -> some View {
        Capsule()
            .fill(accentGradient)
            .overlay {
                Capsule().fill(
                    LinearGradient(colors: [.white.opacity(0.25), .clear], startPoint: .top, endPoint: .center)
                )
            }
            .overlay {
                HStack(spacing: 7 * u) {
                    Text(element.textContent ?? "Get Started")
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Image(systemName: element.iconName ?? "arrow.right")
                }
                .font(.system(size: 16 * u, weight: .bold, design: .rounded))
                .foregroundStyle(accent.readableForeground)
                .padding(.horizontal, 16 * u)
            }
            .shadow(color: accent.opacity(0.45), radius: 12 * canvasScale, y: 6 * canvasScale)
    }

    private func toggleRow(u: CGFloat, accent: Color) -> some View {
        HStack(spacing: 10 * u) {
            iconTile(element.iconName ?? "moon.fill", size: 27 * u, accent: accent)
            Text(element.textContent ?? "Dark Mode")
                .font(.system(size: 12.5 * u, weight: .semibold))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Capsule()
                .fill(Color(hex: 0x34C759))
                .frame(width: 36 * u, height: 21 * u)
                .overlay(alignment: .trailing) {
                    Circle().fill(.white).padding(2 * u).shadow(color: .black.opacity(0.2), radius: 1.5 * u)
                }
        }
        .padding(.horizontal, 11 * u)
    }

    private func sliderRow(u: CGFloat, accent: Color) -> some View {
        let value = CGFloat(min(1, max(0, element.progressValue ?? 0.6)))
        return VStack(alignment: .leading, spacing: 7 * u) {
            HStack {
                Text(element.textContent ?? "Brightness").foregroundStyle(ink)
                Spacer(minLength: 0)
                Text("\(Int((value * 100).rounded()))%").foregroundStyle(accent)
            }
            .font(.system(size: 10.5 * u, weight: .bold))
            .lineLimit(1)
            GeometryReader { geometry in
                let knob = 15 * u
                let x = (geometry.size.width - knob) * value
                ZStack(alignment: .leading) {
                    Capsule().fill(ink.opacity(0.14)).frame(height: 5 * u)
                    Capsule().fill(accent).frame(width: x + knob / 2, height: 5 * u)
                    Circle()
                        .fill(.white)
                        .shadow(color: .black.opacity(0.3), radius: 2 * u, y: u)
                        .frame(width: knob, height: knob)
                        .offset(x: x)
                }
                .frame(height: geometry.size.height)
            }
            .frame(height: 15 * u)
        }
        .padding(.horizontal, 12 * u)
    }

    // MARK: Content

    private func listRow(u: CGFloat, accent: Color) -> some View {
        HStack(spacing: 10 * u) {
            iconTile(element.iconName ?? "bolt.fill", size: 29 * u, accent: accent)
            VStack(alignment: .leading, spacing: 1 * u) {
                Text(element.name)
                    .font(.system(size: 12 * u, weight: .bold))
                    .foregroundStyle(ink)
                Text(element.textContent ?? "")
                    .font(.system(size: 9.5 * u))
                    .foregroundStyle(mutedInk)
            }
            .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Text(element.subtextContent ?? "")
                .font(.system(size: 11 * u, weight: .bold))
                .foregroundStyle(accent)
        }
        .lineLimit(1)
        .padding(.horizontal, 10 * u)
    }

    private func chat(u: CGFloat, accent: Color) -> some View {
        VStack(spacing: 7 * u) {
            chatBubble(
                element.textContent ?? "", fill: usesLightPanel ? .white : Color(hex: 0x2B2E3D),
                ink: ink, isMine: false, u: u
            )
            chatBubble(
                element.subtextContent ?? "", fill: accent, ink: accent.readableForeground, isMine: true, u: u
            )
        }
    }

    private func chatBubble(_ text: String, fill: Color, ink: Color, isMine: Bool, u: CGFloat) -> some View {
        HStack(spacing: 0) {
            if isMine { Spacer(minLength: 26 * u) }
            StableText(text: text, size: 12, width: elementWidth / u - 50, scale: u)
                .foregroundStyle(ink)
                .padding(.horizontal, 12 * u)
                .padding(.vertical, 8 * u)
                .background(
                    fill,
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: 15 * u,
                        bottomLeadingRadius: isMine ? 15 * u : 4 * u,
                        bottomTrailingRadius: isMine ? 4 * u : 15 * u,
                        topTrailingRadius: 15 * u,
                        style: .continuous
                    )
                )
                .shadow(color: .black.opacity(0.2), radius: 8 * canvasScale, y: 4 * canvasScale)
            if !isMine { Spacer(minLength: 26 * u) }
        }
    }

    private func musicPlayer(u: CGFloat, accent: Color) -> some View {
        let value = CGFloat(min(1, max(0, element.progressValue ?? 0.4)))
        return VStack(spacing: 8 * u) {
            HStack(spacing: 9 * u) {
                RoundedRectangle(cornerRadius: 8 * u, style: .continuous)
                    .fill(accentGradient)
                    .frame(width: 34 * u, height: 34 * u)
                    .overlay {
                        Image(systemName: element.iconName ?? "music.note")
                            .font(.system(size: 15 * u, weight: .bold))
                            .foregroundStyle(accent.readableForeground)
                    }
                VStack(alignment: .leading, spacing: 1 * u) {
                    Text(element.name)
                        .font(.system(size: 12 * u, weight: .bold))
                        .foregroundStyle(ink)
                    Text(element.textContent ?? "")
                        .font(.system(size: 9.5 * u))
                        .foregroundStyle(mutedInk)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .layoutPriority(1)
                Spacer(minLength: 0)
                HStack(spacing: 7 * u) {
                    Image(systemName: "backward.fill")
                    Image(systemName: "pause.fill").font(.system(size: 17 * u))
                    Image(systemName: "forward.fill")
                }
                .font(.system(size: 11 * u))
                .foregroundStyle(ink)
            }
            Capsule()
                .fill(ink.opacity(0.16))
                .overlay(alignment: .leading) {
                    GeometryReader { geometry in
                        Capsule().fill(accent).frame(width: geometry.size.width * value)
                    }
                }
                .frame(height: 4 * u)
        }
        .padding(.horizontal, 11 * u)
    }

    private func calendarStrip(u: CGFloat, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 7 * u) {
            Text(element.textContent ?? "This Week")
                .font(.system(size: 11 * u, weight: .bold))
                .foregroundStyle(ink)
                .lineLimit(1)
            HStack(spacing: 0) {
                ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { index, day in
                    let isToday = index == 3
                    VStack(spacing: 3 * u) {
                        Text(day)
                            .font(.system(size: 8 * u, weight: .semibold))
                            .foregroundStyle(mutedInk)
                        Text("\(index + 12)")
                            .font(.system(size: 11 * u, weight: .bold, design: .rounded))
                            .foregroundStyle(isToday ? accent.readableForeground : ink)
                            .frame(width: 23 * u, height: 23 * u)
                            .background(isToday ? accent : (index < 3 ? accent.opacity(0.22) : .clear), in: Circle())
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 10 * u)
    }
}
