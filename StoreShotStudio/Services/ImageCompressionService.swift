import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import zlib

// MARK: - Compressed Image

public struct CompressedImage: Sendable {
    public let data: Data
    public let pixelWidth: Int
    public let pixelHeight: Int
}

// MARK: - Image Compression Service

/// Encodes a rendered page so the file never exceeds a byte limit.
///
/// An image that already fits is written at full quality. Otherwise quality is lowered one step at
/// a time, and the first result that fits wins:
///
/// - JPEG lowers the encoder quality.
/// - PNG first rounds colors by an amount too small to see, then falls back to a palette of 256
///   colors or fewer. Both keep transparency and sharp text.
///
/// Pixel dimensions are only reduced for exports larger than the store canvas (2×, 3×, custom),
/// and never below the canvas itself, because stores reject screenshots of any other size.
public struct ImageCompressionService: Sendable {
    /// 5 MB, counted in decimal like the Files app and the stores do, so it is also below 5 MiB.
    public static let maximumFileSizeBytes = 5_000_000

    private struct PaletteStep {
        let colorCount: Int
        let dithers: Bool
    }

    private static let jpegQualities: [Double] = [1, 0.95, 0.9, 0.8, 0.7, 0.6, 0.5, 0.35, 0.2]

    private static let paletteSteps = [
        PaletteStep(colorCount: 256, dithers: true),
        PaletteStep(colorCount: 256, dithers: false),
        PaletteStep(colorCount: 128, dithers: false),
        PaletteStep(colorCount: 64, dithers: false)
    ]

    /// Low bits dropped from each color channel before falling back to a palette.
    private static let roundedBitSteps = [1, 2]
    /// Rounding saves roughly half the file, so it is skipped when far more has to go.
    private static let roundingSizeFactor = 3

    /// Steps worth trying while the image can still be scaled down. Past these, losing a few
    /// upscaled pixels is less visible than losing more quality.
    private static let resizableJPEGStepCount = 7
    private static let resizablePaletteStepCount = 2

    public init() {}

    /// - Parameter minimumPixelWidth: The store canvas width. The image is never scaled below it.
    public func compress(
        _ image: CGImage,
        format: RenderFormat,
        minimumPixelWidth: Int,
        maximumBytes: Int = maximumFileSizeBytes
    ) throws -> CompressedImage {
        if format == .png {
            let lossless = try Self.encode(image, format: .png)
            if lossless.count <= maximumBytes {
                return CompressedImage(data: lossless, pixelWidth: image.width, pixelHeight: image.height)
            }
            if lossless.count <= maximumBytes * Self.roundingSizeFactor {
                for bits in Self.roundedBitSteps {
                    try Task.checkCancellation()
                    let rounded = try Self.encode(Self.roundColors(of: image, droppingBits: bits), format: .png)
                    if rounded.count <= maximumBytes {
                        return CompressedImage(data: rounded, pixelWidth: image.width, pixelHeight: image.height)
                    }
                }
            }
        }

        var current = image
        while true {
            try Task.checkCancellation()
            let canResize = current.width > minimumPixelWidth
            let attempt = switch format {
            case .jpeg:
                try smallestJPEG(current, canResize: canResize, maximumBytes: maximumBytes)
            case .png:
                try smallestPalettePNG(current, canResize: canResize, maximumBytes: maximumBytes)
            }

            if attempt.count <= maximumBytes {
                return CompressedImage(data: attempt, pixelWidth: current.width, pixelHeight: current.height)
            }
            guard canResize else {
                throw RenderFailure.fileSizeLimitExceeded(maximumBytes: maximumBytes)
            }

            // File size follows the pixel count, so its square root gives the side length to aim
            // for. The margin covers detail getting denser as the image shrinks.
            let ratio = (Double(maximumBytes) / Double(attempt.count)).squareRoot() * 0.95
            let width = max(minimumPixelWidth, Int(Double(current.width) * ratio))
            // Always scale the original so repeated passes do not blur the result.
            current = try Self.resize(image, toWidth: width)
        }
    }

    /// Returns the first JPEG that fits, or the last one tried when none does.
    private func smallestJPEG(_ image: CGImage, canResize: Bool, maximumBytes: Int) throws -> Data {
        let qualities = canResize
            ? Self.jpegQualities.prefix(Self.resizableJPEGStepCount)
            : Self.jpegQualities[...]
        var data = Data()
        for quality in qualities {
            try Task.checkCancellation()
            data = try Self.encode(image, format: .jpeg, quality: quality)
            if data.count <= maximumBytes { break }
        }
        return data
    }

    /// Returns the first palette PNG that fits, or the last one tried when none does.
    private func smallestPalettePNG(_ image: CGImage, canResize: Bool, maximumBytes: Int) throws -> Data {
        let steps = canResize
            ? Self.paletteSteps.prefix(Self.resizablePaletteStepCount)
            : Self.paletteSteps[...]
        let encoder = try PalettePNGEncoder(image: image)
        var data = Data()
        for step in steps {
            try Task.checkCancellation()
            data = try encoder.encode(colorCount: step.colorCount, dithers: step.dithers)
            if data.count <= maximumBytes { break }
        }
        return data
    }

    // MARK: Encoding helpers

    static func encode(_ image: CGImage, format: RenderFormat, quality: Double = 1) throws -> Data {
        let data = NSMutableData()
        let type = format == .png ? UTType.png : UTType.jpeg
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData,
            type.identifier as CFString,
            1,
            nil
        ) else {
            throw RenderFailure.imageDestinationCreationFailed(format: format)
        }

        let options: [CFString: Any]? = format == .jpeg
            ? [kCGImageDestinationLossyCompressionQuality: quality]
            : nil
        CGImageDestinationAddImage(destination, image, options as CFDictionary?)

        guard CGImageDestinationFinalize(destination) else {
            throw RenderFailure.imageEncodingFailed(format: format)
        }
        return data as Data
    }

    /// Rounds red, green and blue to fewer levels, which PNG compresses far better. Black and white
    /// stay exact, and alpha is not changed.
    private static func roundColors(of image: CGImage, droppingBits bits: Int) throws -> CGImage {
        let context = try makeRGBAContext(width: image.width, height: image.height)
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let data = context.data else {
            throw RenderFailure.bitmapContextCreationFailed(width: image.width, height: image.height)
        }

        let maximumLevel = (1 << (8 - bits)) - 1
        let rounded = (0...255).map { value in
            let level = (value * maximumLevel + 127) / 255
            return UInt8((level * 255 + maximumLevel / 2) / maximumLevel)
        }
        rounded.withUnsafeBufferPointer { rounded in
            for y in 0..<image.height {
                var pixel = data.assumingMemoryBound(to: UInt8.self) + y * context.bytesPerRow
                for _ in 0..<image.width {
                    // A premultiplied channel can never exceed its alpha.
                    let alpha = pixel[3]
                    pixel[0] = min(alpha, rounded[Int(pixel[0])])
                    pixel[1] = min(alpha, rounded[Int(pixel[1])])
                    pixel[2] = min(alpha, rounded[Int(pixel[2])])
                    pixel += 4
                }
            }
        }
        guard let result = context.makeImage() else {
            throw RenderFailure.rasterizationFailed
        }
        return result
    }

    private static func resize(_ image: CGImage, toWidth width: Int) throws -> CGImage {
        let height = max(
            1,
            Int((Double(image.height) * Double(width) / Double(image.width)).rounded())
        )
        let context = try makeRGBAContext(width: width, height: height)
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let resized = context.makeImage() else {
            throw RenderFailure.rasterizationFailed
        }
        return resized
    }

    static func makeRGBAContext(width: Int, height: Int) throws -> CGContext {
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw RenderFailure.bitmapContextCreationFailed(width: width, height: height)
        }
        return context
    }
}

// MARK: - Palette PNG Encoder

/// Writes an 8-bit indexed PNG. ImageIO cannot create one with transparency, so the few chunks the
/// format needs are written here.
///
/// Colors stay premultiplied until the palette is written, so nearly transparent pixels carry
/// little weight when colors are chosen.
private final class PalettePNGEncoder {
    /// One group of similar colors, holding the average of the pixels that fell into it.
    private struct ColorBin {
        let index: Int
        let count: Double
        /// Red, green, blue, alpha.
        let average: [Double]
    }

    private struct ColorBox {
        let bins: [ColorBin]
        let mean: [Double]
        let splitChannel: Int
        /// Total squared distance from the mean. The box with the most error is split next.
        let error: Double

        init(bins: [ColorBin]) {
            self.bins = bins
            let total = bins.reduce(0) { $0 + $1.count }
            var mean = [0.0, 0.0, 0.0, 0.0]
            for bin in bins {
                for channel in 0..<4 { mean[channel] += bin.average[channel] * bin.count }
            }
            for channel in 0..<4 { mean[channel] /= total }

            var errors = [0.0, 0.0, 0.0, 0.0]
            for bin in bins {
                for channel in 0..<4 {
                    let difference = bin.average[channel] - mean[channel]
                    errors[channel] += difference * difference * bin.count
                }
            }
            self.mean = mean
            self.error = errors.reduce(0, +)
            self.splitChannel = errors.indices.max { errors[$0] < errors[$1] } ?? 0
        }

        func split() -> (ColorBox, ColorBox)? {
            let lower = bins.filter { $0.average[splitChannel] <= mean[splitChannel] }
            let upper = bins.filter { $0.average[splitChannel] > mean[splitChannel] }
            guard !lower.isEmpty, !upper.isEmpty else { return nil }
            return (ColorBox(bins: lower), ColorBox(bins: upper))
        }
    }

    private struct PaletteColor {
        let red: Int
        let green: Int
        let blue: Int
        let alpha: Int
    }

    /// 5 bits each for red, green and blue, and 3 for alpha.
    private static let binCount = 1 << 18

    private let context: CGContext
    private let pixels: UnsafePointer<UInt8>
    private let width: Int
    private let height: Int
    private let bytesPerRow: Int
    private let bins: [ColorBin]

    init(image: CGImage) throws {
        let context = try ImageCompressionService.makeRGBAContext(width: image.width, height: image.height)
        context.setBlendMode(.copy)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let data = context.data else {
            throw RenderFailure.bitmapContextCreationFailed(width: image.width, height: image.height)
        }
        self.context = context
        self.width = image.width
        self.height = image.height
        self.bytesPerRow = context.bytesPerRow
        self.pixels = UnsafePointer(data.assumingMemoryBound(to: UInt8.self))
        self.bins = Self.makeBins(pixels: pixels, width: width, height: height, bytesPerRow: bytesPerRow)
    }

    func encode(colorCount: Int, dithers: Bool) throws -> Data {
        let palette = makePalette(colorCount: colorCount)
        // `pixels` points into the context's buffer, so the context must outlive the read.
        let scanlines = withExtendedLifetime(context) {
            mapPixels(to: palette, dithers: dithers)
        }
        return try Self.makePNG(scanlines: scanlines, palette: palette, width: width, height: height)
    }

    // MARK: Palette

    /// Fully transparent and fully opaque pixels get alpha levels of their own, so neither can be
    /// averaged into something translucent.
    @inline(__always)
    private static func alphaLevel(_ alpha: Int) -> Int {
        alpha == 255 ? 7 : (alpha == 0 ? 0 : 1 + (alpha - 1) * 6 / 254)
    }

    @inline(__always)
    private static func binIndex(_ red: Int, _ green: Int, _ blue: Int, _ alphaLevel: Int) -> Int {
        (alphaLevel << 15) | ((red >> 3) << 10) | ((green >> 3) << 5) | (blue >> 3)
    }

    /// 0 for transparent, 1 for translucent and 2 for opaque.
    private static func alphaClass(forLevel level: Int) -> Int {
        level == 0 ? 0 : (level == 7 ? 2 : 1)
    }

    private static func makeBins(
        pixels: UnsafePointer<UInt8>,
        width: Int,
        height: Int,
        bytesPerRow: Int
    ) -> [ColorBin] {
        // Five running totals per bin: pixel count, red, green, blue, alpha.
        var totals = [Int](repeating: 0, count: binCount * 5)
        totals.withUnsafeMutableBufferPointer { totals in
            for y in 0..<height {
                var pixel = pixels + y * bytesPerRow
                for _ in 0..<width {
                    let red = Int(pixel[0]), green = Int(pixel[1])
                    let blue = Int(pixel[2]), alpha = Int(pixel[3])
                    let offset = binIndex(red, green, blue, alphaLevel(alpha)) * 5
                    totals[offset] += 1
                    totals[offset + 1] += red
                    totals[offset + 2] += green
                    totals[offset + 3] += blue
                    totals[offset + 4] += alpha
                    pixel += 4
                }
            }
        }

        return (0..<binCount).compactMap { index in
            let offset = index * 5
            guard totals[offset] > 0 else { return nil }
            let count = Double(totals[offset])
            return ColorBin(
                index: index,
                count: count,
                average: (1...4).map { Double(totals[offset + $0]) / count }
            )
        }
    }

    /// Repeatedly splits the group of colors with the most error until the palette is full.
    private func makePalette(colorCount: Int) -> [PaletteColor] {
        var boxes = Dictionary(grouping: bins) { Self.alphaClass(forLevel: $0.index >> 15) }
            .sorted { $0.key < $1.key }
            .map { ColorBox(bins: $0.value) }

        while boxes.count < colorCount {
            guard
                let index = boxes.indices.max(by: { boxes[$0].error < boxes[$1].error }),
                boxes[index].error > 0,
                let (lower, upper) = boxes[index].split()
            else { break }
            boxes[index] = lower
            boxes.append(upper)
        }

        return boxes.map { box in
            let channels = box.mean.map { Int($0.rounded()) }
            return PaletteColor(red: channels[0], green: channels[1], blue: channels[2], alpha: channels[3])
        }
        // PNG only stores alpha up to the last color that needs it, so opaque colors go last.
        .sorted { $0.alpha < $1.alpha }
    }

    // MARK: Pixel mapping

    /// Returns one palette index per pixel, each row prefixed with PNG's "no filter" byte.
    private func mapPixels(to palette: [PaletteColor], dithers: Bool) -> [UInt8] {
        let averages = Dictionary(uniqueKeysWithValues: bins.map { ($0.index, $0.average) })
        var nearestCache = [Int16](repeating: -1, count: Self.binCount)
        var scanlines = [UInt8](repeating: 0, count: (width + 1) * height)
        // Rounding error carried to neighboring pixels, three channels each, in sixteenths. One
        // spare pixel on both ends removes the need for edge checks.
        var currentErrors = [Int](repeating: 0, count: (width + 2) * 3)
        var nextErrors = currentErrors

        scanlines.withUnsafeMutableBufferPointer { scanlines in
            nearestCache.withUnsafeMutableBufferPointer { nearestCache in
                palette.withUnsafeBufferPointer { palette in
                    for y in 0..<height {
                        var pixel = pixels + y * bytesPerRow
                        var output = y * (width + 1) + 1

                        currentErrors.withUnsafeMutableBufferPointer { current in
                            nextErrors.withUnsafeMutableBufferPointer { next in
                                if dithers { next.update(repeating: 0) }

                                for x in 0..<width {
                                    let alpha = Int(pixel[3])
                                    var red = Int(pixel[0])
                                    var green = Int(pixel[1])
                                    var blue = Int(pixel[2])
                                    let slot = (x + 1) * 3

                                    if dithers {
                                        // A premultiplied channel can never exceed its alpha.
                                        red = min(alpha, max(0, red + current[slot] / 16))
                                        green = min(alpha, max(0, green + current[slot + 1] / 16))
                                        blue = min(alpha, max(0, blue + current[slot + 2] / 16))
                                    }

                                    let bin = Self.binIndex(red, green, blue, Self.alphaLevel(alpha))
                                    var match = Int(nearestCache[bin])
                                    if match < 0 {
                                        match = Self.nearestColor(
                                            toBin: bin,
                                            average: averages[bin],
                                            in: palette
                                        )
                                        nearestCache[bin] = Int16(match)
                                    }
                                    scanlines[output] = UInt8(match)

                                    if dithers {
                                        // Floyd–Steinberg weights: 7, 3, 5 and 1 sixteenths.
                                        let color = palette[match]
                                        Self.spread(red - color.red, slot, current, next)
                                        Self.spread(green - color.green, slot + 1, current, next)
                                        Self.spread(blue - color.blue, slot + 2, current, next)
                                    }

                                    output += 1
                                    pixel += 4
                                }
                            }
                        }
                        if dithers { swap(&currentErrors, &nextErrors) }
                    }
                }
            }
        }
        return scanlines
    }

    @inline(__always)
    private static func spread(
        _ error: Int,
        _ slot: Int,
        _ current: UnsafeMutableBufferPointer<Int>,
        _ next: UnsafeMutableBufferPointer<Int>
    ) {
        current[slot + 3] += error * 7
        next[slot - 3] += error * 3
        next[slot] += error * 5
        next[slot + 3] += error
    }

    private static func nearestColor(
        toBin bin: Int,
        average: [Double]?,
        in palette: UnsafeBufferPointer<PaletteColor>
    ) -> Int {
        let level = bin >> 15
        let target: PaletteColor
        if let average {
            target = PaletteColor(
                red: Int(average[0].rounded()),
                green: Int(average[1].rounded()),
                blue: Int(average[2].rounded()),
                alpha: Int(average[3].rounded())
            )
        } else {
            // Dithering can produce a color the image does not contain. Use the bin's center.
            target = PaletteColor(
                red: ((bin >> 10) & 31) << 3 | 4,
                green: ((bin >> 5) & 31) << 3 | 4,
                blue: (bin & 31) << 3 | 4,
                alpha: level == 7 ? 255 : (level == 0 ? 0 : (level * 2 - 1) * 127 / 6)
            )
        }

        let targetClass = alphaClass(forLevel: level)
        var best = 0
        var bestDistance = Int.max
        for index in palette.indices {
            let color = palette[index]
            guard alphaClass(forLevel: alphaLevel(color.alpha)) == targetClass else { continue }
            let red = color.red - target.red
            let green = color.green - target.green
            let blue = color.blue - target.blue
            let alpha = color.alpha - target.alpha
            let distance = red * red + green * green + blue * blue + alpha * alpha
            if distance < bestDistance {
                bestDistance = distance
                best = index
            }
        }
        return best
    }

    // MARK: PNG container

    private static func makePNG(
        scanlines: [UInt8],
        palette: [PaletteColor],
        width: Int,
        height: Int
    ) throws -> Data {
        var compressedSize = compressBound(uLong(scanlines.count))
        var compressed = Data(count: Int(compressedSize))
        let status = compressed.withUnsafeMutableBytes { buffer in
            compress2(
                buffer.bindMemory(to: UInt8.self).baseAddress,
                &compressedSize,
                scanlines,
                uLong(scanlines.count),
                Z_DEFAULT_COMPRESSION
            )
        }
        guard status == Z_OK else {
            throw RenderFailure.imageEncodingFailed(format: .png)
        }
        compressed.count = Int(compressedSize)

        var header = Data()
        header.append(bigEndian: UInt32(width))
        header.append(bigEndian: UInt32(height))
        // 8 bits per pixel, palette color, then default compression, filter and interlacing.
        header.append(contentsOf: [8, 3, 0, 0, 0])

        var colors = Data()
        for color in palette {
            for channel in [color.red, color.green, color.blue] {
                // PNG stores colors without premultiplied alpha.
                let value = color.alpha == 0 ? 0 : (channel * 255 + color.alpha / 2) / color.alpha
                colors.append(UInt8(min(255, value)))
            }
        }
        let transparency = Data(palette.prefix { $0.alpha < 255 }.map { UInt8($0.alpha) })

        var png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        png.appendPNGChunk("IHDR", header)
        png.appendPNGChunk("sRGB", Data([0]))
        png.appendPNGChunk("PLTE", colors)
        if !transparency.isEmpty {
            png.appendPNGChunk("tRNS", transparency)
        }
        png.appendPNGChunk("IDAT", compressed)
        png.appendPNGChunk("IEND", Data())
        return png
    }
}

private extension Data {
    mutating func append(bigEndian value: UInt32) {
        Swift.withUnsafeBytes(of: value.bigEndian) { append(contentsOf: $0) }
    }

    mutating func appendPNGChunk(_ type: String, _ payload: Data) {
        let body = Data(type.utf8) + payload
        let checksum = body.withUnsafeBytes { buffer in
            crc32(0, buffer.bindMemory(to: UInt8.self).baseAddress, uInt(buffer.count))
        }
        append(bigEndian: UInt32(payload.count))
        append(body)
        append(bigEndian: UInt32(checksum))
    }
}
