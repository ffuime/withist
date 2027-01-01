import SwiftUI

/// 項目の画像。達成時の写真 → 場所の写真 → ジャンルのアイコン の順に使う
struct ItemImage: View {
    enum Style { case thumbnail, hero }

    let item: Item
    let style: Style
    @State private var image: UIImage?
    @State private var credit = ""

    private var source: String {
        "\(item.id)|\(item.achievedPhoto == nil ? "" : "\(item.updatedAt.timeIntervalSince1970)")|\(item.placeID ?? "")|\(Places.shared.apiKey.hashValue)"
    }

    var body: some View {
        content
            .task(id: source) { await load() }
            .animation(.easeOut(duration: 0.2), value: image == nil)
    }

    @ViewBuilder private var content: some View {
        switch style {
        case .thumbnail:
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { picture }
                .clipShape(.rect(cornerRadius: 12))
                .accessibilityHidden(true)
        case .hero:
            VStack(spacing: 10) {
                Color.clear
                    .aspectRatio(ratio, contentMode: .fit)
                    .overlay { picture }
                    .clipShape(.rect(cornerRadius: 18))
                    .shadow(color: .black.opacity(0.10), radius: 3, y: 2)
                    .shadow(color: .black.opacity(0.20), radius: 22, y: 14)
                    .frame(maxWidth: ratio > 1 ? 520 : 280)
                    .accessibilityHidden(true)
                if !credit.isEmpty {
                    Text("写真: \(credit) / \(Text(verbatim: "Google Maps"))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }
            }
        }
    }

    /// 縦長の写真は1:1に、横長の写真は16:9までの横長に切り抜く
    private var ratio: CGFloat {
        guard let size = image?.size, size.height > 0 else { return 1 }
        let ratio = size.width / size.height
        return ratio < 1.15 ? 1 : min(ratio, 16 / 9)
    }

    @ViewBuilder private var picture: some View {
        if let image {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            GenreTile(icon: item.genreIcon, tint: item.genreTint)
        }
    }

    private func load() async {
        if item.isAchieved, let data = item.achievedPhoto {
            credit = ""
            image = await Photos.image(data, key: "\(item.id)-\(item.updatedAt.timeIntervalSince1970)", maxPixel: style == .hero ? 1600 : 240)
        } else if let placeID = item.placeID {
            let photo = await Places.shared.photo(placeID)
            image = photo?.image
            credit = photo?.credit ?? ""
        } else {
            image = nil
            credit = ""
        }
    }
}
