import PhotosUI
import SwiftUI

/// 達成するときに、写真を1枚添えられる
struct AchieveSheet: View {
    let item: Item

    @Environment(\.dismiss) private var dismiss
    @State private var selection: PhotosPickerItem?
    @State private var photo: Data?
    @State private var preview: UIImage?
    @State private var isLoading = false
    @State private var failed = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text(item.title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                PhotosPicker(selection: $selection, matching: .images) {
                    Color(.secondarySystemBackground)
                        .overlay {
                            if let preview {
                                Image(uiImage: preview).resizable().scaledToFill()
                            } else if isLoading {
                                ProgressView()
                            } else {
                                VStack(spacing: 10) {
                                    QIcon(name: "image-plus", size: 40)
                                    Text("写真を添える(なくてもOK)").font(.subheadline.weight(.medium))
                                }
                                .foregroundStyle(Color.brand)
                            }
                        }
                        .clipShape(.rect(cornerRadius: 18))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(preview == nil ? "写真を添える" : "写真を選び直す")

                if failed {
                    Text("写真を読み込めませんでした。別の写真を選んでください。")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Button {
                    withAnimation { item.achieve(photo: photo) }
                    dismiss()
                } label: {
                    Text("達成にする")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                }
                .buttonStyle(.glassProminent)
                .tint(Color.brandFill)
                .disabled(isLoading)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
            .navigationTitle("達成")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
                if photo != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button("写真を外す") {
                            selection = nil
                            photo = nil
                            preview = nil
                        }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(.systemBackground))
        .task(id: selection) { await load() }
    }

    private func load() async {
        guard let selection else { return }
        isLoading = true
        failed = false
        defer { isLoading = false }
        guard let raw = try? await selection.loadTransferable(type: Data.self), let data = await Photos.compress(raw) else {
            failed = !Task.isCancelled
            return
        }
        guard !Task.isCancelled else { return }
        photo = data
        preview = UIImage(data: data)
    }
}
