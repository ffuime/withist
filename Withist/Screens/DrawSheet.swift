import SwiftData
import SwiftUI

/// まだ達成していない「やりたい」から、1つを抽選する
struct DrawSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(filter: #Predicate<Item> { $0.kindRaw == "wish" && $0.achievedAt == nil }, sort: \.createdAt, order: .reverse)
    private var items: [Item]
    @Query(filter: #Predicate<Genre> { $0.kindRaw == "wish" }, sort: \.order) private var genres: [Genre]

    @State private var categories = CategorySelection()
    @State private var traits: Set<ItemTrait> = []
    @State private var shownID: UUID?
    @State private var isDrawing = false
    @State private var wins = 0

    private var candidates: [Item] {
        items.filter { item in categories.contains(item) && traits.allSatisfy { $0.matches(item) } }
    }

    private var shown: Item? { items.first { $0.id == shownID } }

    var body: some View {
        let candidates = candidates
        NavigationStack {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    CategoryChips(genres: genres, selection: $categories)
                    TraitChips(traits: $traits)
                }
                .disabled(isDrawing)

                Spacer(minLength: 0)
                stage(count: candidates.count)
                Spacer(minLength: 0)

                VStack(spacing: 12) {
                    MainButton(title: wins == 0 ? "抽選する" : "もう一度", icon: "dice") { draw(candidates) }
                        .disabled(candidates.isEmpty || isDrawing)
                    Button("詳細を見る") {
                        Router.shared.open = shownID
                        dismiss()
                    }
                    .buttonStyle(.glass)
                    .opacity(hasResult ? 1 : 0)
                    .disabled(!hasResult)
                    .accessibilityHidden(!hasResult)
                }
            }
            .padding(.vertical, 12)
            .tint(Color.brand)
            .navigationTitle("抽選")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
            }
        }
        .tint(Color.primary)
        .presentationBackground(Color(.systemBackground))
        .sensoryFeedback(.success, trigger: wins)
        // 条件を変えたら、前の結果は下げる
        .onChange(of: categories) { reset() }
        .onChange(of: traits) { reset() }
    }

    private var hasResult: Bool { shown != nil && !isDrawing }

    @ViewBuilder private func stage(count: Int) -> some View {
        if let item = shown {
            VStack(spacing: 22) {
                ItemImage(item: item, style: .card)
                    .frame(width: 210, height: 210)
                    .shadow(color: .black.opacity(isDrawing ? 0.08 : 0.2), radius: 20, y: 12)
                    .scaleEffect(isDrawing ? 0.9 : 1)
                Text(item.title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .opacity(isDrawing ? 0.5 : 1)
            }
            .padding(.horizontal, 24)
            .animation(.spring(duration: 0.45, bounce: 0.45), value: isDrawing)
            .accessibilityElement(children: .combine)
        } else {
            VStack(spacing: 16) {
                QIcon(name: "dice", size: 84).foregroundStyle(Color.brand)
                Text(count == 0 ? "当てはまるものがありません" : "\(count)件の中から1つ選びます")
                    .font(.headline)
                    .foregroundStyle(count == 0 ? .secondary : .primary)
            }
        }
    }

    private func reset() {
        shownID = nil
        wins = 0
    }

    private func draw(_ candidates: [Item]) {
        // 2件以上あれば、続けて同じものは出さない
        let pool = candidates.count > 1 ? candidates.filter { $0.id != shownID } : candidates
        guard let winner = pool.randomElement()?.id else { return }
        let ids = candidates.map(\.id)
        Task {
            if !reduceMotion, ids.count > 1 {
                isDrawing = true
                for step in 0..<14 {
                    shownID = ids.filter { $0 != shownID }.randomElement()
                    // だんだんゆっくりにする
                    try? await Task.sleep(for: .milliseconds(50 + step * step))
                }
            }
            shownID = winner
            isDrawing = false
            wins += 1
        }
    }
}
