// String catalogs (`*.xcstrings`): the tables `Text("…")`, `String(localized:)` and
// `LocalizedStringResource` look their keys up in, as Xcode compiles them into an app's
// `.lproj` folders. Here the catalog's JSON is read as it is: an app (or its harness) registers
// the catalogs, or, off wasm, they are found next to the executable (SwiftPM resource bundles)
// and in the folders `SWIFTUIWEB_RESOURCES` lists. The language is the app's: the first of the
// preferred languages the catalogs hold (`SWIFTUIWEB_LANGUAGE` overrides), else the catalogs'
// development language, whose keys are their own text.
#if os(WASI)
// FoundationEssentials: JSONDecoder, URL, Data.
#else
import Foundation
#endif

public enum StringCatalogs {
    /// One catalog's strings: language -> key -> entry.
    struct Table {
        var sourceLanguage: String
        var strings: [String: [String: Entry]] = [:]
    }
    /// A string in one language: its value, or its plural forms.
    struct Entry {
        var value: String?
        var plural: [String: String] = [:]
    }

    nonisolated(unsafe) static var tables: [String: Table] = [:]
    nonisolated(unsafe) static var discovered = false
    nonisolated(unsafe) static var chosenLanguage: String?

    // MARK: Registering

    /// Adds the catalog at `url`; its table is the file's name (`Localizable` for `Localizable.xcstrings`).
    public static func register(contentsOf url: URL) {
        guard let data = try? Data(contentsOf: url) else { return }
        register(data: data, table: url.deletingPathExtension().lastPathComponent)
    }

    /// Adds a catalog's JSON as the table `table`.
    public static func register(data: Data, table: String = "Localizable") {
        guard let file = try? JSONDecoder().decode(CatalogFile.self, from: data) else { return }
        var result = tables[table] ?? Table(sourceLanguage: file.sourceLanguage)
        result.sourceLanguage = file.sourceLanguage
        for (key, string) in file.strings {
            for (language, localization) in string.localizations ?? [:] {
                var entry = Entry(value: localization.stringUnit?.value)
                for (form, variation) in localization.variations?.plural ?? [:] {
                    if let value = variation.stringUnit?.value { entry.plural[form] = value }
                }
                result.strings[language, default: [:]][key] = entry
            }
        }
        tables[table] = result
        chosenLanguage = nil
    }

    /// Finds the catalogs beside the executable and in `SWIFTUIWEB_RESOURCES` (once).
    static func discover() {
        guard !discovered else { return }
        discovered = true
        #if !os(WASI)
        var folders: [URL] = []
        if let list = ProcessInfo.processInfo.environment["SWIFTUIWEB_RESOURCES"] {
            folders += list.split(separator: ":").map { URL(fileURLWithPath: String($0)) }
        }
        if let resources = Bundle.main.resourceURL { folders.append(resources) }
        folders.append(Bundle.main.bundleURL)
        let manager = FileManager.default
        var seen = Set<String>()
        func scan(_ folder: URL, depth: Int) {
            guard let names = try? manager.contentsOfDirectory(atPath: folder.path) else { return }
            for name in names.sorted() {
                let url = folder.appendingPathComponent(name)
                if name.hasSuffix(".xcstrings") {
                    if seen.insert(url.standardizedFileURL.path).inserted { register(contentsOf: url) }
                } else if depth > 0, name.hasSuffix(".resources") || name.hasSuffix(".bundle") || name.hasSuffix(".lproj") {
                    scan(url, depth: depth - 1)
                }
            }
        }
        for folder in folders { scan(folder, depth: 2) }
        #endif
    }

    // MARK: The language

    /// The language strings are shown in. Set it to show the app in another language (a
    /// preview of `ja`); nil goes back to the preferred one.
    public static var language: String {
        get {
            discover()
            if let chosenLanguage { return chosenLanguage }
            let available = Set(tables.values.flatMap { $0.strings.keys }).union(tables.values.map(\.sourceLanguage))
            let source = tables["Localizable"]?.sourceLanguage ?? tables.values.first?.sourceLanguage ?? "en"
            var wanted: [String] = []
            #if !os(WASI)
            if let forced = ProcessInfo.processInfo.environment["SWIFTUIWEB_LANGUAGE"] { wanted.append(forced) }
            #endif
            wanted += Locale.preferredLanguages
            let match = wanted.lazy.compactMap { Self.match($0, in: available) }.first
            let result = match ?? source
            chosenLanguage = result
            return result
        }
        set { chosenLanguage = newValue }
    }

    /// `ja-JP` matches `ja`; `zh-Hant-TW` matches `zh-Hant`, then `zh`.
    static func match(_ identifier: String, in available: Set<String>) -> String? {
        var parts = identifier.replacingOccurrences(of: "_", with: "-").split(separator: "-").map(String.init)
        while !parts.isEmpty {
            let candidate = parts.joined(separator: "-")
            if available.contains(candidate) { return candidate }
            parts.removeLast()
        }
        return nil
    }

    // MARK: Looking up

    /// The string for `key` in `table` (default `Localizable`) in the app's language, nil when the
    /// catalogs have none (the caller shows its default value, else the key). `language` asks
    /// for another language than the app's, as `String(localized:locale:)` with a locale does.
    public static func string(forKey key: String, table: String? = nil, pluralCount: Int? = nil, language requested: String? = nil) -> String? {
        discover()
        let available = tables[table ?? "Localizable"].map { Set($0.strings.keys) } ?? []
        let language = requested.flatMap { match($0, in: available) ?? $0 } ?? Self.language
        guard let catalog = tables[table ?? "Localizable"] else { return nil }
        for candidate in [language, catalog.sourceLanguage] {
            guard let entry = catalog.strings[candidate]?[key] else { continue }
            if !entry.plural.isEmpty {
                let form = pluralCount == 1 && entry.plural["one"] != nil ? "one" : (pluralCount == 0 && entry.plural["zero"] != nil ? "zero" : "other")
                if let value = entry.plural[form] ?? entry.plural["other"] { return value }
            }
            if let value = entry.value { return value }
        }
        // An app's key the catalogs lack shows as written, even a word the system translates
        // ("Delete" in an app without its own Japanese stays "Delete" on iOS).
        return nil
    }

    /// A word SwiftUI's own controls show, in the app's language (the system's translation,
    /// else the English word).
    public static func systemWord(_ english: String) -> String {
        systemString(english, language: language) ?? english
    }

    /// The words SwiftUI's own controls show (`EditButton`'s "Edit", a search field's "Search"),
    /// which Apple's frameworks translate whatever the app's catalogs hold: the system's string
    /// in `language`, nil for English and for words not here.
    public static func systemString(_ english: String, language: String) -> String? {
        let base = language.split(separator: "-").first.map(String.init) ?? language
        return systemStrings[base]?[english]
    }

    static let systemStrings: [String: [String: String]] = [
        "ja": ["Edit": "編集", "Done": "完了", "Cancel": "キャンセル", "Delete": "削除", "Search": "検索", "Close": "閉じる",
               "Back": "戻る", "Save": "保存", "Add": "追加", "Select": "選択", "Share": "共有", "More": "その他", "OK": "OK"],
    ]

    /// An interpolated key: the catalog's string for its format (`"%@ items"`, `"%lld件"`) with
    /// the already-written values put in place of the specifiers, nil when the catalogs have none.
    public static func string(forFormat format: String, arguments: [String], table: String? = nil, language: String? = nil) -> String? {
        let count = arguments.lazy.compactMap { Int($0) }.first
        guard let translated = string(forKey: format, table: table, pluralCount: count, language: language) else { return nil }
        return substitute(arguments, into: translated)
    }

    /// Puts `arguments` in place of the printf specifiers of `format`, in order or by position (`%2$@`).
    public static func substitute(_ arguments: [String], into format: String) -> String {
        var result = ""
        var next = 0
        var index = format.startIndex
        while index < format.endIndex {
            let c = format[index]
            guard c == "%" else { result.append(c); index = format.index(after: index); continue }
            var cursor = format.index(after: index)
            if cursor < format.endIndex, format[cursor] == "%" { result.append("%"); index = format.index(after: cursor); continue }
            // %[n$][flags][width][.precision][length]conversion
            var digits = ""
            var scan = cursor
            while scan < format.endIndex, format[scan].isNumber { digits.append(format[scan]); scan = format.index(after: scan) }
            var position: Int?
            if scan < format.endIndex, format[scan] == "$", let n = Int(digits) { position = n - 1; cursor = format.index(after: scan) }
            while cursor < format.endIndex, "-+ #0123456789.hlqLzjt".contains(format[cursor]) { cursor = format.index(after: cursor) }
            guard cursor < format.endIndex else { result += format[index...]; break }
            let argument = position ?? next
            if position == nil { next += 1 }
            result += argument < arguments.count ? arguments[argument] : String(format[index...cursor])
            index = format.index(after: cursor)
        }
        return result
    }

    /// The printf specifier Apple's interpolations write into a key for a value of this type.
    public static func specifier<T>(for value: T) -> String {
        switch value {
        case is Int, is Int64, is Int32, is Int16, is Int8: return "%lld"
        case is UInt, is UInt64, is UInt32, is UInt16, is UInt8: return "%llu"
        case is Double: return "%lf"
        case is Float: return "%f"
        default: return "%@"
        }
    }
}

// The catalog's JSON (Xcode 15+ `.xcstrings`).
private struct CatalogFile: Decodable {
    var sourceLanguage: String
    var strings: [String: CatalogString]
}
private struct CatalogString: Decodable {
    var localizations: [String: CatalogLocalization]?
}
private struct CatalogLocalization: Decodable {
    var stringUnit: CatalogUnit?
    var variations: CatalogVariations?
}
private struct CatalogVariations: Decodable {
    var plural: [String: CatalogVariation]?
}
private struct CatalogVariation: Decodable {
    var stringUnit: CatalogUnit?
}
private struct CatalogUnit: Decodable {
    var value: String?
}
