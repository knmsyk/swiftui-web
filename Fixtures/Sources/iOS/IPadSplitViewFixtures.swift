// iPad split view fixtures (`ipad/splitview/`): a two-column `NavigationSplitView` filling an
// iPad's screen (820 × 1180, the iPad A16 in portrait on iPadOS 27), captured as the whole
// window. They are measured on the iPad simulator only (`gen-goldens-sim.sh ios ipad/`); the
// runtime lays them out as that iPad: regular size classes, 2x, its status band as the safe area.
import SwiftUI
import FixtureKit

public enum IPadSplitViewFixtures {
    static let pad = CGSize(width: 820, height: 1180)

    /// A sidebar list in two titled sections, a selected row, a title over the sidebar, and a
    /// plain detail.
    public static let basic = Fixture("ipad/splitview/basic", size: pad) {
        NavigationSplitView {
            List(selection: .constant(1)) {
                Section("Browse") {
                    Label("Inbox", systemImage: "tray").tag(0).probe("row0")
                    Label("Today", systemImage: "sun.max").tag(1).probe("row1")
                    Label("Starred", systemImage: "star").tag(2).probe("row2")
                }
                .probe("section0")
                Section("Manage") {
                    Label("Settings", systemImage: "gear").tag(3).probe("row3")
                }
            }
            .navigationTitle("Library")
            .probe("sidebar")
        } detail: {
            Text("Detail").probe("detail")
        }
        .probe("split")
    }.platform(.iOS).capturesWindow()

    /// The detail holding a navigation stack: an inline title, a trailing toolbar button, and
    /// scrolling content with a heading.
    public static let detailStack = Fixture("ipad/splitview/detail-stack", size: pad) {
        NavigationSplitView {
            List {
                Text("Apple").probe("row0")
                Text("Banana").probe("row1")
            }
            .probe("sidebar")
        } detail: {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Today").font(.title2.bold()).probe("heading")
                        Text("First paragraph").probe("body")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                }
                .navigationTitle("Inbox")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add", systemImage: "plus") {}.probe("add")
                    }
                }
                .probe("scroll")
            }
            .probe("detail")
        }
        .probe("split")
    }.platform(.iOS).capturesWindow()

    /// A plain sidebar (no title, one section) beside a large-title detail stack.
    public static let largeTitle = Fixture("ipad/splitview/large-title", size: pad) {
        NavigationSplitView {
            List {
                Text("Apple").probe("row0")
                Text("Banana").probe("row1")
            }
            .probe("sidebar")
        } detail: {
            NavigationStack {
                List {
                    Text("Row").probe("detailRow")
                }
                .navigationTitle("Fruit")
                .probe("detailList")
            }
            .probe("detail")
        }
        .probe("split")
    }.platform(.iOS).capturesWindow()

    public static let all: [Fixture] = [basic, detailStack, largeTitle]
}
