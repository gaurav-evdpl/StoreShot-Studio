import Foundation

// MARK: - Elements Library Catalog

public enum ElementCatalog {
    public static let all: [ElementItem] =
        text + socialProof + callouts + badges + cards + decorations + shapes + icons + stickers
            + charts + uiComponents

    public static func items(in category: ElementCategoryType) -> [ElementItem] {
        all.filter { $0.category == category }
    }

    public static func search(_ query: String, in category: ElementCategoryType? = nil) -> [ElementItem] {
        all.filter { (category == nil || $0.category == category) && $0.matches(query) }
    }

    /// Adds an element to a page and returns its id.
    ///
    /// Template layers use stacking positions far above the number of layers, so new elements
    /// take the actual top position instead of the element count, which hid them behind.
    public static func insert(
        _ item: ElementItem,
        into page: inout ScreenshotPage,
        canvasAspectRatio: Double
    ) -> UUID {
        var element = item.makeElement(canvasAspectRatio: canvasAspectRatio)

        if item.isBackdrop {
            page.elements = LayerStacking.normalized(page.elements)
            for index in page.elements.indices { page.elements[index].zIndex += 1 }
            element.zIndex = 0
        } else {
            element.zIndex = LayerStacking.nextTopIndex(in: page.elements)
            // Step aside when the same spot is taken, so adding twice visibly adds two.
            while page.elements.contains(where: {
                abs($0.normalizedCenterX - element.normalizedCenterX) < 0.005
                    && abs($0.normalizedCenterY - element.normalizedCenterY) < 0.005
            }), element.normalizedCenterY < 0.9 {
                element.normalizedCenterX += 0.03
                element.normalizedCenterY += 0.03
            }
        }

        page.elements.append(element)
        return element.id
    }

    // MARK: Colors

    private enum Tint {
        static let violet = "#6c5ce7"
        static let pink = "#ff5fa2"
        static let blue = "#3b82f6"
        static let cyan = "#00d2ff"
        static let green = "#1fb864"
        static let gold = "#ffc83d"
        static let orange = "#ff8a3d"
        static let red = "#ff4757"
        static let ink = "#151722"
        static let white = "#ffffff"
    }

    // MARK: Builder

    private static func item(
        _ category: ElementCategoryType,
        _ kind: String,
        _ title: String,
        _ prototype: CanvasElement,
        size: CGSize? = nil,
        scale: CGFloat = 1.4,
        center: CGPoint = CGPoint(x: 0.5, y: 0.5),
        subcategory: String? = nil,
        keywords: [String] = [],
        isBackdrop: Bool = false
    ) -> ElementItem {
        let design = ElementContentScale.designSize(for: prototype)
        return ElementItem(
            kind: kind,
            title: title,
            category: category,
            subcategory: subcategory,
            keywords: keywords,
            size: size ?? CGSize(width: design.width * scale, height: design.height * scale),
            center: center,
            isBackdrop: isBackdrop,
            prototype: prototype
        )
    }

    // MARK: Text

    private static func textItem(
        _ kind: String,
        _ title: String,
        _ sample: String,
        fontSize: Double,
        size: CGSize,
        style: ElementTextStyle = .plain,
        color: String = "#ffffff",
        secondary: String? = nil,
        font: String? = nil,
        y: CGFloat = 0.22,
        keywords: [String] = []
    ) -> ElementItem {
        item(
            .text, kind, title,
            CanvasElement(
                name: title, elementType: .text, textContent: sample, textFontSize: fontSize,
                textColorHex: color, textFontFamily: font, textStyleRaw: style.rawValue,
                secondaryColorHex: secondary
            ),
            size: size, center: CGPoint(x: 0.5, y: y), keywords: keywords
        )
    }

    private static let text: [ElementItem] = [
        textItem("headline", "Headline", "Your big idea\nin one line", fontSize: 36, size: CGSize(width: 320, height: 96), y: 0.14, keywords: ["title", "heading"]),
        textItem("subheadline", "Subheadline", "Say what makes it useful", fontSize: 22, size: CGSize(width: 310, height: 40), keywords: ["subtitle"]),
        textItem("body", "Body Text", "Describe the feature in a sentence or two.", fontSize: 16, size: CGSize(width: 270, height: 48), color: "#e5e0ed", font: "System Medium", keywords: ["paragraph"]),
        textItem("caption", "Caption", "Small print or a footnote", fontSize: 12, size: CGSize(width: 220, height: 24), color: "#c8c4d7", font: "System Medium", y: 0.94, keywords: ["note"]),
        textItem("gradient_text", "Gradient Text", "Smarter every day", fontSize: 38, size: CGSize(width: 320, height: 96), style: .gradient, color: Tint.cyan, secondary: Tint.pink, font: "Rounded", keywords: ["colorful"]),
        textItem("highlight_text", "Highlight", "Save hours", fontSize: 34, size: CGSize(width: 280, height: 60), style: .highlight, color: Tint.ink, secondary: Tint.gold, keywords: ["marker", "box"]),
        textItem("glow_text", "Neon Glow", "Night Mode", fontSize: 40, size: CGSize(width: 300, height: 70), style: .glow, color: Tint.pink, font: "Rounded", keywords: ["neon", "light"]),
        textItem("pop_text", "Pop Shadow", "WOW!", fontSize: 58, size: CGSize(width: 260, height: 84), style: .pop, color: Tint.gold, secondary: Tint.red, font: "Rounded", keywords: ["3d", "comic", "shadow"]),
        textItem("outline_text", "Outline Text", "BOLD", fontSize: 58, size: CGSize(width: 280, height: 84), style: .outline, keywords: ["stroke"]),
        textItem("number_badge", "Big Number", "10x", fontSize: 92, size: CGSize(width: 240, height: 116), style: .gradient, color: Tint.gold, secondary: Tint.orange, font: "Rounded", keywords: ["stat", "metric"]),
        textItem("serif_text", "Elegant Serif", "Made with care", fontSize: 34, size: CGSize(width: 310, height: 52), font: "Serif", keywords: ["quote"]),
        textItem("script_text", "Handwritten", "simply lovely", fontSize: 42, size: CGSize(width: 300, height: 64), color: "#ffb1c8", font: "Script", keywords: ["script", "cursive"])
    ]

    // MARK: Social Proof

    private static func social(
        _ kind: String,
        _ title: String,
        _ primary: String,
        _ secondary: String? = nil,
        color: String = Tint.gold,
        secondaryColor: String? = nil,
        rating: Double? = nil,
        icon: String? = nil,
        scale: CGFloat = 1.4,
        y: CGFloat = 0.14,
        keywords: [String]
    ) -> ElementItem {
        item(
            .socialProof, kind, title,
            CanvasElement(
                name: title, elementType: .socialProof, textContent: primary, subtextContent: secondary,
                textColorHex: Tint.white, cornerRadius: 22, iconName: icon, fillColorHex: color,
                variantRaw: kind, secondaryColorHex: secondaryColor, progressValue: rating
            ),
            scale: scale, center: CGPoint(x: 0.5, y: y), keywords: keywords
        )
    }

    private static let socialProof: [ElementItem] = [
        social("laurel_award", "Laurel Award", "App of\nthe Year", "Your Award", keywords: ["wreath", "winner", "prize"]),
        social("laurel_rating", "Laurel Rating", "4.9", "12K ratings", rating: 0.98, keywords: ["wreath", "stars"]),
        social("rating_row", "Rating Summary", "4.8", "12,400 ratings", rating: 0.96, keywords: ["stars", "score"]),
        social("stars", "Star Row", "", rating: 1, keywords: ["rating", "five"]),
        social("review_card", "Review Card", "This app replaced three others for me. I use it every single day.", "Alex M.", color: Tint.violet, rating: 1, scale: 1.3, y: 0.78, keywords: ["testimonial", "quote", "user"]),
        social("quote", "Big Quote", "The calmest way to plan my week.", "Sam, designer", color: Tint.pink, scale: 1.25, y: 0.2, keywords: ["testimonial", "review"]),
        social("avatars", "Happy Users", "Loved by 50K+", "people around the world", keywords: ["avatars", "community", "people"]),
        social("big_number", "User Count", "1M+", "happy users", color: Tint.cyan, secondaryColor: Tint.violet, keywords: ["downloads", "stat"]),
        social("press", "Press Mentions", "Daily Tech, AppWeek, Pixel", "AS SEEN IN", scale: 1.3, keywords: ["featured", "logos", "news"]),
        social("award_seal", "Award Seal", "Best\nDesign", "2026", color: Tint.gold, secondaryColor: Tint.orange, icon: "trophy.fill", scale: 1.1, keywords: ["medal", "trophy", "winner"])
    ]

    // MARK: Callouts

    private static func callout(
        _ kind: String,
        _ title: String,
        _ primary: String? = nil,
        _ secondary: String? = nil,
        color: String = Tint.gold,
        style: ElementFillStyle? = nil,
        size: CGSize? = nil,
        scale: CGFloat = 1.1,
        opacity: Double = 1,
        keywords: [String]
    ) -> ElementItem {
        item(
            .callouts, kind, title,
            CanvasElement(
                name: title, elementType: .callout, opacity: opacity, isAspectRatioLocked: primary != nil,
                textContent: primary, subtextContent: secondary, fillColorHex: color, variantRaw: kind,
                fillStyleRaw: style?.rawValue
            ),
            size: size, scale: scale, keywords: keywords
        )
    }

    private static let callouts: [ElementItem] = [
        callout("arrow_curved", "Curved Arrow", size: CGSize(width: 120, height: 84), keywords: ["point", "pointer"]),
        callout("arrow_loop", "Loop Arrow", size: CGSize(width: 130, height: 110), keywords: ["point", "pointer", "swirl"]),
        callout("arrow_straight", "Straight Arrow", size: CGSize(width: 130, height: 54), keywords: ["point", "pointer"]),
        callout("circle_sketch", "Sketch Circle", color: Tint.red, size: CGSize(width: 160, height: 92), keywords: ["hand drawn", "ring", "mark"]),
        callout("underline_sketch", "Sketch Underline", color: Tint.pink, size: CGSize(width: 190, height: 28), keywords: ["hand drawn", "line"]),
        callout("squiggle", "Squiggle", color: Tint.cyan, size: CGSize(width: 180, height: 22), keywords: ["wave", "underline", "zigzag"]),
        callout("highlight_marker", "Marker Highlight", size: CGSize(width: 190, height: 38), keywords: ["highlighter", "underline"]),
        callout("speech_bubble", "Speech Bubble", "So easy to use!", color: Tint.violet, scale: 1.2, keywords: ["chat", "comment", "say"]),
        callout("tooltip", "Tooltip", "Tap to start", color: Tint.white, scale: 1.2, keywords: ["hint", "label", "pointer"]),
        callout("focus_ring", "Focus Ring", size: CGSize(width: 110, height: 110), keywords: ["circle", "zoom", "spot"]),
        callout("focus_brackets", "Focus Brackets", color: Tint.cyan, size: CGSize(width: 170, height: 120), keywords: ["frame", "scan", "corners", "camera"]),
        callout("tap", "Tap Gesture", color: Tint.blue, size: CGSize(width: 110, height: 110), keywords: ["touch", "hand", "finger", "click"]),
        callout("step_number", "Step Number", "1", color: Tint.violet, keywords: ["count", "circle", "order"]),
        callout("step_label", "Step Label", "Pick a template", "1", color: Tint.violet, style: .gradient, scale: 1.3, keywords: ["number", "how to", "order"]),
        callout("label_line", "Pointer Label", "Smart Sync", color: Tint.green, scale: 1.2, keywords: ["annotation", "line", "feature"])
    ]

    // MARK: Badges

    private static func badge(
        _ kind: String,
        _ title: String,
        _ label: String,
        color: String,
        style: ElementFillStyle = .solid,
        secondary: String? = nil,
        keywords: [String] = []
    ) -> ElementItem {
        let height: CGFloat = 38
        return item(
            .badges, kind, title,
            CanvasElement(
                name: "\(title) Badge", elementType: .badge, isAspectRatioLocked: false, textContent: label,
                fillColorHex: color, badgeVariantRaw: kind, fillStyleRaw: style.rawValue,
                secondaryColorHex: secondary
            ),
            size: CGSize(width: height * BadgeLayout.aspectRatio(for: label), height: height),
            center: CGPoint(x: 0.5, y: 0.07), subcategory: "Pills", keywords: keywords
        )
    }

    private static func bannerBadge(
        _ kind: String, _ title: String, _ label: String, _ detail: String? = nil,
        size: CGSize, color: String, secondary: String, keywords: [String]
    ) -> ElementItem {
        item(
            .badges, kind, title,
            CanvasElement(
                name: "\(title) Badge", elementType: .badge, isAspectRatioLocked: kind == "burst",
                textContent: label, subtextContent: detail, fillColorHex: color, badgeVariantRaw: kind,
                fillStyleRaw: ElementFillStyle.gradient.rawValue, secondaryColorHex: secondary
            ),
            size: size, center: CGPoint(x: kind == "burst" ? 0.8 : 0.5, y: 0.1), subcategory: "Banners",
            keywords: keywords
        )
    }

    private static let badges: [ElementItem] = [
        badge("new", "New", "NEW", color: Tint.green),
        badge("pro", "Pro", "PRO", color: Tint.violet, style: .gradient, secondary: Tint.pink),
        badge("ai", "AI", "AI POWERED", color: Tint.blue, style: .gradient, secondary: Tint.cyan, keywords: ["smart", "assistant"]),
        badge("premium", "Premium", "PREMIUM", color: Tint.gold, style: .gradient, secondary: Tint.orange, keywords: ["gold", "crown"]),
        badge("fast", "Fast", "SUPER FAST", color: Tint.orange, keywords: ["speed", "quick"]),
        badge("secure", "Secure", "SECURE", color: Tint.green, style: .soft, keywords: ["safe", "shield"]),
        badge("privacy", "Private", "100% PRIVATE", color: Tint.green, style: .light, keywords: ["lock", "privacy"]),
        badge("verified", "Verified", "VERIFIED", color: Tint.blue, style: .light, keywords: ["trusted", "check"]),
        badge("toprated", "Top Rated", "TOP RATED", color: Tint.gold, keywords: ["stars", "rating"]),
        badge("bestseller", "Best Seller", "BEST SELLER", color: Tint.red),
        badge("trending", "Trending", "TRENDING", color: Tint.pink, style: .gradient, secondary: Tint.orange, keywords: ["popular", "hot"]),
        badge("unlimited", "Unlimited", "UNLIMITED", color: Tint.violet, style: .soft),
        badge("free", "Free", "FREE TO TRY", color: Tint.green, style: .gradient, secondary: Tint.cyan, keywords: ["gift", "trial"]),
        badge("no_ads", "No Ads", "NO ADS", color: Tint.red, style: .soft, keywords: ["ad free"]),
        badge("offline", "Offline", "WORKS OFFLINE", color: Tint.cyan, style: .outline, keywords: ["wifi"]),
        badge("dark_mode", "Dark Mode", "DARK MODE", color: "#2b2e3d", keywords: ["night", "theme"]),
        badge("family", "Family", "FAMILY SHARING", color: Tint.blue, style: .soft, keywords: ["people", "share"]),
        badge("updated", "Updated", "JUST UPDATED", color: Tint.white, style: .outline, keywords: ["refresh", "version"]),
        bannerBadge("burst", "Burst Seal", "NEW", "VERSION 2.0", size: CGSize(width: 116, height: 116), color: Tint.red, secondary: Tint.orange, keywords: ["star", "sticker", "sale"]),
        bannerBadge("ribbon", "Ribbon", "BRAND NEW LOOK", size: CGSize(width: 250, height: 46), color: Tint.violet, secondary: Tint.pink, keywords: ["banner"]),
        bannerBadge("tag", "Tag", "LIMITED", size: CGSize(width: 150, height: 48), color: Tint.orange, secondary: Tint.red, keywords: ["label", "offer"])
    ]

    // MARK: Cards

    private static func card(
        _ kind: String,
        _ title: String,
        heading: String,
        _ primary: String,
        _ secondary: String? = nil,
        _ tertiary: String? = nil,
        color: String = Tint.violet,
        secondaryColor: String? = nil,
        style: ElementFillStyle? = nil,
        icon: String? = nil,
        scale: CGFloat = 1.6,
        keywords: [String] = []
    ) -> ElementItem {
        item(
            .cards, kind, title,
            CanvasElement(
                name: heading, elementType: .card, textContent: primary, subtextContent: secondary,
                tertiaryTextContent: tertiary, cornerRadius: 22, iconName: icon, cardTypeRaw: kind,
                fillColorHex: color, fillStyleRaw: style?.rawValue, secondaryColorHex: secondaryColor
            ),
            scale: scale, center: CGPoint(x: 0.5, y: 0.7), keywords: keywords
        )
    }

    private static let cards: [ElementItem] = [
        card("feature_card", "Feature Card", heading: "Everything in Sync", "On all your devices", "Always backed up", keywords: ["highlight"]),
        card("checklist_card", "Checklist Card", heading: "Why you'll love it", "Set up in seconds", "Works offline", "No account needed", color: Tint.green, style: .light, keywords: ["benefits", "list", "check"]),
        card("tile_card", "Feature Tile", heading: "Lightning Fast", "Opens in a blink", color: Tint.orange, secondaryColor: Tint.pink, style: .gradient, icon: "bolt.fill", scale: 1.25, keywords: ["bento", "square", "icon"]),
        card("step_card", "Step Card", heading: "Choose your goal", "It takes less than a minute", "1", color: Tint.blue, style: .dark, scale: 1.5, keywords: ["how to", "number", "tutorial"]),
        card("compare_card", "Compare Card", heading: "Planning a trip", "Before: 6 apps, 3 hours", "Now: 1 app, 10 minutes", color: Tint.violet, style: .light, scale: 1.4, keywords: ["before", "after", "versus"]),
        card("metrics_card", "Metrics Card", heading: "Metrics", "120K Downloads", "4.8 Rating", "35 Languages", color: Tint.blue, secondaryColor: Tint.violet, style: .gradient, scale: 1.4, keywords: ["stats", "numbers"]),
        card("stat_card", "Statistic Card", heading: "Weekly Active Users", "45.2k", "+12.4%", color: Tint.green, style: .dark, keywords: ["number", "growth"]),
        card("glass_card", "Glass Card", heading: "Crystal Clear", "Frosted glass over your screenshot", color: Tint.cyan, keywords: ["blur", "frosted"]),
        card("gradient_card", "Gradient Card", heading: "Stand Out", "A colorful spot for one key benefit", secondaryColor: Tint.pink, style: .gradient, keywords: ["colorful"]),
        card("floating_card", "Floating Card", heading: "Smart Layers", "Lifts a detail off the screen", style: .light, keywords: ["shadow", "white"]),
        card("container", "Rounded Container", heading: "Your title", "Add a short description", color: "#2b2e3d", keywords: ["box", "panel"])
    ]

    // MARK: Decorations

    private static func decoration(
        _ kind: String,
        _ title: String,
        size: CGSize,
        color: String = Tint.violet,
        secondary: String? = nil,
        opacity: Double = 1,
        y: CGFloat = 0.5,
        group: String,
        isBackdrop: Bool = true,
        keywords: [String] = []
    ) -> ElementItem {
        item(
            .decorations, kind, title,
            CanvasElement(
                name: title, elementType: .decoration, opacity: opacity, isAspectRatioLocked: !isBackdrop,
                fillColorHex: color, decorationTypeRaw: kind, secondaryColorHex: secondary
            ),
            size: size, center: CGPoint(x: 0.5, y: y), subcategory: group, keywords: keywords,
            isBackdrop: isBackdrop
        )
    }

    private static let decorations: [ElementItem] = [
        decoration("glow", "Glow", size: CGSize(width: 420, height: 420), group: "Light", keywords: ["light", "aura"]),
        decoration("aurora", "Aurora", size: CGSize(width: 460, height: 400), color: Tint.cyan, secondary: Tint.violet, group: "Light", keywords: ["gradient", "northern lights"]),
        decoration("mesh_blob", "Mesh Blob", size: CGSize(width: 440, height: 440), secondary: Tint.pink, group: "Light", keywords: ["gradient"]),
        decoration("gradient_blob", "Gradient Blob", size: CGSize(width: 360, height: 360), color: Tint.blue, secondary: Tint.cyan, group: "Light", keywords: ["organic"]),
        decoration("spotlight", "Spotlight", size: CGSize(width: 380, height: 520), color: Tint.white, opacity: 0.6, y: 0.3, group: "Light", keywords: ["beam", "stage"]),
        decoration("sunburst", "Sunburst", size: CGSize(width: 620, height: 620), color: Tint.white, opacity: 0.22, group: "Light", keywords: ["rays", "sun", "comic"]),
        decoration("waves", "Waves", size: CGSize(width: 392, height: 210), secondary: Tint.pink, y: 0.88, group: "Scenes", keywords: ["bottom", "sea"]),
        decoration("hill", "Curved Floor", size: CGSize(width: 392, height: 260), color: Tint.violet, secondary: "#4834d4", y: 0.86, group: "Scenes", keywords: ["arc", "bottom", "hill"]),
        decoration("podium", "Podium", size: CGSize(width: 330, height: 96), secondary: "#a99bff", y: 0.9, group: "Scenes", keywords: ["stage", "stand", "platform"]),
        decoration("confetti", "Confetti", size: CGSize(width: 380, height: 420), secondary: Tint.pink, y: 0.28, group: "Scatter", keywords: ["party", "celebrate"]),
        decoration("stars", "Starfield", size: CGSize(width: 380, height: 460), color: Tint.white, y: 0.3, group: "Scatter", keywords: ["night", "space", "sky"]),
        decoration("bokeh", "Bokeh", size: CGSize(width: 380, height: 420), secondary: Tint.cyan, group: "Scatter", keywords: ["bubbles", "circles"]),
        decoration("sparkle", "Sparkles", size: CGSize(width: 110, height: 110), color: Tint.gold, secondary: Tint.white, y: 0.2, group: "Scatter", isBackdrop: false, keywords: ["shine", "ai", "magic"]),
        decoration("rings", "Orbit Rings", size: CGSize(width: 460, height: 460), color: Tint.white, opacity: 0.6, group: "Patterns", keywords: ["circles", "radar"]),
        decoration("grid", "Grid Pattern", size: CGSize(width: 390, height: 460), color: Tint.white, opacity: 0.4, group: "Patterns", keywords: ["lines"]),
        decoration("dotted", "Dotted Pattern", size: CGSize(width: 390, height: 420), color: Tint.white, opacity: 0.5, group: "Patterns", keywords: ["dots"]),
        decoration("plus_pattern", "Plus Pattern", size: CGSize(width: 390, height: 420), color: Tint.white, opacity: 0.5, group: "Patterns", keywords: ["cross"]),
        decoration("stripes", "Stripes", size: CGSize(width: 390, height: 420), color: Tint.white, opacity: 0.18, group: "Patterns", keywords: ["diagonal", "lines"])
    ]

    // MARK: Shapes

    private static func shape(
        _ kind: ElementShapeKind,
        _ title: String,
        size: CGSize = CGSize(width: 110, height: 110),
        color: String = Tint.violet,
        style: ElementFillStyle = .solid,
        secondary: String? = nil,
        keywords: [String] = []
    ) -> ElementItem {
        let lockedKinds: Set<ElementShapeKind> = [.circle, .ring, .star, .burst, .sparkle, .crescent, .heart]
        return item(
            .shapes, kind.rawValue, title,
            CanvasElement(
                name: title, elementType: .shape, isAspectRatioLocked: lockedKinds.contains(kind),
                textColorHex: color, cornerRadius: kind == .rectangle ? 0 : 24, shapeTypeRaw: kind.rawValue,
                fillColorHex: color, fillStyleRaw: style.rawValue, secondaryColorHex: secondary
            ),
            size: size, keywords: keywords
        )
    }

    private static let shapes: [ElementItem] = [
        shape(.rectangle, "Rectangle", size: CGSize(width: 160, height: 100)),
        shape(.roundedRect, "Rounded Rectangle", size: CGSize(width: 160, height: 100), style: .gradient, secondary: Tint.pink, keywords: ["card", "box"]),
        shape(.capsule, "Capsule", size: CGSize(width: 170, height: 60), color: Tint.blue, keywords: ["pill"]),
        shape(.circle, "Circle", color: Tint.cyan),
        shape(.ring, "Ring", color: Tint.pink, keywords: ["circle", "donut"]),
        shape(.semicircle, "Semicircle", size: CGSize(width: 140, height: 70), color: Tint.orange, keywords: ["half"]),
        shape(.arch, "Arch", size: CGSize(width: 100, height: 140), color: Tint.pink, style: .gradient, secondary: Tint.orange, keywords: ["door", "window"]),
        shape(.blob, "Blob", size: CGSize(width: 150, height: 140), style: .gradient, secondary: Tint.cyan, keywords: ["organic"]),
        shape(.star, "Star", color: Tint.gold, keywords: ["favorite"]),
        shape(.sparkle, "Sparkle", color: Tint.gold, keywords: ["shine", "ai"]),
        shape(.burst, "Burst", color: Tint.red, keywords: ["seal", "sale"]),
        shape(.heart, "Heart", color: Tint.red, keywords: ["love"]),
        shape(.shield, "Shield", size: CGSize(width: 100, height: 118), color: Tint.green, style: .gradient, secondary: Tint.cyan, keywords: ["secure"]),
        shape(.crescent, "Crescent", color: Tint.gold, keywords: ["moon", "night"]),
        shape(.arrow, "Block Arrow", size: CGSize(width: 140, height: 90), color: Tint.blue, keywords: ["right", "next"]),
        shape(.plus, "Plus", color: Tint.green, keywords: ["add", "cross", "health"]),
        shape(.triangle, "Triangle", color: Tint.orange),
        shape(.diamond, "Diamond", color: Tint.cyan, keywords: ["rhombus"]),
        shape(.pentagon, "Pentagon", color: Tint.blue),
        shape(.hexagon, "Hexagon", size: CGSize(width: 124, height: 108), style: .soft),
        shape(.octagon, "Octagon", color: Tint.red, style: .outline, keywords: ["stop"]),
        shape(.parallelogram, "Parallelogram", size: CGSize(width: 160, height: 80), color: Tint.pink, keywords: ["slanted"]),
        shape(.line, "Line", size: CGSize(width: 220, height: 24), color: Tint.white, keywords: ["divider", "separator"]),
        shape(.dashedLine, "Dashed Line", size: CGSize(width: 220, height: 24), color: Tint.white, keywords: ["divider", "separator"])
    ]

    // MARK: Icons

    private static func icons(
        _ group: String,
        color: String,
        secondary: String,
        _ entries: [(symbol: String, title: String, keywords: [String])]
    ) -> [ElementItem] {
        entries.map { entry in
            item(
                .icons, entry.symbol, entry.title,
                CanvasElement(
                    name: entry.title, elementType: .icon, textColorHex: color, iconName: entry.symbol,
                    fillColorHex: color, fillStyleRaw: ElementFillStyle.tile.rawValue,
                    secondaryColorHex: secondary
                ),
                size: CGSize(width: 72, height: 72), subcategory: group, keywords: entry.keywords
            )
        }
    }

    private static let icons: [ElementItem] =
        icons("Popular", color: Tint.violet, secondary: Tint.pink, [
            ("checkmark.seal.fill", "Verified", ["checkmark", "trust"]),
            ("star.fill", "Star", ["favorite", "rating"]),
            ("heart.fill", "Heart", ["love", "like", "health"]),
            ("bolt.fill", "Bolt", ["fast", "power", "energy"]),
            ("sparkles", "Sparkles", ["ai", "magic"]),
            ("crown.fill", "Crown", ["premium", "king"]),
            ("trophy.fill", "Trophy", ["award", "winner"]),
            ("gift.fill", "Gift", ["present", "free"])
        ])
        + icons("Productivity", color: Tint.blue, secondary: Tint.cyan, [
            ("calendar", "Calendar", ["date", "schedule"]),
            ("checklist", "Checklist", ["tasks", "todo"]),
            ("clock.fill", "Clock", ["time"]),
            ("alarm.fill", "Alarm", ["reminder"]),
            ("folder.fill", "Folder", ["files"]),
            ("doc.text.fill", "Document", ["file", "notes"]),
            ("magnifyingglass", "Search", ["find"]),
            ("lightbulb.fill", "Idea", ["bulb", "tip"]),
            ("target", "Goal", ["focus", "aim"]),
            ("wand.and.stars", "Magic Wand", ["ai", "auto"])
        ])
        + icons("Finance", color: Tint.green, secondary: Tint.cyan, [
            ("banknote.fill", "Banknote", ["money", "cash"]),
            ("creditcard.fill", "Credit Card", ["payment"]),
            ("chart.pie.fill", "Analytics", ["chart"]),
            ("chart.line.uptrend.xyaxis", "Growth", ["trend", "stocks"]),
            ("dollarsign.circle.fill", "Dollar", ["money", "coin"]),
            ("percent", "Percent", ["discount", "rate"])
        ])
        + icons("Social", color: Tint.pink, secondary: Tint.orange, [
            ("bell.fill", "Bell", ["notification", "alert"]),
            ("message.fill", "Message", ["chat"]),
            ("bubble.left.and.bubble.right.fill", "Conversation", ["chat", "talk"]),
            ("person.2.fill", "Friends", ["people", "community"]),
            ("envelope.fill", "Mail", ["email"]),
            ("phone.fill", "Phone", ["call"]),
            ("hand.thumbsup.fill", "Thumbs Up", ["like"]),
            ("square.and.arrow.up", "Share", ["send", "export"])
        ])
        + icons("Health", color: Tint.red, secondary: Tint.orange, [
            ("flame.fill", "Flame", ["calories", "streak", "fire"]),
            ("figure.run", "Running", ["fitness", "sport"]),
            ("dumbbell.fill", "Dumbbell", ["gym", "workout"]),
            ("heart.text.square.fill", "Health Record", ["medical"]),
            ("drop.fill", "Water", ["hydration"]),
            ("bed.double.fill", "Sleep", ["rest"]),
            ("leaf.fill", "Leaf", ["nature", "eco"]),
            ("fork.knife", "Food", ["restaurant", "recipe"])
        ])
        + icons("Travel & Shopping", color: Tint.orange, secondary: Tint.red, [
            ("bag.fill", "Shopping Bag", ["store"]),
            ("cart.fill", "Cart", ["store", "buy"]),
            ("airplane", "Airplane", ["flight", "travel"]),
            ("map.fill", "Map", ["route"]),
            ("mappin.and.ellipse", "Location", ["pin", "place"]),
            ("car.fill", "Car", ["drive", "ride"]),
            ("house.fill", "Home", ["house"]),
            ("globe", "Globe", ["world", "language"])
        ])
        + icons("Media", color: Tint.violet, secondary: Tint.cyan, [
            ("camera.fill", "Camera", ["photo"]),
            ("photo.fill", "Photo", ["image", "gallery"]),
            ("play.fill", "Play", ["video"]),
            ("music.note", "Music", ["song", "audio"]),
            ("headphones", "Headphones", ["audio", "podcast"]),
            ("mic.fill", "Microphone", ["voice", "record"]),
            ("book.fill", "Book", ["read", "learn"]),
            ("gamecontroller.fill", "Game", ["play"])
        ])
        + icons("Security & Tech", color: "#2b2e3d", secondary: Tint.blue, [
            ("lock.fill", "Lock", ["secure", "private"]),
            ("shield.fill", "Shield", ["secure", "safe"]),
            ("faceid", "Face ID", ["login", "biometric"]),
            ("key.fill", "Key", ["password"]),
            ("icloud.fill", "Cloud", ["sync", "backup"]),
            ("wifi", "Wi-Fi", ["internet"]),
            ("gearshape.fill", "Settings", ["gear"]),
            ("cpu.fill", "Processor", ["ai", "chip"])
        ])

    // MARK: Stickers

    private static func stickers(_ group: String, _ entries: [(emoji: String, title: String)]) -> [ElementItem] {
        entries.map { entry in
            item(
                .stickers, entry.title.lowercased(), entry.title,
                CanvasElement(
                    name: entry.title, elementType: .sticker, textContent: entry.emoji,
                    fillStyleRaw: ElementFillStyle.sticker.rawValue
                ),
                size: CGSize(width: 88, height: 88), subcategory: group
            )
        }
    }

    private static let stickers: [ElementItem] =
        stickers("Hype", [
            ("🔥", "Fire"), ("🚀", "Rocket"), ("⭐️", "Star"), ("✨", "Sparkles"), ("⚡️", "Lightning"),
            ("💯", "Hundred"), ("🎉", "Confetti"), ("🏆", "Trophy"), ("👑", "Crown"), ("💎", "Gem"),
            ("🎯", "Bullseye"), ("💥", "Boom")
        ])
        + stickers("Reactions", [
            ("❤️", "Heart"), ("😍", "Love Eyes"), ("🤩", "Star Eyes"), ("😎", "Cool"), ("🥳", "Party Face"),
            ("🤯", "Mind Blown"), ("😂", "Laughing"), ("👍", "Thumbs Up"), ("👏", "Clapping"),
            ("🙌", "Raised Hands"), ("💪", "Strong"), ("👀", "Eyes")
        ])
        + stickers("Pointers", [
            ("✅", "Checkmark"), ("👉", "Point Right"), ("👇", "Point Down"), ("👆", "Point Up"),
            ("💡", "Idea"), ("🔔", "Bell"), ("🔒", "Lock"), ("📌", "Pin")
        ])
        + stickers("Things", [
            ("📱", "Phone"), ("💻", "Laptop"), ("📸", "Camera"), ("🎧", "Headphones"), ("🎮", "Game"),
            ("📚", "Books"), ("💰", "Money"), ("🛒", "Shopping Cart"), ("🎁", "Gift"), ("✈️", "Airplane"),
            ("🌍", "Earth"), ("☕️", "Coffee"), ("🍕", "Pizza"), ("🏋️", "Workout"), ("🌙", "Moon"), ("☀️", "Sun")
        ])

    // MARK: Charts

    private static func chart(
        _ kind: String,
        _ title: String,
        name: String? = nil,
        _ primary: String,
        _ secondary: String? = nil,
        _ tertiary: String? = nil,
        color: String = Tint.violet,
        secondaryColor: String? = nil,
        style: ElementFillStyle = .dark,
        value: Double? = nil,
        scale: CGFloat = 1.5,
        keywords: [String] = []
    ) -> ElementItem {
        item(
            .charts, kind, title,
            CanvasElement(
                name: name ?? title, elementType: .chart, textContent: primary, subtextContent: secondary,
                tertiaryTextContent: tertiary, cornerRadius: 22, fillColorHex: color, chartTypeRaw: kind,
                fillStyleRaw: style.rawValue, secondaryColorHex: secondaryColor, progressValue: value
            ),
            scale: scale, center: CGPoint(x: 0.5, y: 0.7), keywords: keywords
        )
    }

    private static let charts: [ElementItem] = [
        chart("bar_chart", "Bar Chart", "Monthly Growth", "+24%", keywords: ["columns"]),
        chart("line_chart", "Line Chart", "Your Progress", "+38%", color: Tint.cyan, keywords: ["trend", "graph"]),
        chart("weekly_bars", "Weekly Activity", "This Week", "5h 24m", color: Tint.orange, secondaryColor: Tint.pink, keywords: ["days", "columns"]),
        chart("sparkline", "Trend Card", name: "Portfolio", "$12,480", "▲ 8.2% today", color: Tint.green, style: .light, keywords: ["stocks", "sparkline"]),
        chart("progress_ring", "Progress Ring", "78%", color: Tint.green, value: 0.78, scale: 1.3, keywords: ["goal", "circle"]),
        chart("donut_chart", "Donut Chart", "$1,240", "spent", secondaryColor: Tint.pink, value: 0.55, scale: 1.4, keywords: ["pie", "budget"]),
        chart("pie_chart", "Pie Chart", "65%", color: Tint.blue, secondaryColor: Tint.cyan, value: 0.65, scale: 1.3, keywords: ["circle"]),
        chart("gauge", "Gauge", "82%", "Sleep score", color: Tint.cyan, secondaryColor: Tint.violet, value: 0.82, scale: 1.3, keywords: ["score", "meter"]),
        chart("progress_bar", "Progress Bar", "Daily Goal", "7,840 / 10,000", color: Tint.green, value: 0.78, keywords: ["goal", "level"]),
        chart("heatmap", "Streak Calendar", "Habit Streak", "42 days", color: Tint.green, keywords: ["habit", "heatmap", "grid"]),
        chart("ranked_bars", "Ranked Bars", "Focus 82%", "Meetings 54%", "Breaks 31%", color: Tint.blue, secondaryColor: Tint.pink, keywords: ["comparison", "horizontal"]),
        chart("compare_bars", "Before & After", "Before 34%", "After 92%", color: Tint.violet, secondaryColor: Tint.pink, style: .light, scale: 1.4, keywords: ["comparison", "versus"]),
        chart("stats_widget", "Statistics Widget", name: "Total Revenue", "$45,290", scale: 1.4, keywords: ["number", "metric"])
    ]

    // MARK: UI Components

    private static func component(
        _ kind: String,
        _ title: String,
        name: String? = nil,
        _ primary: String? = nil,
        _ secondary: String? = nil,
        _ tertiary: String? = nil,
        color: String = Tint.violet,
        secondaryColor: String? = nil,
        style: ElementFillStyle = .dark,
        icon: String? = nil,
        value: Double? = nil,
        scale: CGFloat = 1.6,
        y: CGFloat = 0.75,
        radius: Double = 22,
        keywords: [String] = []
    ) -> ElementItem {
        item(
            .uiComponents, kind, title,
            CanvasElement(
                name: name ?? title, elementType: .uiComponent, textContent: primary, subtextContent: secondary,
                tertiaryTextContent: tertiary, cornerRadius: radius, iconName: icon, fillColorHex: color,
                uiComponentTypeRaw: kind, fillStyleRaw: style.rawValue, secondaryColorHex: secondaryColor,
                progressValue: value
            ),
            scale: scale, center: CGPoint(x: 0.5, y: y), keywords: keywords
        )
    }

    private static let uiComponents: [ElementItem] = [
        component("cta_button", "Action Button", "Get Started", color: Tint.violet, secondaryColor: Tint.pink, icon: "arrow.right", scale: 1.3, y: 0.9, keywords: ["cta", "download", "call to action"]),
        component("notification", "Notification", name: "Your App", "Your order is on the way!", "now", style: .light, icon: "bell.fill", keywords: ["banner", "push"]),
        component("chat", "Chat Bubbles", "What should I cook tonight?", "How about a 15-minute pasta?", color: Tint.blue, keywords: ["message", "ai", "conversation"]),
        component("toast", "Success Toast", "Saved to Photos", color: Tint.green, style: .light, scale: 1.4, keywords: ["done", "message", "check"]),
        component("list_row", "List Row", name: "Morning Run", "5.2 km in 28 min", "+320", color: Tint.orange, icon: "figure.run", keywords: ["item", "activity", "transaction"]),
        component("toggle_row", "Toggle Switch", "Dark Mode", icon: "moon.fill", keywords: ["switch", "setting"]),
        component("slider_row", "Slider", "Brightness", color: Tint.gold, value: 0.65, keywords: ["control", "setting"]),
        component("segmented", "Segmented Control", "Day", "Week", "Month", color: Tint.blue, radius: 16, keywords: ["tabs", "switch"]),
        component("music_player", "Music Player", name: "Golden Hour", "Evening Mix", color: Tint.pink, secondaryColor: Tint.orange, value: 0.42, keywords: ["audio", "now playing", "podcast"]),
        component("calendar_strip", "Week Calendar", "This Week", color: Tint.red, style: .light, scale: 1.5, keywords: ["days", "schedule", "dates"]),
        component("search_bar", "Search Bar", "Search anything...", style: .light, radius: 30, keywords: ["find"]),
        component("nav_bar", "Navigation Bar", name: "Dashboard", y: 0.1, keywords: ["header", "title"]),
        component("tab_bar", "Tab Bar", y: 0.93, radius: 30, keywords: ["menu", "bottom"]),
        component("alert", "Alert Box", name: "Discard Changes?", "Your current canvas edits will be lost.", "Cancel", "Confirm", y: 0.6, keywords: ["dialog", "popup"]),
        component("popup", "Action Menu", name: "Select Action", "Share", "Duplicate", "Add to Favorites", y: 0.7, keywords: ["sheet", "popup", "modal"]),
        component("dynamic_island", "Dynamic Island", name: "Live Call", color: Tint.green, scale: 1.4, y: 0.06, keywords: ["live activity"]),
        component("fab", "Round Button", color: Tint.violet, icon: "plus", scale: 1.1, y: 0.85, keywords: ["fab", "add", "plus"])
    ]
}
