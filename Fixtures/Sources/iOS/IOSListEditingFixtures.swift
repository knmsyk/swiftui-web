// iOS list editing (`ios/list/editing`): a list in edit mode shows delete circles and reorder
// grips on the rows whose `ForEach` has `onDelete` and `onMove`, and nothing on the others;
// rendered on the iPhone SE simulator (decision 0015) and reproduced by the runtime's iOS
// profile (Docs/elements/List.md, Docs/elements/iOS.md).
import SwiftUI
import FixtureKit

@Observable
public final class IOSEditingModel {
    public var items = ["Apple", "Banana", "Cherry"]
    public init() {}
}

public enum IOSListEditingFixtures {
    /// Edit mode: deletable and movable rows, then deletable-only rows, then plain rows.
    public static let editing = Fixture(
        "ios/list/editing", size: CGSize(width: 320, height: 420),
        model: { IOSEditingModel() },
        steps: []
    ) { model in
        List {
            Section("Editable") {
                ForEach(model.items, id: \.self) { item in
                    Text(item).probe(item.lowercased())
                }
                .onDelete { model.items.remove(atOffsets: $0) }
                .onMove { model.items.move(fromOffsets: $0, toOffset: $1) }
            }
            Section("Deletable") {
                ForEach(["Date"], id: \.self) { item in
                    Text(item).probe("date")
                }
                .onDelete { _ in }
            }
            Section("Fixed") {
                Text("Detail").probe("fixed")
            }
        }
        .fixtureEditModeActive()
        .probe("list")
    }.platform(.iOS)

    /// The same rows under an English and a Japanese locale: plain text, Japanese text, labels
    /// with an icon, a navigation link and a text field. Their heights show whether the
    /// locale or the script changes a row's line height.
    @MainActor static func localeRows(_ identifier: String) -> some View {
        NavigationStack {
            List {
                Section {
                    Text("Apple").probe("latin")
                    Text("日本語の行").probe("japanese")
                    Label("Files", systemImage: "doc").probe("labelLatin")
                    Label("書類の設定", systemImage: "doc").probe("labelJapanese")
                    NavigationLink(value: 1) { Label("書類の設定", systemImage: "number") }.probe("link")
                    TextField("名前", text: .constant("山田")).probe("field")
                    TextField("Name", text: .constant("Smith")).probe("fieldLatin")
                }
                Section {
                    Text("Two lines of Japanese text: 長い説明の文章がここで折り返されて二行になります。").probe("wrapped")
                }
            }
            .probe("list")
            .navigationTitle("Rows")
        }
        .environment(\.locale, Locale(identifier: identifier))
    }

    public static let rowsEnglish = Fixture("ios/list/rows-en", size: CGSize(width: 320, height: 640)) {
        localeRows("en_US")
    }.platform(.iOS)

    public static let rowsJapanese = Fixture("ios/list/rows-ja", size: CGSize(width: 320, height: 640)) {
        localeRows("ja_JP")
    }.platform(.iOS)

    /// Rows that hold controls: a switch row, a borderless button beside a switch (the button's
    /// label fills the row), a borderless button alone, a plain button row and a text with a
    /// switch. Their spacing shows whether a borderless button makes its row taller.
    public static let controlRows = Fixture("ios/list/control-rows", size: CGSize(width: 390, height: 640)) {
        NavigationStack {
            List {
                Section {
                    Toggle("Automatic", isOn: .constant(false)).probe("toggleRow")
                    HStack(spacing: 16) {
                        Button {} label: {
                            Text("6:00").frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless).probe("timeButton")
                        Toggle(isOn: .constant(true)) { Text("6:00") }.labelsHidden().probe("timeToggle")
                    }
                    .probe("timeRow")
                    HStack {
                        Button("Plain") {}.buttonStyle(.borderless).probe("borderlessButton")
                        Spacer()
                    }
                    .probe("borderlessRow")
                    Button("Add") {}.probe("addRow")
                    HStack {
                        Text("Label").probe("label")
                        Spacer()
                        Toggle("Label", isOn: .constant(true)).labelsHidden().probe("labelToggle")
                    }
                    .probe("labelRow")
                }
            }
            .probe("list")
            .navigationTitle("Controls")
        }
    }.platform(.iOS)

    /// ContentUnavailableView icons of other shapes than a tray: the icon's frame at the view's
    /// symbol size.
    public static let unavailableIcons = Fixture("ios/unavailable/icons", size: CGSize(width: 390, height: 900)) {
        VStack(spacing: 0) {
            ForEach(["clock.arrow.circlepath", "magnifyingglass", "exclamationmark.triangle"], id: \.self) { name in
                ContentUnavailableView {
                    Label { Text("No Saved Items") } icon: { Image(systemName: name).probe(name) }
                } description: {
                    Text("Items you save will stay available here for later reading.")
                }
                .frame(height: 300).probe("view-" + name)
            }
        }
    }.platform(.iOS)

    public static let all: [Fixture] = [editing, rowsEnglish, rowsJapanese, controlRows, unavailableIcons]
}
