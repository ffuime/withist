import SwiftData
import SwiftUI

struct DetailScreen: View {
    let item: Item

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var isAchieving = false
    @State private var reverting: Item?
    @State private var deleting: Item?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                ItemImage(item: item, style: .hero)
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                VStack(spacing: 8) {
                    Text(item.title)
                        .font(.title.bold())
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    if Share.shared.isOn, item.isPrivate {
                        Label { Text("自分だけ") } icon: { QIcon(name: "lock", size: 16) }
                            .labelIconToTitleSpacing(4)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if let date = item.date {
                        Text(date.japanese).foregroundStyle(.secondary)
                        if let note = reminderNote {
                            Label { Text(note) } icon: { QIcon(name: "bell", size: 16) }
                                .labelIconToTitleSpacing(4)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity)

                if !item.memo.isEmpty {
                    Text(item.memo)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 16) {
                    if let url = item.linkURL { link(url.host() ?? "リンクを開く", icon: "link", to: url) }
                    if let url = item.mapURL { link("Google マップで開く", icon: "map-pin", to: url) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if item.kind == .wish { achievement.padding(.top, 20) }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .tint(Color.brand)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { isEditing = true } label: { Label("編集", image: "q-edit") }
                Button { deleting = item } label: {
                    Label("削除", image: "q-trash").foregroundStyle(.red)
                }
                .tint(.red)
            }
        }
        .sheet(isPresented: $isEditing) { EditorSheet(kind: item.kind, item: item, genre: nil) }
        .sheet(isPresented: $isAchieving) { AchieveSheet(item: item) }
        .revertAlert($reverting)
        .deleteAlert($deleting) { item in
            dismiss()
            // 戻る動きが終わってから消す。先に消すと、画面が消えたデータを読んでしまう
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                guard item.modelContext != nil else { return }
                withAnimation {
                    context.delete(item)
                    try? context.save()
                }
            }
        }
        .onAppear { Router.shared.shown = item.id }
        .onDisappear { Router.shared.shown = nil }
        .sensoryFeedback(.success, trigger: item.isAchieved) { _, achieved in achieved }
    }

    @ViewBuilder private var achievement: some View {
        if let date = item.achievedAt {
            VStack(spacing: 6) {
                Label { Text("\(date.japanese)に達成") } icon: { QIcon(name: "check-circle", size: 22) }
                    .font(.headline)
                    .foregroundStyle(Color.brand)
                TextButton("未達成に戻す") { reverting = item }
            }
        } else {
            MainButton(title: "達成", icon: "check") { isAchieving = true }
        }
    }

    private var reminderNote: String? {
        let parts = [item.repeatsYearly ? "毎年" : nil, item.isAchieved ? nil : item.reminderDays.map { "\(Reminders.label($0))に通知" }]
        return parts.compactMap { $0 }.isEmpty ? nil : parts.compactMap { $0 }.joined(separator: "・")
    }

    private func link(_ title: String, icon: String, to url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 8) {
                QIcon(name: icon, size: 20)
                Text(title).lineLimit(1)
                QIcon(name: "external-link", size: 16).foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.medium))
        }
    }
}
