import SwiftData
import SwiftUI

struct GenresScreen: View {
    let kind: Kind

    @Environment(\.modelContext) private var context
    @Query private var genres: [Genre]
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
            } footer: {
                Text("ジャンルを削除しても中身は消えず、「その他」に移ります。")
            }
        }
        .navigationTitle("\(kind.title)のジャンル")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                EditButton()
                Button { isAdding = true } label: { Label("ジャンルを追加", image: "q-plus") }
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
            Form {
                Section("名前") { TextField("ジャンルの名前", text: $name) }
                Section("色") { TintGrid(selection: $tint) }
                Section("アイコン") { IconGrid(icons: GenreIcons.all, style: .duotone, tint: tint, selection: $icon) }
            }
            .navigationTitle(genre == nil ? "ジャンルを追加" : "ジャンルを編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("保存", image: "q-check") }
                        .buttonStyle(.glassProminent)
                        .tint(Color.brandFill)
                        .disabled(cleanName.isEmpty)
                }
            }
        }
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
                .accessibilityLabel(icon)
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
