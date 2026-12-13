// The system font on Linux is a substitute (fontconfig's "sans-serif", Inter in the reference
// setup), whose advances are close to SF's untracked ones. SF tracks by point size (looser
// below 12 pt, tighter from 13 pt, much tighter for the display sizes), so the substitute takes
// the per-character difference SF's measured widths show (Fixtures/Goldens/text-metrics.json
// against Inter: 17 pt -0.42 per character, SF's documented -0.43; large titles from iOS
// Simulator shots), interpolated between the sizes measured.
#if canImport(CCairo)
import WebGraphics

enum SubstituteTracking {
    /// (point size, points per character).
    static let table: [(CGFloat, CGFloat)] = [
        (10, 0.15), (11, 0.19), (12, 0.08), (13, -0.04), (15, -0.05), (16, -0.15),
        (17, -0.44), (20, -0.5), (23, -0.4), (34, -0.85),
    ]

    /// The extra advance after each character of the system font at `size`.
    static func perCharacter(size: CGFloat) -> CGFloat {
        guard let first = table.first, let last = table.last else { return 0 }
        if size <= first.0 { return first.1 }
        if size >= last.0 { return last.1 }
        for (a, b) in zip(table, table.dropFirst()) where size <= b.0 {
            return a.1 + (b.1 - a.1) * (size - a.0) / (b.0 - a.0)
        }
        return 0
    }

    /// Whether `family` is drawn with the substitute (and `text` not with the CJK face).
    static func applies(family: String, text: String) -> Bool {
        (family == "system" || family == "system-rounded") && !text.unicodeScalars.contains(where: { $0.value >= 0x2E80 })
    }
}
#endif
