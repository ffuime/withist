import PhotosUI
import SwiftData
import SwiftUI

/// 追加と編集
struct EditorSheet: View {
    let kind: Kind
    let item: Item?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @Query private var genres: [Genre]

    @State private var title: String
    @State private var memo: String
    @State private var genre: Genre?
    @State private var photo: PhotoDraft
    @State private var achievedPhoto: PhotoDraft
    @State private var placeID: String?
    @State private var placeName: String?
    @State private var hasLink: Bool
    @State private var link: String
    @State private var hasDate: Bool
    @State private var date: Date
    @State private var reminderDays: Int?
    @State private var repeatsYearly: Bool
    @State private var isPrivate: Bool
    @State private var isNotificationOff = false
    @FocusState private var focus: Field?

    private enum Field { case title, link }

    init(kind: Kind, item: Item?, genre: Genre?) {
        self.kind = kind
        self.item = item
        let raw = kind.rawValue
        _genres = Query(filter: #Predicate<Genre> { $0.kindRaw == raw }, sort: \.order)
        _title = State(initialValue: item?.title ?? "")
        _memo = State(initialValue: item?.memo ?? "")
        _genre = State(initialValue: item == nil ? genre : item?.genre)
        _photo = State(initialValue: PhotoDraft(item?.photo))
        _achievedPhoto = State(initialValue: PhotoDraft(item?.achievedPhoto))
        _placeID = State(initialValue: item?.placeID)
        _hasLink = State(initialValue: item?.link != nil)
        _link = State(initialValue: item?.link ?? "")
        _hasDate = State(initialValue: item?.date != nil)
        _date = State(initialValue: item?.date ?? Date())
        _isPrivate = State(initialValue: item?.isPrivate ?? false)
        // 日付を入れたら、最初は当日に知らせる。記念日などは毎年にする
        _reminderDays = State(initialValue: item?.date == nil ? 0 : item?.reminderDays)
        _repeatsYearly = State(initialValue: item?.date == nil ? kind == .precious : item?.repeatsYearly ?? false)
    }

    private var cleanTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var cleanLink: String? {
        let text = link.trimmingCharacters(in: .whitespacesAndNewlines)
        return hasLink && !text.isEmpty ? text : nil
    }
    private var isLinkValid: Bool { cleanLink.map { WebLink.url($0) != nil } ?? true }
    private var canSave: Bool { !cleanTitle.isEmpty && isLinkValid && !photo.isLoading && !achievedPhoto.isLoading }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(kind == .wish ? "やりたいこと" : "大切なこと", text: $title)
                        .font(.title.bold())
                        .focused($focus, equals: .title)
                        .submitLabel(.done)
                        .padding(.vertical, 6)
                    TextField("メモ", text: $memo, axis: .vertical)
                        .lineLimit(3...10)
                }

                Section("カテゴリ") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                        ForEach(genres) { g in
                            genreCell(g.name, icon: g.icon, tint: g.tint, isOn: genre?.id == g.id) { genre = g }
                        }
                        genreCell("その他", icon: "shapes", tint: .gray, isOn: genre == nil) { genre = nil }
                    }
                    .padding(.vertical, 4)
                }

                Section { PhotoRows(title: "写真", draft: photo) }
                if item?.isAchieved == true {
                    Section { PhotoRows(title: "達成の写真", draft: achievedPhoto) }
                }

                placeSection
                linkSection
                dateSection
                // ほかの人の項目は、自分だけのものにできない
                if Share.shared.isOn, item == nil || item?.authorID == Profile.id {
                    Section { Toggle(isOn: $isPrivate) { FormLabel(title: "自分だけ", icon: "lock") } }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .tint(Color.brand)
            .navigationTitle(item == nil ? "追加" : "編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ConfirmButton(title: "保存", action: save)
                        .disabled(!canSave)
                }
            }
            .onAppear { if item == nil, title.isEmpty { focus = .title } }
        }
        .tint(Color.primary)
        .interactiveDismissDisabled(hasChanges)
        .onAppear { Share.shared.hold() }
        .onDisappear { Share.shared.release() }
        .task(id: NotificationCheck(isOn: hasDate && reminderDays != nil, phase: phase)) {
            guard hasDate, reminderDays != nil, phase == .active else { return }
            isNotificationOff = await !Reminders.authorize()
        }
    }

    private struct NotificationCheck: Equatable { let isOn: Bool, phase: ScenePhase }

    private var placeSection: some View {
        Section {
            NavigationLink {
                PlaceSearchScreen(query: cleanTitle) { place in
                    placeID = place.id
                    placeName = place.name
                    if cleanTitle.isEmpty { title = place.name }
                }
            } label: {
                FormLabel(title: placeID == nil ? "場所を追加" : placeName ?? "場所を変更", icon: "map-pin",
                          style: placeID == nil ? .outline : .fill)
            }
            if placeID != nil {
                Button("場所を外す", role: .destructive) {
                    withAnimation {
                        placeID = nil
                        placeName = nil
                    }
                }
                .tint(.red)
            }
        }
    }

    private var linkSection: some View {
        Section {
            if hasLink {
                HStack(spacing: 12) {
                    QIcon(name: "link", size: 22).foregroundStyle(Color.brand)
                    TextField("https://", text: $link)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .link)
                        .accessibilityLabel("リンク")
                }
                Button("リンクを外す", role: .destructive) {
                    withAnimation {
                        hasLink = false
                        link = ""
                    }
                }
                .tint(.red)
            } else {
                Button {
                    withAnimation { hasLink = true }
                    focus = .link
                } label: {
                    FormLabel(title: "リンクを追加", icon: "link")
                }
            }
        } footer: {
            if !isLinkValid { Text("リンクの形が正しくありません。").foregroundStyle(.red) }
        }
    }

    private var dateSection: some View {
        Section {
            Toggle(isOn: $hasDate.animation()) {
                FormLabel(title: kind == .wish ? "予定日" : "日付", icon: "calendar")
            }
            if hasDate {
                DatePicker("日付", selection: $date, displayedComponents: .date)
                Picker("通知", selection: $reminderDays) {
                    Text("なし").tag(Int?.none)
                    ForEach(Reminders.choices, id: \.self) { Text(Reminders.label($0)).tag(Optional($0)) }
                }
                Toggle("毎年くり返す", isOn: $repeatsYearly)
            }
        } footer: {
            if hasDate, reminderDays != nil, isNotificationOff {
                VStack(alignment: .leading, spacing: 8) {
                    Text("通知が許可されていないため、知らせられません。").foregroundStyle(.red)
                    Button("設定アプリで許可する") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                    .font(.footnote.weight(.semibold))
                }
            }
        }
    }

    private var hasChanges: Bool {
        guard let item else {
            return !cleanTitle.isEmpty || !memo.isEmpty || photo.data != nil || placeID != nil || cleanLink != nil || hasDate
        }
        return title != item.title || memo != item.memo || genre?.id != item.genre?.id || placeID != item.placeID
            || cleanLink != item.link || photo.data != item.photo || achievedPhoto.data != item.achievedPhoto
            || isPrivate != item.isPrivate
            || (hasDate ? date : nil) != item.date
            || hasDate && (reminderDays != item.reminderDays || repeatsYearly != item.repeatsYearly)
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
        target.photo = photo.data
        if target.isAchieved { target.achievedPhoto = achievedPhoto.data }
        target.link = cleanLink
        target.date = hasDate ? date : nil
        target.reminderDays = hasDate ? reminderDays : nil
        target.repeatsYearly = hasDate && repeatsYearly
        target.isPrivate = isPrivate
        target.updatedAt = Date()
        try? context.save()
        dismiss()
    }
}

/// フォームの行。アイコンと文字
struct FormLabel: View {
    let title: String
    let icon: String
    var style = QIcon.Style.outline

    var body: some View {
        Label {
            Text(title).foregroundStyle(Color.primary)
        } icon: {
            QIcon(name: icon, style: style, size: 22).foregroundStyle(Color.brand)
        }
    }
}

/// 写真を1枚付ける行。付けたあとは、切り抜き・選び直し・取り外しができる
struct PhotoRows: View {
    let title: String
    @Bindable var draft: PhotoDraft

    var body: some View {
        let isLoading = draft.isLoading
        if let image = draft.image {
            FramedPhoto(image: image, cornerRadius: 14)
                .frame(maxWidth: .infinity, maxHeight: 220)
                .padding(.vertical, 4)
                .accessibilityElement()
                .accessibilityLabel("付けた\(title)")
                .cropper(draft)
            Button { draft.isCropping = true } label: { FormLabel(title: "切り抜く", icon: "crop") }
            PhotosPicker(selection: $draft.selection, matching: .images) { FormLabel(title: "\(title)を選び直す", icon: "image") }
            Button("\(title)を外す", role: .destructive) { withAnimation { draft.remove() } }
                .tint(.red)
        } else {
            PhotosPicker(selection: $draft.selection, matching: .images) {
                HStack {
                    FormLabel(title: "\(title)を追加", icon: "image-plus")
                    if isLoading {
                        Spacer()
                        ProgressView()
                    }
                }
            }
        }
        if draft.failed {
            Text("写真を読み込めませんでした。別の写真を選んでください。")
                .font(.footnote)
                .foregroundStyle(.red)
        }
    }
}
