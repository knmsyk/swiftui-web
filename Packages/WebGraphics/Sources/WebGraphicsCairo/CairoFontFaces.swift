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
    /// Kana and punctuation at their proportional widths (the face's 'palt' feature, which the
    /// toy API does not apply), as Apple's platforms set Japanese system text.
    public var proportional: Bool
    /// The size the face is drawn at against the font's point size (`CairoFontFaces.cjkEm`).
    public var scale: CGFloat = 1
    /// The CJK substitute: its glyphs take the ideograph adjustments (ink scale, drop).
    public var cjk = false
    /// The key of this face's pair kerning in `CairoFontFaces.pairKerning` (the toy API applies
    /// no kerning of its own); nil draws unkerned.
    public var kerningKey: String?

    public init(family: String, bold: Bool = false, tracking: CGFloat = 0, proportional: Bool = false) {
        self.family = family
        self.bold = bold
        self.tracking = tracking
        self.proportional = proportional
    }

    /// The proportional adjustment of `scalar` at `size`: where its glyph is drawn from the pen,
    /// and how much its advance changes, in points.
    func proportionalAdjustment(of scalar: Unicode.Scalar, size: CGFloat) -> (placement: CGFloat, advance: CGFloat) {
        guard proportional, let entry = (bold ? CJKProportionalTable.bold : CJKProportionalTable.regular)[scalar.value] else { return (0, 0) }
        return (CGFloat(entry.placement) * size / 1000, CGFloat(entry.advance) * size / 1000)
    }
}

@MainActor
public enum CairoFontFaces {
    /// Pair kerning a host knows for its faces, in ems: by `CairoFontFace.kerningKey`, then by
    /// the two characters written together ("To"). Apple's text is kerned, and without it a
    /// line runs up to half a percent long and can wrap a word earlier than Apple's.
    public static var pairKerning: [String: [String: CGFloat]] = [:]

    static func kerning(_ face: CairoFontFace, _ first: Character, _ second: Character, size: CGFloat) -> CGFloat {
        guard let key = face.kerningKey, let table = pairKerning[key], let value = table[String(first) + String(second)] else { return 0 }
        return value * size
    }

    /// Picks the face for a system family ("system" or "system-rounded") at a size and weight;
    /// nil, or a nil answer, keeps the substitute. Set it before the first text is measured:
    /// measured widths are cached.
    public static var systemResolver: (@Sendable (_ family: String, _ size: CGFloat, _ weight: Int) -> CairoFontFace?)?

    /// How large the Japanese and Chinese substitute draws its kana and ideographs against its
    /// em, about each glyph's centre (1 draws the substitute as is). Comparisons with Apple's
    /// Japanese face, whose glyphs sit smaller in the em than Noto Sans CJK's, set it below 1;
    /// layout (advances) is unchanged.
    public static var ideographInkScale: CGFloat = 1
    /// How far below the substitute's position the kana and ideographs are drawn, in ems (Apple's
    /// Japanese face sits its glyphs lower on the baseline than Noto Sans CJK does).
    public static var ideographDrop: CGFloat = 0

    /// Whether `scalar` takes the CJK face (kana, ideographs, CJK punctuation, full-width forms).
    static func isCJK(_ scalar: Unicode.Scalar) -> Bool { scalar.value >= 0x2E80 }

    /// `text` in runs of one face each: a system font's Latin and CJK runs apart, as Apple's
    /// cascade sets Latin letters, digits and spaces in the system face within Japanese text;
    /// any other family, or text of one kind, is one run.
    static func runs(family: String, text: String) -> [String] {
        guard family == "system" || family == "system-rounded" else { return [text] }
        var runs: [String] = []
        var current = "", currentIsCJK: Bool?
        for character in text {
            let cjk = character.unicodeScalars.first.map(isCJK) ?? false
            if let currentIsCJK, currentIsCJK != cjk { runs.append(current); current = "" }
            current.append(character)
            currentIsCJK = cjk
        }
        if !current.isEmpty { runs.append(current) }
        return runs
    }

    /// The space set between a CJK run and a run of Latin letters next to it, in ems
    /// (0: none). Apple's iOS 27 text system sets about an eighth of an em there.
    public static var cjkLatinSpacing: CGFloat = 0

    /// The space set between a CJK run and a run of digits next to it, in ems (0: none).
    /// Apple's iOS 27 text system sets a little less there than next to letters ("30 日間").
    public static var cjkDigitSpacing: CGFloat = 0

    /// The space between `run` and the run after it.
    static func spacing(after run: String, before next: String, size: CGFloat) -> CGFloat {
        guard cjkLatinSpacing != 0 || cjkDigitSpacing != 0, let last = run.unicodeScalars.last, let first = next.unicodeScalars.first else { return 0 }
        func letter(_ scalar: Unicode.Scalar) -> Bool { scalar.properties.isAlphabetic }
        func digit(_ scalar: Unicode.Scalar) -> Bool { ("0"..."9").contains(scalar) }
        // Only between CJK letters and Latin letters or digits: no space next to CJK
        // punctuation ("、Wi-Fi").
        let (cjk, other) = isCJK(last) ? (last, first) : (first, last)
        guard isCJK(cjk), !isCJK(other), letter(cjk) else { return 0 }
        if digit(other) { return cjkDigitSpacing * size }
        return letter(other) ? cjkLatinSpacing * size : 0
    }

    /// Apple's Japanese setting, where set: CJK characters drawn at this fraction of the point
    /// size on full-width advances (no proportional kana), and the comma, full stop and
    /// brackets on half an em at the text's ends. iOS 27 measures 0.9373 (every kana, kanji and
    /// full-width form at each text style); nil keeps the substitute's proportional setting.
    public static var cjkEm: CGFloat?

    static let trimmedAtEnd: Set<Character> = Set("、。，．」』）】〉》〕］｝")
    static let trimmedAtStart: Set<Character> = Set("「『（【〈《〔［｛")
    static let closingBrackets: Set<Character> = Set("」』）】〉》〕］｝")

    /// With `cjkEm` set, a bracket takes half an em plus a gap on its open side (before an
    /// opening bracket, after a closing one), in ems: none at the text's ends, `cjk` against a
    /// kana or kanji, `punctuation` against another bracket or comma, `latin` against a run of
    /// Latin text. iOS 27 (17e, body and subheadline): 一（一）一 is 4.71 em, ten brackets in a
    /// row 7.41, Mac「あ and 」Mac set the bracket about three quarters of an em.
    public static var bracketGap: (cjk: CGFloat, punctuation: CGFloat, latin: CGFloat) = (0.3535, 0.267, 0.245)
    /// The part of a comma's open half kept before a run of Latin text, in ems.
    public static var commaLatinGap: CGFloat = 0.42

    /// The installed family that sets kana, kanji and CJK punctuation for the system fonts.
    public static var cjkFamily = "Noto Sans CJK JP"

    /// The installed family of the substitute's medium weight ("Noto Sans CJK JP Medium"), and
    /// the weights that take it. nil draws only regular and bold. Apple's Japanese face has a
    /// medium of its own on iOS 27 (tab labels at 3x: the ink of Noto's medium, not its bold),
    /// and macOS 27 draws the regular weight about as heavy as Noto's medium.
    public static var cjkMediumFamily: String?
    public static var cjkMediumWeights: ClosedRange<Int> = 450...550

    /// One run in one face, glyph by glyph: each glyph's offset from the pen and its advance,
    /// as the engine measures and the painter places them. `context` has the face selected.
    static func glyphs(_ context: OpaquePointer, _ text: String, face: CairoFontFace, size: CGFloat,
                       atStart: Bool, atEnd: Bool, tabularSlot: CGFloat? = nil) -> [(glyph: String, character: Character, placement: CGFloat, advance: CGFloat)] {
        var out: [(glyph: String, character: Character, placement: CGFloat, advance: CGFloat)] = []
        let characters = Array(text)
        for (index, character) in characters.enumerated() {
            let glyph = String(character)
            var extents = cairo_text_extents_t()
            cairo_text_extents(context, glyph, &extents)
            var placement: CGFloat = 0, advance = CGFloat(extents.x_advance)
            for scalar in character.unicodeScalars {
                let each = face.proportionalAdjustment(of: scalar, size: size)
                placement += each.placement
                advance += each.advance
            }
            if face.cjk, cjkEm != nil {
                let opening = trimmedAtStart.contains(character), closing = closingBrackets.contains(character)
                if opening || closing {
                    // The neighbour on the open side: none at the text's ends, another run's
                    // Latin text at the run's ends.
                    let neighbourIndex = opening ? index - 1 : index + 1
                    let gap: CGFloat
                    if characters.indices.contains(neighbourIndex) {
                        let neighbour = characters[neighbourIndex]
                        gap = trimmedAtStart.contains(neighbour) || trimmedAtEnd.contains(neighbour) ? bracketGap.punctuation : bracketGap.cjk
                    } else {
                        gap = (opening ? atStart : atEnd) ? 0 : bracketGap.latin
                    }
                    let half = advance / 2
                    let em = advance
                    advance = half + gap * em
                    if opening { placement -= half - gap * em }
                } else if index == characters.count - 1, trimmedAtEnd.contains(character) {
                    if atEnd { advance /= 2 }
                    // A comma before Latin text keeps `commaLatinGap` of its open half (iOS 27:
                    // あ、Mac sets the comma 0.92 em at body and subheadline; the full stop stays whole).
                    else if character == "、" || character == "，" { advance *= 0.5 + commaLatinGap }
                }
            }
            if let tabularSlot, isDigit(character) {
                // A tabular figure: centred on the common slot, unkerned.
                placement = (tabularSlot - advance) / 2
                advance = tabularSlot
            } else if index + 1 < characters.count, tabularSlot == nil || !isDigit(characters[index + 1]) { advance += kerning(face, character, characters[index + 1], size: size) }
            out.append((glyph, character, placement, advance + face.tracking))
        }
        return out
    }

    static func isDigit(_ character: Character) -> Bool { character >= "0" && character <= "9" }

    /// The slot tabular figures take in the selected face (`TabularFigures`): nil without them,
    /// and in the CJK and monospaced faces, whose digits already share one width.
    static func tabularSlot(_ context: OpaquePointer, tabular: Bool, face: CairoFontFace, family: String, size: CGFloat, weight: Int) -> CGFloat? {
        guard tabular, !face.cjk, family != "system-monospaced" else { return nil }
        var extents = cairo_text_extents_t()
        cairo_text_extents(context, "0", &extents)
        return CGFloat(extents.x_advance) * TabularFigures.slotRatio(size: size, weight: weight)
    }

    static func face(family: String, size: CGFloat, weight: Int, text: String) -> CairoFontFace {
        let cjk = text.unicodeScalars.contains(where: isCJK)
        switch family {
        case "system", "system-rounded":
            if cjk {
                // Regular and bold, medium taking the heavier, unless the host names a family
                // for the weights in between.
                let medium = cjkMediumFamily.flatMap { cjkMediumWeights.contains(weight) ? $0 : nil }
                var face = CairoFontFace(family: medium ?? cjkFamily, bold: medium == nil && weight >= 500, proportional: cjkEm == nil)
                face.scale = cjkEm ?? 1
                face.cjk = true
                return face
            }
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
        cairo_set_font_size(context, Double(size * face.scale))
        cairo_set_font_options(context, appleLikeOptions)
    }

    /// Glyphs as Apple's platforms draw them, whatever the host's fontconfig says: greyscale
    /// antialiasing (no subpixel colour fringes, which also read heavier), no hinting, and
    /// unhinted advances (a hinted advance rounds every glyph to a whole pixel).
    private static let appleLikeOptions: OpaquePointer = {
        let options = cairo_font_options_create()!
        cairo_font_options_set_antialias(options, CAIRO_ANTIALIAS_GRAY)
        cairo_font_options_set_subpixel_order(options, CAIRO_SUBPIXEL_ORDER_DEFAULT)
        cairo_font_options_set_hint_style(options, CAIRO_HINT_STYLE_NONE)
        cairo_font_options_set_hint_metrics(options, CAIRO_HINT_METRICS_OFF)
        return options
    }()
}
#endif
