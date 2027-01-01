import SwiftData
import SwiftUI

/// 一覧の画面から、カテゴリの設定だけを開く
struct GenresSheet: View {
    let kind: Kind
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            GenresScreen(kind: kind)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                    }
                }
        }
        .tint(Color.primary)
    }
}

struct GenresScreen: View {
    let kind: Kind

    @Environment(\.modelContext) private var context
    @Query private var genres: [Genre]
    @State private var mode = EditMode.inactive
    @State private var editing: Genre?
    @State private var isAdding = false

    init(kind: Kind) {
        self.kind = kind
        let raw = kind.rawValue
        _genres = Query(filter: #Predicate<Genre> { $0.kindRaw == raw }, sort: \.order)
    }

    var body: some View {
        List {
            Section {
                ForEach(genres) { genre in
                    Button { editing = genre } label: {
                        Label {
                            Text(genre.name).foregroundStyle(Color.primary)
                        } icon: {
                            QIcon(name: genre.icon, style: .duotone, size: 24).foregroundStyle(genre.tint.color)
                        }
                    }
                }
                .onMove(perform: move)
                .onDelete(perform: delete)
            }
        }
        .environment(\.editMode, $mode)
        .tint(Color.brand)
        .navigationTitle("\(kind.title)のカテゴリ")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { withAnimation { mode = mode.isEditing ? .inactive : .active } } label: {
                    mode.isEditing ? Label("編集を終える", image: "q-check") : Label("編集", image: "q-edit")
                }
                Button { isAdding = true } label: { Label("カテゴリを追加", image: "q-plus") }
            }
        }
        .sheet(item: $editing) { GenreEditor(kind: kind, genre: $0, order: $0.order) }
        .sheet(isPresented: $isAdding) { GenreEditor(kind: kind, genre: nil, order: (genres.last?.order ?? -1) + 1) }
    }

    private func move(from: IndexSet, to: Int) {
        var list = genres
        list.move(fromOffsets: from, toOffset: to)
        for (order, genre) in list.enumerated() { genre.order = order }
        try? context.save()
    }

    private func delete(_ offsets: IndexSet) {
        offsets.map { genres[$0] }.forEach(context.delete)
        try? context.save()
    }
}

struct GenreEditor: View {
    let kind: Kind
    let genre: Genre?
    let order: Int

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var icon: String
    @State private var tint: Tint
    @State private var search = ""
    @FocusState private var isSearching: Bool

    init(kind: Kind, genre: Genre?, order: Int) {
        self.kind = kind
        self.genre = genre
        self.order = order
        _name = State(initialValue: genre?.name ?? "")
        _icon = State(initialValue: genre?.icon ?? "star")
        _tint = State(initialValue: genre?.tint ?? .brand)
    }

    private var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
            Form {
                Section("名前") { TextField("カテゴリの名前", text: $name) }
                Section("色") { TintGrid(selection: $tint) }
                Section("アイコン") {
                    HStack(spacing: 10) {
                        QIcon(name: "search", size: 20).foregroundStyle(.secondary)
                        TextField("アイコンを検索", text: $search)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                            .focused($isSearching)
                        if !search.isEmpty {
                            Button { search = "" } label: {
                                QIcon(name: "close", size: 18).foregroundStyle(.secondary).frame(width: 32, height: 32).contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("入力を消す")
                        }
                    }
                    .id("search")
                    let icons = IconCatalog.search(search)
                    if icons.isEmpty {
                        Text("見つかりませんでした").foregroundStyle(.secondary)
                    } else {
                        IconGrid(icons: icons, style: .duotone, tint: tint, selection: $icon)
                            .accessibilityElement(children: .contain)
                            // 候補が減っても、検索の欄がキーボードの下へずれないようにする
                            .frame(minHeight: search.isEmpty ? nil : 320, alignment: .top)
                            .listRowSeparator(.hidden, edges: .bottom)
                    }
                }
            }
            .onChange(of: isSearching) {
                guard isSearching else { return }
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    withAnimation { scroll.scrollTo("search", anchor: .top) }
                }
            }
            }
            .tint(Color.brand)
            .navigationTitle(genre == nil ? "追加" : "編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ConfirmButton(title: "保存", action: save)
                        .disabled(cleanName.isEmpty)
                }
            }
        }
        .tint(Color.primary)
    }

    private func save() {
        if let genre {
            genre.name = cleanName
            genre.icon = icon
            genre.tintRaw = tint.rawValue
        } else {
            context.insert(Genre(kind: kind, name: cleanName, icon: icon, tint: tint, order: order))
        }
        try? context.save()
        dismiss()
    }
}

struct IconGrid: View {
    let icons: [String]
    let style: QIcon.Style
    let tint: Tint
    @Binding var selection: String

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 8)], spacing: 8) {
            ForEach(icons, id: \.self) { icon in
                Button { selection = icon } label: {
                    QIcon(name: icon, style: style, size: 26)
                        .foregroundStyle(selection == icon ? tint.color : Color.secondary)
                        .frame(width: 48, height: 48)
                        .background(tint.color.opacity(selection == icon ? 0.2 : 0), in: .rect(cornerRadius: 12))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(IconCatalog.names[icon] ?? icon)
                .accessibilityAddTraits(selection == icon ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

struct TintGrid: View {
    @Binding var selection: Tint

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 8)], spacing: 8) {
            ForEach(Tint.allCases) { tint in
                Button { selection = tint } label: {
                    Circle()
                        .fill(tint.color)
                        .frame(width: 32, height: 32)
                        .padding(5)
                        .overlay { Circle().strokeBorder(tint.color, lineWidth: selection == tint ? 2.5 : 0) }
                        .frame(width: 48, height: 48)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tint.label)
                .accessibilityAddTraits(selection == tint ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}
