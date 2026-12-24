import WebFoundation
// The window toolbar (API/Toolbar.swift): `ToolbarNode`s register items while mounted; a host that
// paints window chrome gets a 52 pt bar across the top of the window (the macOS unified toolbar,
// measured 2026-09-04) holding the navigation title and the items in 36 pt capsule platters, and
// the content is laid out below it.

/// `toolbar`: transparent to layout; registers its items with the runtime — or with the sheet
/// or other presentation it sits in, which shows them in a bar of its own (sw-toolbar). On iOS
/// the items belong to the navigation bar of the nearest `NavigationStack` (ios/sheet/nav: a
/// stack inside a sheet shows its own items), and there is no window bar.
@MainActor
package final class ToolbarNode<Content: View>: UnaryLayoutModifierNode<Content, _ToolbarModifier> {
    private enum Owner { case runtime, presentation(PresentationNode), stack(NavigationStackNode) }

    private var owner: Owner {
        let isIOS = environment.platformProfile.isIOS
        var current = parent
        while let node = current {
            if let presentation = node as? PresentationNode { return .presentation(presentation) }
            if isIOS, let stack = node as? NavigationStackNode { return .stack(stack) }
            current = node.parent
        }
        return .runtime
    }

    override package init(_ context: _NodeContext<ModifiedContent<Content, _ToolbarModifier>>) {
        super.init(context)
        register(modifier.items)
    }

    override package func update(view: ModifiedContent<Content, _ToolbarModifier>, environment: EnvironmentValues, force: Bool) {
        super.update(view: view, environment: environment, force: force)
        register(view.modifier.items)
    }

    private func register(_ items: [_ToolbarItemData]) {
        // Each item carries the environment here, for the bar that mounts it elsewhere.
        let environment = environment
        let items = items.map { item in
            var item = item
            item.environment = environment
            return item
        }
        switch owner {
        case .presentation(let presentation): presentation.registerToolbar(self, items: items)
        case .stack(let stack): stack.registerToolbar(self, items: items)
        case .runtime: runtime.registerToolbar(self, items: items)
        }
    }

    override package func unmount() {
        switch owner {
        case .presentation(let presentation): presentation.unregisterToolbar(self)
        case .stack(let stack): stack.unregisterToolbar(self)
        case .runtime: runtime.unregisterToolbar(self)
        }
        super.unmount()
    }
}

/// `toolbarBackground`: registers a style or visibility for its bars while mounted.
@MainActor
package final class ToolbarBackgroundNode<Content: View>: UnaryLayoutModifierNode<Content, _ToolbarBackgroundModifier> {
    override package init(_ context: _NodeContext<ModifiedContent<Content, _ToolbarBackgroundModifier>>) {
        super.init(context)
        runtime.setToolbarBackground(self, modifier)
    }

    override package func update(view: ModifiedContent<Content, _ToolbarBackgroundModifier>, environment: EnvironmentValues, force: Bool) {
        super.update(view: view, environment: environment, force: force)
        runtime.setToolbarBackground(self, view.modifier)
    }

    override package func unmount() {
        runtime.setToolbarBackground(self, nil)
        super.unmount()
    }
}

/// `toolbarRole`: registers the role while mounted.
@MainActor
package final class ToolbarRoleNode<Content: View>: UnaryLayoutModifierNode<Content, _ToolbarRoleModifier> {
    override package init(_ context: _NodeContext<ModifiedContent<Content, _ToolbarRoleModifier>>) {
        super.init(context)
        runtime.setToolbarRole(self, modifier.role)
    }

    override package func update(view: ModifiedContent<Content, _ToolbarRoleModifier>, environment: EnvironmentValues, force: Bool) {
        super.update(view: view, environment: environment, force: force)
        runtime.setToolbarRole(self, view.modifier.role)
    }

    override package func unmount() {
        runtime.setToolbarRole(self, nil)
        super.unmount()
    }
}

/// `toolbar(_:for:)`: hides the bar while mounted with `.hidden`.
@MainActor
package final class ToolbarVisibilityNode<Content: View>: UnaryLayoutModifierNode<Content, _ToolbarVisibilityModifier> {
    override package init(_ context: _NodeContext<ModifiedContent<Content, _ToolbarVisibilityModifier>>) {
        super.init(context)
        runtime.setToolbarVisibility(self, modifier.visibility)
        runtime.setTabBarVisibility(self, modifier.tabBar)
    }

    override package func update(view: ModifiedContent<Content, _ToolbarVisibilityModifier>, environment: EnvironmentValues, force: Bool) {
        super.update(view: view, environment: environment, force: force)
        runtime.setToolbarVisibility(self, view.modifier.visibility)
        runtime.setTabBarVisibility(self, view.modifier.tabBar)
    }

    override package func unmount() {
        runtime.setToolbarVisibility(self, nil)
        runtime.setTabBarVisibility(self, nil)
        super.unmount()
    }
}

/// `toolbar(removing:)`: takes the default item out of the bar while mounted.
@MainActor
package final class ToolbarRemovingNode<Content: View>: UnaryLayoutModifierNode<Content, _ToolbarRemovingModifier> {
    override package init(_ context: _NodeContext<ModifiedContent<Content, _ToolbarRemovingModifier>>) {
        super.init(context)
        runtime.setRemovedToolbarItem(self, modifier.kind)
    }

    override package func update(view: ModifiedContent<Content, _ToolbarRemovingModifier>, environment: EnvironmentValues, force: Bool) {
        super.update(view: view, environment: environment, force: force)
        runtime.setRemovedToolbarItem(self, view.modifier.kind)
    }

    override package func unmount() {
        runtime.setRemovedToolbarItem(self, nil)
        super.unmount()
    }
}

/// The bar's view: leading items, the title, principal items centred, trailing items.
struct _ToolbarBarView: View {
    let items: [_ToolbarItemData]
    let title: String?
    let search: SearchSource?
    let scopes: SearchScopeSource?
    /// `.editor` leads with the title.
    var role: ToolbarRole = .automatic
    /// A `NavigationSplitView` in the window: the sidebar toggle leads the bar (macOS puts it
    /// in the toolbar's leading group; `Runtime.toggleSidebar`).
    var sidebarToggle: (@MainActor () -> Void)?
    /// macOS with a split view showing its sidebar: the bar's part over the sidebar, its width
    /// from the window's edge, and the items the sidebar's own `toolbar` adds. The part holds
    /// the window buttons' room, those items and the toggle, right-aligned 8 pt in from the
    /// sidebar's edge; the rest of the bar starts 10.5 pt after that edge.
    var sidebarWidth: CGFloat?
    var sidebarItems: [_ToolbarItemData] = []
    /// The room the window buttons take at the bar's leading end, when the runtime draws them.
    var windowButtonsWidth: CGFloat = 0

    private func platters(_ group: ToolbarItemPlacement.Group) -> some View {
        ForEach(Array(items.enumerated()).filter { $0.element.placement.group == group }, id: \.offset) { entry in
            entry.element.view.fixedSize(horizontal: true, vertical: false)
                .environment(\._toolbarPlatterHidden, !entry.element.sharesBackground)
        }
    }

    private var toggleButton: some View {
        Group {
            if let sidebarToggle {
                Button(action: sidebarToggle) { Image(systemName: "sidebar.leading").modifier(_ToolbarSymbolWeight()) }.accessibilityLabel(Text("Toggle Sidebar")).help("Toggle Sidebar")
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            bar
            if let scopes {
                _ToolbarScopeRowView(scopes: scopes)
            }
        }
    }

    private var titleView: some View {
        Group {
            if let title {
                Text(title).font(.system(size: 15, weight: .semibold)).lineLimit(1).padding(.leading, 8)
            }
        }
    }

    private var bar: some View {
        Group {
            if let sidebarWidth {
                HStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Spacer(minLength: 0)
                        ForEach(Array(sidebarItems.enumerated()), id: \.offset) { entry in
                            entry.element.view.fixedSize(horizontal: true, vertical: false)
                                .environment(\._toolbarPlatterHidden, !entry.element.sharesBackground)
                        }
                        toggleButton
                    }
                    .padding(.leading, windowButtonsWidth)
                    .padding(.trailing, 8)
                    // As tall as the bar, so that the clip leaves the platters' rings whole.
                    .frame(width: sidebarWidth, height: Runtime.toolbarHeight)
                    .clipped()
                    detailItems.padding(.leading, 8).padding(.trailing, 8)
                }
            } else {
                HStack(spacing: 8) {
                    toggleButton
                    detailItems
                }
                .padding(.leading, max(8, windowButtonsWidth))
                .padding(.trailing, 8)
            }
        }
        .frame(height: Runtime.toolbarHeight)
        .buttonStyle(_ToolbarButtonStyle())
        .font(.system(size: 13, weight: .semibold))
        // The bar draws its symbols large (macOS 27.3 window: a 13.5 pt plus, a 19.5 × 15 sidebar).
        .imageScale(.large)
        // A title-and-icon menu in the bar sets its title 4.5 pt after the symbol's ink (a
        // captured macOS 27 window); a button's label keeps the usual gap (`_ToolbarButtonStyle`).
        .environment(\._labelIconToTitleSpacing, 3)
        // An inactive window's items are grey (178 over white); colours they set stay.
        .transformEnvironment(\.self) { environment in
            guard !environment.appearsActive else { return }
            environment.foregroundColor = Color(storage: .dynamic(light: RGBA(r: 0, g: 0, b: 0, a: 0.3), dark: RGBA(r: 255, g: 255, b: 255, a: 0.3)))
        }
    }

    private var detailItems: some View {
        HStack(spacing: 8) {
            if role == .editor { titleView }
            platters(.leading)
            if role != .editor { titleView }
            Spacer(minLength: 8)
            platters(.principal)
            Spacer(minLength: 8)
            platters(.trailing)
            if let search {
                _SearchFieldView(source: search, presented: search.presented)
            }
        }
    }
}

/// Toolbar buttons: the label in a 36 pt capsule platter (macOS 26's glass pill, approximated
/// as a translucent grey), darker while pressed.
struct _ToolbarButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .environment(\._labelIconToTitleSpacing, nil)   // macOS 27.3: 10 pt from ink to ink
            .padding(.horizontal, _ToolbarPlatter.padding)
            .frame(minWidth: 36, minHeight: 36, maxHeight: 36)
            .background(_ToolbarPlatter(pressed: configuration.isPressed))
    }
}

/// A toolbar item's platter: macOS 27's glass pill as a captured window shows it, a near-white
/// capsule in a half-point ring (a 1.6 % ink fill, a 21 % ring), darker while pressed.
struct _ToolbarPlatter: View {
    /// Between the item's sides and its label (macOS 27.3 window: the sidebar button 36 pt wide
    /// around a 19.5 pt symbol, a title with tabular digits the same distance in).
    static let padding: CGFloat = 6.25
    /// The ring runs just outside the item's 36 pt frame.
    static let outset: CGFloat = 0.5

    /// An inactive window's platter is a grey capsule in a black ring in both appearances
    /// (macOS 27.3 window: 240 in 212 over white, 59 in 26 over a dark bar of 39).
    static func fill(pressed: Bool, active: Bool) -> Color {
        pressed ? ink(0.15) : active ? ink(0.016) : Color(storage: .dynamic(light: RGBA(r: 0, g: 0, b: 0, a: 0.059), dark: RGBA(r: 255, g: 255, b: 255, a: 0.093)))
    }
    static func ring(active: Bool) -> Color {
        active ? ink(0.21) : Color(storage: .dynamic(light: RGBA(r: 0, g: 0, b: 0, a: 0.165), dark: RGBA(r: 0, g: 0, b: 0, a: 0.33)))
    }

    private static func ink(_ alpha: Double) -> Color { Color.primary.opacity(alpha) }

    var pressed = false
    @Environment(\.appearsActive) private var appearsActive
    @Environment(\._toolbarPlatterHidden) private var hidden
    var body: some View {
        // `sharedBackgroundVisibility(.hidden)` leaves the item bare.
        if !hidden {
            Capsule().fill(Self.fill(pressed: pressed, active: appearsActive))
                .overlay(Capsule().strokeBorder(Self.ring(active: appearsActive), lineWidth: 0.5))
                .padding(-Self.outset)
        }
    }
}

package struct ToolbarPlatterHiddenKey: EnvironmentKey { package static let defaultValue = false }
extension EnvironmentValues {
    /// A toolbar item drawn without its platter (`sharedBackgroundVisibility(.hidden)`).
    package var _toolbarPlatterHidden: Bool {
        get { self[ToolbarPlatterHiddenKey.self] }
        set { self[ToolbarPlatterHiddenKey.self] = newValue }
    }
}

/// The runtime-owned bar node, laid out over the top of the window.
@MainActor
package final class ToolbarChromeNode: ViewNode {
    package private(set) var content: TypedNode<AnyView>!

    package init(runtime: Runtime, view: AnyView, environment: EnvironmentValues) {
        var environment = environment
        environment._automaticLabelContext = .toolbar
        super.init(parent: runtime.root, runtime: runtime, environment: environment)
        content = AnyView._makeNode(_NodeContext(view: view, parent: self, environment: environment))
    }

    package func update(view: AnyView, environment: EnvironmentValues) {
        var environment = environment
        environment._automaticLabelContext = .toolbar
        self.environment = environment
        content.update(view: view, environment: environment, force: false)
    }

    package func layout(in window: CGSize) {
        let height = Runtime.toolbarHeight + (runtime.activeSearchScopes != nil ? Runtime.toolbarScopeRowHeight : 0)
        frame = CGRect(x: 0, y: 0, width: window.width, height: height)
        for node in content.layoutChildren {
            node.place(at: .zero, anchor: .topLeading, proposal: ProposedViewSize(frame.size), by: self)
        }
    }

    override package func paint(into list: inout DisplayList, context: PaintContext) {
        let bar = context.absoluteRect(frame)
        // The ground: the window colour under a 12 % hairline; a `toolbarBackground` style
        // instead, or nothing at all when hidden.
        let background = runtime.toolbarBackground(for: .windowToolbar)
        let inactive = !environment.platformProfile.isIOS && !environment.appearsActive
        if background.visibility != .hidden {
            if let style = background.style {
                style._fill(Path(bar), in: bar, eoFill: false, environment: environment, scale: context.scale, into: &list)
            } else {
                list.append(.fillRect(bar, environment._windowBackground))
            }
            let hairline = 1 / context.scale
            var lineStart = bar.minX
            if inactive, let edge = runtime.toolbarSidebarEdge {
                // An inactive window's sidebar runs up under the bar in its grey.
                let dark = environment.colorScheme == .dark
                list.append(.fillRect(CGRect(x: bar.minX, y: bar.minY, width: edge, height: bar.height + hairline),
                                      dark ? PlatformMetrics.sidebarInactivePanelColorDark : PlatformMetrics.sidebarInactivePanelColor))
                lineStart = bar.minX + edge
            }
            list.append(.fillRect(CGRect(x: lineStart, y: bar.maxY, width: bar.maxX - lineStart, height: hairline), environment._ink(0.12)))
            // The sidebar's edge runs up through the bar (a half-point line just inside it).
            if let edge = runtime.toolbarSidebarEdge, PlatformMetrics.sidebarDividerThickness > 0 {
                list.append(.fillRect(CGRect(x: bar.minX + edge - 0.5, y: bar.minY, width: 0.5, height: bar.height - hairline), environment._ink(0.1)))
            }
        }
        if runtime.paintsWindowButtons {
            // The window's close, minimise and zoom buttons; an inactive window's are grey rings.
            let active = environment.appearsActive
            let colours: [RGBA] = [RGBA(r: 255, g: 95, b: 87), RGBA(r: 254, g: 188, b: 46), RGBA(r: 40, g: 200, b: 64)]
            let d = Runtime.windowButtonDiameter
            for (i, x) in Runtime.windowButtonCentres.enumerated() {
                let dot = context.absoluteRect(CGRect(x: x - d / 2, y: Runtime.toolbarHeight / 2 - d / 2, width: d, height: d))
                if active {
                    list.append(.fillPath(Path(ellipseIn: dot), colours[i]))
                } else {
                    list.append(.fillPath(Path(ellipseIn: dot), environment._ink(0.06)))
                    list.append(.strokePath(Path(ellipseIn: dot.insetBy(dx: 0.25, dy: 0.25)), style: StrokeStyle(lineWidth: 0.5), environment._ink(0.18)))
                }
            }
        }
        for node in content.layoutChildren {
            node.paint(into: &list, context: context.child(at: node.presentedFrame))
        }
    }

    /// A secondary click on the bar (not on an item) of a customisable toolbar: a menu of every
    /// item to show or hide.
    package func presentCustomizationMenu(at point: CGPoint) -> Bool {
        guard frame.contains(point), interactiveNode(at: point) == nil else { return false }
        let items = runtime.toolbarItems.filter { $0.customizationID != nil && $0.id != nil }
        guard !items.isEmpty else { return false }
        let runtime = self.runtime
        let rows = AnyView(ForEach(Array(items.enumerated()), id: \.offset) { entry in
            let item = entry.element
            Toggle(isOn: Binding(get: { runtime.isToolbarItemVisible(item) }, set: { runtime.setToolbarItem(item.id!, visible: $0, in: item.customizationID!) })) {
                item.view
            }
        })
        runtime.present(kind: .menu, view: AnyView(_MenuContent(content: rows)), environment: environment, anchor: nil, at: point) {}
        return true
    }

    override package var isLayoutNode: Bool { true }
    override package var structuralChildren: [ViewNode] { [content] }
    override package var layoutChildren: [ViewNode] { content.layoutChildren }
    override package var paintedChildren: [ViewNode] { content.layoutChildren }
    override package var nodeDescription: String { "Toolbar" }

    package var interactiveNodes: [ViewNode & _Interactive] {
        content.layoutChildren.flatMap { $0.collectNodes(where: { $0.isInteractiveNode }) }.compactMap { $0 as? (ViewNode & _Interactive) }
    }

    /// The interactive node under a window point, if the point is in the bar.
    package func interactiveNode(at point: CGPoint) -> (ViewNode & _Interactive)? {
        guard frame.contains(point) else { return nil }
        for node in content.layoutChildren.reversed() {
            let local = CGPoint(x: point.x - node.frame.minX, y: point.y - node.frame.minY)
            if let hit = node.hitTest(local, where: { $0.isInteractiveNode }) { return hit as? (ViewNode & _Interactive) }
        }
        return nil
    }
}

extension Runtime {
    /// The unified toolbar's height (macOS 26, measured on a titled window).
    public static let toolbarHeight: CGFloat = 52
    /// The room the window's three buttons take at the bar's leading end: items start at 96
    /// (Docs/elements/Toolbar.md); the buttons are 14 pt across, centred 25.75, 48.75 and 71.75
    /// pt from the window's edge, halfway down the bar.
    static let windowButtonsWidth: CGFloat = 96
    static let windowButtonCentres: [CGFloat] = [25.75, 48.75, 71.75]
    static let windowButtonDiameter: CGFloat = 14
    /// The scope bar's row under it while a search with scopes is active (unmeasured).
    public static let toolbarScopeRowHeight: CGFloat = 30

    package func registerToolbar(_ node: ViewNode, items: [_ToolbarItemData]) {
        if let index = toolbarSources.firstIndex(where: { $0.node === node }) {
            toolbarSources[index].items = items
        } else {
            toolbarSources.append(ToolbarSource(node: node, items: items))
        }
        requestLayout()
    }

    package func unregisterToolbar(_ node: ViewNode) {
        toolbarSources.removeAll { $0.node === node || $0.node == nil }
        requestLayout()
    }

    package func setRemovedToolbarItem(_ node: ViewNode, _ kind: ToolbarDefaultItemKind?) {
        removedToolbarItems.removeAll { $0.node === node || $0.node == nil }
        if let kind { removedToolbarItems.append(ToolbarRemovalSource(node: node, kind: kind)) }
        requestLayout()
    }

    /// Whether a mounted `toolbar(removing:)` takes the default item out.
    package func removesToolbarItem(_ kind: ToolbarDefaultItemKind) -> Bool {
        removedToolbarItems.contains { $0.node?.isMounted == true && $0.kind == kind }
    }

    package func setToolbarVisibility(_ node: ViewNode, _ visibility: Visibility?) {
        toolbarVisibility.removeAll { $0.node === node || $0.node == nil }
        if let visibility { toolbarVisibility.append(ToolbarVisibilitySource(node: node, visibility: visibility)) }
        requestLayout()
    }

    package func setTabBarVisibility(_ node: ViewNode, _ visibility: Visibility?) {
        let had = tabBarVisibility.contains { $0.node === node }
        tabBarVisibility.removeAll { $0.node === node || $0.node == nil }
        if let visibility, visibility != .automatic { tabBarVisibility.append(ToolbarVisibilitySource(node: node, visibility: visibility)) }
        if had || visibility.map({ $0 != .automatic }) == true { requestLayout() }
    }

    /// The items every mounted `toolbar` contributes, in tree order, the customisable ones the
    /// user hid (or that hide by default) left out.
    public var toolbarItems: [_ToolbarItemData] {
        toolbarSources.filter { $0.node?.isMounted == true }.flatMap(\.items).filter { isToolbarItemVisible($0) }
    }

    /// Whether a customisable toolbar shows an item: the user's choice for the session, else
    /// `showsByDefault`; items outside customisable toolbars always show.
    public func isToolbarItemVisible(_ item: _ToolbarItemData) -> Bool {
        guard let toolbarID = item.customizationID, let id = item.id else { return true }
        return toolbarCustomization[toolbarID]?[id] ?? item.showsByDefault
    }

    /// Shows or hides an item of a customisable toolbar (`toolbar(id:)`) for the session.
    public func setToolbarItem(_ id: AnyHashable, visible: Bool, in toolbarID: String) {
        toolbarCustomization[toolbarID, default: [:]][id] = visible
        requestLayout()
    }

    package func setToolbarBackground(_ node: ViewNode, _ modifier: _ToolbarBackgroundModifier?) {
        toolbarBackgrounds.removeAll { $0.node === node || $0.node == nil }
        if let modifier { toolbarBackgrounds.append(ToolbarBackgroundSource(node: node, modifier: modifier)) }
        setNeedsDisplay()
    }

    /// The background a bar takes: the last mounted `toolbarBackground` naming it (or every bar).
    package func toolbarBackground(for bar: ToolbarPlacement) -> (style: AnyShapeStyle?, visibility: Visibility?) {
        var style: AnyShapeStyle?
        var visibility: Visibility?
        for source in toolbarBackgrounds where source.node?.isMounted == true {
            guard source.modifier.bars.contains(where: { $0 == bar || $0 == .automatic }) else { continue }
            if let s = source.modifier.style { style = s }
            if let v = source.modifier.visibility { visibility = v }
        }
        return (style, visibility)
    }

    package func setToolbarRole(_ node: ViewNode, _ role: ToolbarRole?) {
        toolbarRoles.removeAll { $0.node === node || $0.node == nil }
        if let role { toolbarRoles.append(ToolbarRoleSource(node: node, role: role)) }
        requestLayout()
    }

    /// The toolbar's role: the last mounted `toolbarRole`, else automatic.
    package var toolbarRole: ToolbarRole { toolbarRoles.last { $0.node?.isMounted == true }?.role ?? .automatic }

    /// Whether the window holds a navigation split view (its toggle leads the toolbar).
    package var hasSplitView: Bool { !root.descendants(where: { $0 is NavigationSplitViewNode }).isEmpty }

    /// Whether the host should show a toolbar: chrome painting on, items (or a split view's
    /// toggle, or a search field) present, not hidden. An iOS window has no toolbar: items go
    /// to a navigation bar, and the search field to the stack's bottom band.
    package var showsToolbar: Bool {
        paintsWindowChrome && !rootEnvironment.platformProfile.isIOS && (!toolbarItems.isEmpty || searchField != nil || hasSplitView) && !toolbarVisibility.contains { $0.node?.isMounted == true && $0.visibility == .hidden }
    }

    /// The bar's frame while it shows; the content is laid out below it.
    public var toolbarFrame: CGRect? { toolbar.map(\.frame) }

    /// Creates, refreshes or drops the bar for this layout pass.
    package func layoutToolbar(in size: CGSize) {
        guard showsToolbar else {
            toolbar?.unmount()
            toolbar = nil
            return
        }
        var environment = rootEnvironment
        environment.colorScheme = root.environment.colorScheme
        var toggle: (@MainActor () -> Void)?
        if hasSplitView && !removesToolbarItem(.sidebarToggle) { toggle = { [weak self] in _ = self?.toggleSidebar() } }
        // macOS: a split view showing its sidebar splits the bar at the sidebar's edge, the
        // sidebar's own items over it (the window is unified: its columns reach the top).
        var items = toolbarItems
        var sidebarItems: [_ToolbarItemData] = []
        var sidebarWidth: CGFloat?
        if !rootEnvironment.platformProfile.isIOS, let split = root.descendants(where: { $0 is NavigationSplitViewNode }).first as? NavigationSplitViewNode,
           let edge = split.sidebarEdge(in: CGSize(width: size.width, height: max(0, size.height - Runtime.toolbarHeight))) {
            sidebarWidth = edge
            let inSidebar = toolbarSources.filter { $0.node?.isMounted == true && $0.node.map(split.isInSidebar) == true }.flatMap(\.items).filter { isToolbarItemVisible($0) }
            sidebarItems = inSidebar
            items = toolbarSources.filter { $0.node?.isMounted == true && $0.node.map(split.isInSidebar) != true }.flatMap(\.items).filter { isToolbarItemVisible($0) }
        }
        toolbarSidebarEdge = sidebarWidth
        let view = AnyView(_ToolbarBarView(items: items, title: chromeShowsTitle && !removesToolbarItem(.title) ? navigationTitle : nil, search: searchField, scopes: activeSearchScopes, role: toolbarRole, sidebarToggle: toggle,
                                           sidebarWidth: sidebarWidth, sidebarItems: sidebarItems, windowButtonsWidth: paintsWindowButtons ? Self.windowButtonsWidth : 0))
        if let toolbar {
            toolbar.update(view: view, environment: environment)
        } else {
            toolbar = ToolbarChromeNode(runtime: self, view: view, environment: environment)
        }
        toolbar?.layout(in: size)
    }
}

/// One `toolbar` modifier's contribution.
package struct ToolbarSource {
    weak var node: ViewNode?
    var items: [_ToolbarItemData]
}

package struct ToolbarBackgroundSource {
    weak var node: ViewNode?
    var modifier: _ToolbarBackgroundModifier
}

package struct ToolbarRoleSource {
    weak var node: ViewNode?
    var role: ToolbarRole
}

package struct ToolbarRemovalSource {
    weak var node: ViewNode?
    var kind: ToolbarDefaultItemKind
}

package struct ToolbarVisibilitySource {
    weak var node: ViewNode?
    var visibility: Visibility
}

/// The toolbar's search field: a magnifier and a plain text field in a 36 pt capsule; tokens
/// precede the text as small grey tags (approximate: the toolbar is not capturable). The
/// field's focus is the search's presentation.
struct _SearchFieldView: View {
    let source: SearchSource
    let presented: Bool
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
            if let tokens = source.tokens, tokens.count() > 0 {
                HStack(spacing: 3) {
                    ForEach(Array(tokens.views().enumerated()), id: \.offset) { entry in
                        entry.element
                            .font(.system(size: 12))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .frame(height: 18)
                            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color(PlatformMetrics.searchTokenFill)))
                    }
                }
            }
            TextField(source.prompt ?? StringCatalogs.systemWord("Search"), text: source.text).textFieldStyle(.plain).font(.system(size: 13)).focused($focused)
        }
        .padding(.horizontal, 10)
        .frame(minWidth: 120, maxWidth: 325, minHeight: 36, maxHeight: 36)
        .background(_ToolbarPlatter())
        .layoutPriority(1)
        .onChange(of: focused) { _, now in
            if now != presented { source.setPresented(now) }
        }
        .onChange(of: presented, initial: true) { _, now in
            if focused != now { focused = now }
        }
    }
}

/// The scope bar under the macOS toolbar while the search is active (approximate, unmeasured:
/// the toolbar is not capturable): a centred segmented control in a 30 pt row.
struct _ToolbarScopeRowView: View {
    let scopes: SearchScopeSource

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            _SearchScopePicker(scopes: scopes).fixedSize()
            Spacer(minLength: 0)
        }
        .frame(height: Runtime.toolbarScopeRowHeight)
    }
}

/// The items of an iOS navigation bar (ios/sheet/nav, iOS 27): the leading group at the bar's
/// leading inset, the trailing group at its trailing one, principal items centred, each
/// button a glass pill (`_IOSBarButtonStyle`).
struct _IOSBarItemsView: View {
    let items: [_ToolbarItemData]
    /// The trailing end an iPad's search field takes, the gap before it included.
    var searchWidth: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var inset: CGFloat {
        horizontalSizeClass == .regular ? PlatformMetrics.navigationBarRegularItemInset : PlatformMetrics.navigationBarItemInset
    }

    private func item(_ data: _ToolbarItemData, sharedGlass: Bool = false, outerGlass: Bool = false) -> some View {
        data.view
            .environment(\._iOSBarItem, true)
            .environment(\._iOSBarSharedGlass, sharedGlass)
            .environment(\._iOSBarOuterGlass, outerGlass)
            .buttonStyle(_IOSBarButtonStyle(confirmation: data.placement.isProminentOnIOS))
            .font(.body)
            .imageScale(PlatformMetrics.navigationBarImageScale)
            .fixedSize(horizontal: true, vertical: false)
            .modifier(_ToolbarItemEnvironment(captured: data.environment))
    }

    /// The items of one placement group, in runs: neighbouring plain items share one glass
    /// capsule (iOS 27: three icon items about 55 apart in a 159 pt capsule), a prominent item
    /// keeps its own, and a `ToolbarSpacer` between two items splits the run (the gap between
    /// the two capsules is the bar's pill spacing, unmeasured).
    private func runs(_ group: ToolbarItemPlacement.Group) -> [[_ToolbarItemData]] {
        var result: [[_ToolbarItemData]] = []
        var previousShares = false
        for data in items where data.placement.iOSGroup == group {
            let shares = !data.placement.isProminentOnIOS && !data.isGroup
            if shares, previousShares, !data.followsSpacer { result[result.count - 1].append(data) } else { result.append([data]) }
            previousShares = shares
        }
        return result
    }

    private func pills(_ group: ToolbarItemPlacement.Group) -> some View {
        let pills = Array(runs(group).enumerated())
        return ForEach(pills, id: \.offset) { entry in
            pill(entry.element).padding(.trailing, entry.offset < pills.count - 1 ? PlatformMetrics.navigationBarPillSpacing - PlatformMetrics.navigationBarItemSpacing : 0)
        }
    }

    @ViewBuilder private func pill(_ run: [_ToolbarItemData]) -> some View {
        if run.count == 1, run[0].isGroup, !run[0].placement.isProminentOnIOS {
            // A `ToolbarItemGroup`'s plain items share one capsule too (iOS 27: a search
            // button and a "…" menu in one group sit in a single glass pill).
            HStack(spacing: PlatformMetrics.navigationBarSharedItemSpacing) { item(run[0], sharedGlass: true) }
                .modifier(_IOSBarSharedCapsule())
        } else if run.count == 1 {
            // The capsule goes around the item as the bar gets it: a frame outside the button
            // widens it (iPadOS and iOS 27: a "…" menu framed 44 wide in a 53 pt capsule).
            item(run[0], outerGlass: true)
                .frame(height: PlatformMetrics.navigationBarItemHeight)
                .backgroundPreferenceValue(_IOSBarOuterGlassKey.self) { glass in
                    if let glass { _IOSBarGlass(prominent: false, isPressed: glass.isPressed).opacity(glass.opacity) }
                }
        } else {
            HStack(spacing: PlatformMetrics.navigationBarSharedItemSpacing) {
                ForEach(Array(run.enumerated()), id: \.offset) { item($0.element, sharedGlass: true) }
            }
            .modifier(_IOSBarSharedCapsule())
        }
    }

    /// A group's pills, marked so the bar's inline title can keep clear of them.
    @ViewBuilder private func group(_ group: ToolbarItemPlacement.Group) -> some View {
        if !runs(group).isEmpty {
            HStack(spacing: PlatformMetrics.navigationBarItemSpacing) { pills(group) }
                .modifier(_IOSBarGroupMarker(group: group))
        }
    }

    var body: some View {
        HStack(spacing: PlatformMetrics.navigationBarItemSpacing) {
            group(.leading)
            Spacer(minLength: PlatformMetrics.navigationBarItemSpacing)
            pills(.principal)
            Spacer(minLength: PlatformMetrics.navigationBarItemSpacing)
            group(.trailing)
        }
        // Items centre on the pill row whatever their own height: an item that asks for a
        // taller frame (a 44 pt hit target) overflows it evenly and its pill stays in line.
        .frame(height: PlatformMetrics.navigationBarItemHeight)
        .padding(.leading, inset)
        .padding(.trailing, inset + searchWidth)
        .padding(.top, PlatformMetrics.navigationBarItemTop)
        .frame(maxHeight: .infinity, alignment: .top)
        .font(.body)
    }
}

/// An iOS 26 navigation bar button: the label in the body size (semibold for a confirmation
/// action) in a 36 pt capsule of glass (approximate: a faint rim and a soft shadow over the
/// bar, the interior a touch lighter than what is behind it), pressed darker.
struct _IOSBarButtonStyle: ButtonStyle {
    /// A confirmation action's button: filled with the tint around a `Label`, plain glass around a
    /// title, semibold, or a bare `Image` (iOS 27 Simulator; ios/sheet/nav's "Add"). The confirm
    /// role fills it whatever it shows.
    let confirmation: Bool
    func makeBody(configuration: Configuration) -> some View {
        let isIcon = configuration._labelIsIcon
        configuration.label.modifier(_IOSBarPill(prominentWhenEnabled: configuration.role == .confirm || (confirmation && configuration._labelIsLabel),
                                                 emphasized: confirmation, isPressed: configuration.isPressed, iconOnly: isIcon, titled: configuration._labelIsText))
    }
}

/// The one capsule around bar items that share it: as tall as any other, whatever its items ask
/// for (iPadOS 27: two items framed 44 × 44 in a capsule 45 tall).
struct _IOSBarSharedCapsule: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, PlatformMetrics.navigationBarSharedInset)
            .frame(height: PlatformMetrics.navigationBarItemHeight)
            .background(_IOSBarGlass(prominent: false, isPressed: false))
    }
}

/// The title of a `Label` in a bar item whose label shows as a symbol by itself: a style set on it
/// (`.labelStyle(.titleOnly)`) shows the title, which takes a title's room in the capsule.
struct _IOSBarShownTitle: ViewModifier {
    @Environment(\._iOSBarPadsShownTitles) private var pads

    func body(content: Content) -> some View {
        content.padding(.horizontal, pads ? PlatformMetrics.navigationBarItemPadding : 0)
    }
}

package struct IOSBarPadsShownTitlesKey: EnvironmentKey { package static let defaultValue = false }
extension EnvironmentValues {
    /// Inside an iOS bar item's label that is a symbol unless it shows a title of its own.
    package var _iOSBarPadsShownTitles: Bool {
        get { self[IOSBarPadsShownTitlesKey.self] }
        set { self[IOSBarPadsShownTitlesKey.self] = newValue }
    }
}

/// How the glass drawn around a bar item looks, told by the button or menu inside it.
struct _IOSBarOuterGlassKey: PreferenceKey {
    struct Glass: Equatable { var opacity: Double; var isPressed: Bool }
    static var defaultValue: Glass? { nil }
    static func reduce(value: inout Glass?, nextValue: () -> Glass?) { value = value ?? nextValue() }
}

/// The glass pill of an iOS 26 bar item: buttons (through `_IOSBarButtonStyle`) and menus wear it.
struct _IOSBarPill: ViewModifier {
    /// A confirmation action: tinted glass while enabled; disabled, it is a plain item (iOS 27).
    let prominentWhenEnabled: Bool
    private var prominent: Bool { prominentWhenEnabled && isEnabled }
    /// A confirmation action's title is semibold on plain glass too; a symbol keeps its weight
    /// in either (iOS 27 Simulator: a checkmark on the tint).
    var emphasized = false
    var isPressed = false
    var iconOnly = false
    /// The label is a title; one built of several views sits closer to the capsule's ends.
    var titled = true
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\._tint) private var tint
    @Environment(\._iOSBarOuterGlass) private var outerGlass

    private var opacity: Double { isPressed ? 0.7 : isEnabled ? 1 : PlatformMetrics.disabledBarItemOpacity }

    func body(content: Content) -> some View {
        glass(content
            .fontWeight(!iconOnly && (prominent || (emphasized && isEnabled)) ? .semibold : nil)
            // Bar items are drawn in the label colour; a confirmation action is prominent glass on iOS 26: white on the tint.
            // A disabled item dims its label like other controls and fades the whole pill
            // (iOS 27: the label about 11% black over white).
            .foregroundStyle(prominent ? AnyShapeStyle(Color.white)
                             : !isEnabled ? AnyShapeStyle(Color.primary.opacity(isSystemEditButton ? PlatformMetrics.disabledEditButtonLabelOpacity : PlatformMetrics.disabledBarItemLabelOpacity))
                             // An explicit `tint` colours the item (iOS 27 captures of a tinted app); otherwise the label colour.
                             : tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.primary))
            .modifier(_IOSBarItemPadding(iconOnly: iconOnly, titled: titled, shared: sharedGlass))
            .frame(minWidth: PlatformMetrics.navigationBarItemHeight, minHeight: PlatformMetrics.navigationBarItemHeight, maxHeight: PlatformMetrics.navigationBarItemHeight))
        // The glass reaches `navigationBarGlassOutset` past the item's frame (iOS 27: a 36 pt
        // item in a 44 pt capsule, ios/search/empty-list).
        .opacity(opacity)
        .preference(key: _IOSBarOuterGlassKey.self, value: outerGlass && !prominent ? .init(opacity: opacity, isPressed: isPressed) : nil)
    }

    @Environment(\._iOSBarSharedGlass) private var sharedGlass
    @Environment(\._isSystemEditButton) private var isSystemEditButton

    @ViewBuilder private func glass(_ content: some View) -> some View {
        if sharedGlass || (outerGlass && !prominent) { content } else { content.background(_IOSBarGlass(prominent: prominent, isPressed: isPressed)) }
    }
}

/// The sides of a bar item's label inside its capsule (iOS 27): 12 pt for a title, 6 for a label
/// built of several views (a title and a chevron, 95 wide in a 103 pt capsule) or a link's. A
/// symbol alone has none, unless a style of its own shows its title (26 and 28 pt symbols fill the same 44 pt circle as a plus); beside
/// another in one capsule it has 7.5, less when it is framed wider than 28: a frame of 44 takes 43.
struct _IOSBarItemPadding: ViewModifier {
    let iconOnly: Bool
    let titled: Bool
    let shared: Bool

    func body(content: Content) -> some View {
        if iconOnly, shared {
            _SymbolSides { content.environment(\._iOSBarPadsShownTitles, true) }
        } else if iconOnly {
            content.environment(\._iOSBarPadsShownTitles, true)
        } else {
            content.padding(.horizontal, (titled ? PlatformMetrics.navigationBarItemPadding : PlatformMetrics.navigationBarViewPadding)
                + (shared ? PlatformMetrics.navigationBarSharedTitlePadding : 0))
        }
    }

    struct _SymbolSides: Layout {
        private func side(_ width: CGFloat) -> CGFloat { min(PlatformMetrics.navigationBarSharedIconPadding, max(-0.5, (43 - width) / 2)) }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let size = subviews.first?.sizeThatFits(proposal) ?? .zero
            return CGSize(width: size.width + 2 * side(size.width), height: size.height)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: proposal)
        }
    }
}

/// The glass capsule behind iOS bar items, reaching `navigationBarGlassOutset` past the frame.
struct _IOSBarGlass: View {
    let prominent: Bool
    let isPressed: Bool
    var outset = PlatformMetrics.navigationBarGlassOutset
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._tint) private var tint

    /// The back button's glass.
    private var plain: Color {
        let fill = colorScheme == .dark ? PlatformMetrics.navigationBackFillDark : PlatformMetrics.navigationBackFill
        return Color(.sRGB, red: fill.red, green: fill.green, blue: fill.blue, opacity: fill.alpha * (!isPressed ? 1 : colorScheme == .dark ? 1.5 : 2.0 / 3))
    }

    var body: some View {
        Capsule()
            .fill(prominent ? AnyShapeStyle((tint ?? Color.accentColor).opacity(isPressed ? 0.7 : 1))
                            : AnyShapeStyle(plain))
            .shadow(color: Color(.sRGB, white: 0, opacity: PlatformMetrics.navigationBarGlassShadowAlpha), radius: PlatformMetrics.navigationBarGlassShadowRadius, y: PlatformMetrics.navigationBarGlassShadowOffset)
            .overlay {
                if colorScheme != .dark, PlatformMetrics.navigationBarGlassHighlight > 0 {
                    // Fainter over a coloured fill (17e: 171 on 147).
                    let white = Color(.sRGB, white: 1, opacity: PlatformMetrics.navigationBarGlassHighlight * (prominent ? 0.25 : 1)), clear = Color(.sRGB, white: 1, opacity: 0)
                    Capsule().strokeBorder(LinearGradient(stops: [.init(color: white, location: 0), .init(color: clear, location: 0.35), .init(color: clear, location: 0.65), .init(color: white, location: 1)],
                                                          startPoint: .top, endPoint: .bottom), lineWidth: 2.0 / 3)
                }
            }
            .overlay(_IOSGlassRim(alpha: PlatformMetrics.navigationBarGlassRimAlpha, side: PlatformMetrics.navigationBarGlassRimSideAlpha, isOutside: true))
            .padding(-outset)
    }
}

/// The hairline rim of an iOS glass capsule: `alpha` black along its top and bottom, darker
/// (`glassRimSideAlpha`) where its ends turn vertical (iOS 27: bar pills, the search field
/// and the tab capsule read about a quarter black at their sides, a tenth on top).
struct _IOSGlassRim: View {
    let alpha: Double
    var side = PlatformMetrics.glassRimSideAlpha
    /// Light glass has it around its edge rather than inside.
    var isOutside = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let side = max(alpha, side)
        if colorScheme == .dark || side == alpha {
            Capsule().strokeBorder(Color(.sRGB, white: colorScheme == .dark ? 1 : 0, opacity: alpha), lineWidth: 0.5)
        } else {
            // The path is widened rather than the frame, which would snap to whole pixels.
            _Edge(outset: isOutside ? 0.25 : -0.25)
                .stroke(LinearGradient(stops: [.init(color: Color(.sRGB, white: 0, opacity: alpha), location: 0),
                                               .init(color: Color(.sRGB, white: 0, opacity: side), location: 0.5),
                                               .init(color: Color(.sRGB, white: 0, opacity: alpha), location: 1)],
                                       startPoint: .top, endPoint: .bottom), lineWidth: 0.5)
        }
    }

    private struct _Edge: Shape {
        let outset: CGFloat
        func path(in rect: CGRect) -> Path { Capsule().path(in: rect.insetBy(dx: -outset, dy: -outset)) }
    }
}

package struct IOSBarSharedGlassKey: EnvironmentKey {
    package static let defaultValue = false
}
extension EnvironmentValues {
    /// Inside a run of iOS bar items that share one glass capsule: the items draw none.
    package var _iOSBarSharedGlass: Bool {
        get { self[IOSBarSharedGlassKey.self] }
        set { self[IOSBarSharedGlassKey.self] = newValue }
    }
}

package struct IOSBarOuterGlassKey: EnvironmentKey { package static let defaultValue = false }
extension EnvironmentValues {
    /// Inside an iOS bar item whose capsule the bar draws around the whole item.
    package var _iOSBarOuterGlass: Bool {
        get { self[IOSBarOuterGlassKey.self] }
        set { self[IOSBarOuterGlassKey.self] = newValue }
    }
}

/// An iOS screen's bottom toolbar (`ToolbarItem(placement: .bottomBar)`): the items in a row
/// across the bottom of the navigation stack, each in the bar's glass pills; an item that
/// spaces itself (`HStack { Spacer(); Button }`) takes the row's free width. Unmeasured: the
/// row sits where the search field rests (ios/search), 20 pt in from the window's sides.
struct _IOSBottomBarItemsView: View {
    let items: [_ToolbarItemData]

    var body: some View {
        HStack(spacing: PlatformMetrics.navigationBarItemSpacing) {
            ForEach(Array(items.enumerated()), id: \.offset) { entry in
                entry.element.view
                    .buttonStyle(_IOSBarButtonStyle(confirmation: entry.element.placement.isProminentOnIOS))
                    .font(.body)
                    .modifier(_ToolbarItemEnvironment(captured: entry.element.environment))
            }
        }
    }
}

/// Marks the leading or trailing pills of an iOS bar, so the inline title reads their frames.
struct _IOSBarGroupMarker: ViewModifier {
    typealias Body = Never
    let group: ToolbarItemPlacement.Group

    @MainActor static func _makeNode<Content: View>(_ context: _NodeContext<ModifiedContent<Content, Self>>) -> TypedNode<ModifiedContent<Content, Self>> {
        IOSBarGroupNode(context)
    }
}

@MainActor
final class IOSBarGroupNode<Content: View>: UnaryLayoutModifierNode<Content, _IOSBarGroupMarker>, _IOSBarGroupMarking {
    var barGroup: ToolbarItemPlacement.Group { modifier.group }
    override var nodeDescription: String { "IOSBarGroup" }
}

@MainActor protocol _IOSBarGroupMarking: AnyObject {
    var barGroup: ToolbarItemPlacement.Group { get }
}
