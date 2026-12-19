import UIKit
import PDFKit
import UniformTypeIdentifiers

/// 导入的题目文件（PDF 或单张图片）。PDF 页面按需渲染成图片，作为书写区背景。
final class ImportedDocument {
    enum ImportError: LocalizedError {
        case unreadable
        case empty

        var errorDescription: String? {
            switch self {
            case .unreadable: return "无法读取这个文件。"
            case .empty: return "这个文件里没有页面。"
            }
        }
    }

    private enum Source {
        case pdf(PDFDocument)
        case image(UIImage)
    }

    /// 渲染 PDF 页面的宽度（point）。thumbnail 按屏幕倍率出图，2x 屏约 2200 像素宽。
    static let renderPointWidth: CGFloat = 1100

    let name: String
    private let source: Source
    private let cache = NSCache<NSNumber, UIImage>()

    private init(name: String, source: Source) {
        self.name = name
        self.source = source
        cache.countLimit = 3   // 每页图片约 25 MB，只缓存当前页附近几页
    }

    var pageCount: Int {
        switch source {
        case .pdf(let pdf): return pdf.pageCount
        case .image: return 1
        }
    }

    /// 第 `index` 页的图片（从 0 开始）。
    func image(at index: Int) -> UIImage {
        switch source {
        case .image(let image):
            return image
        case .pdf(let pdf):
            if let cached = cache.object(forKey: NSNumber(value: index)) { return cached }
            guard let page = pdf.page(at: index) else { return UIImage() }
            let rendered = Self.render(page)
            cache.setObject(rendered, forKey: NSNumber(value: index))
            return rendered
        }
    }

    /// 从文件选择器给出的 URL 读取。先把数据读进内存，避免离开安全作用域后无法访问。
    static func load(from url: URL) throws -> ImportedDocument {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw ImportError.unreadable }

        let name = url.deletingPathExtension().lastPathComponent
        let isPDF = UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) ?? false

        if isPDF {
            guard let pdf = PDFDocument(data: data) else { throw ImportError.unreadable }
            guard pdf.pageCount > 0 else { throw ImportError.empty }
            return ImportedDocument(name: name, source: .pdf(pdf))
        } else {
            guard let image = UIImage(data: data) else { throw ImportError.unreadable }
            return ImportedDocument(name: name, source: .image(image))
        }
    }

    private static func render(_ page: PDFPage) -> UIImage {
        let bounds = page.bounds(for: .cropBox)
        let rotated = abs(page.rotation) % 180 == 90
        let pageSize = rotated ? CGSize(width: bounds.height, height: bounds.width) : bounds.size
        guard pageSize.width > 0, pageSize.height > 0 else { return UIImage() }
        let scale = renderPointWidth / pageSize.width
        let target = CGSize(width: renderPointWidth, height: (pageSize.height * scale).rounded())
        // thumbnail 会处理页面旋转，并填充白色背景。
        return page.thumbnail(of: target, for: .cropBox)
    }
}
