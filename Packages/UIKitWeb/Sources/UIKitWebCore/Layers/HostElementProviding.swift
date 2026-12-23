// A view or layer the host shows as an element of its own where it is (a `WKWebView`'s page in
// the host's `<iframe>`, a camera preview layer's stream in a `<video>`). The SwiftUI hosting
// tree collects them when it paints a representable (SwiftUIWebUIKit's RepresentableTree); a
// change of what to show asks for a repaint (`setNeedsDisplay`).
#if os(WASI)
import WebFoundation
#else
import Foundation
#endif

/// The kind says what the host shows, nil says nothing yet.
@MainActor
public protocol _UIHostElementProviding: AnyObject {
    var _hostElementKind: HostElement.Kind? { get }
}

/// A view whose content the host shows no element for (a map), which a still can stand for.
@MainActor
public protocol _UIHostStillProviding: AnyObject {
    var _hostStillContent: HostStillRequest.Content { get }
}

extension CALayer {
    /// The host's still picture for what this layer or its view would show, over its background
    /// and under its content and sublayers.
    func paintHostStill(into list: inout DisplayList, in rect: CGRect, scale: CGFloat, style: UIUserInterfaceStyle) {
        guard HostStills.provider != nil else { return }
        let element = (self as? _UIHostElementProviding) ?? (view as? _UIHostElementProviding)
        guard let content = element?._hostElementKind?._stillContent ?? (view as? _UIHostStillProviding)?._hostStillContent else { return }
        HostStills._paint(content, in: rect, scale: scale, isDark: style == .dark, into: &list)
    }
}
