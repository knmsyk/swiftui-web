// An iOS section header's slot: its insets (10 above and below, or `listRowInsets`' own) around its
// content, and never lower than 28 in a grouped list or 26 in a plain one. The numbers are the
// header views' heights in a probe of SwiftUI on iOS 27.3 (iPhone 17e).
import Testing
import SwiftUI
import SwiftUIWebCore
import SwiftUIWebHeadless

#if !os(WASI)
@Suite @MainActor struct IOSListHeaderInsetsTests {
    private struct Box: View {
        let height: CGFloat, insets: EdgeInsets?
        var body: some View { Color.red.frame(height: height).listRowInsets(insets) }
    }

    /// How far below the top of the list the first row under the header starts.
    private func rowTop(height: CGFloat, insets: EdgeInsets?, plain: Bool = false) throws -> CGFloat {
        var environment = EnvironmentValues()
        environment.platformProfile = .iOS
        let runtime = Runtime(environment: environment)
        runtime.textEngine = IOSToolbarEnvironmentTests.ProportionalTextEngine()
        let list = List { Section { Text("Milk") } header: { Box(height: height, insets: insets).opacity(0) } }
        runtime.mount(plain ? AnyView(list.listStyle(.plain)) : AnyView(list.listStyle(.insetGrouped)))
        runtime.layout(in: CGSize(width: 390, height: 844))
        return try #require(runtime.semanticsTree().first { $0.label == "Milk" }).frame.minY
    }

    @Test(arguments: [(5, nil, 28), (20, nil, 40), (60, nil, 80),
                      (5, EdgeInsets(), 28), (20, EdgeInsets(), 28), (60, EdgeInsets(), 60),
                      (20, EdgeInsets(top: 4, leading: 8, bottom: 6, trailing: 0), 30),
                      (20, EdgeInsets(top: 30, leading: 0, bottom: 30, trailing: 0), 80)] as [(CGFloat, EdgeInsets?, CGFloat)])
    func aGroupedHeadersSlot(height: CGFloat, insets: EdgeInsets?, slot: CGFloat) throws {
        let tall = try rowTop(height: 100, insets: EdgeInsets())
        #expect(abs(try rowTop(height: height, insets: insets) - (tall - 100 + slot)) < 0.01)
    }

    @Test(arguments: [(5, nil, 26), (20, nil, 40), (20, EdgeInsets(), 26), (60, EdgeInsets(), 60)] as [(CGFloat, EdgeInsets?, CGFloat)])
    func aPlainHeadersSlot(height: CGFloat, insets: EdgeInsets?, slot: CGFloat) throws {
        let tall = try rowTop(height: 100, insets: EdgeInsets(), plain: true)
        #expect(abs(try rowTop(height: height, insets: insets, plain: true) - (tall - 100 + slot)) < 0.01)
    }
}
#endif
