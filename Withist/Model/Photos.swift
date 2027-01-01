import ImageIO
import UIKit
import UniformTypeIdentifiers

enum Photos {
    /// 共有のサーバーが1枚で受け取れる大きさ
    static let maxBytes = 1_400_000
    private static let cache = NSCache<NSString, UIImage>()

    /// 表示する大きさに縮めて読み込む
    static func image(_ data: Data, key: String, maxPixel: CGFloat) async -> UIImage? {
        let id = "\(key)@\(Int(maxPixel))" as NSString
        if let hit = cache.object(forKey: id) { return hit }
        let image = await Task.detached(priority: .userInitiated) { downsample(data, maxPixel: maxPixel).map { UIImage(cgImage: $0) } }.value
        if let image { cache.setObject(image, forKey: id) }
        return image
    }

    /// 保存用に長辺1600pxのJPEGへ縮める。位置情報などの付加情報も落ちる
    static func compress(_ data: Data) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            downsample(data, maxPixel: 1600).flatMap { jpeg(UIImage(cgImage: $0), quality: 0.82) }
        }.value
    }

    /// 写真の一部を切り取る
    static func crop(_ image: UIImage, to rect: CGRect) -> Data? {
        let bounds = CGRect(x: 0, y: 0, width: image.cgImage?.width ?? 0, height: image.cgImage?.height ?? 0)
        let rect = rect.integral.intersection(bounds)
        guard rect.width >= 1, rect.height >= 1, let cut = image.cgImage?.cropping(to: rect) else { return nil }
        return jpeg(UIImage(cgImage: cut), quality: 0.88)
    }

    /// 大きすぎる写真を、共有できる大きさに収める
    static func fit(_ data: Data) -> Data? {
        data.count <= maxBytes ? data : downsample(data, maxPixel: 1600).flatMap { jpeg(UIImage(cgImage: $0), quality: 0.82) }
    }

    nonisolated private static func jpeg(_ image: UIImage, quality: CGFloat) -> Data? {
        var quality = quality, data = image.jpegData(compressionQuality: quality)
        while let now = data, now.count > maxBytes, quality > 0.2 {
            quality -= 0.15
            data = image.jpegData(compressionQuality: quality)
        }
        return data
    }

    nonisolated private static func downsample(_ data: Data, maxPixel: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ] as CFDictionary)
    }
}
