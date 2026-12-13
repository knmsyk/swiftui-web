// String catalogs: an app's Localizable.xcstrings read the way Foundation reads the compiled
// tables, for `String(localized:)` and SwiftUI's `Text`.
import Testing
import Foundation
@testable import WebFoundation

@Suite(.serialized)
struct StringCatalogsTests {
    static let catalog = Data("""
    {
      "sourceLanguage" : "en",
      "strings" : {
        "Settings" : { "localizations" : { "ja" : { "stringUnit" : { "state" : "translated", "value" : "設定" } } } },
        "%lld items" : { "localizations" : { "ja" : { "variations" : { "plural" : {
          "other" : { "stringUnit" : { "state" : "translated", "value" : "%lld件" } } } } } } },
        "%1$@ of %2$@" : { "localizations" : { "ja" : { "stringUnit" : { "state" : "translated", "value" : "%2$@の%1$@" } } } },
        "Untranslated" : { }
      },
      "version" : "1.0"
    }
    """.utf8)

    init() {
        StringCatalogs.tables = [:]
        StringCatalogs.discovered = true
        StringCatalogs.register(data: Self.catalog)
    }

    @Test func looksKeysUpInTheAppLanguage() {
        StringCatalogs.language = "ja"
        #expect(StringCatalogs.string(forKey: "Settings") == "設定")
        #expect(StringCatalogs.string(forKey: "Untranslated") == nil)
        #expect(String(localized: "Settings") == "設定")
        #expect(String(localized: "Untranslated") == "Untranslated")
        StringCatalogs.language = "en"
        #expect(String(localized: "Settings") == "Settings")
    }

    @Test func interpolationsUseTheFormatKey() {
        StringCatalogs.language = "ja"
        let count = 3
        let value: String.LocalizationValue = "\(count) items"
        #expect(value.format == "%lld items")
        #expect(value.arguments == ["3"])
        #expect(StringCatalogs.string(forFormat: "%lld items", arguments: ["3"]) == "3件")
        #expect(String(localized: value) == "3件")
        let written = String(localized: "\(count) items")
        #expect(written == "3件")
        let resource: LocalizedStringResource = "\(count) items"
        #expect(resource.key == "%lld items" && String(localized: resource) == "3件")
        StringCatalogs.language = "en"
        #expect(String(localized: resource) == "3 items")
        StringCatalogs.language = "ja"
        #expect(StringCatalogs.string(forFormat: "%1$@ of %2$@", arguments: ["A", "B"]) == "BのA")
    }

    @Test func aLocaleArgumentPicksItsLanguage() {
        StringCatalogs.language = "en"
        #expect(String(localized: "Settings", locale: Locale(identifier: "ja_JP")) == "設定")
        #expect(String(localized: "Settings", locale: .current) == "Settings")
    }

    @Test func systemWordsFollowTheLanguage() {
        StringCatalogs.language = "ja"
        #expect(StringCatalogs.systemWord("Edit") == "編集")
        // An app's own key is not translated by the system's words.
        #expect(StringCatalogs.string(forKey: "Edit") == nil)
        StringCatalogs.language = "en"
        #expect(StringCatalogs.systemWord("Edit") == "Edit")
    }
}
