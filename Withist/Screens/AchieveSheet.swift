import PhotosUI
import SwiftUI

/// 達成するときに、写真を1枚添えられる
struct AchieveSheet: View {
    let item: Item

    @Environment(\.dismiss) private var dismiss
    @State private var photo = PhotoDraft()

    var body: some View {
        let image = photo.image, isLoading = photo.isLoading
        NavigationStack {
            VStack(spacing: 18) {
                Text(item.title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                PhotosPicker(selection: $photo.selection, matching: .images) {
                    if let image {
                        // 切り抜いた形がそのまま分かるように、全体を見せる
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(.rect(cornerRadius: 18))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(.rect)
                    } else {
                        Color(.secondarySystemBackground)
                            .overlay {
                                if isLoading {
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
                }
                .buttonStyle(.plain)
                .accessibilityLabel(photo.image == nil ? "写真を添える" : "写真を選び直す")

                if photo.image != nil {
                    HStack(spacing: 10) {
                        small("切り抜く", icon: "crop") { photo.isCropping = true }
                        small("写真を外す", icon: "trash") { photo.remove() }
                    }
                }

                if photo.failed {
                    Text("写真を読み込めませんでした。別の写真を選んでください。")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                MainButton(title: "達成にする", icon: "check") {
                    withAnimation { item.achieve(photo: photo.data) }
                    dismiss()
                }
                .disabled(photo.isLoading)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
            .tint(Color.brand)
            .navigationTitle("達成")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
            }
        }
        .tint(Color.primary)
        .cropper(photo)
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(.systemBackground))
    }

    private func small(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                QIcon(name: icon, size: 17)
                Text(title)
            }
            .font(.subheadline.weight(.medium))
        }
        .buttonStyle(.glass)
    }
}
