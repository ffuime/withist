import SwiftUI

/// 写真を拡大・移動して、枠の中だけを切り抜く。この画面だけは、いつも黒い背景にする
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
        let value = image.displayRatio
        _ratio = State(initialValue: value < 1.15 ? .square : value < 1.55 ? .landscape : .wide)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                GeometryReader { geo in
                    let frame = frame(in: geo.size)
                    CropView(image: image, frame: frame, area: area)
                        .overlay {
                            CropShade(hole: frame)
                                .fill(.black, style: FillStyle(eoFill: true))
                                .opacity(area.isIdle ? 1 : 0.5)
                                .animation(.easeInOut(duration: area.isIdle ? 0.6 : 0.15), value: area.isIdle)
                                .allowsHitTesting(false)
                        }
                        .overlay {
                            CropShade(hole: frame, isBorder: true)
                                .stroke(.white, lineWidth: 2)
                                .allowsHitTesting(false)
                        }
                        .animation(CropArea.move, value: ratio)
                }
                .clipped()

                Picker("縦横の比率", selection: $ratio) {
                    ForEach(Ratio.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 300)
            }
            .padding(.bottom, 20)
            .background(Color.black.ignoresSafeArea())
            .tint(Color.brand)
            .navigationTitle("切り抜き")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Label("閉じる", image: "q-close") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ConfirmButton(title: "完了") {
                        onDone(area.rect)
                        dismiss()
                    }
                }
            }
        }
        .tint(Color.primary)
        // preferredColorScheme だと、後ろの画面まで暗くなって戻らない
        .environment(\.colorScheme, .dark)
        .background { DarkScreen() }
    }

    private func frame(in size: CGSize) -> CGRect {
        let width = max(1, min(size.width - 40, (size.height - 24) * ratio.value))
        let height = width / ratio.value
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }
}

/// 入っている画面だけをダークにする
private struct DarkScreen: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            darken()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            darken()
        }

        private func darken() {
            var top = parent
            while let next = top?.parent { top = next }
            top?.overrideUserInterfaceStyle = .dark
        }
    }
}

/// 枠の外を覆う影と、枠の線。比率を変えたときに、形がなめらかに変わる
private struct CropShade: Shape {
    var hole: CGRect
    var isBorder = false

    var animatableData: CGRect.AnimatableData {
        get { hole.animatableData }
        set { hole.animatableData = newValue }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            if !isBorder { path.addRect(rect) }
            path.addRoundedRect(in: hole, cornerSize: CGSize(width: 18, height: 18))
        }
    }
}

/// いま枠に入っている範囲と、動きが止まっているかどうか
@MainActor @Observable
final class CropArea {
    static let move = Animation.smooth(duration: 0.4)

    /// しばらく動きがないと true になり、枠の外が真っ黒になる
    private(set) var isIdle = false
    @ObservationIgnored fileprivate weak var scroll: UIScrollView?
    @ObservationIgnored fileprivate var frame = CGRect.zero
    @ObservationIgnored private var timer: Task<Void, Never>?

    /// 写真の画素の単位
    var rect: CGRect {
        guard let scroll, scroll.zoomScale > 0 else { return .zero }
        return CGRect(x: (scroll.contentOffset.x + frame.minX) / scroll.zoomScale, y: (scroll.contentOffset.y + frame.minY) / scroll.zoomScale,
                      width: frame.width / scroll.zoomScale, height: frame.height / scroll.zoomScale)
    }

    fileprivate func touch() {
        if isIdle { isIdle = false }
        timer?.cancel()
        timer = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { isIdle = true }
        }
    }
}

private struct CropView: UIViewRepresentable {
    let image: UIImage
    let frame: CGRect
    let area: CropArea

    func makeCoordinator() -> Coordinator { Coordinator(UIImageView(image: image), area: area) }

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
        let size = image.size
        guard area.frame != frame, frame.width > 1, size.width > 0, size.height > 0 else { return }
        let isFirst = area.frame == .zero
        // いま枠の中央にある写真の位置を覚えておき、枠の形を変えても中央に残す
        let old = area.rect
        let center = isFirst ? CGPoint(x: size.width / 2, y: size.height / 2) : CGPoint(x: old.midX, y: old.midY)
        // 枠をちょうど埋める大きさから始める。これより小さくはできない
        let fit = max(frame.width / size.width, frame.height / size.height)
        let zoom = isFirst ? fit : min(max(scroll.zoomScale, fit), fit * 5)
        area.frame = frame

        let frame = frame
        func apply() {
            scroll.contentInset = UIEdgeInsets(top: frame.minY, left: frame.minX, bottom: frame.minY, right: frame.minX)
            scroll.minimumZoomScale = fit
            scroll.maximumZoomScale = fit * 5
            scroll.zoomScale = zoom
            func offset(_ center: CGFloat, _ length: CGFloat, _ hole: CGFloat, _ inset: CGFloat) -> CGFloat {
                min(max(center * zoom - hole / 2, 0), max(length * zoom - hole, 0)) - inset
            }
            scroll.contentOffset = CGPoint(x: offset(center.x, size.width, frame.width, frame.minX),
                                           y: offset(center.y, size.height, frame.height, frame.minY))
        }
        if isFirst { apply() } else { UIView.animate(CropArea.move, changes: apply) }
        // 画面を描いている最中に状態を変えないよう、次の番に回す
        Task { area.touch() }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        let view: UIImageView
        private let area: CropArea

        init(_ view: UIImageView, area: CropArea) {
            self.view = view
            self.area = area
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { view }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            if scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating || scrollView.isZooming { area.touch() }
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            if scrollView.isZooming || scrollView.isZoomBouncing { area.touch() }
        }
    }
}
