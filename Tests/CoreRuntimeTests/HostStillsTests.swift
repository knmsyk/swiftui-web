// `HostStills`: a host that renders stills hands a picture for what only a live host shows. The
// picture fills the place, under what the app draws over it; without a provider nothing changes.
import Testing
import SwiftUI
import MapKit
import WebKit
import UIKit
import WebGraphics
#if !os(WASI)
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking   // Linux keeps URLRequest here
#endif
#endif

@Suite(.serialized) @MainActor struct HostStillsTests {
    private func commands<V: View>(_ view: V) -> [DisplayCommand] {
        let runtime = Runtime()
        runtime.mount(view)
        runtime.layout(in: CGSize(width: 200, height: 100))
        return runtime.render(scale: 2).commands
    }

    private func images(_ commands: [DisplayCommand]) -> [ImageDraw] {
        commands.compactMap { if case .drawImage(let draw) = $0 { draw } else { nil } }
    }

    private func providing(_ body: () -> Void) -> [HostStillRequest] {
        var requests: [HostStillRequest] = []
        HostStills.provider = { requests.append($0); return HostStill(file: "still.png", pixelSize: CGSize(width: 50, height: 50)) }
        defer { HostStills.provider = nil }
        body()
        return requests
    }

    struct HostedMap: UIViewRepresentable {
        func makeUIView(context: Context) -> MKMapView {
            let map = MKMapView()
            map.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 0, longitude: 0), span: MKCoordinateSpan(latitudeDelta: 1, longitudeDelta: 1))
            return map
        }
        func updateUIView(_ view: MKMapView, context: Context) {}
    }

    struct HostedPage: UIViewRepresentable {
        func makeUIView(context: Context) -> WKWebView {
            let view = WKWebView()
            view.load(URLRequest(url: URL(string: "https://example.com/")!))
            return view
        }
        func updateUIView(_ view: WKWebView, context: Context) {}
    }

    @Test func nothingIsPaintedWithoutAProvider() {
        #expect(images(commands(WebView(url: URL(string: "https://example.com/")))).isEmpty)
        #expect(images(commands(HostedMap())).isEmpty)
    }

    @Test func aPictureFillsThePlace() {
        var draws: [ImageDraw] = []
        let requests = providing { draws = images(commands(WebView(url: URL(string: "https://example.com/")))) }
        #expect(requests.first == HostStillRequest(content: .web(url: "https://example.com/"), size: CGSize(width: 200, height: 100), scale: 2, isDark: false))
        #expect(draws.map(\.file) == ["still.png"])
        #expect(draws.first?.rect == CGRect(x: 0, y: 0, width: 200, height: 200), "\(String(describing: draws.first?.rect))")
    }

    @Test func aMapAsksForTheRectangleItShowsUnderItsMarkers() throws {
        let centre = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        let map = Map(initialPosition: .region(MKCoordinateRegion(center: centre, span: MKCoordinateSpan(latitudeDelta: 1, longitudeDelta: 1)))) {
            Annotation("", coordinate: centre) { Color.red.frame(width: 10, height: 10) }
        }
        var painted: [DisplayCommand] = []
        let requests = providing { painted = commands(map) }
        guard case .map(let rect)? = requests.first?.content else { Issue.record("no map request"); return }
        #expect(abs(rect.midX - 0.5) < 1e-9 && abs(rect.midY - 0.5) < 1e-9 && abs(rect.width / rect.height - 2) < 1e-9)
        let picture = try #require(painted.firstIndex { if case .drawImage = $0 { true } else { false } })
        let marker = try #require(painted.lastIndex { if case .fillRect(let r, _) = $0 { r.width == 10 } else { false } })
        #expect(picture < marker)
        // Its centre is kept (a page's top).
        if case .drawImage(let draw) = painted[picture] { #expect(draw.rect == CGRect(x: 0, y: -50, width: 200, height: 200), "\(draw.rect)") }
    }

    @Test func uiKitViewsAskToo() {
        let page = providing { _ = commands(HostedPage()) }
        #expect(page.first?.content == .web(url: "https://example.com/"))
        let map = providing { _ = commands(HostedMap()) }
        guard case .map(let rect)? = map.first?.content else { Issue.record("no map request"); return }
        #expect(abs(rect.width - 2 / 360) < 1e-4 && abs(rect.height - 1 / 360) < 1e-4, "\(rect)")
    }
}
