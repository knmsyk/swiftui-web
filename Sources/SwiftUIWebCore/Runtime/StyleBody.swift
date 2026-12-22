/// A style that reads the environment (or keeps state) in its own properties, as SwiftUI lets a
/// `ButtonStyle` or a `LabelStyle` do: the properties are installed in the node that draws the
/// style's body, so `@Environment(\.isEnabled)` is the control's value, not the default.
@MainActor
struct _StyleBody<Style>: View {
    var style: _InstalledStyle<Style>
    let make: @MainActor (Style) -> AnyView

    var body: some View { make(style.value) }

    /// The body itself for a style without dynamic properties, else a view that installs them first.
    static func erased(_ style: Style, _ make: @escaping @MainActor (Style) -> AnyView) -> AnyView {
        guard !_DynamicPropertyFields<Style>.shared.fields.isEmpty else { return make(style) }
        return AnyView(_StyleBody(style: _InstalledStyle(value: style), make: make))
    }
}

/// Holds a style as a dynamic property, so its own dynamic properties are installed.
struct _InstalledStyle<Style>: DynamicProperty {
    var value: Style

    mutating func _install(in node: ViewNode, slot: inout AnyObject?) {
        _DynamicPropertyFields<Style>.installAll(into: &value, node: node, slot: &slot)
    }
}
