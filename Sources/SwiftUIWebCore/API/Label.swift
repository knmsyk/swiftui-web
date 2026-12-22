import WebFoundation   // LocalizedStringResource

/// A standard label for user interface items, consisting of an icon with a title.
///
/// The icon is centred on the title's cap height (half the environment font's cap height above
/// the first baseline), 8 pt before the title (`Docs/elements/Label.md`).
public struct Label<Title: View, Icon: View>: View {
    nonisolated(unsafe) package let title: Title
    nonisolated(unsafe) package let icon: Icon

    /// Creates a label with a custom title and icon.
    nonisolated public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {
        self.title = title()
        self.icon = icon()
    }

    @Environment(\.labelStyle) private var style
    @Environment(\._iOSBarItem) private var iOSBarItem

    public var body: some View {
        // The icon is decoration beside the title, in every style (a custom one composes the
        // same icon): a label reads as its title — VoiceOver says "Sign In" for
        // `Label("Sign In", systemImage:)`, not the symbol's name first. The icon-only styles
        // show it again, reading as the title.
        let configuration = LabelStyleConfiguration(
            title: LabelStyleConfiguration.Title(AnyView(title)), icon: LabelStyleConfiguration.Icon(AnyView(icon.accessibilityHidden(true))))
        // An iOS 26 navigation bar shows a label's icon alone, whatever the built-in style asks for.
        if iOSBarItem && (style is DefaultLabelStyle || style is TitleAndIconLabelStyle) {
            IconOnlyLabelStyle().makeBodyErased(configuration)
        } else {
            style.makeBodyErased(configuration)
        }
    }
}

extension Label where Title == Text, Icon == Image {
    /// Creates a label with an icon image and a title generated from a localized string.
    nonisolated public init(_ titleKey: LocalizedStringKey, image name: String) {
        self.init(title: { Text(titleKey) }, icon: { Image(name) })
    }

    /// Creates a label with an icon image and a title generated from a string.
    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, image name: String) {
        self.init(title: { Text(title) }, icon: { Image(name) })
    }

    /// Creates a label with an image set of the app's asset catalogs (`.logo`) and a title from a
    /// localized string.
    public init(_ titleKey: LocalizedStringKey, image resource: ImageResource) {
        self.init(title: { Text(titleKey) }, icon: { Image(resource) })
    }

    /// Creates a label with an image set of the app's asset catalogs and a title from a string.
    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image resource: ImageResource) {
        self.init(title: { Text(title) }, icon: { Image(resource) })
    }

    /// Creates a label with a system symbol image and a title generated from a localized string
    /// (the symbol is a stub until the icon table lands: it draws nothing and has no size).
    nonisolated public init(_ titleKey: LocalizedStringKey, systemImage name: String) {
        self.init(title: { Text(titleKey) }, icon: { Image(systemName: name) })
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, systemImage name: String) {
        self.init(title: { Text(title) }, icon: { Image(systemName: name) })
    }

    /// Creates a label with a system symbol image and a title from a localized string resource
    /// (Mlem's `Label(_:icon:)` passes one on): the resource's string, as `Text(_:)` gives it.
    @_disfavoredOverload
    nonisolated public init(_ titleResource: LocalizedStringResource, systemImage name: String) {
        self.init(title: { Text(titleResource) }, icon: { Image(systemName: name) })
    }

    /// Creates a label with an icon image and a title from a localized string resource.
    @_disfavoredOverload
    nonisolated public init(_ titleResource: LocalizedStringResource, image name: String) {
        self.init(title: { Text(titleResource) }, icon: { Image(name) })
    }
}

// MARK: - Styles

/// The properties of a label.
public struct LabelStyleConfiguration {
    /// A type-erased title view of a label.
    public struct Title: View {
        package let content: AnyView
        package init(_ content: AnyView) { self.content = content }
        public var body: some View { content }
    }

    /// A type-erased icon view of a label.
    public struct Icon: View {
        package let content: AnyView
        package init(_ content: AnyView) { self.content = content }
        public var body: some View { content }
    }

    public let title: Title
    public let icon: Icon
}

/// A type that applies a custom appearance to all labels within a view.
@MainActor @preconcurrency
public protocol LabelStyle {
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Self.Configuration) -> Self.Body
    typealias Configuration = LabelStyleConfiguration
}

extension LabelStyle {
    @MainActor
    package func makeBodyErased(_ configuration: Configuration) -> AnyView {
        _StyleBody.erased(self) { AnyView($0.makeBody(configuration: configuration)) }
    }
}

/// The default label style: icon and title, side by side.
public struct DefaultLabelStyle: LabelStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        _AutomaticLabelBody(configuration: configuration)
    }
}

/// The automatic style resolved by context: a label in a toolbar shows its icon alone (the
/// title is its help), anywhere else the title and icon (Apple's documented behaviour; a
/// toolbar is window chrome outside the goldens).
struct _AutomaticLabelBody: View {
    let configuration: LabelStyleConfiguration
    @Environment(\._automaticLabelContext) private var context

    var body: some View {
        if context == .toolbar {
            let icon = configuration.icon.modifier(_ToolbarSymbolWeight())
            if let title = (configuration.title.content.storage as? AnyViewStorage<Text>)?.view {
                icon.help(title).accessibilityHidden(false).accessibilityLabel(title)
            } else {
                icon.accessibilityHidden(false)
            }
        } else {
            _TitleAndIconLabel(configuration: configuration, isAutomatic: true)
        }
    }
}

/// The Mac's window toolbar draws its symbols in the regular weight beside its semibold titles
/// (macOS 27.3 window); a weight set on the item stays.
struct _ToolbarSymbolWeight: ViewModifier {
    @Environment(\._automaticLabelContext) private var context
    @Environment(\.platformProfile) private var profile
    @Environment(\._fontWeight) private var weight

    func body(content: Content) -> some View {
        content.fontWeight(weight ?? (context == .toolbar && !profile.isIOS ? .regular : nil))
    }
}

/// Where a label sits, for the automatic style.
package enum _AutomaticLabelContext: Sendable { case toolbar }

package struct AutomaticLabelContextKey: EnvironmentKey { package static let defaultValue: _AutomaticLabelContext? = nil }

extension EnvironmentValues {
    package var _automaticLabelContext: _AutomaticLabelContext? {
        get { self[AutomaticLabelContextKey.self] }
        set { self[AutomaticLabelContextKey.self] = newValue }
    }
}

/// A label style that shows both the title and icon of the label using a system-standard layout.
public struct TitleAndIconLabelStyle: LabelStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        _TitleAndIconLabel(configuration: configuration)
    }
}

/// How a container lays out the icons of its labels: `List` gives them a fixed-width slot the
/// icon is centred in (overflowing it when larger) and the accent tint (`Docs/elements/List.md`).
package struct _LabelIconLayout: Equatable {
    package var iconWidth: CGFloat
    package var spacing: CGFloat
    package var tint: Color
    /// The image scale the icon takes (iOS list rows: large), or the environment's.
    package var scale: Image.Scale?
    /// The icon overflows the row rather than growing it (iOS 27: a row is its title's line).
    package var iconOverflows: Bool
    /// A label deeper in a row (under a vertical stack): its icon keeps its own size and style,
    /// and the slot and spacing scale with the label's font against body.
    package var nested = false
    /// The icon's ink where the row's own ink would otherwise colour it (an inactive Mac
    /// window's sidebar: the icons fainter than the titles); a style set on the label wins.
    package var ink: Color? = nil

    package init(iconWidth: CGFloat, spacing: CGFloat, tint: Color, scale: Image.Scale? = nil, iconOverflows: Bool = false) {
        self.iconWidth = iconWidth
        self.spacing = spacing
        self.tint = tint
        self.scale = scale
        self.iconOverflows = iconOverflows
    }
}

package struct LabelIconLayoutKey: EnvironmentKey {
    package static let defaultValue: _LabelIconLayout? = nil
}

extension EnvironmentValues {
    package var _labelIconLayout: _LabelIconLayout? {
        get { self[LabelIconLayoutKey.self] }
        set { self[LabelIconLayoutKey.self] = newValue }
    }
}

/// The icon and title side by side; inside a list the icon takes the container's slot and tint.
package struct _TitleAndIconLabel: View {
    package let configuration: LabelStyleConfiguration
    /// The automatic style takes a list row's icon look deeper in the row too; an explicit
    /// `titleAndIcon` there keeps the icon the text's size and colour (iOS 27 Simulator).
    let isAutomatic: Bool
    @Environment(\._labelIconLayout) private var iconLayout
    @Environment(\.font) private var font
    @Environment(\.platformProfile) private var profile
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\._labelIconToTitleSpacing) private var iconSpacing
    @Environment(\._labelReservedIconWidth) private var reservedIconWidth
    /// A foreground style set around the label: its icon takes it rather than the container's tint (iOS).
    @Environment(\.foregroundColor) private var foregroundColor
    @Environment(\._foregroundIsExplicit) private var foregroundIsExplicit

    package init(configuration: LabelStyleConfiguration, isAutomatic: Bool = false) {
        self.configuration = configuration
        self.isAutomatic = isAutomatic
    }

    /// The label's font size over the row's body size.
    private var nestedFactor: CGFloat {
        let size = (font ?? .body).resolve(profile: profile, dynamicTypeSize: dynamicTypeSize).size
        let body = Font.body.resolve(profile: profile, dynamicTypeSize: dynamicTypeSize).size
        return body > 0 ? size / body : 1
    }

    package var body: some View {
        let icon = configuration.icon.modifier(_ToolbarSymbolWeight())
        if let iconLayout, iconLayout.nested, profile.isIOS, !isAutomatic || nestedFactor != 1 {
            // iOS 27: a subheadline label in a row's stack sets its title where the row's slot
            // and spacing, scaled to 15/17, put it; the icon stays the text's size.
            let factor = nestedFactor
            HStack(alignment: ._iconCenter, spacing: iconSpacing ?? iconLayout.spacing * factor) {
                // iOS 27 (17e): the icon's slot narrows with the font once more (a semibold subheadline
                // label's icon centred 8.5 pt in, its title 34 pt in). A Mac label there is a plain one:
                // the icon at its own width, 8 before the title (macOS 27.3, body to subheadline).
                icon.frame(width: reservedIconWidth ?? iconLayout.iconWidth * factor * factor)
                _IconAlignedTitle(content: configuration.title)
            }
        } else if let iconLayout, !iconLayout.nested || profile.isIOS {
            let width = reservedIconWidth ?? iconLayout.iconWidth
            // iOS 27: the icon's frame is centred on the whole title, however many lines it has
            // (ios/label/list: 61, 113 and 165 for both; a two-line title in a 17e capture).
            HStack(alignment: iconLayout.iconOverflows ? .center : ._iconCenter, spacing: iconSpacing ?? iconLayout.spacing) {
                let tint = (foregroundIsExplicit ? nil : iconLayout.ink) ?? foregroundColor ?? iconLayout.tint
                let icon = icon.environment(\._containerIconTint, foregroundIsExplicit || foregroundColor != nil ? nil : tint)
                if let scale = iconLayout.scale {
                    icon.imageScale(scale).foregroundStyle(tint).frame(width: width)
                        .frame(height: iconLayout.iconOverflows ? 0 : nil)
                } else {
                    icon.foregroundStyle(tint).frame(width: width)
                        .frame(height: iconLayout.iconOverflows ? 0 : nil)
                }
                _IconAlignedTitle(content: configuration.title)
            }
        } else {
            HStack(alignment: ._iconCenter, spacing: iconSpacing ?? PlatformMetrics.labelIconSpacing) {
                if let reservedIconWidth {
                    icon.frame(width: reservedIconWidth)
                } else {
                    icon
                }
                _IconAlignedTitle(content: configuration.title)
            }
        }
    }
}

/// The space between a label's icon and its title, and the width its icon takes
/// (`labelIconToTitleSpacing(_:)`, `labelReservedIconWidth(_:)`): unset, the style's or container's own.
package struct LabelIconToTitleSpacingKey: EnvironmentKey { package static let defaultValue: CGFloat? = nil }
package struct LabelReservedIconWidthKey: EnvironmentKey { package static let defaultValue: CGFloat? = nil }

package struct ContainerIconTintKey: EnvironmentKey { package static let defaultValue: Color? = nil }

extension EnvironmentValues {
    /// The colour a container gave this icon, which a selected row's ink replaces; one the icon set itself stays.
    package var _containerIconTint: Color? {
        get { self[ContainerIconTintKey.self] }
        set { self[ContainerIconTintKey.self] = newValue }
    }
    package var _labelIconToTitleSpacing: CGFloat? {
        get { self[LabelIconToTitleSpacingKey.self] }
        set { self[LabelIconToTitleSpacingKey.self] = newValue }
    }
    package var _labelReservedIconWidth: CGFloat? {
        get { self[LabelReservedIconWidthKey.self] }
        set { self[LabelReservedIconWidthKey.self] = newValue }
    }
}

extension View {
    /// Sets the space between the icon and the title of the labels inside this view.
    nonisolated public func labelIconToTitleSpacing(_ spacing: CGFloat) -> some View {
        environment(\._labelIconToTitleSpacing, spacing)
    }
    /// Gives the icons of the labels inside this view a slot of this width, centring each icon in it,
    /// so titles line up whatever the icons' own widths.
    nonisolated public func labelReservedIconWidth(_ value: CGFloat) -> some View {
        environment(\._labelReservedIconWidth, value)
    }
}

/// A label style that only displays the title of the label.
public struct TitleOnlyLabelStyle: LabelStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { configuration.title.modifier(_IOSBarShownTitle()) }
}

/// A label style that only displays the icon of the label.
public struct IconOnlyLabelStyle: LabelStyle {
    nonisolated public init() {}
    /// The icon alone, reading as the title (SwiftUI keeps the title as the accessibility label:
    /// Scrumdinger's icon-only "Add Attendee" button).
    public func makeBody(configuration: Configuration) -> some View {
        if let title = (configuration.title.content.storage as? AnyViewStorage<Text>)?.view {
            configuration.icon.accessibilityHidden(false).accessibilityLabel(title)
        } else {
            configuration.icon.accessibilityHidden(false)
        }
    }
}

extension LabelStyle where Self == DefaultLabelStyle {
    public static var automatic: DefaultLabelStyle { DefaultLabelStyle() }
}
extension LabelStyle where Self == TitleAndIconLabelStyle {
    public static var titleAndIcon: TitleAndIconLabelStyle { TitleAndIconLabelStyle() }
}
extension LabelStyle where Self == TitleOnlyLabelStyle {
    public static var titleOnly: TitleOnlyLabelStyle { TitleOnlyLabelStyle() }
}
extension LabelStyle where Self == IconOnlyLabelStyle {
    public static var iconOnly: IconOnlyLabelStyle { IconOnlyLabelStyle() }
}

package struct IOSBarItemKey: EnvironmentKey {
    package static let defaultValue = false
}
extension EnvironmentValues {
    /// Inside an iOS navigation bar's item (labels show their icons alone there).
    package var _iOSBarItem: Bool {
        get { self[IOSBarItemKey.self] }
        set { self[IOSBarItemKey.self] = newValue }
    }
}

package struct LabelStyleKey: EnvironmentKey {
    package nonisolated(unsafe) static let defaultValue: any LabelStyle = DefaultLabelStyle()
}

extension EnvironmentValues {
    package var labelStyle: any LabelStyle {
        get { self[LabelStyleKey.self] }
        set { self[LabelStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the style for labels within this view.
    nonisolated public func labelStyle<S: LabelStyle>(_ style: S) -> some View {
        environment(\.labelStyle, style)
    }
}

// MARK: - Icon alignment

extension VerticalAlignment {
    package enum _IconCenter: AlignmentID {
        package static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    /// The guide icons and checkboxes centre on: their own centre, and for text the middle of the
    /// first line's cap height (`Label`, `Toggle`).
    package static let _iconCenter = VerticalAlignment(_IconCenter.self)
}

extension EnvironmentValues {
    /// Half the cap height of the environment's font (the fallback 0.7046 em is SF's ratio).
    package var _halfCapHeight: CGFloat {
        let resolved = (font ?? platformProfile.defaultFont).resolve(in: self)
        let capHeight = platformProfile.systemFontMetrics(for: resolved).capHeight
        return (capHeight > 0 ? capHeight : resolved.size * 0.7046) / 2
    }
}

/// A title whose `_iconCenter` guide sits half a cap height above its first baseline.
package struct _IconAlignedTitle<Content: View>: View {
    package let content: Content
    @Environment(\.self) private var environment

    package init(content: Content) { self.content = content }

    package var body: some View {
        let half = environment._halfCapHeight
        content.alignmentGuide(._iconCenter) { $0[.firstTextBaseline] - half }
    }
}

extension Label: _TitleProviding where Title == Text {
    /// Views are built on the main actor; the title is read there.
    nonisolated public var _title: String { MainActor.assumeIsolated { title.resolvedString } }
}
