import SwiftUI
import UIKit
import XCTest
@testable import StoreShotStudio

final class ElementCatalogTests: XCTestCase {
    private let phoneRatio = Double(CanvasPreset.iphone15Pro.aspectRatio)

    func testEveryCategoryHasElementsWithUniqueIDs() {
        for category in ElementCategoryType.allCases {
            XCTAssertGreaterThanOrEqual(ElementCatalog.items(in: category).count, 8, category.rawValue)
        }
        let ids = ElementCatalog.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    /// A misspelled symbol draws nothing, and symbols differ between iOS versions.
    func testEverySymbolExists() {
        var symbols = ElementCatalog.all.compactMap(\.prototype.iconName)
        symbols += ElementCatalog.all.compactMap(\.prototype.defaultIconName)
        symbols += ElementCategoryType.allCases.map(\.iconName)
        symbols += ["laurel.leading", "laurel.trailing", "quote.opening"]
        for symbol in Set(symbols) {
            XCTAssertNotNil(UIImage(systemName: symbol), symbol)
        }
    }

    func testSearchMatchesTitlesAndKeywords() {
        XCTAssertTrue(ElementCatalog.search("arrow").contains { $0.kind == "arrow_curved" })
        XCTAssertTrue(ElementCatalog.search("testimonial").contains { $0.kind == "review_card" })
        XCTAssertTrue(ElementCatalog.search("ribbon", in: .badges).allSatisfy { $0.category == .badges })
        XCTAssertTrue(ElementCatalog.search("background").contains(where: \.isBackdrop))
        XCTAssertTrue(ElementCatalog.search("no such element").isEmpty)
    }

    func testElementsKeepTheirProportionsOnEveryCanvas() throws {
        let circle = try XCTUnwrap(ElementCatalog.items(in: .shapes).first { $0.kind == "circle" })
        for ratio in [phoneRatio, 0.75, 1.6] {
            let element = circle.makeElement(canvasAspectRatio: ratio)
            XCTAssertEqual(element.normalizedWidth * ratio, element.normalizedHeight, accuracy: 0.0001)
        }
    }

    /// Templates stack their layers up to position 42 with only a handful of elements.
    func testNewElementLandsAboveTemplateLayers() throws {
        var page = try XCTUnwrap(BundledTemplates.all.first?.pages.first)
        let badge = try XCTUnwrap(ElementCatalog.items(in: .badges).first)
        let id = ElementCatalog.insert(badge, into: &page, canvasAspectRatio: phoneRatio)
        XCTAssertEqual(LayerStacking.topFirst(page.elements).first?.id, id)

        let second = ElementCatalog.insert(badge, into: &page, canvasAspectRatio: phoneRatio)
        let first = try XCTUnwrap(page.elements.first { $0.id == id })
        let added = try XCTUnwrap(page.elements.first { $0.id == second })
        XCTAssertNotEqual(first.normalizedCenterY, added.normalizedCenterY)
    }

    func testBackdropLandsBehindEverythingWithoutReordering() throws {
        var page = try XCTUnwrap(BundledTemplates.all.first?.pages.first)
        let before = LayerStacking.topFirst(page.elements).map(\.id)
        let waves = try XCTUnwrap(ElementCatalog.items(in: .decorations).first { $0.kind == "waves" })
        let id = ElementCatalog.insert(waves, into: &page, canvasAspectRatio: phoneRatio)

        XCTAssertEqual(LayerStacking.topFirst(page.elements).map(\.id), before + [id])
        // The editor draws the page background at stacking position 0.
        XCTAssertGreaterThanOrEqual(page.elements.map(\.zIndex).min() ?? -1, 0)
    }

    func testProjectsSavedBeforeStylesExistedStillDecode() throws {
        let encoded = try JSONEncoder().encode(CanvasElement(name: "Gradient Text", elementType: .text))
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        for key in ["variantRaw", "textStyleRaw", "fillStyleRaw", "secondaryColorHex", "progressValue", "lineThickness"] {
            json.removeValue(forKey: key)
        }
        let decoded = try JSONDecoder().decode(
            CanvasElement.self, from: JSONSerialization.data(withJSONObject: json)
        )
        XCTAssertEqual(decoded.textStyle, .gradient)
    }

    func testStylesSurviveSavingAndDuplicating() throws {
        for item in ElementCatalog.all {
            let element = item.makeElement(canvasAspectRatio: phoneRatio)
            let decoded = try JSONDecoder().decode(CanvasElement.self, from: JSONEncoder().encode(element))
            XCTAssertEqual(decoded, element, item.id)

            let copy = element.duplicated()
            XCTAssertNotEqual(copy.id, element.id)
            XCTAssertEqual(copy.secondaryColorHex, element.secondaryColorHex)
            XCTAssertEqual(copy.fillStyleRaw, element.fillStyleRaw)
        }
    }

    func testProgressUpdatesOnlyLabelsThatRepeatIt() {
        var ring = CanvasElement(name: "Ring", elementType: .chart, textContent: "78%", chartTypeRaw: "progress_ring")
        ring.setProgress(0.5)
        XCTAssertEqual(ring.textContent, "50%")

        ring.textContent = "Done"
        ring.setProgress(0.9)
        XCTAssertEqual(ring.textContent, "Done")

        var rating = CanvasElement(name: "Rating", elementType: .socialProof, textContent: "4.9", variantRaw: "rating_row")
        rating.setProgress(0.9)
        XCTAssertEqual(rating.textContent, "4.5")
    }

    func testChartRowParsing() {
        XCTAssertEqual(
            ChartRowParser.row(from: "Deep Focus 82%"),
            .init(label: "Deep Focus", valueText: "82%", value: 0.82)
        )
        XCTAssertEqual(ChartRowParser.row(from: "Focus").value, 0)
    }

    func testPickedColorRoundTripsThroughHex() {
        XCTAssertEqual(Color(appHex: "#6c5ce7").appHexString, "#6c5ce7")
        XCTAssertEqual(Color.white.appHexString, "#ffffff")
    }

    /// Every element in every style must draw something, and the same thing in a small preview
    /// and in a full-size export.
    @MainActor
    func testEveryElementRendersIdenticallyAtEverySize() throws {
        for item in ElementCatalog.all where item.category != .icons && item.category != .stickers {
            var element = item.makeElement(canvasAspectRatio: phoneRatio)
            // Centered on the page, so nothing is cropped away.
            element.normalizedCenterX = 0.5
            element.normalizedCenterY = 0.5
            let styles = ElementFillStyle.options(for: element)
            for style in styles.isEmpty ? [nil] : styles.map(Optional.some) {
                element.fillStyleRaw = style?.rawValue
                let name = "\(item.id) \(style?.rawValue ?? "")"
                let small = try averageColors(of: element, width: 195)
                let large = try averageColors(of: element, width: 585)
                let background = try averageColors(of: nil, width: 195)

                XCTAssertGreaterThan(difference(small, background), 0.02, "\(name) draws nothing")
                XCTAssertLessThan(difference(small, large), 2.5, "\(name) changes with size")
            }
        }
    }

    private func difference(_ lhs: [UInt8], _ rhs: [UInt8]) -> Double {
        zip(lhs, rhs).map { abs(Double($0) - Double($1)) }.reduce(0, +) / Double(max(1, lhs.count))
    }

    @MainActor
    private func averageColors(of element: CanvasElement?, width: CGFloat) throws -> [UInt8] {
        let page = ScreenshotPage(
            pageName: "Element", orderIndex: 0,
            background: BackgroundDefinition(style: .solid, primaryColorHex: "#20222e"),
            elements: element.map { [$0] } ?? []
        )
        let size = CGSize(width: width, height: width / CanvasPreset.iphone15Pro.aspectRatio)
        let renderer = ImageRenderer(
            content: ExportCanvasView(page: page, preset: .iphone15Pro)
                .frame(width: size.width, height: size.height)
        )
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage)

        let columns = 39
        let rows = 84
        var pixels = [UInt8](repeating: 0, count: columns * rows * 4)
        try pixels.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(
                CGContext(
                    data: buffer.baseAddress, width: columns, height: rows,
                    bitsPerComponent: 8, bytesPerRow: columns * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
            )
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: columns, height: rows))
        }
        return pixels
    }
}
