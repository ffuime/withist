import SwiftData
import SwiftUI

@main
struct WithistApp: App {
    private let container: ModelContainer

    init() {
        Reminders.start()
        #if DEBUG
        if Demo.isOn {
            Reminders.check()
            container = Demo.container()
            // 見本データでは状態を保存しない。-server で手元のサーバーを使う
            let server = UserDefaults.standard.string(forKey: "server").flatMap { URL(string: $0) }
            Share.shared.start(container.mainContext, file: nil, server: server ?? Share.server)
            return
        }
        #endif
        do {
            container = try ModelContainer(for: Item.self, Genre.self)
        } catch {
            fatalError("データを開けませんでした: \(error)")
        }
        Seed.run(container.mainContext)
        Share.shared.start(container.mainContext, file: Share.defaultFile)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(Color.brand)
                .environment(\.locale, Locale(identifier: "ja_JP"))
        }
        .modelContainer(container)
    }
}

/// 画面の移り先
enum Route: Hashable { case item(UUID), search(Kind) }

/// NavigationStack を TabView の外側に置く。移った先の画面がタブバーごと上に重なり、タブバーはメイン画面に残る
struct RootView: View {
    @Environment(\.modelContext) private var context
    @State private var tab = Kind.wish
    @State private var path: [Route] = []
    @State private var isDrawing = false
    @State private var isShowingSettings = false
    @AppStorage(Theme.key) private var theme = Theme.system

    var body: some View {
        NavigationStack(path: $path) {
            TabView(selection: $tab) {
                ForEach(Kind.allCases) { kind in
                    Tab(kind.title, image: tab == kind ? "q-\(kind.icon)-fill" : "q-\(kind.icon)", value: kind) {
                        ListScreen(kind: kind)
                    }
                }
            }
            .tint(Color.brand)
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { path.append(.search(tab)) } label: { Label("検索", image: "q-search") }
                    SortMenu(kind: tab).id(tab)
                    Button { isShowingSettings = true } label: { Label("設定", image: "q-settings") }
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .item(let id): ItemDestination(id: id)
                case .search(let kind): SearchScreen(kind: kind)
                }
            }
        }
        // ツールバーのアイコンは黒(ダークでは白)。中身は内側でブランドカラーに戻す
        .tint(Color.primary)
        .background { FirstTabLongPress { if path.isEmpty { isDrawing = true } } }
        .background { ReminderSync() }
        .modifier(ShareEvents(path: $path) {
            guard isShowingSettings || isDrawing else { return false }
            isShowingSettings = false
            isDrawing = false
            return true
        })
        .sheet(isPresented: $isDrawing) { DrawSheet() }
        .sheet(isPresented: $isShowingSettings) { SettingsScreen() }
        .sensoryFeedback(.impact, trigger: isDrawing) { _, isOn in isOn }
        .onAppear { theme.apply() }
        .onChange(of: theme) { theme.apply() }
        .onChange(of: Router.shared.open, initial: true) { _, id in
            guard let id else { return }
            let found = try? context.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.id == id })).first
            if let found {
                tab = found.kind
                path = [.item(id)]
            }
            Router.shared.open = nil
        }
    }
}

/// 同期と、招待のリンク、共有についての知らせ
private struct ShareEvents: ViewModifier {
    private struct Invite: Identifiable { let id: String }

    @Binding var path: [Route]
    /// 開いているシートを閉じる。閉じるものがあったら true
    let closeSheets: () -> Bool
    @State private var invite: Invite?

    init(path: Binding<[Route]>, closeSheets: @escaping () -> Bool) {
        _path = path
        self.closeSheets = closeSheets
    }

    func body(content: Content) -> some View {
        content
            .background { ShareSync() }
            .onOpenURL { url in
                if url.scheme == "withist", url.host() == "join" { Router.shared.invite = Share.code(from: url.path()) }
            }
            .onChange(of: Router.shared.invite, initial: true) { _, code in
                guard let code else { return }
                Router.shared.invite = nil
                let isBusy = closeSheets()
                Task {
                    if isBusy { try? await Task.sleep(for: .milliseconds(600)) }
                    invite = Invite(id: code)
                }
            }
            .onChange(of: Router.shared.close) { _, isClosing in
                guard isClosing else { return }
                path.removeAll()
                Router.shared.close = false
            }
            .sheet(item: $invite) { ShareSheet(code: $0.id) }
            .alert(Share.shared.notice ?? "", isPresented: Binding { Share.shared.notice != nil } set: { if !$0 { Share.shared.notice = nil } }) {
                Button("OK") {}
            }
    }
}

/// IDから項目を探して詳細を出す
private struct ItemDestination: View {
    @Query private var items: [Item]

    init(id: UUID) { _items = Query(filter: #Predicate<Item> { $0.id == id }) }

    var body: some View {
        if let item = items.first { DetailScreen(item: item) }
    }
}

enum Theme: String, CaseIterable, Identifiable {
    static let key = "theme"
    case system, light, dark

    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "自動"
        case .light: "ライト"
        case .dark: "ダーク"
        }
    }

    /// ウィンドウごと切り替えるので、開いているシートにもすぐ反映される
    @MainActor func apply() {
        let style: UIUserInterfaceStyle = self == .system ? .unspecified : self == .light ? .light : .dark
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.windows.forEach { $0.overrideUserInterfaceStyle = style }
        }
    }
}
