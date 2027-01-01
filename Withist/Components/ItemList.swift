import SwiftData
import SwiftUI

/// 項目の並び。スワイプと長押しの操作をまとめて持ち、一覧と検索の両方で使う
struct ItemList: View {
    let items: [Item]
    let genres: [Genre]

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @State private var editing: Item?
    @State private var achieving: Item?
    @State private var reverting: Item?
    @State private var deleting: Item?
    /// 払いきって、端まで動いて消えている行。確認をやめたら戻す
    @State private var awayID: UUID?

    private var isAsking: Bool { achieving != nil || reverting != nil || deleting != nil }

    var body: some View {
        let items = items.filter { $0.id != awayID }
        return List(items) { item in
            NavigationLink(value: Route.item(item.id)) { ItemRow(item: item) }
                .navigationLinkIndicatorVisibility(.hidden)
                .listRowSeparator(item.id == items.first?.id ? .hidden : .automatic, edges: .top)
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    // role が .destructive だと、払いきったときに行が端まで動いて消える
                    if item.kind == .wish {
                        achieveButton(item, role: .destructive) { awayID = item.id }
                            .tint(item.isAchieved ? .gray : Color.brandFill)
                    }
                    editButton(item).tint(.orange)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        awayID = item.id
                        deleting = item
                    } label: {
                        Label("削除", image: "q-trash")
                    }
                    .tint(.red)
                }
                .contextMenu { menu(item) }
        }
        .listStyle(.plain)
        .animation(.default, value: items.map(\.id))
        .sheet(item: $editing) { EditorSheet(kind: $0.kind, item: $0, genre: nil) }
        .sheet(item: $achieving) { AchieveSheet(item: $0) }
        .revertAlert($reverting)
        .deleteAlert($deleting) { item in
            guard item.modelContext != nil else { return }
            withAnimation {
                context.delete(item)
                try? context.save()
            }
        }
        .onChange(of: isAsking, initial: false) { _, isAsking in
            // 確認を出しているあいだに、相手の変更で項目が消えないようにする
            if isAsking { Share.shared.hold() } else { Share.shared.release() }
        }
        .onChange(of: isAsking) {
            guard !isAsking, awayID != nil else { return }
            Task {
                // 削除や達成が先に反映されるのを待つ。やめたときだけ、行が戻って見える
                try? await Task.sleep(for: .milliseconds(80))
                if !isAsking { withAnimation { awayID = nil } }
            }
        }
    }

    @ViewBuilder private func achieveButton(_ item: Item, role: ButtonRole? = nil, before: @escaping () -> Void = {}) -> some View {
        if item.isAchieved {
            Button(role: role) {
                before()
                reverting = item
            } label: {
                Label("未達成に戻す", image: "q-undo")
            }
        } else {
            Button(role: role) {
                before()
                achieving = item
            } label: {
                Label("達成", image: "q-check")
            }
        }
    }

    private func editButton(_ item: Item) -> some View {
        Button { editing = item } label: { Label("編集", image: "q-edit") }
    }

    @ViewBuilder private func menu(_ item: Item) -> some View {
        Section {
            if item.kind == .wish { achieveButton(item) }
            editButton(item)
            Menu {
                Picker("カテゴリ", selection: genre(of: item)) {
                    ForEach(genres) { Label($0.name, image: "q-\($0.icon)").tag(Optional($0.id)) }
                    Label("その他", image: "q-shapes").tag(UUID?.none)
                }
            } label: {
                Label("カテゴリを変更", image: "q-tag")
            }
            if Share.shared.isOn, item.authorID == Profile.id {
                Button {
                    withAnimation {
                        item.isPrivate.toggle()
                        try? context.save()
                    }
                } label: {
                    item.isPrivate ? Label("共有する", image: "q-users") : Label("自分だけにする", image: "q-lock")
                }
            }
        }
        Section {
            if let url = item.linkURL {
                Button { openURL(url) } label: { Label("リンクを開く", image: "q-link") }
            }
            if let url = item.mapURL {
                Button { openURL(url) } label: { Label("Google マップで開く", image: "q-map-pin") }
            }
        }
        Section {
            Button(role: .destructive) { deleting = item } label: { Label("削除", image: "q-trash") }
                .tint(.red)
        }
    }

    private func genre(of item: Item) -> Binding<UUID?> {
        Binding { item.genre?.id } set: { id in
            withAnimation {
                item.genre = genres.first { $0.id == id }
                item.updatedAt = Date()
                try? context.save()
            }
        }
    }
}

struct ItemRow: View {
    let item: Item
    @ScaledMetric(relativeTo: .body) private var titleSize = 19
    @ScaledMetric(relativeTo: .caption) private var memoSize = 12.5

    var body: some View {
        HStack(spacing: 12) {
            ItemImage(item: item, style: .thumbnail).frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: titleSize, weight: .semibold))
                    .strikethrough(item.isAchieved)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: memoSize))
                        .foregroundStyle(.secondary)
                        .strikethrough(item.isAchieved)
                }
            }
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                if Share.shared.isOn, item.isPrivate {
                    QIcon(name: "lock", size: 16)
                        .foregroundStyle(.secondary)
                        .accessibilityElement()
                        .accessibilityLabel("自分だけ")
                }
                QIcon(name: item.genreIcon, size: 20)
                    .foregroundStyle(item.genreTint.color)
                    .accessibilityElement()
                    .accessibilityLabel(item.genreName)
                Avatar(size: 24, authorID: item.authorID)
            }
        }
        .opacity(item.isAchieved ? 0.5 : 1)
        .contentShape(.rect)
    }

    /// 改行は空白にして、1行に入るだけ見せる
    private var detail: String {
        let memo = item.memo.split(whereSeparator: \.isNewline).joined(separator: " ")
        return [item.date?.japanese, memo.isEmpty ? nil : memo].compactMap { $0 }.joined(separator: "・")
    }
}

extension View {
    func deleteAlert(_ item: Binding<Item?>, delete: @escaping (Item) -> Void) -> some View {
        alert("削除しますか？", isPresented: item.isPresent(), presenting: item.wrappedValue) { target in
            Button("削除", role: .destructive) { delete(target) }
            Button("キャンセル", role: .cancel) {}
        } message: { target in
            Text("「\(target.title)」を削除します。元に戻せません。")
        }
    }

    func revertAlert(_ item: Binding<Item?>) -> some View {
        alert("未達成に戻しますか？", isPresented: item.isPresent(), presenting: item.wrappedValue) { target in
            Button("未達成に戻す", role: target.achievedPhoto == nil ? nil : .destructive) {
                withAnimation {
                    target.unachieve()
                    try? target.modelContext?.save()
                }
            }
            Button("キャンセル", role: .cancel) {}
        } message: { target in
            if target.achievedPhoto != nil { Text("達成のときに添えた写真は削除され、元に戻せません。") }
        }
    }
}

extension Binding {
    /// 値があるあいだ true。false にすると値を消す
    func isPresent<T>() -> Binding<Bool> where Value == T? {
        Binding<Bool> { wrappedValue != nil } set: { if !$0 { wrappedValue = nil } }
    }
}
