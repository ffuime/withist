import SwiftData
import SwiftUI

/// 追加と編集
struct EditorSheet: View {
    let kind: Kind
    let item: Item?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var genres: [Genre]

    @State private var title: String
    @State private var memo: String
    @State private var genre: Genre?
    @State private var placeID: String?
    @State private var placeName: String?
    @State private var hasDate: Bool
    @State private var date: Date
    @FocusState private var isTitleFocused: Bool

    init(kind: Kind, item: Item?, genre: Genre?) {
        self.kind = kind
        self.item = item
        let raw = kind.rawValue
        _genres = Query(filter: #Predicate<Genre> { $0.kindRaw == raw }, sort: \.order)
        _title = State(initialValue: item?.title ?? "")
        _memo = State(initialValue: item?.memo ?? "")
        _genre = State(initialValue: item == nil ? genre : item?.genre)
        _placeID = State(initialValue: item?.placeID)
        _hasDate = State(initialValue: item?.date != nil)
        _date = State(initialValue: item?.date ?? Date())
    }

    private var cleanTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(kind == .wish ? "行きたい場所・やりたいこと" : "大切なこと", text: $title)
                        .font(.headline)
                        .focused($isTitleFocused)
                        .submitLabel(.done)
                    TextField("メモ", text: $memo, axis: .vertical)
                        .lineLimit(3...10)
                }

                Section("ジャンル") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                        ForEach(genres) { g in
                            genreCell(g.name, icon: g.icon, tint: g.tint, isOn: genre?.id == g.id) { genre = g }
                        }
                        genreCell("その他", icon: "shapes", tint: .gray, isOn: genre == nil) { genre = nil }
                    }
                    .padding(.vertical, 4)
                }

                if kind == .precious {
                    Section {
                        Toggle("日付", isOn: $hasDate.animation())
                        if hasDate {
                            DatePicker("日付", selection: $date, displayedComponents: .date)
                        }
                    }
                }

                Section {
                    NavigationLink {
                        PlaceSearchScreen(query: cleanTitle) { place in
                            placeID = place.id
                            placeName = place.name
                            if cleanTitle.isEmpty { title = place.name }
                        }
                    } label: {
                        Label {
                            Text(placeID == nil ? "場所を紐付ける" : placeName ?? "場所を紐付け済み")
                        } icon: {
                            QIcon(name: "map-pin", style: placeID == nil ? .outline : .fill, size: 22)
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    if placeID != nil {
                        Button("場所を外す", role: .destructive) {
                            withAnimation {
                                placeID = nil
                                placeName = nil
                            }
                        }
                    }
                } footer: {
                    Text("場所を紐付けると、その場所の写真が表示されます。")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(item == nil ? "\(kind.title)を追加" : "編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("保存", image: "q-check") }
                        .buttonStyle(.glassProminent)
                        .tint(Color.brandFill)
                        .disabled(cleanTitle.isEmpty)
                }
            }
            .onAppear { if item == nil, title.isEmpty { isTitleFocused = true } }
        }
        .interactiveDismissDisabled(hasChanges)
    }

    private var hasChanges: Bool {
        guard let item else { return !cleanTitle.isEmpty || !memo.isEmpty }
        return title != item.title || memo != item.memo || genre?.id != item.genre?.id || placeID != item.placeID
            || (hasDate ? date : nil) != item.date
    }

    private func genreCell(_ name: String, icon: String, tint: Tint, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                QIcon(name: icon, style: .duotone, size: 26).foregroundStyle(tint.color)
                Text(name)
                    .font(.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(tint.color.opacity(isOn ? 0.2 : 0.06), in: .rect(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14).strokeBorder(tint.color, lineWidth: isOn ? 2 : 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func save() {
        let target = item ?? Item(kind: kind, title: cleanTitle)
        if item == nil { context.insert(target) }
        target.title = cleanTitle
        target.memo = memo.trimmingCharacters(in: .whitespacesAndNewlines)
        target.genre = genre
        target.placeID = placeID
        target.date = kind == .precious && hasDate ? date : nil
        target.updatedAt = Date()
        try? context.save()
        dismiss()
    }
}
