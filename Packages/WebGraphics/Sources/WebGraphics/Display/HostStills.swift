// Still pictures for content that only a live host can show: a map's tiles, a web page, a video,
// a camera. A host that renders stills (a headless screenshot has no `<iframe>` or `<video>` to
// place over the canvas, and may have no network) can hand a picture for each, painted where the
// content would be, under what the app draws over it. Without a provider nothing changes.
#if os(WASI)
import WebFoundation
#else
import Foundation
#endif

/// Content whose picture the host is asked for.
public struct HostStillRequest: Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        /// A map: the rectangle of the world it shows, in unit Web Mercator coordinates (0 to 1
        /// from the north-west corner of the square world).
        case map(CGRect)
        case web(url: String?)
        case video(url: String)
        case camera
    }
    public var content: Content
    /// The size of the place, in points, and the pixels a point has.
    public var size: CGSize
    public var scale: CGFloat
    public var isDark: Bool

    public init(content: Content, size: CGSize, scale: CGFloat, isDark: Bool) {
        self.content = content; self.size = size; self.scale = scale; self.isDark = isDark
    }
}

/// A picture as the painter finds it: its file and its size in pixels.
public struct HostStill: Equatable, Sendable {
    public var file: String
    public var pixelSize: CGSize
    public init(file: String, pixelSize: CGSize) { self.file = file; self.pixelSize = pixelSize }
}

@MainActor
public enum HostStills {
    /// The host's pictures. Called each time the content is painted, so a slow provider keeps
    /// what it made.
    public static var provider: (@MainActor (HostStillRequest) -> HostStill?)?

    /// Paints the picture for `content` in `rect` (absolute), scaled to fill it: its centre
    /// kept, or a page's top.
    public static func _paint(_ content: @autoclosure () -> HostStillRequest.Content, in rect: CGRect, scale: CGFloat, isDark: Bool, into list: inout DisplayList) {
        guard let provider, rect.width > 0, rect.height > 0 else { return }
        let content = content()
        guard let still = provider(HostStillRequest(content: content, size: rect.size, scale: scale, isDark: isDark)),
              still.pixelSize.width > 0, still.pixelSize.height > 0 else { return }
        let ratio = max(rect.width / still.pixelSize.width, rect.height / still.pixelSize.height)
        let size = CGSize(width: still.pixelSize.width * ratio, height: still.pixelSize.height * ratio)
        let top = if case .web = content { rect.minY } else { rect.midY - size.height / 2 }
        list.append(.save)
        list.append(.clipRect(rect))
        list.append(.drawImage(ImageDraw(file: still.file, scale: 1 / ratio, pixelSize: still.pixelSize,
                                         rect: CGRect(x: rect.midX - size.width / 2, y: top, width: size.width, height: size.height))))
        list.append(.restore)
    }
}

extension HostElement.Kind {
    /// What the element shows, for a still of it.
    public var _stillContent: HostStillRequest.Content {
        switch self {
        case .video(let url, _, _, _, _, _, _, _, _): .video(url: url)
        case .web(let url, _): .web(url: url)
        case .camera: .camera
        }
    }
}
