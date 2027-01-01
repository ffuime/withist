import SwiftData
import SwiftUI

struct DetailScreen: View {
    let item: Item

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var isAchieving = false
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
                    if let date = item.date {
                        Text(date.japanese).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)

                if !item.memo.isEmpty {
                    Text(item.memo)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let placeID = item.placeID, let url = Places.mapURL(placeID: placeID, title: item.title) {
                    Link(destination: url) {
                        HStack(spacing: 8) {
                            QIcon(name: "map-pin", size: 20)
                            Text("Google マップで開く")
                            QIcon(name: "external-link", size: 16).foregroundStyle(.secondary)
                        }
                        .font(.subheadline.weight(.medium))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if item.kind == .wish { achievement }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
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
        .deleteAlert($deleting) { item in
            dismiss()
            // 戻る動きが終わってから消す。先に消すと、画面が消えたデータを読んでしまう
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                withAnimation {
                    context.delete(item)
                    try? context.save()
                }
            }
        }
        .sensoryFeedback(.success, trigger: item.isAchieved) { _, achieved in achieved }
    }

    @ViewBuilder private var achievement: some View {
        if let date = item.achievedAt {
            VStack(spacing: 14) {
                Label { Text("\(date.japanese)に達成") } icon: { QIcon(name: "check-circle", size: 22) }
                    .font(.headline)
                    .foregroundStyle(Color.accentColor)
                Button("未達成に戻す") { withAnimation { item.unachieve() } }
                    .buttonStyle(.glass)
            }
        } else {
            Button { isAchieving = true } label: {
                Label { Text("達成") } icon: { QIcon(name: "check", size: 22) }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
            }
            .buttonStyle(.glassProminent)
            .tint(Color.brandFill)
        }
    }
}
