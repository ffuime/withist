import SwiftUI

/// 項目の画像。達成時の写真 → 自分で付けた写真 → 場所の写真 → カテゴリのアイコン の順に使う
struct ItemImage: View {
    enum Style {
        case thumbnail, card, hero
        var maxPixel: CGFloat { self == .thumbnail ? 240 : self == .card ? 800 : 1600 }
    }

    let item: Item
    let style: Style
    @State private var image: UIImage?
    @State private var credit = ""

    /// 手元にある写真と、それを見分ける名前
    private var local: (data: Data, key: String)? {
        let time = item.updatedAt.timeIntervalSince1970
        if item.isAchieved, let data = item.achievedPhoto { return (data, "\(item.id)-achieved-\(time)") }
        return item.photo.map { ($0, "\(item.id)-own-\(time)") }
    }

    private var source: String { "\(local?.key ?? "")|\(item.placeID ?? "")|\(Places.shared.apiKey.hashValue)" }

    var body: some View {
        content
            .task(id: source) { await load() }
            .animation(.easeOut(duration: 0.2), value: image == nil)
    }

    @ViewBuilder private var content: some View {
        switch style {
        case .thumbnail, .card:
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { picture }
                .clipShape(.rect(cornerRadius: style == .card ? 22 : 12))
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

    private var ratio: CGFloat { image?.displayRatio ?? 1 }

    @ViewBuilder private var picture: some View {
        if let image {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            GenreTile(icon: item.genreIcon, tint: item.genreTint)
        }
    }

    private func load() async {
        if let local {
            credit = ""
            image = await Photos.image(local.data, key: local.key, maxPixel: style.maxPixel)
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

extension UIImage {
    /// 見せるときの縦横比。縦長の写真は1:1に、横長の写真は16:9までの横長にして、真ん中を見せる
    var displayRatio: CGFloat {
        guard size.height > 0 else { return 1 }
        let ratio = size.width / size.height
        return ratio < 1.15 ? 1 : min(ratio, 16 / 9)
    }
}

/// 選んだ写真を、詳細画面と同じ比率で見せる
struct FramedPhoto: View {
    let image: UIImage
    let cornerRadius: CGFloat

    var body: some View {
        Color.clear
            .aspectRatio(image.displayRatio, contentMode: .fit)
            .overlay { Image(uiImage: image).resizable().scaledToFill() }
            .clipShape(.rect(cornerRadius: cornerRadius))
            .contentShape(.rect)
    }
}
