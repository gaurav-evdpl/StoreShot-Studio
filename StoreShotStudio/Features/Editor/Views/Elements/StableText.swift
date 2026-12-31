import CoreText
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Text of cards, bubbles and reviews that wraps at the same words at every size.
///
/// The system font changes its letter spacing with point size, so a sentence could break in one
/// place on the editor canvas and in another in the export. The breaks are therefore computed
/// once at the authored size and fixed. `ReferenceScaledText` solves this for text elements, but
/// draws through `Canvas` and cannot hug its content the way a chat bubble has to.
struct StableText: View {
    let text: String
    /// Authored font size and available width, before scaling by `scale`.
    let size: CGFloat
    var weight: Weight = .medium
    var design: Font.Design = .default
    let width: CGFloat
    var maxLines = 2
    let scale: CGFloat

    enum Weight {
        case medium, semibold, bold

        var font: Font.Weight {
            switch self {
            case .medium: return .medium
            case .semibold: return .semibold
            case .bold: return .bold
            }
        }
    }

    var body: some View {
        let lines = Self.lines(of: text, size: size, weight: weight, design: design, width: width)
        Text(lines.joined(separator: "\n"))
            .font(.system(size: size * scale, weight: weight.font, design: design))
            .lineLimit(min(max(1, lines.count), maxLines))
            .minimumScaleFactor(0.5)
    }

    static func lines(
        of text: String, size: CGFloat, weight: Weight, design: Font.Design, width: CGFloat
    ) -> [String] {
        #if canImport(UIKit)
        let uiWeight: UIFont.Weight = weight == .medium ? .medium : (weight == .semibold ? .semibold : .bold)
        let uiDesign: UIFontDescriptor.SystemDesign = design == .serif
            ? .serif
            : (design == .rounded ? .rounded : .default)
        let base = UIFont.systemFont(ofSize: size, weight: uiWeight)
        let font = base.fontDescriptor.withDesign(uiDesign).map { UIFont(descriptor: $0, size: size) } ?? base

        let string = NSAttributedString(string: text, attributes: [.font: font])
        let typesetter = CTTypesetterCreateWithAttributedString(string)
        // A little slack, because the same line can be slightly wider at another size.
        let available = Double(max(1, width) * 0.96)
        var lines: [String] = []
        var start = 0
        while start < string.length {
            let count = max(1, CTTypesetterSuggestLineBreak(typesetter, start, available))
            let line = (text as NSString).substring(with: NSRange(location: start, length: count))
            lines.append(line.trimmingCharacters(in: .whitespacesAndNewlines))
            start += count
        }
        return lines
        #else
        return [text]
        #endif
    }
}
