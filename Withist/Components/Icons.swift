import SwiftUI

/// Qicons のアイコン
struct QIcon: View {
    enum Style: String { case outline = "", fill = "-fill", duotone = "-duotone" }

    let name: String
    var style = Style.outline
    var size: CGFloat = 24

    var body: some View {
        Image("q-\(name)\(style.rawValue)")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// 自分のアイコン
struct Avatar: View {
    static let icons = ["smile", "cat", "dog", "rabbit", "bear", "panda", "penguin", "fox", "hamster", "frog",
                        "duck", "koala", "owl", "whale", "crown", "star", "heart", "user"]

    @AppStorage(Profile.iconKey) private var icon = "smile"
    @AppStorage(Profile.tintKey) private var tint = Tint.brand
    @AppStorage(Profile.nameKey) private var name = ""
    var size: CGFloat = 24

    var body: some View {
        QIcon(name: icon, style: .fill, size: size * 0.66)
            .foregroundStyle(tint.color)
            .frame(width: size, height: size)
            .background(tint.color.opacity(0.18), in: .circle)
            .accessibilityElement()
            .accessibilityLabel(name.isEmpty ? "自分が追加" : "\(name)が追加")
    }
}

/// ジャンルのアイコンを1:1の面いっぱいに置いたもの。画像がないときに使う
struct GenreTile: View {
    let icon: String
    let tint: Tint

    var body: some View {
        GeometryReader { geo in
            QIcon(name: icon, style: .duotone, size: geo.size.width * 0.5)
                .foregroundStyle(tint.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(tint.color.opacity(0.16))
        .background(Color(.systemBackground))
    }
}

enum GenreIcons {
    static let all = ["utensils", "coffee", "cake", "ramen", "sushi", "beer", "pizza", "suitcase", "plane", "train", "car",
                      "compass", "map-pin", "tent", "onsen", "mountain", "beach-umbrella", "wave", "flower", "cherry-blossom",
                      "snowflake", "fireworks", "ferris-wheel", "dice", "joystick", "theater", "clapperboard", "music", "palette",
                      "camera", "book", "soccer", "ski", "dumbbell", "shopping-bag", "gift", "ticket", "home", "sofa", "bulb",
                      "graduation-cap", "handshake", "calendar-heart", "notebook", "message-heart", "photo-frame", "family",
                      "baby", "pill", "ring", "trophy", "yen", "star", "heart", "shapes"]
}

struct Chip: View {
    let title: String
    var icon: String?
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { QIcon(name: icon, size: 17) }
                Text(title).font(.subheadline.weight(.medium))
            }
            .padding(.horizontal, 14)
            .frame(height: 36)
            .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(isOn ? .regular.tint(Color.brandFill).interactive() : .regular.interactive(), in: .capsule)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension Color {
    /// ブランドカラー。緑寄りの青
    static let brand = Color("AccentColor")
    /// 白い文字を載せる面に使うブランドカラー
    static let brandFill = Color("BrandFill")
}

extension Date {
    var japanese: String { formatted(.dateTime.year().month().day().locale(Locale(identifier: "ja_JP"))) }
}
