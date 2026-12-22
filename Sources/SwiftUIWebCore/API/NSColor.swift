// `NSColor` and `NSAppearance` where AppKit is absent (Linux, the browser), so the colour code of
// sources written for the macOS profile builds unchanged: `Color(nsColor:)` of a system colour is
// that colour of the profile, and a colour made from components, or by a provider for each
// appearance, keeps its light and dark values. Drawing with an NSColor (`setFill()`) does nothing:
// there is no AppKit drawing context here.
#if !canImport(AppKit)
#if os(WASI)
import WebFoundation
#else
import Foundation
#endif

/// The light or dark look of the interface, as AppKit names it.
public final class NSAppearance: @unchecked Sendable {
    public struct Name: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public init(_ rawValue: String) { self.rawValue = rawValue }
        public static let aqua = Name("NSAppearanceNameAqua")
        public static let darkAqua = Name("NSAppearanceNameDarkAqua")
        public static let vibrantLight = Name("NSAppearanceNameVibrantLight")
        public static let vibrantDark = Name("NSAppearanceNameVibrantDark")
    }

    public let name: Name
    package var isDark: Bool { name == .darkAqua || name == .vibrantDark }

    public init?(named name: Name) { self.name = name }

    /// The appearance of the current drawing: the light one.
    nonisolated(unsafe) public static var currentDrawing = NSAppearance(named: .aqua)!

    /// The first of `names` that matches this appearance's light or dark look.
    public func bestMatch(from names: [Name]) -> Name? {
        names.first { (NSAppearance(named: $0)?.isDark ?? false) == isDark }
    }
}

/// An object that stores color data, as AppKit's: a system colour of the macOS profile, or light
/// and dark components.
public final class NSColor: @unchecked Sendable, Hashable {
    package let system: Color.SystemColor?
    package let light: RGBA
    package let dark: RGBA

    package init(system: Color.SystemColor) {
        self.system = system
        light = PlatformProfile.macOS.resolve(system, scheme: .light)
        dark = PlatformProfile.macOS.resolve(system, scheme: .dark)
    }

    package init(light: RGBA, dark: RGBA) {
        system = nil
        self.light = light
        self.dark = dark
    }

    public convenience init(srgbRed red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        let rgba = RGBA(red: Double(red), green: Double(green), blue: Double(blue), alpha: Double(alpha))
        self.init(light: rgba, dark: rgba)
    }

    public convenience init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.init(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    public convenience init(calibratedRed red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.init(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }

    public convenience init(white: CGFloat, alpha: CGFloat) {
        self.init(srgbRed: white, green: white, blue: white, alpha: alpha)
    }

    public convenience init(hue: CGFloat, saturation: CGFloat, brightness: CGFloat, alpha: CGFloat) {
        let color = Color(hue: Double(hue), saturation: Double(saturation), brightness: Double(brightness))
        let rgba = color.resolve(in: EnvironmentValues())
        self.init(light: RGBA(red: rgba.red, green: rgba.green, blue: rgba.blue, alpha: Double(alpha)),
                  dark: RGBA(red: rgba.red, green: rgba.green, blue: rgba.blue, alpha: Double(alpha)))
    }

    /// A colour the provider gives for each appearance.
    public convenience init(name: String?, dynamicProvider: @escaping (NSAppearance) -> NSColor) {
        self.init(light: dynamicProvider(NSAppearance(named: .aqua)!).light, dark: dynamicProvider(NSAppearance(named: .darkAqua)!).dark)
    }

    public func withAlphaComponent(_ alpha: CGFloat) -> NSColor {
        NSColor(light: RGBA(red: light.red, green: light.green, blue: light.blue, alpha: Double(alpha)),
                dark: RGBA(red: dark.red, green: dark.green, blue: dark.blue, alpha: Double(alpha)))
    }

    public var alphaComponent: CGFloat { CGFloat(light.alpha) }

    /// Drawing with the colour: there is no AppKit context to draw into here.
    public func set() {}
    public func setFill() {}
    public func setStroke() {}

    public static func == (a: NSColor, b: NSColor) -> Bool { a.system == b.system && a.light == b.light && a.dark == b.dark }
    public func hash(into hasher: inout Hasher) { hasher.combine(light); hasher.combine(dark) }

    public static var labelColor: NSColor { NSColor(system: .primary) }
    public static var secondaryLabelColor: NSColor { NSColor(system: .secondary) }
    public static var tertiaryLabelColor: NSColor { NSColor.labelColor.withAlphaComponent(0.26) }
    public static var quaternaryLabelColor: NSColor { NSColor.labelColor.withAlphaComponent(0.1) }
    public static var windowBackgroundColor: NSColor { NSColor(system: .windowBackground) }
    public static var controlBackgroundColor: NSColor { NSColor(system: .controlBackground) }
    public static var textBackgroundColor: NSColor { NSColor(system: .controlBackground) }
    public static var underPageBackgroundColor: NSColor { NSColor(system: .windowBackground) }
    public static var separatorColor: NSColor { NSColor(light: RGBA(red: 0, green: 0, blue: 0, alpha: 0.1), dark: RGBA(red: 1, green: 1, blue: 1, alpha: 0.1)) }
    public static var gridColor: NSColor { separatorColor }
    public static var controlAccentColor: NSColor { NSColor(system: .accentColor) }
    public static var linkColor: NSColor { NSColor(system: .link) }
    public static var textColor: NSColor { NSColor(system: .primary) }
    public static var controlTextColor: NSColor { NSColor(system: .primary) }
    public static var disabledControlTextColor: NSColor { NSColor.labelColor.withAlphaComponent(0.25) }
    public static var systemRed: NSColor { NSColor(system: .red) }
    public static var systemOrange: NSColor { NSColor(system: .orange) }
    public static var systemYellow: NSColor { NSColor(system: .yellow) }
    public static var systemGreen: NSColor { NSColor(system: .green) }
    public static var systemBlue: NSColor { NSColor(system: .blue) }
    public static var systemPurple: NSColor { NSColor(system: .purple) }
    public static var systemPink: NSColor { NSColor(system: .pink) }
    public static var systemGray: NSColor { NSColor(system: .gray) }
    public static var systemTeal: NSColor { NSColor(system: .teal) }
    public static var systemIndigo: NSColor { NSColor(system: .indigo) }
    public static var systemBrown: NSColor { NSColor(system: .brown) }
    public static var systemMint: NSColor { NSColor(system: .mint) }
    public static var systemCyan: NSColor { NSColor(system: .cyan) }
    public static var white: NSColor { NSColor(white: 1, alpha: 1) }
    public static var black: NSColor { NSColor(white: 0, alpha: 1) }
    public static var clear: NSColor { NSColor(system: .clear) }
    public static var red: NSColor { NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1) }
    public static var gray: NSColor { NSColor(white: 0.5, alpha: 1) }
}

extension Color {
    /// A colour from an `NSColor`: a system colour stays the profile's, others keep their light
    /// and dark values.
    public init(nsColor: NSColor) {
        if let system = nsColor.system {
            self.init(storage: .system(system))
        } else {
            self.init(storage: .dynamic(light: nsColor.light, dark: nsColor.dark))
        }
    }

    public init(_ nsColor: NSColor) { self.init(nsColor: nsColor) }
}
#endif
