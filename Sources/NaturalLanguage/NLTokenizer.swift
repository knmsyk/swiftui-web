// `NLTokenizer`: splits text into words, sentences or paragraphs. Apps use word tokens to keep
// Japanese words whole when a line wraps (word joiners between a word's characters) and to count
// or highlight words. Apple's tokenizer is dictionary based; this one is rule based. Latin, Cyrillic
// and other spaced scripts give runs of letters and digits (an apostrophe or a period between
// letters stays inside: don't, U.S); Japanese and Chinese runs split where BudouX's word model
// starts a word, and where the script changes between kanji, hiragana, katakana and the rest.
// Spaces and punctuation are never tokens.
import WebGraphics

/// The unit a tokenizer splits text into.
public enum NLTokenUnit: Int, Sendable {
    case word, sentence, paragraph, document
}

/// Splits text into tokens of one unit.
open class NLTokenizer: @unchecked Sendable {
    /// Hints about a token's characters.
    public struct Attributes: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let numeric = Attributes(rawValue: 1 << 0)
        public static let symbolic = Attributes(rawValue: 1 << 1)
        public static let emoji = Attributes(rawValue: 1 << 2)
    }

    public let unit: NLTokenUnit
    /// The text to tokenize.
    open var string: String?
    private var language: NLLanguage?

    public init(unit: NLTokenUnit) { self.unit = unit }

    /// Sets the text's language instead of letting the tokenizer guess it.
    open func setLanguage(_ language: NLLanguage) { self.language = language }

    /// The tokens that overlap the range, in order.
    open func tokens(for range: Range<String.Index>) -> [Range<String.Index>] {
        var result: [Range<String.Index>] = []
        enumerateTokens(in: range) { token, _ in result.append(token); return true }
        return result
    }

    /// The token that contains the index (an empty range at the index when there is none).
    open func tokenRange(at index: String.Index) -> Range<String.Index> {
        guard let string else { return index..<index }
        return allTokens(string).first { $0.range.contains(index) }?.range ?? index..<index
    }

    /// The smallest range of whole tokens that covers the range.
    open func tokenRange(for range: Range<String.Index>) -> Range<String.Index> {
        guard let string else { return range }
        let touching = allTokens(string).map(\.range).filter { $0.overlaps(range) || $0.contains(range.lowerBound) }
        guard let first = touching.first, let last = touching.last else { return range }
        return min(first.lowerBound, range.lowerBound)..<max(last.upperBound, range.upperBound)
    }

    /// Calls the block for each token that overlaps the range, until it returns false.
    open func enumerateTokens(in range: Range<String.Index>, using block: (Range<String.Index>, Attributes) -> Bool) {
        guard let string else { return }
        for token in allTokens(string) where token.range.overlaps(range) {
            if !block(token.range, token.attributes) { break }
        }
    }

    private func allTokens(_ string: String) -> [(range: Range<String.Index>, attributes: Attributes)] {
        switch unit {
        case .word: return _Tokens.words(string)
        case .sentence: return _Tokens.sentences(string).map { ($0, []) }
        case .paragraph: return _Tokens.paragraphs(string).map { ($0, []) }
        case .document:
            return string.contains(where: { !$0.isWhitespace }) ? [(string.startIndex..<string.endIndex, [])] : []
        }
    }
}

enum _Tokens {
    enum Kind: Equatable { case letter, kanji, hiragana, katakana, digit, other }

    static func kind(_ c: Character) -> Kind {
        guard let scalar = c.unicodeScalars.first else { return .other }
        switch scalar.value {
        case 0x3041...0x309F: return .hiragana
        case 0x30A1...0x30FA, 0x30FC...0x30FF, 0x31F0...0x31FF, 0xFF66...0xFF9F: return .katakana
        case 0x3005, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x20000...0x2FA1F: return .kanji
        default:
            if c.isNumber { return .digit }
            if c.isLetter || scalar.properties.isEmojiPresentation { return .letter }
            return .other
        }
    }

    static func isCJK(_ kind: Kind) -> Bool { kind == .kanji || kind == .hiragana || kind == .katakana }

    static func words(_ string: String) -> [(range: Range<String.Index>, attributes: NLTokenizer.Attributes)] {
        let indices = Array(string.indices) + [string.endIndex]
        let chars = Array(string)
        var result: [(Range<String.Index>, NLTokenizer.Attributes)] = []
        var i = 0
        while i < chars.count {
            let k = kind(chars[i])
            if k == .other { i += 1; continue }
            var j = i + 1
            if isCJK(k) {
                // A run of Japanese or Chinese text, split at the word model's starts and where
                // the script changes (kanji to kana, kana to katakana), except okurigana: hiragana
                // after kanji stays with it unless the model starts a word there.
                while j < chars.count, isCJK(kind(chars[j])) { j += 1 }
                let run = Array(chars[i..<j])
                let starts = JapaneseWords.starts(run)
                var lo = 0
                for p in 1..<max(run.count, 1) {
                    let a = kind(run[p - 1]), b = kind(run[p])
                    let scriptChange = a != b && !(a == .kanji && b == .hiragana)
                    if starts.contains(p) || scriptChange {
                        result.append((indices[i + lo]..<indices[i + p], []))
                        lo = p
                    }
                }
                result.append((indices[i + lo]..<indices[j], []))
            } else {
                // Letters and digits; an apostrophe, period or hyphen between two of them stays inside.
                while j < chars.count {
                    let next = kind(chars[j])
                    if next == .letter || next == .digit { j += 1; continue }
                    if "'’.-".contains(chars[j]), j + 1 < chars.count, [.letter, .digit].contains(kind(chars[j + 1])) {
                        j += 2; continue
                    }
                    break
                }
                let numeric = chars[i..<j].allSatisfy { kind($0) == .digit || ".,".contains($0) }
                result.append((indices[i]..<indices[j], numeric ? .numeric : []))
            }
            i = j
        }
        return result
    }

    static func sentences(_ string: String) -> [Range<String.Index>] {
        let indices = Array(string.indices) + [string.endIndex]
        let chars = Array(string)
        var result: [Range<String.Index>] = []
        var start = 0
        func close(_ end: Int) {
            // A sentence keeps the spaces after it, as Apple's does; empty ones are dropped.
            if chars[start..<end].contains(where: { !$0.isWhitespace }) { result.append(indices[start]..<indices[end]) }
            start = end
        }
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if "。！？!?".contains(c) || (c == "." && (i + 1 == chars.count || chars[i + 1].isWhitespace || chars[i + 1].isNewline)) {
                var end = i + 1
                while end < chars.count, "」』）)\"'”’".contains(chars[end]) { end += 1 }
                while end < chars.count, chars[end] == " " || chars[end] == "\t" { end += 1 }
                if end < chars.count, chars[end].isNewline { end += 1 }
                close(end); i = end; continue
            }
            if c.isNewline { close(i + 1) }
            i += 1
        }
        if start < chars.count { close(chars.count) }
        return result
    }

    static func paragraphs(_ string: String) -> [Range<String.Index>] {
        let indices = Array(string.indices) + [string.endIndex]
        let chars = Array(string)
        var result: [Range<String.Index>] = []
        var start = 0
        for i in chars.indices where chars[i].isNewline {
            if chars[start..<i].contains(where: { !$0.isWhitespace }) { result.append(indices[start]..<indices[i + 1]) }
            start = i + 1
        }
        if start < chars.count, chars[start...].contains(where: { !$0.isWhitespace }) { result.append(indices[start]..<string.endIndex) }
        return result
    }
}
