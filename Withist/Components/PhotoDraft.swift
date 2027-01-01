import PhotosUI
import SwiftUI

/// 保存する前の、選んでいる途中の写真
@MainActor @Observable
final class PhotoDraft {
    private(set) var data: Data?
    private(set) var image: UIImage?
    private(set) var isLoading = false
    private(set) var failed = false
    /// 切り抜く前の写真。開いているあいだは、何度でも元から切り抜き直せる
    private(set) var original: UIImage?
    var selection: PhotosPickerItem? { didSet { load() } }
    var isCropping = false

    @ObservationIgnored private var task: Task<Void, Never>?

    init(_ data: Data? = nil) {
        self.data = data
        image = data.flatMap { UIImage(data: $0) }
        original = image
    }

    func remove() {
        task?.cancel()
        selection = nil
        set(nil)
    }

    func crop(to rect: CGRect) {
        guard let original, let data = Photos.crop(original, to: rect) else { return }
        self.data = data
        image = UIImage(data: data)
    }

    private func set(_ data: Data?) {
        self.data = data
        image = data.flatMap { UIImage(data: $0) }
        original = image
    }

    private func load() {
        guard let selection else { return }
        task?.cancel()
        isLoading = true
        failed = false
        task = Task {
            let raw = try? await selection.loadTransferable(type: Data.self)
            var data: Data?
            if let raw { data = await Photos.compress(raw) }
            guard !Task.isCancelled else { return }
            isLoading = false
            if let data { set(data) } else { failed = true }
        }
    }
}

extension View {
    func cropper(_ draft: PhotoDraft) -> some View {
        fullScreenCover(isPresented: Binding { draft.isCropping } set: { draft.isCropping = $0 }) {
            if let original = draft.original { CropScreen(image: original) { draft.crop(to: $0) } }
        }
    }
}

/// 写真を拡大・移動して、枠の中だけを切り抜く
struct CropScreen: View {
    enum Ratio: String, CaseIterable, Identifiable {
        case square, landscape, wide

        var id: String { rawValue }
        var title: String { self == .square ? "正方形" : self == .landscape ? "4:3" : "16:9" }
        var value: CGFloat { self == .square ? 1 : self == .landscape ? 4 / 3 : 16 / 9 }
    }

    let image: UIImage
    let onDone: (CGRect) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var ratio: Ratio
    @State private var area = CropArea()

    init(image: UIImage, onDone: @escaping (CGRect) -> Void) {
        self.image = image
        self.onDone = onDone
        let value = image.size.width / max(image.size.height, 1)
        _ratio = State(initialValue: value < 1.15 ? .square : value < 1.55 ? .landscape : .wide)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                GeometryReader { geo in
                    let frame = frame(in: geo.size)
                    CropView(image: image, frame: frame, area: area)
                        .overlay {
                            Path { path in
                                path.addRect(CGRect(origin: .zero, size: geo.size))
                                path.addRoundedRect(in: frame, cornerSize: CGSize(width: 18, height: 18))
                            }
                            .fill(Color(.systemBackground).opacity(0.72), style: FillStyle(eoFill: true))
                            .allowsHitTesting(false)
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 18)
                                .strokeBorder(.white, lineWidth: 2)
                                .shadow(color: .black.opacity(0.35), radius: 3)
                                .frame(width: frame.width, height: frame.height)
                                .allowsHitTesting(false)
                        }
                }
                .clipped()

                Picker("縦横の比率", selection: $ratio) {
                    ForEach(Ratio.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 300)

                Text("写真を動かしたり、2本の指で広げたりして合わせます")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 20)
            .tint(Color.brand)
            .navigationTitle("切り抜き")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onDone(area.rect)
                        dismiss()
                    } label: {
                        Label("完了", image: "q-check")
                    }
                }
            }
        }
        .tint(Color.primary)
    }

    private func frame(in size: CGSize) -> CGRect {
        let width = max(1, min(size.width - 40, (size.height - 24) * ratio.value))
        let height = width / ratio.value
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }
}

/// いま枠に入っている範囲(写真の画素の単位)
@MainActor final class CropArea {
    fileprivate weak var scroll: UIScrollView?
    fileprivate var frame = CGRect.zero

    var rect: CGRect {
        guard let scroll, scroll.zoomScale > 0 else { return .zero }
        return CGRect(x: (scroll.contentOffset.x + frame.minX) / scroll.zoomScale, y: (scroll.contentOffset.y + frame.minY) / scroll.zoomScale,
                      width: frame.width / scroll.zoomScale, height: frame.height / scroll.zoomScale)
    }
}

private struct CropView: UIViewRepresentable {
    let image: UIImage
    let frame: CGRect
    let area: CropArea

    func makeCoordinator() -> Coordinator { Coordinator(UIImageView(image: image)) }

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.delegate = context.coordinator
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.showsHorizontalScrollIndicator = false
        scroll.showsVerticalScrollIndicator = false
        scroll.alwaysBounceVertical = true
        scroll.alwaysBounceHorizontal = true
        scroll.decelerationRate = .fast
        scroll.isAccessibilityElement = true
        scroll.accessibilityLabel = "切り抜く写真"
        scroll.addSubview(context.coordinator.view)
        scroll.contentSize = image.size
        area.scroll = scroll
        return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) {
        guard area.frame != frame, frame.width > 1, image.size.width > 0, image.size.height > 0 else { return }
        area.frame = frame
        scroll.contentInset = UIEdgeInsets(top: frame.minY, left: frame.minX, bottom: frame.minY, right: frame.minX)
        // 枠をちょうど埋める大きさから始める。これより小さくはできない
        let fit = max(frame.width / image.size.width, frame.height / image.size.height)
        scroll.minimumZoomScale = fit
        scroll.maximumZoomScale = fit * 5
        scroll.zoomScale = fit
        scroll.contentOffset = CGPoint(x: (image.size.width * fit - frame.width) / 2 - frame.minX,
                                       y: (image.size.height * fit - frame.height) / 2 - frame.minY)
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        let view: UIImageView
        init(_ view: UIImageView) { self.view = view }
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { view }
    }
}
