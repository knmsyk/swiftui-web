// `String(localized:)` and `LocalizedStringResource` on wasm, where FoundationEssentials has
// neither, and on Linux, where swift-corelibs-foundation lacks them (Docs/coverage.md:
// `localized:` is an extraneous label in 7 apps, the resource type is missing in 4). Both look
// the key up in the app's string catalogs (`StringCatalogs`), then in the bundle's tables the
// way `Bundle.localizedString(forKey:value:table:)` does, falling back to the default value and
// then to the key. An interpolated literal is looked up by its format key, as Foundation's is
// (`"%lld items"`), with the written values put in the translation's specifiers.
// A `locale:` other than the current one picks that locale's language, as Foundation's does.
#if os(WASI) || os(Linux)

extension String {
    /// The language a `locale:` argument asks for: nil for the current locale, which leaves the
    /// app's language (`StringCatalogs.language`); another locale's language otherwise, as
    /// Foundation looks a key up in that locale's localization.
    static func _language(_ locale: Locale) -> String? {
        guard locale.identifier != Locale.current.identifier else { return nil }
        return locale.language.languageCode?.identifier
    }

    /// The string a catalog (`StringCatalogs`) or the bundle's tables give `key`, else `value`.
    static func _localized(_ key: String, value: String?, table: String?, bundle: Bundle?, locale: Locale = .current) -> String {
        if let string = StringCatalogs.string(forKey: key, table: table, language: _language(locale)) { return string }
        return (bundle ?? .main).localizedString(forKey: key, value: value, table: table)
    }

    /// Creates a localized string from a static key, with a default value for when the tables
    /// have none.
    public init(localized key: StaticString, defaultValue: String, table: String? = nil, bundle: Bundle? = nil, locale: Locale = .current, comment: StaticString? = nil) {
        self = Self._localized("\(key)", value: defaultValue, table: table, bundle: bundle, locale: locale)
    }

    /// Creates a string from a localized string resource.
    public init(localized resource: LocalizedStringResource) {
        self = resource.resolved
    }

    /// Creates a localized string from a localization value: an interpolated literal is looked
    /// up by its format key (`"%lld items"`, as Xcode extracts it), its values put in the
    /// translation's specifiers; with no entry, the text with the values in place.
    public init(localized keyAndValue: LocalizationValue, table: String? = nil, bundle: Bundle? = nil, locale: Locale = .current, comment: StaticString? = nil) {
        self = keyAndValue.resolved(table: table, bundle: bundle, locale: locale)
    }

    /// Creates a localized string from a static key, with a localization value as the default.
    public init(localized key: StaticString, defaultValue: LocalizationValue, table: String? = nil, bundle: Bundle? = nil, locale: Locale = .current, comment: StaticString? = nil) {
        self = Self._localized("\(key)", value: defaultValue.resolved(table: table, bundle: bundle, locale: locale), table: table, bundle: bundle, locale: locale)
    }

    /// A localizable string's key and default value, built from a literal: the text with the
    /// values in place, and the format key Xcode extracts (`%@`, `%lld` for the values) with
    /// the written values.
    public struct LocalizationValue: Hashable, Sendable, Codable, ExpressibleByStringInterpolation, CustomDebugStringConvertible {
        package var key: String
        package var format: String
        package var arguments: [String] = []

        public init(_ value: String) { key = value; format = value }
        public init(stringLiteral value: String) { key = value; format = value }
        public init(stringInterpolation: StringInterpolation) {
            key = stringInterpolation.output
            format = stringInterpolation.format
            arguments = stringInterpolation.arguments
        }

        public var debugDescription: String { key }

        /// The catalog's string for the format key with the values in place, else for the text, else the text.
        func resolved(table: String?, bundle: Bundle?, locale: Locale = .current) -> String {
            if !arguments.isEmpty, let string = StringCatalogs.string(forFormat: format, arguments: arguments, table: table, language: String._language(locale)) { return string }
            return String._localized(key, value: key, table: table, bundle: bundle, locale: locale)
        }

        public struct StringInterpolation: StringInterpolationProtocol, Sendable {
            package var output = ""
            package var format = ""
            package var arguments: [String] = []
            public init(literalCapacity: Int, interpolationCount: Int) { output.reserveCapacity(literalCapacity) }
            private mutating func append(_ written: String, specifier: String) {
                output += written
                format += specifier
                arguments.append(written)
            }
            public mutating func appendLiteral(_ literal: String) {
                output += literal
                format += literal.replacingOccurrences(of: "%", with: "%%")
            }
            public mutating func appendInterpolation(_ string: String) { append(string, specifier: "%@") }
            public mutating func appendInterpolation<T>(_ value: T) { append(String(describing: value), specifier: StringCatalogs.specifier(for: value)) }
            /// A value written with a printf specifier: `"\(count, specifier: "%02d")"`.
            public mutating func appendInterpolation<T>(_ value: T, specifier: String) {
                #if os(WASI)
                append(_PrintfFormat.format(specifier, [value]), specifier: specifier)
                #else
                append((value as? CVarArg).map { String(format: specifier, $0) } ?? String(describing: value), specifier: specifier)
                #endif
            }
            /// A value written by a format style: `"\(date, format: .dateTime.year())"`.
            public mutating func appendInterpolation<F: FormatStyle>(_ input: F.FormatInput, format: F) where F.FormatOutput == String {
                append(format.format(input), specifier: "%@")
            }
        }
    }
}

#endif

#if os(WASI) || os(Linux)
/// A type that names itself with a localizable string (AppIntents' display representations).
public protocol CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { get }
}

/// A reference to a localizable string, accessible from another process.
public struct LocalizedStringResource: Hashable, Sendable, Codable, CustomStringConvertible,
                                       ExpressibleByStringLiteral, ExpressibleByStringInterpolation {
    /// Where a resource's strings are looked up.
    public enum BundleDescription: Hashable, Sendable, Codable {
        case main
        case atURL(URL)
        /// A framework's bundle by the path it was built at; resolved like the main bundle here.
        case forClassPath(String)
    }

    public var key: String
    public var defaultValue: String
    public var table: String?
    public var locale: Locale
    public var bundle: BundleDescription
    /// An interpolated literal's written values, for the specifiers of its format key (`key`).
    package var arguments: [String]?

    public init(_ keyAndValue: String, table: String? = nil, locale: Locale = .current, bundle: BundleDescription = .main, comment: StaticString? = nil) {
        key = keyAndValue
        defaultValue = keyAndValue
        self.table = table
        self.locale = locale
        self.bundle = bundle
    }

    public init(_ key: StaticString, defaultValue: String, table: String? = nil, locale: Locale = .current, bundle: BundleDescription = .main, comment: StaticString? = nil) {
        self.key = "\(key)"
        self.defaultValue = defaultValue
        self.table = table
        self.locale = locale
        self.bundle = bundle
    }

    public init(stringLiteral value: String) { self.init(value) }
    /// An interpolated literal, keyed by its format (`"%lld items"`) as Xcode extracts it.
    public init(stringInterpolation: String.LocalizationValue.StringInterpolation) {
        let value = String.LocalizationValue(stringInterpolation: stringInterpolation)
        self.init(value.format)
        defaultValue = value.key
        if !value.arguments.isEmpty { arguments = value.arguments }
    }

    /// The string the tables give the key (with the written values in place), else the default value.
    var resolved: String {
        if let arguments {
            return StringCatalogs.string(forFormat: key, arguments: arguments, table: table, language: String._language(locale)) ?? defaultValue
        }
        return String._localized(key, value: defaultValue, table: table, bundle: nil, locale: locale)
    }

    public var description: String { resolved }

    public static func == (lhs: LocalizedStringResource, rhs: LocalizedStringResource) -> Bool {
        lhs.key == rhs.key && lhs.defaultValue == rhs.defaultValue && lhs.table == rhs.table && lhs.bundle == rhs.bundle
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(key)
        hasher.combine(table)
    }

    private enum CodingKeys: String, CodingKey { case key, defaultValue, table, bundle }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = try container.decode(String.self, forKey: .key)
        defaultValue = try container.decodeIfPresent(String.self, forKey: .defaultValue) ?? key
        table = try container.decodeIfPresent(String.self, forKey: .table)
        bundle = try container.decodeIfPresent(BundleDescription.self, forKey: .bundle) ?? .main
        locale = .current
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(key, forKey: .key)
        try container.encode(defaultValue, forKey: .defaultValue)
        try container.encodeIfPresent(table, forKey: .table)
        try container.encode(bundle, forKey: .bundle)
    }
}

extension LocalizedStringResource.BundleDescription {
    /// The current module's resource bundle: `LocalizedStringResource("key", defaultValue: "…",
    /// bundle: .module)` in a package. SwiftPM writes this member into each package target only
    /// when it builds for an Apple platform; here a target's strings resolve like the main
    /// bundle's (see `resolved`), so it is `.main`. A target that declares its own `module`
    /// shadows this one.
    public static var module: Self { .main }
}
#endif
