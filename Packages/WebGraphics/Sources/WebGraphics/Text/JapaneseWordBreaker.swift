// Word boundaries in Japanese text, for line breaking in a Japanese locale: Apple's text
// system then breaks Japanese at word boundaries (新しい項目を追加すると…表示 | されます) rather than
// between any two characters. The boundaries come from BudouX's word model, scored as BudouX's
// parser does; between two hiragana (an inflection, a particle run) only where its phrase model
// also ends a phrase (表示されます stays whole, 書類を | ここから splits).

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

    /// The indices `i` of `chars` where a word starts (a break may come before `chars[i]`).
    static func boundaries(_ chars: [Character]) -> Set<Int> {
        let words = scored(chars, words)
        let phrases = scored(chars, phrases)
        return words.filter { i in !(isHiragana(chars[i - 1]) && isHiragana(chars[i])) || phrases.contains(i) }
    }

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
