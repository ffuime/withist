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
