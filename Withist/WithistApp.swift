import SwiftData
import SwiftUI

@main
struct WithistApp: App {
    private let container: ModelContainer

    init() {
        #if DEBUG
        if Demo.isOn {
            container = Demo.container()
            return
        }
        #endif
        do {
            container = try ModelContainer(for: Item.self, Genre.self)
        } catch {
            fatalError("データを開けませんでした: \(error)")
        }
        Seed.run(container.mainContext)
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

struct RootView: View {
    @State private var tab = Kind.wish
    @AppStorage(Theme.key) private var theme = Theme.system

    var body: some View {
        TabView(selection: $tab) {
            ForEach(Kind.allCases) { kind in
                Tab(kind.title, image: tab == kind ? "q-\(kind.icon)-fill" : "q-\(kind.icon)", value: kind) {
                    ListScreen(kind: kind)
                }
            }
        }
        .onAppear { theme.apply() }
        .onChange(of: theme) { theme.apply() }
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
