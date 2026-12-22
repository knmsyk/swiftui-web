/// Greedy paragraph layout for engines that can measure advances but not break lines
/// (Canvas2D `measureText`; tests with a synthetic measurer). Reproduces the rules measured from
/// SwiftUI on macOS (`Docs/elements/Text.md`):
///
/// - a line breaks after a space; trailing spaces hang, so a candidate line fits if its drawn
///   width is within the proposal, but the width it reports includes the trailing space (capped
///   at the proposal);
/// - a word wider than the proposal wraps by character (a zero proposal gives one character per
///   line), and a line never reports more than the proposal;
/// - widths are rounded up to the half point; consecutive baselines are `linePitch` apart, or the
///   font's unrounded line height plus `lineSpacing` when that is more (`SystemFontMetrics`);
/// - a paragraph that wraps to exactly two lines moves the first line's last word down rather
///   than leave a single word alone, when that evens the two widths out and fits;
/// - `lineLimit` truncates the last permitted line with an ellipsis at the head, middle or tail,
///   cutting at character granularity and dropping spaces next to the ellipsis; `minimumLines`
///   pads the height with empty lines (the last baseline stays on the last line of text);
/// - `"\n"` forces a break;
/// - a line with several fonts takes the tallest run's line height and baseline.
public struct TextLayouter {
    /// Unrounded advance width of `string` set in `font`.
    public var measure: (String, ResolvedFont) -> CGFloat
    /// Line metrics of a font.
    public var metrics: (ResolvedFont) -> SystemFontMetrics

    public init(measure: @escaping (String, ResolvedFont) -> CGFloat, metrics: @escaping (ResolvedFont) -> SystemFontMetrics) {
        self.measure = measure
        self.metrics = metrics
    }

    public static let ellipsis = "\u{2026}"

    /// The letter spacing the options ask for: tracking when set, else kerning.
    public static func letterSpacing(_ options: TextLayoutOptions) -> CGFloat {
        options.tracking != 0 ? options.tracking : options.kerning
    }

    /// The most `allowsTightening` closes the letter spacing, as a fraction of the font size per
    /// character: a 72nd (0.18 pt at 13 pt; `text/fit` holds one more character than plain
    /// truncation and comes out 2.5 pt narrower).
    public static let maximumTightening: CGFloat = 1 / 72
    /// Halvings of the scale search (`minimumScaleFactor`): five put the fitted width a little
    /// under the available width, as SwiftUI's own search does (`text/fit`).
    public static let scaleSearchSteps = 5

    /// The layout, tightened or shrunk to fit when the options allow it (Docs/elements/Text.md,
    /// "Fitting"). `allowsTightening`: a single line that would be truncated closes its letter
    /// spacing by just what it needs when that is within `maximumTightening` (a 72nd of the font
    /// size per character), else the text is truncated with the maximum tightening (so the line
    /// holds a little more). `minimumScaleFactor`:
    /// a line that still does not fit shrinks its fonts to the largest scale (a five-step search
    /// down to the minimum) at which nothing is truncated, and truncates at the minimum when even
    /// that does not fit.
    public func layout(_ runs: [StyledRun], options: TextLayoutOptions, width maxWidth: CGFloat?) -> TextLayout {
        guard options.minimumScaleFactor < 1 || options.allowsTightening, let maxWidth, !runs.isEmpty else {
            return layoutBase(runs, options: options, width: maxWidth)
        }
        var plain = options
        plain.minimumScaleFactor = 1
        plain.allowsTightening = false
        var result = layoutBase(runs, options: plain, width: maxWidth)
        guard result.isTruncated else { return result }
        if options.allowsTightening {
            let size = runs[0].font.size
            let base = Self.letterSpacing(options)
            let count = CGFloat(runs.reduce(0) { $0 + $1.string.count })
            let maximum = size * Self.maximumTightening
            func tightened(_ tightening: CGFloat) -> TextLayout {
                var tight = plain
                tight.kerning = 0
                tight.tracking = base - tightening
                var layout = layoutBase(runs, options: tight, width: maxWidth)
                layout.tightening = -tightening
                return layout
            }
            if options.lineLimit == 1 || options.lineLimit == nil, count > 0 {
                let natural = layoutBase(runs, options: plain, width: nil)
                let needed = (natural.size.width - maxWidth) / count
                if needed > 0, needed <= maximum {
                    let exact = tightened(needed)
                    if !exact.isTruncated { return exact }
                }
            }
            result = tightened(maximum)
            if !result.isTruncated { return result }
        }
        guard options.minimumScaleFactor < 1 else { return result }
        func scaled(_ scale: CGFloat) -> TextLayout {
            var layout = layoutBase(runs.map { StyledRun($0.string, font: $0.font.scaled(by: scale)) }, options: plain, width: maxWidth)
            layout.scale = scale
            return layout
        }
        var low = options.minimumScaleFactor, high: CGFloat = 1
        var best = scaled(low)
        if best.isTruncated { return best }
        for _ in 0..<Self.scaleSearchSteps {
            let mid = (low + high) / 2
            let candidate = scaled(mid)
            if candidate.isTruncated { high = mid } else { low = mid; best = candidate }
        }
        return best
    }

    /// A line may break between two characters when either is Japanese or Chinese (kana,
    /// ideographs, full-width forms), as UAX #14 allows for ideographic text, except before
    /// closing punctuation, small kana and the prolonged sound mark and after opening
    /// brackets (the strict kinsoku rules Apple's Japanese line breaking follows).
    static func breaksBetween(_ before: Character, _ after: Character) -> Bool {
        guard before != " ", after != " ", before != "\n", after != "\n" else { return false }
        // A word joiner (or zero-width no-break space) keeps its neighbours on one line.
        guard !isJoiner(before), !isJoiner(after) else { return false }
        guard isIdeographic(before) || isIdeographic(after) else { return false }
        if noBreakBefore.contains(after) || noBreakAfter.contains(before) { return false }
        return true
    }

    /// U+2060 WORD JOINER and U+FEFF: no width, no glyph, no break on either side.
    static func isJoiner(_ character: Character) -> Bool { character == "\u{2060}" || character == "\u{FEFF}" }

    public static func isIdeographic(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first else { return false }
        switch scalar.value {
        case 0x3000...0x303F, 0x3040...0x309F, 0x30A0...0x30FF, 0x31F0...0x31FF, 0x3400...0x4DBF,
             0x4E00...0x9FFF, 0xF900...0xFAFF, 0xFF00...0xFFEF, 0x20000...0x2FFFF:
            return true
        default:
            return false
        }
    }

    private static let noBreakBefore: Set<Character> = Set("、。，．・：；？！ー―‐〜～」』）】〉》〕］｝〙〗’”ゝゞヽヾ々〻ぁぃぅぇぉっゃゅょゎゕゖァィゥェォッャュョヮヵヶㇰㇱㇲㇳㇴㇵㇶㇷㇸㇹㇺㇻㇼㇽㇾㇿ.,:;?!)]}%")
    private static let closingPunctuation: Set<Character> = Set("、。，．」』）】〉》〕］｝")
    private static let noBreakAfter: Set<Character> = Set("「『（【〈《〔［｛〘〖‘“([{")

    private func layoutBase(_ runs: [StyledRun], options: TextLayoutOptions, width maxWidth: CGFloat?) -> TextLayout {
        // The secondary text scale measures the scaled font plus its tracking after every
        // character; line metrics stay the base font's (`ResolvedFont.secondaryScaled`).
        if options.textScale == .secondary {
            let base = measure
            var scaled = self
            scaled.measure = { text, font in
                guard let secondary = font.secondaryScaled else { return base(text, font) }
                return base(text, secondary.font) + secondary.tracking * CGFloat(text.count)
            }
            var plain = options
            plain.textScale = .default
            return scaled.layoutBase(runs, options: plain, width: maxWidth)
        }
        // Kerning and tracking add their value after every character, spaces and the last one
        // included (measured 2026-09-04: "Hello" 31 → 41 at 2 pt; Docs/elements/TextStyle.md).
        let spacing = Self.letterSpacing(options)
        if spacing != 0 {
            let base = measure
            var spread = self
            spread.measure = { text, font in base(text, font) + spacing * CGFloat(text.count) }
            return spread.layoutBase(runs, options: options.withoutLetterSpacing, width: maxWidth)
        }
        let string = runs.map(\.string).joined()
        let chars = Array(string)
        var runOf: [Int] = []
        runOf.reserveCapacity(chars.count)
        for (index, run) in runs.enumerated() { runOf += Array(repeating: index, count: run.string.count) }
        let fonts = runs.map(\.font)
        let firstFont = fonts.first ?? ResolvedFont(family: "system", size: 13, weight: .regular, italic: false, textStyle: nil)
        let inlineWidths = runs.map(\.inlineWidth)
        /// The width of `text` from run `run`: an inline object's width, else measured.
        func measureRun(_ text: String, _ run: Int) -> CGFloat {
            if let inline = inlineWidths[run] { return text.isEmpty ? 0 : inline }
            return measure(text, fonts[run])
        }

        func half(_ w: CGFloat) -> CGFloat { (w * 2).rounded(.up) / 2 }
        func isSpace(_ c: Character) -> Bool { c == " " || c == "\n" }
        /// Segments of [lo, hi) by run.
        func segments(_ lo: Int, _ hi: Int) -> [(text: String, run: Int)] {
            var result: [(String, Int)] = []
            var start = lo
            while start < hi {
                let run = runOf[start]
                var end = start
                while end < hi, runOf[end] == run { end += 1 }
                // Joiners take no room and draw nothing.
                result.append((String(chars[start..<end].filter { !Self.isJoiner($0) }), run))
                start = end
            }
            return result
        }
        /// The width of a segment followed on its line by `next`: Japanese closing punctuation at
        /// a style run's end keeps the width it has inside the text rather than being trimmed
        /// as at a line's end (iOS 27: a comma before a bold run of kana stays a full em).
        func measureSegment(_ text: String, _ run: Int, next: Character?) -> CGFloat {
            guard let next, inlineWidths[run] == nil, let last = text.last, Self.closingPunctuation.contains(last) else { return measureRun(text, run) }
            return measure(text + String(next), fonts[run]) - measure(String(next), fonts[run])
        }
        func raw(_ lo: Int, _ hi: Int) -> CGFloat {
            var width: CGFloat = 0
            var at = lo
            for segment in segments(lo, hi) {
                at += segment.text.count
                width += measureSegment(segment.text, segment.run, next: at < hi ? chars[at] : nil)
            }
            return width
        }
        /// End of the drawn part of [lo, hi): trailing spaces and newlines are not drawn.
        func inkEnd(_ lo: Int, _ hi: Int) -> Int {
            var end = hi
            while end > lo, isSpace(chars[end - 1]) { end -= 1 }
            return end
        }

        struct Piece { var lo: Int; var hi: Int; var width: CGFloat; var inkWidth: CGFloat; var fragments: [TextLayout.Fragment]; var runsShown: [Int]; var truncated = false }
        func plainPiece(_ lo: Int, _ hi: Int, limit: CGFloat?) -> Piece {
            let ink = inkEnd(lo, hi)
            // A hard-broken or final line reports its ink; a wrapped line includes its trailing space.
            let reportEnd = (hi < chars.count && chars[hi - 1] == " ") ? hi : ink
            var reported = half(raw(lo, reportEnd))
            if let limit { reported = min(reported, limit) }
            var fragments: [TextLayout.Fragment] = []
            var x: CGFloat = 0
            var at = lo
            for segment in segments(lo, ink) {
                at += segment.text.count
                let w = measureSegment(segment.text, segment.run, next: at < ink ? chars[at] : nil)
                fragments.append(.init(text: segment.text, run: segment.run, x: x, width: w))
                x += w
            }
            let runsShown = ink > lo ? Array(Set(runOf[lo..<ink])).sorted() : [runOf.indices.contains(lo) ? runOf[lo] : 0]
            return Piece(lo: lo, hi: hi, width: reported, inkWidth: half(x), fragments: fragments, runsShown: runsShown)
        }

        /// The rest of the text from `lo`, truncated to fit `limit` with an ellipsis.
        func truncatedPiece(_ lo: Int, limit: CGFloat) -> Piece {
            let end = chars.count
            func ellipsisWidth(_ run: Int) -> CGFloat { measure(Self.ellipsis, fonts[run]) }
            var fragments: [TextLayout.Fragment] = []
            var x: CGFloat = 0
            func append(_ text: String, _ run: Int) {
                let w = text == Self.ellipsis ? measure(text, fonts[run]) : measureRun(text, run)
                fragments.append(.init(text: text, run: run, x: x, width: w))
                x += w
            }
            func appendSegments(_ a: Int, _ b: Int) { for s in segments(a, b) { append(s.text, s.run) } }
            // Spaces next to the ellipsis are dropped (fixture text/line-limit: "wrap this…" is
            // 144 wide, not 147.5), so a prefix is measured up to its last non-space character
            // and a suffix from its first.
            func suffixStart(_ k: Int) -> Int { var s = k; while s < end, isSpace(chars[s]) { s += 1 }; return s }
            func prefixWidth(_ k: Int) -> CGFloat { raw(lo, inkEnd(lo, k)) }
            func suffixWidth(_ k: Int) -> CGFloat { raw(suffixStart(k), end) }
            switch options.truncationMode {
            case .tail:
                var keep = lo
                var k = lo + 1
                while k <= end {
                    let run = runOf[k - 1]
                    if half(prefixWidth(k) + ellipsisWidth(run)) <= limit { keep = k; k += 1 } else { break }
                }
                keep = inkEnd(lo, keep)
                let run = keep > lo ? runOf[keep - 1] : runOf[min(lo, end - 1)]
                appendSegments(lo, keep)
                append(Self.ellipsis, run)
            case .head:
                var keep = end
                var k = end - 1
                while k >= lo {
                    let run = runOf[k]
                    if half(ellipsisWidth(run) + suffixWidth(k)) <= limit { keep = k; k -= 1 } else { break }
                }
                keep = suffixStart(keep)
                let run = keep < end ? runOf[keep] : runOf[min(lo, end - 1)]
                append(Self.ellipsis, run)
                appendSegments(keep, end)
            case .middle:
                var a = lo, b = end
                var growPrefix = true
                func fits(_ a: Int, _ b: Int) -> Bool {
                    let run = a > lo ? runOf[a - 1] : runOf[min(b, end - 1)]
                    return half(prefixWidth(a) + ellipsisWidth(run) + suffixWidth(b)) <= limit
                }
                while a < b {
                    let (na, nb) = growPrefix ? (a + 1, b) : (a, b - 1)
                    if fits(na, nb) {
                        a = na; b = nb
                        growPrefix.toggle()
                    } else if growPrefix, b - 1 > a, fits(a, b - 1) {
                        // The prefix cannot grow; the suffix still can.
                        b -= 1
                    } else {
                        break
                    }
                }
                a = inkEnd(lo, a)
                b = suffixStart(b)
                let run = a > lo ? runOf[a - 1] : (b < end ? runOf[b] : runOf[min(lo, end - 1)])
                appendSegments(lo, a)
                append(Self.ellipsis, run)
                appendSegments(b, end)
            }
            let width = min(half(x), limit)
            let shown = Array(Set(fragments.map(\.run))).sorted()
            return Piece(lo: lo, hi: end, width: width, inkWidth: width, fragments: fragments, runsShown: shown, truncated: true)
        }

        // Break the text into pieces (lines before vertical placement).
        let wordStarts: Set<Int>? = options.japaneseWordBreaks && chars.contains(where: Self.isIdeographic) ? JapaneseWordBreaker.boundaries(chars) : nil
        /// Breaks the text into pieces, allowing a break before index `i` only where `allowed(i)`.
        func breakPieces(_ allowed: (Int) -> Bool) -> [Piece] {
        var pieces: [Piece] = []
        if chars.isEmpty {
            pieces.append(Piece(lo: 0, hi: 0, width: 0, inkWidth: 0, fragments: [], runsShown: [0]))
        } else {
            var lo = 0
            let limitCount = options.lineLimit.map { max($0, 1) }
            while lo < chars.count {
                // Candidate ends: after each space (the space counts towards the width), at a
                // newline, or at the end of the text. The last candidate that fits wins.
                var hi = lo
                var best: Int? = nil
                while hi < chars.count {
                    hi += 1
                    guard hi == chars.count || isSpace(chars[hi - 1]) || (Self.breaksBetween(chars[hi - 1], chars[hi]) && allowed(hi)) else { continue }
                    // Trailing spaces hang: only the drawn part has to fit.
                    if let maxWidth, half(raw(lo, inkEnd(lo, hi))) > maxWidth { break }
                    best = hi
                    if chars[hi - 1] == "\n" { break }
                }
                var end: Int
                if let best {
                    end = best
                } else if let maxWidth {
                    // Not even the first word fits: wrap by character, at least one per line.
                    end = lo + 1
                    while end < chars.count, !isSpace(chars[end - 1]), !isSpace(chars[end]), half(raw(lo, end + 1)) <= maxWidth { end += 1 }
                    // Spaces after the piece hang off its end rather than starting a line.
                    while end < chars.count, isSpace(chars[end]) { end += 1 }
                } else {
                    end = chars.count
                }
                let isLastPermitted = limitCount.map { pieces.count == $0 - 1 } ?? false
                if isLastPermitted, end < chars.count, let maxWidth {
                    pieces.append(truncatedPiece(lo, limit: maxWidth))
                    lo = chars.count
                    break
                }
                pieces.append(plainPiece(lo, end, limit: maxWidth))
                lo = end
                if let limitCount, pieces.count >= limitCount, lo < chars.count {
                    // Over the limit with no width to truncate against (unspecified proposal): the
                    // remaining text is dropped.
                    break
                }
            }
        }
        return pieces
        }
        // Japanese text wraps by character, but when the last line would start inside a word,
        // that last break moves back to the word's start (measured iOS 27: ContentUnavailableView
        // descriptions end on whole words while earlier lines break mid-word). macOS leading text
        // keeps the character wrap (macOS 27: a list item may end …しま | した).
        // Title text styles do not split a Japanese word between lines at all (iOS 17+: "UIKit
        // prevents such splitting for title text styles"). Its words are finer than phrases: a
        // katakana run is a word of its own, so a line may end between a kanji compound and the
        // katakana word after it. A word wider than the line still wraps by character.
        let titleStyles: Set<FontTextStyle> = [.largeTitle, .title, .title2, .title3]
        var pieces: [Piece]
        if let wordStarts, let style = firstFont.textStyle, titleStyles.contains(style) {
            func isKatakana(_ c: Character) -> Bool {
                c.unicodeScalars.first.map { (0x30A1...0x30FA).contains($0.value) || $0.value == 0x30FC } ?? false
            }
            var titleStarts = wordStarts
            for i in 1 ..< max(chars.count, 1) where isKatakana(chars[i]) != isKatakana(chars[i - 1])
                && (Self.isIdeographic(chars[i]) || isKatakana(chars[i]))
                && (Self.isIdeographic(chars[i - 1]) || isKatakana(chars[i - 1])) {
                titleStarts.insert(i)
            }
            pieces = breakPieces { titleStarts.contains($0) }
        } else {
            pieces = breakPieces { _ in true }
        }
        if let wordStarts, options.startsJapaneseLastLineAtWord, maxWidth != nil, pieces.count >= 2, let last = pieces.last, !last.truncated,
           last.lo < chars.count, !wordStarts.contains(last.lo), chars[last.lo - 1] != "\n", !isSpace(chars[last.lo - 1]) {
            let previousStart = pieces[pieces.count - 2].lo
            let snapped = breakPieces { $0 <= previousStart || wordStarts.contains($0) }
            if snapped.count == pieces.count { pieces = snapped }
        } else if wordStarts == nil, maxWidth != nil, pieces.count >= 2, let last = pieces.last, !last.truncated,
                  last.lo < chars.count, last.hi - last.lo >= 2, chars.contains(where: Self.isIdeographic), chars[last.lo - 1] != "\n",
                  !(last.lo + 1 ..< last.hi).contains(where: { Self.breaksBetween(chars[$0 - 1], chars[$0]) }) {
            // Outside a Japanese locale every ideograph is a word, and a last line of one with
            // its closing punctuation takes one more from the line above (measured iOS 27:
            // "…ありま" / "せん。", not "…ありませ" / "ん。"); a lone character without
            // punctuation stays (a last line of one bare ideograph).
            let orphanStart = last.lo
            let pushed = breakPieces { $0 != orphanStart }
            if pushed.count == pieces.count { pieces = pushed }
        }
        // A paragraph that wraps to exactly two lines does not leave a single word alone on the
        // second: the first line's last word moves down when that makes the two lines more
        // even in width and still fits (measured: "Layout must wrap" at 75–107 pt is
        // "Layout" / "must wrap", but "Layout wrap sentence" at 89–129 pt keeps "sentence" alone).
        if let maxWidth, options.balancesTwoLines {
            var start = 0
            var index = 0
            while index < pieces.count {
                let piece = pieces[index]
                let endsParagraph = piece.hi >= chars.count || chars[piece.hi - 1] == "\n"
                if endsParagraph {
                    if index - start == 1, !pieces[start].truncated, !piece.truncated {
                        let first = pieces[start], second = piece
                        let ink1 = inkEnd(first.lo, first.hi), ink2 = inkEnd(second.lo, second.hi)
                        // A run without spaces is one word only outside Japanese and Chinese text.
                        let secondIsOneWord = !chars[second.lo..<ink2].contains(" ") && !chars[second.lo..<ink2].contains(where: Self.isIdeographic)
                        if let wordStarts {
                            // Japanese: centered, a second line under half the first takes words from it
                            // at the split that makes the two most even (measured iOS 27: a centered
                            // description of 7 against 15 characters is split 8 / 12 at a word); leading
                            // text keeps its wrap (7 against 15 characters stays).
                            let width1 = raw(first.lo, ink1), width2 = raw(second.lo, ink2)
                            func breakable(_ split: Int) -> Bool {
                                Self.breaksBetween(chars[split - 1], chars[split]) || isSpace(chars[split - 1])
                            }
                            if !options.balancesJapaneseTwoLines {
                                // Leading text: a last line starts at a word, so a second line that is the
                                // tail of the first line's last word takes that word's start with it (iOS 27:
                                // ここで | 見られます, not ここで見 | られます). A last line of one kanji word takes
                                // the first line's last word too (保存 | する設定), one in kana stays alone
                                // (色を青に | しました, 雨の日が | ある).
                                func isKanji(_ character: Character) -> Bool {
                                    character.unicodeScalars.first.map { (0x3400...0x9FFF).contains($0.value) || (0xF900...0xFAFF).contains($0.value) } ?? false
                                }
                                func isHiragana(_ character: Character) -> Bool {
                                    character.unicodeScalars.first.map { (0x3041...0x309F).contains($0.value) } ?? false
                                }
                                let secondIsKanji = chars[second.lo..<ink2].allSatisfy(isKanji)
                                // Kana after a one-kanji stem is its inflection (見 | られます), not a word of its own;
                                // after a kanji compound it starts one (変更 | しますか, iOS 27).
                                let afterOneKanji = isKanji(chars[second.lo - 1]) && (second.lo < 2 || !isKanji(chars[second.lo - 2]))
                                let breaksAtWord = wordStarts.contains(second.lo) && !(afterOneKanji && isHiragana(chars[second.lo]))
                                let secondIsOneJapaneseWord = (secondIsKanji || !breaksAtWord)
                                    && !(second.lo + 1 ..< ink2).contains { wordStarts.contains($0) && breakable($0) }
                                if options.startsJapaneseLastLineAtWord, secondIsOneJapaneseWord, let split = wordStarts.filter({ $0 > first.lo && $0 < ink1 && breakable($0) }).max() {
                                    let newWidth1 = raw(first.lo, inkEnd(first.lo, split)), newWidth2 = raw(split, ink2)
                                    if half(newWidth2) <= maxWidth, abs(newWidth1 - newWidth2) < abs(width1 - width2) {
                                        pieces[start] = plainPiece(first.lo, split, limit: maxWidth)
                                        pieces[index] = plainPiece(split, second.hi, limit: maxWidth)
                                    }
                                }
                            } else if width2 * 2 < width1 {
                                var best: (split: Int, difference: CGFloat)? = nil
                                for split in wordStarts.sorted() where split > first.lo && split < first.hi && breakable(split) {
                                    let newWidth1 = raw(first.lo, inkEnd(first.lo, split)), newWidth2 = raw(split, ink2)
                                    guard half(newWidth2) <= maxWidth else { continue }
                                    let difference = abs(newWidth1 - newWidth2)
                                    if difference < (best?.difference ?? abs(width1 - width2)) { best = (split, difference) }
                                }
                                if let best {
                                    pieces[start] = plainPiece(first.lo, best.split, limit: maxWidth)
                                    pieces[index] = plainPiece(best.split, second.hi, limit: maxWidth)
                                }
                            }
                        } else if secondIsOneWord, let lastSpace = chars[first.lo..<ink1].lastIndex(of: " ") {
                            let split = lastSpace + 1
                            let width1 = raw(first.lo, ink1), width2 = raw(second.lo, ink2)
                            let newWidth1 = raw(first.lo, inkEnd(first.lo, split)), newWidth2 = raw(split, ink2)
                            if half(newWidth2) <= maxWidth, abs(newWidth1 - newWidth2) < abs(width1 - width2) {
                                pieces[start] = plainPiece(first.lo, split, limit: maxWidth)
                                pieces[index] = plainPiece(split, second.hi, limit: maxWidth)
                            }
                        }
                    }
                    start = index + 1
                }
                index += 1
            }
        }
        if options.minimumLines > pieces.count {
            let last = pieces.last!
            for _ in pieces.count..<options.minimumLines {
                pieces.append(Piece(lo: last.hi, hi: last.hi, width: 0, inkWidth: 0, fragments: [], runsShown: last.runsShown))
            }
        }

        // Vertical placement: each line takes the tallest font on it. For a text style at another
        // Dynamic Type category the lines after the first sit a pitch below the one before,
        // unrounded, and their baselines and the total height are rounded up to the half point,
        // as SwiftUI reports them (two lines of iOS body at xxxLarge: 32.71 + 34.25 = 66.96 → 67,
        // the second baseline 24.5 + 34.25 = 58.75 → 59; at accessibility4 66.17 + 66.17 → 132.5;
        // measured on `ios/text/dynamic-*`). Other fonts keep their rounded line (a bundled font's
        // four lines are four times its 26, `text/custom-font`); the general rule is unmeasured.
        // macOS 27: a text style's first line is about its point size's line, on the point size's
        // baseline, and the lines after it sit the style's line height apart, in every locale
        // (`SystemFontMetricsTables.macOSStyleLines`).
        func lineMetrics(of font: ResolvedFont) -> SystemFontMetrics {
            guard font.profile == "macOS", let style = font.textStyle, font.sizeCategory == nil else { return metrics(font) }
            var plain = font
            plain.textStyle = nil
            var line = metrics(plain)
            if let measured = SystemFontMetricsTables.macOSStyleLines[style] {
                line.lineHeight = measured.line
                line.linePitch = measured.pitch
                line.unroundedLineHeight = min(line.unroundedLineHeight, measured.pitch)
            }
            return line
        }
        var lines: [TextLayout.Line] = []
        var top: CGFloat = 0
        var widest: CGFloat = 0
        var height: CGFloat = 0
        func halfUp(_ value: CGFloat) -> CGFloat { (value * 2 - 1e-9).rounded(.up) / 2 }
        for (index, piece) in pieces.enumerated() {
            let lineFonts = piece.runsShown.map { fonts.indices.contains($0) ? fonts[$0] : firstFont }
            let lineMetrics = lineFonts.map(lineMetrics(of:))
            let inlineHeight = piece.runsShown.compactMap { runs.indices.contains($0) ? runs[$0].inlineHeight : nil }.max() ?? 0
            let lineHeight = max(lineMetrics.map(\.lineHeight).max() ?? 0, inlineHeight)
            let scaledStyle = lineFonts.contains { $0.sizeCategory != nil }
            let unroundedHeight = scaledStyle ? max(lineMetrics.map { $0.unroundedLineHeight > 0 ? $0.unroundedLineHeight : $0.lineHeight }.max() ?? 0, inlineHeight) : lineHeight
            let baseline = lineMetrics.map(\.baseline).max() ?? 0
            let pitch = (lineMetrics.map { $0.pitch(lineSpacing: options.lineSpacing) }.max() ?? 0) + options.linePitchAdjustment
            let start = string.index(string.startIndex, offsetBy: piece.lo)
            let end = string.index(string.startIndex, offsetBy: piece.hi)
            lines.append(TextLayout.Line(range: start..<end, width: piece.width, inkWidth: piece.inkWidth,
                                         baseline: index == 0 || !scaledStyle ? top + baseline : halfUp(top + baseline), fragments: piece.fragments))
            widest = max(widest, piece.width)
            height = index == 0 || !scaledStyle ? top + lineHeight : halfUp(top + unroundedHeight)
            if index < pieces.count - 1 { top += pitch }
        }
        // Reserved (empty) lines add height but the last baseline stays on the last line of text.
        let lastText = lines.indices.last { !lines[$0].fragments.isEmpty } ?? lines.indices.last
        var layout = TextLayout(size: CGSize(width: widest, height: height),
                                firstBaseline: lines.first?.baseline ?? 0, lastBaseline: lastText.map { lines[$0].baseline } ?? 0, lines: lines)
        layout.isTruncated = pieces.contains(where: \.truncated)
        return layout
    }
}
