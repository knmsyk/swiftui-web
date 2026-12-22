// The looks iOS 27 gives buttons, and the menus and system controls drawn as buttons: a menu wears
// the button style in effect, a bordered button takes its border shape, a disabled plain button
// fades as one picture, a confirmation action fills only around a `Label`.
import Testing
import SwiftUI
import SwiftUIWebCore
import SwiftUIWebHeadless

#if !os(WASI)
@Suite @MainActor struct IOSButtonLooksTests {
    private final class ProportionalTextEngine: TextEngine {
        func layout(_ runs: [StyledRun], options: TextLayoutOptions, width: CGFloat?) -> TextLayout {
            let string = runs.map(\.string).joined()
            let size = runs.first?.font.size ?? 17
            let w = CGFloat(string.count) * size * 0.55
            let line = TextLayout.Line(range: string.startIndex..<string.endIndex, width: w, baseline: size, fragments: [TextLayout.Fragment(text: string, run: 0, x: 0, width: w)])
            return TextLayout(size: CGSize(width: w, height: size * 1.3), firstBaseline: size, lastBaseline: size, lines: [line])
        }
        func metrics(for font: ResolvedFont) -> FontMetrics { FontMetrics(lineHeight: font.size * 1.3, spacingBelow: 0, spacingAbove: 0, textToText: 0) }
    }

    private struct Chip: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.padding(10).background(Rectangle().fill(Color(.sRGB, red: 1, green: 0, blue: 0)))
        }
    }

    private func runtime<V: View>(_ view: V) -> Runtime {
        var environment = EnvironmentValues()
        environment.platformProfile = .iOS
        let runtime = Runtime(environment: environment)
        runtime.textEngine = ProportionalTextEngine()
        runtime.mount(view)
        runtime.layout(in: CGSize(width: 390, height: 600))
        return runtime
    }

    private func commands(_ runtime: Runtime) -> [String] { runtime.render(scale: 2).commands.map(\.description) }

    /// The outline filled behind a control's text.
    private func shape(_ runtime: Runtime) -> Path? {
        for command in runtime.render(scale: 2).commands {
            if case .fillPath(let path, _, _) = command { return path }
        }
        return nil
    }

    /// The shapes drawn behind a control's text.
    private func fills(_ runtime: Runtime) -> [String] {
        commands(runtime).filter { $0.hasPrefix("fill") && !$0.contains("#FFFFFF") }
    }

    @Test func aMenuWearsTheButtonStyleInEffect() {
        func same<S: PrimitiveButtonStyle>(_ style: S) {
            let menu = runtime(Menu("Hi") { Button("One") {} }.buttonStyle(style)._probe("it"))
            let button = runtime(Button("Hi") {}.buttonStyle(style)._probe("it"))
            #expect(menu.probeFrames["it"] == button.probeFrames["it"], "\(S.self)")
            #expect(!fills(menu).isEmpty && fills(menu) == fills(button), "\(S.self): \(fills(menu)) \(fills(button))")
        }
        same(.bordered)
        same(.borderedProminent)
        let menu = runtime(Menu("Hi") { Button("One") {} }.buttonStyle(Chip())._probe("it"))
        #expect(fills(menu).contains { $0.contains("#FF0000") }, "\(commands(menu))")
        #expect(menu.probeFrames["it"] == runtime(Button("Hi") {}.buttonStyle(Chip())._probe("it")).probeFrames["it"])
    }

    @Test func aMenuLabelTakesTheWidthItIsOffered() {
        let menu = runtime(Menu { Button("One") {} } label: { HStack { Text("Hi"); Spacer(); Text("Hi") } }._probe("it"))
        #expect(menu.probeFrames["it"]?.width == 390)
    }

    @Test func aBorderedButtonTakesItsBorderShape() throws {
        // A symbol's button is its padding and no more: 12 and 7 about it, 7 all round in a circle.
        let icon = try #require(runtime(Image(systemName: "star")._probe("it")).probeFrames["it"]).size
        func size(_ shape: ButtonBorderShape) -> CGSize? {
            runtime(Button { } label: { Image(systemName: "star") }.buttonStyle(.bordered).buttonBorderShape(shape)._probe("it")).probeFrames["it"]?.size
        }
        #expect(size(.automatic) == CGSize(width: icon.width + 24, height: icon.height + 14))
        #expect(size(.circle) == CGSize(width: icon.width + 14, height: icon.height + 14))
        let capsule = runtime(Button("Hi") {}.buttonStyle(.bordered).buttonBorderShape(.capsule)._probe("it"))
        let automatic = runtime(Button("Hi") {}.buttonStyle(.bordered)._probe("it"))
        #expect(fills(capsule) == fills(automatic))
        // The same frame with other corners.
        let rounded = runtime(Button("Hi") {}.buttonStyle(.bordered).buttonBorderShape(.roundedRectangle(radius: 5))._probe("it"))
        #expect(rounded.probeFrames["it"] == automatic.probeFrames["it"])
        #expect(shape(rounded) != nil && shape(rounded) != shape(automatic))
    }

    @Test func aDisabledPlainButtonFadesAsOnePicture() {
        // One group around the glyph and its circle, neither faded on its own.
        let circle = Color(.sRGB, red: 1, green: 0, blue: 0)
        let drawn = commands(runtime(Button { } label: { Text("Hi").foregroundColor(.white).background(circle, in: Circle()) }.buttonStyle(.plain).disabled(true)))
        #expect(drawn.filter { $0.hasPrefix("beginGroup") } == ["beginGroup(opacity: 0.5)"], "\(drawn)")
        #expect(drawn.contains { $0.hasPrefix("drawText(\"Hi\"") && $0.contains("#FFFFFF") }, "\(drawn)")
    }

    @Test func aRowsNestedLabelTakesTheListsIconUnlessItsStyleIsExplicit() {
        func iconWidth<S: LabelStyle>(_ style: S) -> CGFloat? {
            runtime(List { VStack { HStack { Label { Text("Hi") } icon: { Image(systemName: "star")._probe("icon") }.labelStyle(style) } } }).probeFrames["icon"]?.width
        }
        let row = runtime(List { Label { Text("Hi") } icon: { Image(systemName: "star")._probe("icon") } }).probeFrames["icon"]?.width
        #expect(row != nil && iconWidth(.automatic) == row)
        #expect(iconWidth(.titleAndIcon) == runtime(Image(systemName: "star")._probe("icon")).probeFrames["icon"]?.width)
    }

    @Test func aSuppliedSymbolIsDrawnAtItsFontWeight() {
        let glyph = SymbolGlyph(icon: "test.weight", mode: 3)
        func square(_ side: Double) -> SymbolGlyphOutline {
            SymbolGlyphOutline(firstElement: 13, bounds: (0, 0, side, side), ops: [0, 0, 0, 1, side, 0, 1, side, side, 1, 0, side, 3], unitsPerEm: 100)
        }
        SystemSymbolGlyphs.supplied["test.weight"] = (glyph, square(50))
        SystemSymbolGlyphs.suppliedAtWeight = { name, weight in name == "test.weight" && weight == 600 ? square(80) : nil }
        defer {
            SystemSymbolGlyphs.supplied["test.weight"] = nil
            SystemSymbolGlyphs.suppliedAtWeight = nil
        }
        #expect(shape(runtime(Image(systemName: "test.weight").fontWeight(.semibold))) != shape(runtime(Image(systemName: "test.weight"))))
    }

    @Test func aConfirmationActionFillsAroundALabelOnly() {
        func bar<V: View>(_ item: V) -> [String] {
            commands(runtime(NavigationStack {
                Text("Hi").toolbar { ToolbarItem(placement: .confirmationAction) { item } }
            }.tint(Color(.sRGB, red: 1, green: 0, blue: 0)))).filter { $0.hasPrefix("fill") && $0.contains("#FF0000") }
        }
        #expect(bar(Button("Add") {}).isEmpty)
        #expect(bar(Button { } label: { Image(systemName: "checkmark") }).isEmpty)
        #expect(!bar(Button { } label: { Label("Add", systemImage: "checkmark") }).isEmpty)
        #expect(!bar(Button("Add", role: .confirm) {}).isEmpty)
    }

    @Test func thePasteControlKeepsItsSizeAndFadesWhole() throws {
        let paste = runtime(PasteButton(payloadType: String.self) { _ in }.labelStyle(.iconOnly).tint(Color(.sRGB, red: 1, green: 0, blue: 0))._probe("it"))
        let frame = try #require(paste.probeFrames["it"])
        #expect(abs(frame.height - PlatformProfile.iOS.metrics.buttonHeight) < 0.1)
        let drawn = commands(paste)
        #expect(drawn.contains("beginGroup(opacity: 0.25)") && drawn.contains { $0.hasPrefix("fill") && $0.contains("#FF0000") }, "\(drawn)")
        let capsule = runtime(PasteButton(payloadType: String.self) { _ in }.labelStyle(.iconOnly).buttonBorderShape(.capsule)._probe("it"))
        #expect(capsule.probeFrames["it"] == paste.probeFrames["it"] && shape(capsule) != shape(paste))
    }

    @Test func aListWithATitledEmptySectionKeepsItsGround() {
        let empty = commands(runtime(List { Section("Hi") { ForEach([String](), id: \.self) { Text($0) } } }))
        #expect(empty.contains { $0.hasPrefix("fillRect") && $0.contains("#F2F2F7") }, "\(empty)")
    }

    @Test func aButtonInASectionHeaderKeepsTheControlFont() {
        let drawn = commands(runtime(List { Section { Text("Row") } header: { HStack { Text("Title"); Button("More") {} } } }))
        #expect(drawn.contains { $0.hasPrefix("drawText(\"More\" system 17 w400") }, "\(drawn)")
    }

    @Test func aRowsIconIsCentredOnItsWholeTitle() throws {
        let row = runtime(List { Label { VStack { Text("Hi"); Text("Hi") }._probe("title") } icon: { Image(systemName: "arrow.clockwise")._probe("icon") } })
        let title = try #require(row.probeFrames["title"]), icon = try #require(row.probeFrames["icon"])
        #expect(abs(title.midY - icon.midY) < 0.01, "\(title) \(icon)")
    }

    @Test func aBarsCapsuleGoesAroundTheItemAndKeepsItsHeight() {
        /// The capsules' sizes in thirds of a point, widest first.
        func capsules<T: ToolbarContent>(@ToolbarContentBuilder _ items: @escaping () -> T) -> [CGSize] {
            let screen = runtime(NavigationStack { Text("Hi").toolbar(content: items) })
            let sizes: [CGSize] = screen.render(scale: 3).commands.compactMap { command in
                switch command {
                case .fillPath(let path, _, _): path.boundingRect.size
                case .fillRRect(let rect, _, _): rect.size
                default: nil
                }
            }
            let thirds: [CGSize] = sizes.map { CGSize(width: ($0.width * 3).rounded(), height: ($0.height * 3).rounded()) }
            return thirds.filter { $0.height == 132 }.sorted { $0.width > $1.width }
        }
        // A plus and a wider symbol fill the same circle; a frame outside the menu widens it.
        #expect(capsules { ToolbarItem { Button { } label: { Image(systemName: "plus") } } }.first?.width == 132)
        #expect(capsules { ToolbarItem { Button { } label: { Image(systemName: "gearshape") } } }.first?.width == 132)
        #expect(capsules { ToolbarItem { Menu { } label: { Image(systemName: "ellipsis") }.frame(minWidth: 44, minHeight: 44) } }.first?.width == 156)
        // A label that shows its title takes a title's room.
        let title = capsules { ToolbarItem { Button("Cancel") {} } }.first?.width
        #expect(title != 132 && title == capsules { ToolbarItem { Button { } label: { Label("Cancel", systemImage: "xmark").labelStyle(.titleOnly) } } }.first?.width)
        #expect(title == capsules { ToolbarItem { Button("Cancel", systemImage: "xmark") {}.labelStyle(.titleOnly) } }.first?.width)
        // A filled item stands 12 from its neighbour, and its symbol keeps its weight.
        let pair = runtime(NavigationStack {
            Text("Hi").toolbar {
                ToolbarItem { Button { } label: { Image(systemName: "plus") }._probe("plain") }
                ToolbarItem(placement: .confirmationAction) { Button { } label: { Label("Add", systemImage: "checkmark") }._probe("filled") }
            }
        })
        if let plain = pair.probeFrames["plain"], let filled = pair.probeFrames["filled"] { #expect(abs(filled.midX - plain.midX - 56) < 0.1, "\(plain) \(filled)") } else { Issue.record("no frames") }
        // Two framed items share one capsule, no taller than any other.
        #expect(capsules {
            ToolbarItemGroup {
                Button { } label: { Image(systemName: "plus").frame(width: 44, height: 44) }
                Button { } label: { Image(systemName: "star").frame(width: 44, height: 44) }
            }
        }.first?.width == 327)
    }

    @Test func theBackButtonIsInLineWithTheBarsLeadingItems() {
        /// The leading edge of the bar's glass at rest: 16 in.
        func edge<V: View>(_ screen: V) -> CGFloat? {
            barGlass(runtime(screen)).map(\.minX).min()
        }
        let path = PathBox()
        let pushed = runtime(NavigationStack(path: Binding(get: { path.path }, set: { path.path = $0 })) {
            Text("Hi").navigationDestination(for: Int.self) { _ in Text("There") }
        })
        path.path = [1]
        pushed.layout(in: CGSize(width: 390, height: 600))
        pushed.advanceAnimations(elapsed: 1)
        let back = barGlass(pushed).map(\.minX).min()
        let item = edge(NavigationStack { Text("Hi").toolbar { ToolbarItem(placement: .topBarLeading) { Button("Go") {} } } })
        #expect(back != nil && item != nil && abs((back ?? 0) - 16) < 0.01 && abs((item ?? 0) - 16) < 0.01, "\(String(describing: back)) \(String(describing: item))")
    }

    @Test func aSelectedSidebarRowsIconShowsOnItsFill() {
        var environment = EnvironmentValues()
        environment.platformProfile = .iOS
        environment.horizontalSizeClass = .regular
        let runtime = Runtime(environment: environment)
        runtime.textEngine = ProportionalTextEngine()
        runtime.mount(NavigationSplitView {
            List(selection: .constant(Int?.some(1))) { Label("Hi", systemImage: "star").tag(1); Label("There", systemImage: "star").tag(2) }
        } detail: { Text("Detail") })
        runtime.layout(in: CGSize(width: 1180, height: 820))
        let drawn = commands(runtime)
        let icons = drawn.filter { $0.hasPrefix("strokePath(26") }
        #expect(icons.count == 2 && icons.first?.hasSuffix("#FFFFFF") == true && icons.last?.hasSuffix("#0088FF") == true, "\(drawn)")
    }

    private func barGlass(_ runtime: Runtime) -> [CGRect] {
        runtime.render(scale: 3).commands.compactMap { command in
            switch command {
            case .fillPath(let path, _, _): path.boundingRect
            case .fillRRect(let rect, _, _): rect
            default: nil
            }
        }.filter { $0.minY < 60 && abs($0.height - 44) < 0.1 }
    }
}

@Observable private final class PathBox: @unchecked Sendable { var path: [Int] = [] }
#endif
