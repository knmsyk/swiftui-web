// A text engine over cairo's toy font API (pf-linux): advances from `cairo_text_extents`
// on the system's fonts, line metrics from the measured font tables (as the canvas engine
// does), lines broken by the shared `TextLayouter`. Approximate: the glyphs are whatever
// fontconfig resolves "sans-serif" to, so widths differ from SF's; the recorded engine
// (`WebGraphicsHeadless`) stays the one the goldens are checked with.
#if canImport(CCairo)
import CCairo
import WebFoundation
import WebGraphics

@MainActor
public final class CairoTextEngine: TextEngine {
    /// A scratch surface the extents are measured on.
    private let surface: OpaquePointer
    private let context: OpaquePointer
    private var widths: [String: CGFloat] = [:]

    public init() {
        surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, 1, 1)
        context = cairo_create(surface)
    }

    /// The unrounded advance of `text` in `font`.
    public func advance(of text: String, font: ResolvedFont) -> CGFloat {
        let key = font.key + "|" + text
        if let cached = widths[key] { return cached }
        let runs = CairoFontFaces.runs(family: font.family, text: text)
        var width: CGFloat = 0
        for (index, run) in runs.enumerated() {
            width += advance(ofRun: run, font: font, atStart: index == 0, atEnd: index == runs.count - 1)
            if index + 1 < runs.count { width += CairoFontFaces.spacing(after: run, before: runs[index + 1], size: font.size) }
        }
        widths[key] = width
        return width
    }

    /// One run of one face; `atStart` and `atEnd` say whether it begins or ends the text.
    private func advance(ofRun text: String, font: ResolvedFont, atStart: Bool, atEnd: Bool) -> CGFloat {
        let face = CairoFontFaces.face(family: font.family, size: font.size, weight: font.weight.value, text: text)
        CairoFontFaces.select(context, face, size: font.size, italic: font.italic)
        let slot = CairoFontFaces.tabularSlot(context, tabular: font.tabularDigits, face: face, family: font.family, size: font.size, weight: font.weight.value)
        if face.proportional || face.cjk || face.kerningKey != nil || slot != nil {
            // Glyph by glyph, each advance adjusted (the painter places them the same way).
            return CairoFontFaces.glyphs(context, text, face: face, size: font.size, atStart: atStart, atEnd: atEnd, tabularSlot: slot).reduce(0) { $0 + $1.advance }
        }
        var extents = cairo_text_extents_t()
        cairo_text_extents(context, text, &extents)
        return CGFloat(extents.x_advance) + face.tracking * CGFloat(text.count)
    }

    public func layout(_ runs: [StyledRun], options: TextLayoutOptions, width: CGFloat?) -> TextLayout {
        let layouter = TextLayouter(measure: { [unowned self] text, font in self.advance(of: text, font: font) },
                                    metrics: { font in SystemFontMetricsTables.systemFontMetrics(for: font) })
        return layouter.layout(runs, options: options, width: width)
    }

    public func metrics(for font: ResolvedFont) -> FontMetrics {
        SystemFontMetricsTables.systemFontMetrics(for: font).fontMetrics
    }
}
#endif
