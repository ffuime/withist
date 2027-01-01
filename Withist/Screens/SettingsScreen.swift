import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsScreen: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Theme.key) private var theme = Theme.system
    @AppStorage(Profile.nameKey) private var name = ""
    @AppStorage(Reminders.timeKey) private var reminderMinutes = Reminders.defaultTime

    @State private var backup: BackupFile?
    @State private var isImporting = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("プロフィール") {
                    NavigationLink { ProfileScreen() } label: {
                        HStack(spacing: 12) {
                            Avatar(size: 40)
                            Text(name.isEmpty ? "名前を設定" : name).font(.headline)
                        }
                    }
                }

                Section("テーマ") {
                    Picker("テーマ", selection: $theme) {
                        ForEach(Theme.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("カテゴリ") {
                    ForEach(Kind.allCases) { kind in
                        NavigationLink { GenresScreen(kind: kind) } label: { row(kind.title, icon: kind.icon) }
                    }
                }

                Section {
                    DatePicker(selection: reminderTime, displayedComponents: .hourAndMinute) { row("知らせる時刻", icon: "bell") }
                } header: {
                    Text("通知")
                } footer: {
                    Text("日付を入れた項目を、この時刻に知らせます。知らせる日は項目ごとに選べます。")
                }

                Section("場所") {
                    NavigationLink { PlacesSettingsScreen() } label: {
                        LabeledContent {
                            Text(Places.shared.hasKey ? "登録済み" : "未登録")
                        } label: {
                            row("Google APIキー", icon: "key")
                        }
                    }
                }

                Section {
                    Button(action: export) { row("書き出す", icon: "upload") }
                    Button { isImporting = true } label: { row("読み込む", icon: "download") }
                } header: {
                    Text("バックアップ")
                } footer: {
                    Text("データはこのiPhoneの中だけにあり、アプリを消すと一緒に消えます。ときどき書き出しておくと安心です。")
                }

                Section("このアプリ") {
                    LabeledContent("バージョン", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    if let url = URL(string: "https://ffui.me/qicons/") {
                        Link(destination: url) {
                            LabeledContent("アイコン") { Text(verbatim: "Qicons") }
                        }
                        .foregroundStyle(Color.primary)
                    }
                }
            }
            .tint(Color.brand)
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
            }
        }
        .tint(Color.primary)
        .fileExporter(isPresented: Binding { backup != nil } set: { if !$0 { backup = nil } }, document: backup,
                      contentType: .json, defaultFilename: "Withist-\(Date().formatted(.iso8601.year().month().day()))") { result in
            if case .failure(let error) = result { message = "書き出せませんでした。\(error.localizedDescription)" }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json], onCompletion: restore)
        .alert(message ?? "", isPresented: Binding { message != nil } set: { if !$0 { message = nil } }) {
            Button("OK") {}
        }
    }

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: Date()) ?? Date()
        } set: {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
            reminderMinutes = (parts.hour ?? 9) * 60 + (parts.minute ?? 0)
        }
    }

    private func row(_ title: String, icon: String) -> some View {
        Label {
            Text(title).foregroundStyle(Color.primary)
        } icon: {
            QIcon(name: icon, size: 22).foregroundStyle(Color.brand)
        }
    }

    private func export() {
        do {
            backup = BackupFile(data: try Backup.export(context))
        } catch {
            message = "書き出せませんでした。\(error.localizedDescription)"
        }
    }

    private func restore(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let count = try Backup.restore(Data(contentsOf: url), into: context)
            message = "\(count)件を読み込みました。"
        } catch {
            context.rollback()
            message = "読み込めませんでした。Withistで書き出したファイルか確認してください。"
        }
    }
}

struct ProfileScreen: View {
    @AppStorage(Profile.nameKey) private var name = ""
    @AppStorage(Profile.iconKey) private var icon = "smile"
    @AppStorage(Profile.tintKey) private var tint = Tint.brand

    var body: some View {
        Form {
            Section {
                Avatar(size: 96).frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)
            Section("名前") { TextField("名前", text: $name) }
            Section("アイコン") { IconGrid(icons: IconCatalog.avatar, style: .fill, tint: tint, selection: $icon) }
            Section("色") { TintGrid(selection: $tint) }
        }
        .tint(Color.brand)
        .navigationTitle("プロフィール")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PlacesSettingsScreen: View {
    private enum Status: Equatable { case idle, testing, ok, failed(String) }

    @State private var key = Places.shared.apiKey
    @State private var status = Status.idle

    private var bundleID: String { Bundle.main.bundleIdentifier ?? "" }

    var body: some View {
        Form {
            Section {
                SecureField("APIキー", text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(action: save) {
                    HStack {
                        Text("保存して接続を確認")
                        if status == .testing {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(status == .testing)
            } footer: {
                switch status {
                case .ok: Text("接続できました。").foregroundStyle(.green)
                case .failed(let reason): Text(reason).foregroundStyle(.red)
                default: Text("Google Cloudで「Places API (New)」を有効にしたキーを入れてください。キーはこのiPhoneの中だけに保存します。")
                }
            }

            Section {
                LabeledContent("今月の写真取得", value: "\(Places.shared.photoCount) / \(Places.monthlyLimit)回")
            } footer: {
                Text("写真の無料枠は月1,000回です。上限に達すると、翌月まで写真の代わりにカテゴリのアイコンを表示します。数えるのはこのiPhoneの分だけです。")
            }

            Section {
                Text(bundleID).font(.footnote.monospaced()).textSelection(.enabled)
            } header: {
                Text("バンドルID")
            } footer: {
                Text("キーの制限で「iOSアプリ」を選ぶときは、このIDを登録してください。")
            }
        }
        .tint(Color.brand)
        .navigationTitle("Google APIキー")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func save() {
        guard Places.shared.setKey(key) else {
            status = .failed("キーチェーンに保存できませんでした。")
            return
        }
        guard Places.shared.hasKey else {
            status = .idle
            return
        }
        status = .testing
        Task {
            do {
                _ = try await Places.shared.search("東京駅")
                status = .ok
            } catch {
                status = .failed(error.localizedDescription)
            }
        }
    }
}
