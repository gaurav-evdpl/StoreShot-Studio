import SwiftUI

// MARK: - Mock App Screen

/// The sample app interface drawn inside a device frame until a real screenshot is imported.
///
/// Every measurement is multiplied by `unit`, which comes from the width the screen is given. The
/// mock therefore keeps the same proportions in a 30pt page chip, on the editor canvas at any
/// zoom or element size, and in a full-resolution export.
struct MockAppScreenView: View {
    let style: MockScreenStyle
    let accent: Color

    /// The width, in points, at which `unit` equals 1.
    private static let designWidth: CGFloat = 200

    var body: some View {
        GeometryReader { geometry in
            let screen = style.content
            let palette = MockPalette(isLight: screen.isLight, accent: accent)

            MockScreenLayout(
                screen: screen,
                palette: palette,
                unit: max(0.01, geometry.size.width / Self.designWidth)
            )
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
            .background(palette.background)
            .clipped()
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Screen Catalog

/// Stored on a screenshot element as `placeholderStyleRaw`.
///
/// Projects saved before the field existed decode it as `nil`, which resolves to `.finance` — the
/// dashboard those projects already showed.
enum MockScreenStyle: String, CaseIterable {
    case finance
    case spending
    case paymentCards
    case fitness
    case training
    case focus
    case storefront
    case checkout
    case explore
    case itinerary
    case contentCalendar
    case audience

    init(storedValue: String?) {
        self = storedValue.flatMap(MockScreenStyle.init(rawValue:)) ?? .finance
    }

    var content: MockScreenContent {
        switch self {
        case .finance:
            return MockScreenContent(
                title: "Overview",
                subtitle: "Good morning, Alex",
                sections: [
                    .hero(label: "Total balance", value: "$45,392", detail: "+2.4% today"),
                    .actions([
                        ("arrow.up", "Send"), ("arrow.down", "Request"),
                        ("plus", "Top up"), ("ellipsis", "More")
                    ]),
                    .header("Recent activity"),
                    .rows([
                        ("cart.fill", "Groceries", "Today", "-$64.20"),
                        ("briefcase.fill", "Salary", "Yesterday", "+$4,200"),
                        ("bolt.fill", "Electricity", "Mon", "-$88.00")
                    ])
                ],
                tabs: ["house.fill", "chart.bar.fill", "creditcard.fill", "person.fill"]
            )
        case .spending:
            return MockScreenContent(
                title: "Spending",
                subtitle: "This week",
                sections: [
                    .bars(label: "Total spent", value: "$1,284", values: [0.42, 0.68, 0.5, 0.92, 0.6, 0.78, 0.36]),
                    .header("Top categories"),
                    .progress([
                        ("Dining", 0.72, "$420"), ("Travel", 0.54, "$310"), ("Software", 0.36, "$198")
                    ])
                ],
                tabs: ["house.fill", "chart.bar.fill", "creditcard.fill", "person.fill"],
                selectedTab: 1
            )
        case .paymentCards:
            return MockScreenContent(
                title: "Cards",
                subtitle: "2 active",
                sections: [
                    .paymentCard(name: "Team card", number: "•••• 4821"),
                    .progress([("Monthly limit", 0.62, "$6.2k")]),
                    .header("Approvals"),
                    .rows([
                        ("person.fill", "Design tools", "Maya", "$240"),
                        ("airplane", "Flight to Berlin", "Jon", "$386"),
                        ("desktopcomputer", "New monitor", "Priya", "$520")
                    ])
                ],
                tabs: ["house.fill", "chart.bar.fill", "creditcard.fill", "person.fill"],
                selectedTab: 2
            )
        case .fitness:
            return MockScreenContent(
                title: "Today",
                subtitle: "Day 7 of your streak",
                sections: [
                    .ring(value: 0.78, label: "78%", caption: "Move goal"),
                    .tiles([
                        ("flame.fill", "642", "kcal"), ("figure.run", "8.2", "km"),
                        ("heart.fill", "128", "bpm"), ("moon.fill", "7.5", "hours")
                    ]),
                    .header("Up next"),
                    .rows([("figure.strengthtraining.traditional", "Upper body", "32 min", "Start")])
                ],
                tabs: ["house.fill", "figure.run", "chart.bar.fill", "person.fill"]
            )
        case .training:
            return MockScreenContent(
                title: "Progress",
                subtitle: "Last 7 days",
                sections: [
                    .line(label: "Training load", value: "+18%", values: [0.3, 0.42, 0.36, 0.58, 0.52, 0.74, 0.9]),
                    .header("Personal bests"),
                    .rows([
                        ("figure.run", "5 km run", "24:18", "-0:42"),
                        ("dumbbell.fill", "Deadlift", "110 kg", "+5 kg"),
                        ("figure.outdoor.cycle", "Ride", "42 km", "+6 km")
                    ])
                ],
                tabs: ["house.fill", "figure.run", "chart.bar.fill", "person.fill"],
                selectedTab: 2
            )
        case .focus:
            return MockScreenContent(
                title: "Today",
                subtitle: "3 tasks left",
                isLight: true,
                sections: [
                    .hero(label: "Focus session", value: "42:00", detail: "Deep work"),
                    .header("Tasks"),
                    .checklist([
                        ("Plan the week", true), ("Write launch notes", true),
                        ("Review designs", false), ("Call with Sam", false), ("Read 20 pages", false)
                    ])
                ],
                tabs: ["checklist", "timer", "calendar", "person.fill"]
            )
        case .storefront:
            return MockScreenContent(
                title: "Discover",
                subtitle: "New this week",
                isLight: true,
                sections: [
                    .banner(icon: "bag.fill", title: "Autumn edit", detail: "Up to 30% off"),
                    .header("Popular"),
                    .products([
                        ("shoe.fill", "Trail runner", "$89"), ("handbag.fill", "Day tote", "$64"),
                        ("eyeglasses", "Frames", "$120"), ("tshirt.fill", "Linen tee", "$32")
                    ])
                ],
                tabs: ["house.fill", "magnifyingglass", "bag.fill", "person.fill"]
            )
        case .checkout:
            return MockScreenContent(
                title: "Checkout",
                subtitle: "2 items",
                isLight: true,
                sections: [
                    .rows([
                        ("shoe.fill", "Trail runner", "Size 9", "$89"),
                        ("tshirt.fill", "Linen tee", "Medium", "$32")
                    ]),
                    .header("Payment"),
                    .paymentCard(name: "Personal", number: "•••• 1108"),
                    .rows([("shippingbox.fill", "Delivery", "Tomorrow", "Free")]),
                    .button("Pay $121.00")
                ],
                tabs: []
            )
        case .explore:
            return MockScreenContent(
                title: "Explore",
                subtitle: "Lisbon, Portugal",
                sections: [
                    .map,
                    .header("Saved nearby"),
                    .rows([
                        ("fork.knife", "Mercado", "350 m", "4.8"),
                        ("building.columns.fill", "Old town", "1.2 km", "4.9"),
                        ("cup.and.saucer.fill", "Rooftop café", "600 m", "4.7")
                    ])
                ],
                tabs: ["map.fill", "calendar", "heart.fill", "person.fill"]
            )
        case .itinerary:
            return MockScreenContent(
                title: "Day 2",
                subtitle: "Thursday in Lisbon",
                sections: [
                    .banner(icon: "tram.fill", title: "Alfama walk", detail: "4 stops · 3.1 km"),
                    .header("Schedule"),
                    .timeline([
                        ("09:00", "Breakfast", "Rooftop café"), ("10:30", "Castle visit", "Tickets saved"),
                        ("13:00", "Lunch", "Mercado"), ("16:00", "River cruise", "Pier 4")
                    ])
                ],
                tabs: ["map.fill", "calendar", "heart.fill", "person.fill"],
                selectedTab: 1
            )
        case .contentCalendar:
            return MockScreenContent(
                title: "Calendar",
                subtitle: "6 posts scheduled",
                sections: [
                    .calendar(highlighted: [3, 5, 9, 12, 16, 20]),
                    .header("Up next"),
                    .rows([
                        ("play.rectangle.fill", "Studio tour", "Today, 18:00", "Video"),
                        ("photo.fill", "Launch carousel", "Fri, 09:00", "Post"),
                        ("mic.fill", "Episode 12", "Sat, 11:00", "Audio")
                    ])
                ],
                tabs: ["calendar", "plus.app.fill", "chart.bar.fill", "person.fill"]
            )
        case .audience:
            return MockScreenContent(
                title: "Insights",
                subtitle: "Last 30 days",
                sections: [
                    .line(label: "Followers", value: "48.2K", values: [0.2, 0.28, 0.4, 0.38, 0.56, 0.72, 0.94]),
                    .tiles([
                        ("eye.fill", "1.2M", "views"), ("heart.fill", "86K", "likes"),
                        ("bubble.left.fill", "4.1K", "replies"), ("arrowshape.turn.up.right.fill", "9.3K", "shares")
                    ])
                ],
                tabs: ["calendar", "plus.app.fill", "chart.bar.fill", "person.fill"],
                selectedTab: 2
            )
        }
    }
}

struct MockScreenContent {
    enum Section {
        case hero(label: String, value: String, detail: String)
        case actions([(icon: String, title: String)])
        case header(String)
        case rows([(icon: String, title: String, detail: String, value: String)])
        case bars(label: String, value: String, values: [CGFloat])
        case line(label: String, value: String, values: [CGFloat])
        case progress([(title: String, value: CGFloat, label: String)])
        case paymentCard(name: String, number: String)
        case ring(value: CGFloat, label: String, caption: String)
        case tiles([(icon: String, value: String, caption: String)])
        case checklist([(title: String, isDone: Bool)])
        case banner(icon: String, title: String, detail: String)
        case products([(icon: String, title: String, price: String)])
        case button(String)
        case map
        case timeline([(time: String, title: String, detail: String)])
        case calendar(highlighted: Set<Int>)
    }

    let title: String
    let subtitle: String
    var isLight = false
    let sections: [Section]
    let tabs: [String]
    var selectedTab = 0
}

// MARK: - Palette

private struct MockPalette {
    let isLight: Bool
    let accent: Color

    var background: Color { isLight ? Color(hex: 0xF6F6F9) : Color(hex: 0x0D0E16) }
    var surface: Color { isLight ? .white : Color(hex: 0x1A1C28) }
    var primaryText: Color { isLight ? Color(hex: 0x15161F) : Color(hex: 0xF5F5FA) }
    var secondaryText: Color { isLight ? Color(hex: 0x7A7D8C) : Color(hex: 0x9498AB) }
    var hairline: Color { isLight ? Color.black.opacity(0.07) : Color.white.opacity(0.08) }
    var onAccent: Color { accent.readableForeground }
}

// MARK: - Layout

private struct MockScreenLayout: View {
    let screen: MockScreenContent
    let palette: MockPalette
    let unit: CGFloat

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 11 * unit) {
                titleBar

                ForEach(Array(screen.sections.enumerated()), id: \.offset) { _, section in
                    view(for: section)
                }
            }
            .padding(.horizontal, 14 * unit)
            // Clears the display cutout.
            .padding(.top, 30 * unit)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if !screen.tabs.isEmpty {
                tabBar
            }
        }
    }

    private var titleBar: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 1 * unit) {
                label(screen.subtitle, size: 8, weight: .medium, color: palette.secondaryText)
                label(screen.title, size: 18, weight: .bold)
            }
            Spacer(minLength: 0)
            Circle()
                .fill(palette.accent.opacity(0.2))
                .frame(width: 24 * unit, height: 24 * unit)
                .overlay { symbol("person.fill", size: 10, color: palette.accent) }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(screen.tabs.enumerated()), id: \.offset) { index, icon in
                symbol(
                    icon,
                    size: 13,
                    color: index == screen.selectedTab ? palette.accent : palette.secondaryText
                )
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 11 * unit)
        .padding(.bottom, 20 * unit)
        .background(palette.surface)
        .overlay(alignment: .top) {
            Rectangle().fill(palette.hairline).frame(height: 0.7 * unit)
        }
    }

    // MARK: Sections

    @ViewBuilder
    private func view(for section: MockScreenContent.Section) -> some View {
        switch section {
        case .hero(let title, let value, let detail):
            VStack(alignment: .leading, spacing: 3 * unit) {
                label(title, size: 9, weight: .medium, color: palette.onAccent.opacity(0.78))
                label(value, size: 25, weight: .bold, color: palette.onAccent)
                label(detail, size: 8.5, weight: .semibold, color: palette.onAccent)
                    .padding(.horizontal, 7 * unit)
                    .padding(.vertical, 3 * unit)
                    .background(palette.onAccent.opacity(0.16), in: Capsule())
                    .padding(.top, 3 * unit)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(13 * unit)
            .background(accentGradient, in: rounded(16))

        case .actions(let actions):
            HStack(spacing: 0) {
                ForEach(Array(actions.enumerated()), id: \.offset) { _, action in
                    VStack(spacing: 4 * unit) {
                        Circle()
                            .fill(palette.surface)
                            .frame(width: 30 * unit, height: 30 * unit)
                            .overlay { symbol(action.icon, size: 11, color: palette.accent) }
                        label(action.title, size: 7.5, weight: .medium, color: palette.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

        case .header(let title):
            label(title, size: 11, weight: .bold)
                .padding(.top, 1 * unit)

        case .rows(let rows):
            VStack(spacing: 6 * unit) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 8 * unit) {
                        iconTile(row.icon)
                        VStack(alignment: .leading, spacing: 1 * unit) {
                            label(row.title, size: 9.5, weight: .semibold)
                            label(row.detail, size: 7.5, weight: .regular, color: palette.secondaryText)
                        }
                        Spacer(minLength: 0)
                        label(row.value, size: 9, weight: .bold, color: palette.accentText)
                    }
                    .padding(7 * unit)
                    .background(palette.surface, in: rounded(11))
                }
            }

        case .bars(let title, let value, let values):
            panel {
                metric(title: title, value: value)
                HStack(alignment: .bottom, spacing: 7 * unit) {
                    ForEach(Array(values.enumerated()), id: \.offset) { _, amount in
                        rounded(4)
                            .fill(palette.accent.opacity(amount == values.max() ? 1 : 0.34))
                            .frame(height: 82 * unit * amount)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 82 * unit, alignment: .bottom)
            }

        case .line(let title, let value, let values):
            panel {
                metric(title: title, value: value)
                ZStack {
                    TrendShape(values: values, isClosed: true)
                        .fill(
                            LinearGradient(
                                colors: [palette.accent.opacity(0.4), palette.accent.opacity(0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    TrendShape(values: values, isClosed: false)
                        .stroke(
                            palette.accent,
                            style: StrokeStyle(lineWidth: 2.4 * unit, lineCap: .round, lineJoin: .round)
                        )
                }
                .frame(height: 78 * unit)
            }

        case .progress(let items):
            panel {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(spacing: 4 * unit) {
                        HStack {
                            label(item.title, size: 9, weight: .semibold)
                            Spacer(minLength: 0)
                            label(item.label, size: 8.5, weight: .medium, color: palette.secondaryText)
                        }
                        GeometryReader { geometry in
                            Capsule().fill(palette.hairline)
                            Capsule()
                                .fill(palette.accent)
                                .frame(width: geometry.size.width * item.value)
                        }
                        .frame(height: 5 * unit)
                    }
                }
            }

        case .paymentCard(let name, let number):
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    label(name, size: 10, weight: .semibold, color: palette.onAccent)
                    Spacer(minLength: 0)
                    symbol("wave.3.right", size: 11, color: palette.onAccent.opacity(0.8))
                }
                Spacer(minLength: 0)
                label(number, size: 13, weight: .semibold, color: palette.onAccent)
            }
            .padding(13 * unit)
            .frame(height: 96 * unit)
            .background(accentGradient, in: rounded(14))

        case .ring(let value, let title, let caption):
            ZStack {
                Circle()
                    .stroke(palette.surface, lineWidth: 13 * unit)
                Circle()
                    .trim(from: 0, to: value)
                    .stroke(palette.accent, style: StrokeStyle(lineWidth: 13 * unit, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    label(title, size: 25, weight: .bold)
                    label(caption, size: 8.5, weight: .medium, color: palette.secondaryText)
                }
            }
            .frame(width: 112 * unit, height: 112 * unit)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7 * unit)

        case .tiles(let tiles):
            grid(spacing: 7, count: tiles.count) { index in
                let tile = tiles[index]
                VStack(alignment: .leading, spacing: 4 * unit) {
                    symbol(tile.icon, size: 11, color: palette.accent)
                    HStack(alignment: .firstTextBaseline, spacing: 3 * unit) {
                        label(tile.value, size: 14, weight: .bold)
                        label(tile.caption, size: 7.5, weight: .medium, color: palette.secondaryText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(9 * unit)
                .background(palette.surface, in: rounded(12))
            }

        case .checklist(let items):
            VStack(spacing: 6 * unit) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(spacing: 8 * unit) {
                        symbol(
                            item.isDone ? "checkmark.circle.fill" : "circle",
                            size: 13,
                            color: item.isDone ? palette.accentText : palette.secondaryText.opacity(0.6)
                        )
                        label(
                            item.title,
                            size: 10,
                            weight: .medium,
                            color: item.isDone ? palette.secondaryText : palette.primaryText
                        )
                        .strikethrough(item.isDone)
                        Spacer(minLength: 0)
                    }
                    .padding(10 * unit)
                    .background(palette.surface, in: rounded(11))
                }
            }

        case .banner(let icon, let title, let detail):
            VStack(alignment: .leading, spacing: 2 * unit) {
                Spacer(minLength: 0)
                label(title, size: 15, weight: .bold, color: palette.onAccent)
                label(detail, size: 9, weight: .medium, color: palette.onAccent.opacity(0.8))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12 * unit)
            .frame(height: 104 * unit)
            .background(alignment: .topTrailing) {
                symbol(icon, size: 54, color: palette.onAccent.opacity(0.22))
                    .padding(10 * unit)
            }
            .background(accentGradient, in: rounded(16))

        case .products(let products):
            grid(spacing: 8, count: products.count) { index in
                let product = products[index]
                VStack(alignment: .leading, spacing: 3 * unit) {
                    rounded(9)
                        .fill(palette.accent.opacity(0.13))
                        .frame(height: 58 * unit)
                        .overlay { symbol(product.icon, size: 23, color: palette.accent) }
                    label(product.title, size: 8.5, weight: .semibold)
                    label(product.price, size: 8.5, weight: .bold, color: palette.accentText)
                }
                .padding(6 * unit)
                .background(palette.surface, in: rounded(13))
            }

        case .button(let title):
            label(title, size: 11, weight: .bold, color: palette.onAccent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12 * unit)
                .background(palette.accent, in: Capsule())

        case .map:
            mapView

        case .timeline(let entries):
            VStack(spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                    HStack(alignment: .top, spacing: 8 * unit) {
                        label(entry.time, size: 8.5, weight: .semibold, color: palette.secondaryText)
                            .frame(width: 27 * unit, alignment: .leading)
                        VStack(spacing: 0) {
                            Circle()
                                .fill(palette.accent)
                                .frame(width: 8 * unit, height: 8 * unit)
                            Rectangle()
                                .fill(palette.accent.opacity(index == entries.count - 1 ? 0 : 0.35))
                                .frame(width: 1.4 * unit, height: 30 * unit)
                        }
                        VStack(alignment: .leading, spacing: 1 * unit) {
                            label(entry.title, size: 10, weight: .semibold)
                            label(entry.detail, size: 8, weight: .regular, color: palette.secondaryText)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(11 * unit)
            .background(palette.surface, in: rounded(14))

        case .calendar(let highlighted):
            panel {
                VStack(spacing: 5 * unit) {
                    ForEach(0..<4, id: \.self) { week in
                        HStack(spacing: 0) {
                            ForEach(1..<8, id: \.self) { weekday in
                                let day = week * 7 + weekday
                                let isActive = highlighted.contains(day)
                                label(
                                    "\(day)",
                                    size: 8.5,
                                    weight: isActive ? .bold : .medium,
                                    color: isActive ? palette.onAccent : palette.secondaryText
                                )
                                .frame(width: 19 * unit, height: 19 * unit)
                                .background(isActive ? palette.accent : .clear, in: Circle())
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
        }
    }

    private var mapView: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height

            ZStack {
                palette.surface

                Path { path in
                    path.move(to: CGPoint(x: 0, y: height * 0.32))
                    path.addLine(to: CGPoint(x: width, y: height * 0.14))
                    path.move(to: CGPoint(x: 0, y: height * 0.8))
                    path.addLine(to: CGPoint(x: width, y: height * 0.58))
                    path.move(to: CGPoint(x: width * 0.3, y: 0))
                    path.addLine(to: CGPoint(x: width * 0.42, y: height))
                    path.move(to: CGPoint(x: width * 0.72, y: 0))
                    path.addLine(to: CGPoint(x: width * 0.84, y: height))
                }
                .stroke(palette.hairline, lineWidth: 6 * unit)

                Path { path in
                    path.move(to: CGPoint(x: width * 0.2, y: height * 0.76))
                    path.addCurve(
                        to: CGPoint(x: width * 0.78, y: height * 0.36),
                        control1: CGPoint(x: width * 0.36, y: height * 0.2),
                        control2: CGPoint(x: width * 0.6, y: height * 0.95)
                    )
                }
                .stroke(palette.accent, style: StrokeStyle(lineWidth: 3 * unit, lineCap: .round))

                Circle()
                    .fill(palette.accent)
                    .stroke(.white, lineWidth: 2 * unit)
                    .frame(width: 11 * unit, height: 11 * unit)
                    .position(x: width * 0.2, y: height * 0.76)

                symbol("mappin.circle.fill", size: 24, color: palette.accent)
                    .background(.white, in: Circle().inset(by: 3 * unit))
                    .position(x: width * 0.78, y: height * 0.32)
            }
        }
        .frame(height: 142 * unit)
        .clipShape(rounded(16))
    }

    // MARK: Building Blocks

    private var accentGradient: LinearGradient {
        LinearGradient(
            colors: [palette.accent, palette.accent.opacity(0.74)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private func rounded(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius * unit, style: .continuous)
    }

    private func label(
        _ text: String,
        size: CGFloat,
        weight: Font.Weight,
        color: Color? = nil
    ) -> Text {
        Text(text)
            .font(.system(size: size * unit, weight: weight))
            .foregroundStyle(color ?? palette.primaryText)
    }

    private func symbol(_ name: String, size: CGFloat, color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: size * unit, weight: .semibold))
            .foregroundStyle(color)
    }

    private func iconTile(_ name: String) -> some View {
        rounded(8)
            .fill(palette.accent.opacity(0.17))
            .frame(width: 25 * unit, height: 25 * unit)
            .overlay { symbol(name, size: 11, color: palette.accentText) }
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1 * unit) {
            label(title, size: 9, weight: .medium, color: palette.secondaryText)
            label(value, size: 21, weight: .bold)
        }
    }

    private func panel<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9 * unit, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12 * unit)
            .background(palette.surface, in: rounded(15))
    }

    /// A two-column grid. `LazyVGrid` is avoided because `ImageRenderer` can skip lazy content.
    private func grid<Cell: View>(
        spacing: CGFloat,
        count: Int,
        @ViewBuilder cell: @escaping (Int) -> Cell
    ) -> some View {
        VStack(spacing: spacing * unit) {
            ForEach(Array(stride(from: 0, to: count, by: 2)), id: \.self) { start in
                HStack(spacing: spacing * unit) {
                    ForEach(start..<min(start + 2, count), id: \.self) { index in
                        cell(index)
                    }
                }
            }
        }
    }
}

private extension MockPalette {
    /// Pale accents disappear as small text on a light screen, so those use the body color.
    var accentText: Color {
        isLight && accent.isPerceptuallyLight ? primaryText : accent
    }
}

// MARK: - Trend Line

/// A smooth line through evenly spaced 0...1 values, optionally closed for an area fill.
struct TrendShape: Shape {
    let values: [CGFloat]
    let isClosed: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard values.count > 1 else { return path }

        let step = rect.width / CGFloat(values.count - 1)
        let points = values.enumerated().map { index, value in
            CGPoint(x: rect.minX + CGFloat(index) * step, y: rect.maxY - value * rect.height)
        }

        path.move(to: points[0])
        for (previous, next) in zip(points, points.dropFirst()) {
            let middle = (previous.x + next.x) / 2
            path.addCurve(
                to: next,
                control1: CGPoint(x: middle, y: previous.y),
                control2: CGPoint(x: middle, y: next.y)
            )
        }

        if isClosed {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

// MARK: - Contrast

extension Color {
    /// Whether dark content reads better than white on top of this color.
    var isPerceptuallyLight: Bool {
        let components = resolve(in: EnvironmentValues())
        let luminance = 0.2126 * Double(components.linearRed)
            + 0.7152 * Double(components.linearGreen)
            + 0.0722 * Double(components.linearBlue)
        return luminance > 0.36
    }

    /// Ink that stays legible on a solid fill of this color.
    var readableForeground: Color {
        isPerceptuallyLight ? Color(hex: 0x10121F) : .white
    }
}
