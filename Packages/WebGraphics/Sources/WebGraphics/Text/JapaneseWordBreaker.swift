// Word boundaries in Japanese text, for line breaking in a Japanese locale: Apple's text
// system wraps Japanese between any two characters but starts a last line at a word
// (一覧に表示 | されます, not 一覧に表示され | ます). The boundaries come from BudouX's word model, scored as BudouX's
// parser does; between two hiragana (an inflection, a particle run) only where its phrase model
// also ends a phrase (表示されます stays whole, 書類を | ここから splits), or where a helping
// verb follows a te-form (行って | ください).

enum JapaneseWordBreaker {
    private struct Model {
        var groups: [String: [String: Int]] = [:]
        var total = 0
    }

    private static let words = load(JapaneseWordBreakModel.words)
    private static let phrases = load(JapaneseWordBreakModel.phrases)

    private static func load(_ data: String) -> Model {
        var model = Model()
        for line in data.split(separator: "\n", omittingEmptySubsequences: true) {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count == 3, let weight = Int(fields[2]) else { continue }
            model.groups[String(fields[0]), default: [:]][String(fields[1])] = weight
            model.total += weight
        }
        return model
    }

    private static func isHiragana(_ character: Character) -> Bool {
        guard let value = character.unicodeScalars.first?.value else { return false }
        return (0x3041...0x309F).contains(value)
    }

    /// Helping verbs written in kana start a word of their own after a verb's te-form
    /// (行って | ください, measured iOS 27), unlike inflections and particles.
    private static let auxiliaryVerbs: [[Character]] = ["くださ", "いただ"].map(Array.init)
    private static func startsAuxiliaryVerb(_ chars: [Character], at i: Int) -> Bool {
        guard chars[i - 1] == "て" || chars[i - 1] == "で" else { return false }
        return auxiliaryVerbs.contains { verb in i + verb.count <= chars.count && Array(chars[i ..< i + verb.count]) == verb }
    }

    /// The indices `i` of `chars` where a word starts (a break may come before `chars[i]`).
    static func boundaries(_ chars: [Character]) -> Set<Int> {
        let words = scored(chars, words)
        let phrases = scored(chars, phrases)
        var result = words.filter { i in
            !(isHiragana(chars[i - 1]) && isHiragana(chars[i])) || phrases.contains(i) || startsAuxiliaryVerb(chars, at: i)
                || endsParticle(chars, words, at: i)
        }
        // A question's closing か after a polite ending is a word of its own: iOS 27 leaves it alone
        // on a last line (…どちらを使います | か？).
        for i in words where chars[i] == "か" && (chars[i - 1] == "す" || chars[i - 1] == "た")
            && (i + 1 == chars.count || "？?。".contains(chars[i + 1])) { result.insert(i) }
        // A kanji numeral is a word of its own: iOS 27 ends a line on 二 and starts the last
        // one at 行 in …折り返されて二 | 行になります。 (ios/list/rows-ja).
        for i in 1..<chars.count where isKanjiNumeral(chars[i - 1]) && !isKanjiNumeral(chars[i]) { result.insert(i) }
        return result
    }

    /// A one-kana case particle the word model sets apart on both sides ends a word, also
    /// before more kana (iOS 27 ends a line on such a particle before a kana verb).
    private static func endsParticle(_ chars: [Character], _ words: Set<Int>, at i: Int) -> Bool {
        i >= 2 && "がをにでへと".contains(chars[i - 1]) && words.contains(i - 1)
    }

    private static func isKanjiNumeral(_ c: Character) -> Bool { "〇一二三四五六七八九十百千万億".contains(c) }

    private static func scored(_ chars: [Character], _ m: Model) -> Set<Int> {
        func w(_ group: String, _ key: String) -> Int { m.groups[group]?[key] ?? 0 }
        let s = chars.map { String($0) }
        var result = Set<Int>()
        guard s.count > 1 else { return result }
        for i in 1..<s.count {
            var score = -m.total
            if i > 2 {
                score += 2 * w("UW1", s[i - 3])
                score += 2 * w("TW1", s[i - 3] + s[i - 2] + s[i - 1])
            }
            if i > 1 {
                score += 2 * w("UW2", s[i - 2])
                score += 2 * w("BW1", s[i - 2] + s[i - 1])
                score += 2 * w("TW2", s[i - 2] + s[i - 1] + s[i])
            }
            score += 2 * w("UW3", s[i - 1])
            score += 2 * w("UW4", s[i])
            score += 2 * w("BW2", s[i - 1] + s[i])
            if i + 1 < s.count {
                score += 2 * w("UW5", s[i + 1])
                score += 2 * w("BW3", s[i] + s[i + 1])
                score += 2 * w("TW3", s[i - 1] + s[i] + s[i + 1])
            }
            if i + 2 < s.count {
                score += 2 * w("UW6", s[i + 2])
                score += 2 * w("TW4", s[i] + s[i + 1] + s[i + 2])
            }
            if score > 0 { result.insert(i) }
        }
        return result
    }
}

/// The word starts of Japanese text, for word tokenizers outside the text layout (Natural
/// Language's `NLTokenizer`): the indices `i` of `chars` where a word starts.
public enum JapaneseWords {
    public static func starts(_ chars: [Character]) -> Set<Int> { chars.count < 2 ? [] : JapaneseWordBreaker.boundaries(chars) }
}
