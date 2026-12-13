// The faces cairo's toy font API draws each font with. The system families default to the
// substitute (fontconfig's "sans-serif", with `SubstituteTracking`); a host that has the
// platform's own faces installed can name them through `CairoFontFaces.systemResolver`.
// Text with CJK characters always takes the CJK face: the toy API has no per-glyph fallback.
#if canImport(CCairo)
import CCairo
import WebGraphics

/// A face for one font: the fontconfig family name, whether to ask for the bold weight, and
/// the extra advance after each character, in points.
public struct CairoFontFace: Hashable, Sendable {
    public var family: String
    public var bold: Bool
    public var tracking: CGFloat

    public init(family: String, bold: Bool = false, tracking: CGFloat = 0) {
        self.family = family
        self.bold = bold
        self.tracking = tracking
    }
}

@MainActor
public enum CairoFontFaces {
    /// Picks the face for a system family ("system" or "system-rounded") at a size and weight;
    /// nil, or a nil answer, keeps the substitute. Set it before the first text is measured:
    /// measured widths are cached.
    public static var systemResolver: (@Sendable (_ family: String, _ size: CGFloat, _ weight: Int) -> CairoFontFace?)?

    static func face(family: String, size: CGFloat, weight: Int, text: String) -> CairoFontFace {
        let cjk = text.unicodeScalars.contains(where: { $0.value >= 0x2E80 })
        switch family {
        case "system", "system-rounded":
            if cjk { return CairoFontFace(family: "Noto Sans CJK JP", bold: weight >= 600) }
            if let face = systemResolver?(family, size, weight) { return face }
            return CairoFontFace(family: "sans-serif", bold: weight >= 600, tracking: SubstituteTracking.perCharacter(size: size))
        case "system-serif": return CairoFontFace(family: "serif", bold: weight >= 600)
        case "system-monospaced": return CairoFontFace(family: "monospace", bold: weight >= 600)
        default: return CairoFontFace(family: family, bold: weight >= 600)
        }
    }

    static func select(_ context: OpaquePointer, _ face: CairoFontFace, size: CGFloat, italic: Bool) {
        cairo_select_font_face(context, face.family, italic ? CAIRO_FONT_SLANT_ITALIC : CAIRO_FONT_SLANT_NORMAL,
                               face.bold ? CAIRO_FONT_WEIGHT_BOLD : CAIRO_FONT_WEIGHT_NORMAL)
        cairo_set_font_size(context, Double(size))
    }
}
#endif
