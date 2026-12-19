import SwiftUI
import PencilKit

/// 一页题目 + 书写区：题目图片作为 PKCanvasView 的背景，随缩放一起移动。
struct PageCanvasView: UIViewRepresentable {
    let pageImage: UIImage
    /// 页面标识；变化时切换背景图并载入该页的笔迹。
    let pageKey: Int
    @Binding var drawing: PKDrawing
    /// 每次笔迹变化（新笔画、擦除、撤销）时调用。之后的停顿检测在这里记录"最后一笔时间"。
    var onDrawingChanged: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> PageCanvas {
        let canvas = PageCanvas()
        canvas.delegate = context.coordinator

        #if targetEnvironment(simulator)
        canvas.drawingPolicy = .anyInput   // 模拟器里没有 Pencil，允许鼠标书写方便测试
        #else
        canvas.drawingPolicy = .pencilOnly // 真机：只用 Pencil 写，手指滚动/缩放
        #endif

        // 页面始终是白底：固定浅色外观，否则深色模式下黑色笔迹会被反转成白色。
        canvas.overrideUserInterfaceStyle = .light

        let picker = context.coordinator.toolPicker
        picker.colorUserInterfaceStyle = .light
        picker.addObserver(canvas)
        picker.addObserver(context.coordinator)
        picker.setVisible(true, forFirstResponder: canvas)
        context.coordinator.canvas = canvas

        context.coordinator.load(page: pageImage, key: pageKey, drawing: drawing, into: canvas)
        return canvas
    }

    func updateUIView(_ canvas: PageCanvas, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.currentKey != pageKey {
            context.coordinator.load(page: pageImage, key: pageKey, drawing: drawing, into: canvas)
        }
        // 文件选择器、弹窗关闭后重新显示工具栏。
        if canvas.window != nil, !canvas.isFirstResponder {
            canvas.becomeFirstResponder()
        }
    }

    static func dismantleUIView(_ canvas: PageCanvas, coordinator: Coordinator) {
        coordinator.toolPicker.setVisible(false, forFirstResponder: canvas)
        coordinator.toolPicker.removeObserver(canvas)
        coordinator.toolPicker.removeObserver(coordinator)
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate, PKToolPickerObserver {
        var parent: PageCanvasView
        let toolPicker = PKToolPicker()
        weak var canvas: PageCanvas?
        private(set) var currentKey: Int?
        private var isLoading = false

        init(parent: PageCanvasView) {
            self.parent = parent
        }

        func load(page: UIImage, key: Int, drawing: PKDrawing, into canvas: PageCanvas) {
            isLoading = true
            currentKey = key
            canvas.setPage(page)
            canvas.drawing = drawing
            canvas.undoManager?.removeAllActions() // 撤销不能跨页
            isLoading = false
        }

        /// 工具栏停靠在底部时，留出空间让页面底部能滚动出来。
        func toolPickerFramesObscuredDidChange(_ toolPicker: PKToolPicker) {
            guard let canvas else { return }
            let obscured = toolPicker.frameObscured(in: canvas)
            canvas.contentInset.bottom = obscured.isNull ? 0 : obscured.height
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            guard !isLoading else { return }
            parent.drawing = canvasView.drawing
            parent.onDrawingChanged?()
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            (scrollView as? PageCanvas)?.layoutPage()
        }
    }
}

/// 带背景页面的画布。页面逻辑宽度固定为 `pageWidth`，笔迹坐标都在这个坐标系里，
/// 因此旋转屏幕或换设备后笔迹仍然和题目对齐。
final class PageCanvas: PKCanvasView {
    static let pageWidth: CGFloat = 1000

    private let pageImageView = UIImageView()
    private var pageSize = CGSize(width: PageCanvas.pageWidth, height: PageCanvas.pageWidth * 1.414)
    private var fittedWidth: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        // 必须透明：PKCanvasView 会把背景色画在内部的笔迹层上，盖住下面的页面图片。
        // 灰色底由 SwiftUI 外层的 .background 提供。
        backgroundColor = .clear
        isOpaque = false
        contentInsetAdjustmentBehavior = .never
        alwaysBounceVertical = true
        pageImageView.contentMode = .scaleToFill
        pageImageView.backgroundColor = .white
        pageImageView.layer.shadowColor = UIColor.black.cgColor
        pageImageView.layer.shadowOpacity = 0.15
        pageImageView.layer.shadowRadius = 4
        pageImageView.layer.shadowOffset = .zero
        insertSubview(pageImageView, at: 0)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setPage(_ image: UIImage) {
        pageImageView.image = image
        let w = image.size.width, h = image.size.height
        if w > 0, h > 0 {
            pageSize = CGSize(width: Self.pageWidth, height: Self.pageWidth * h / w)
        }
        fittedWidth = 0          // 换页后重新适配宽度并回到页顶
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width > 0, bounds.width != fittedWidth {
            fitToWidth()
        }
        layoutPage()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            DispatchQueue.main.async { [weak self] in _ = self?.becomeFirstResponder() }
        }
    }

    /// 页面宽度铺满画布宽度。
    private func fitToWidth() {
        let wasFitted = fittedWidth > 0
        let relative = wasFitted ? zoomScale / (fittedWidth / Self.pageWidth) : 1
        fittedWidth = bounds.width
        let fit = bounds.width / Self.pageWidth
        minimumZoomScale = fit * 0.5
        maximumZoomScale = fit * 4
        setZoomScale(fit * relative, animated: false)
        if !wasFitted { contentOffset = .zero }
    }

    /// 让背景图和内容区域跟随当前缩放比例。
    func layoutPage() {
        let size = CGSize(width: pageSize.width * zoomScale, height: pageSize.height * zoomScale)
        let frame = CGRect(origin: .zero, size: size)
        if pageImageView.frame != frame {
            pageImageView.frame = frame
            pageImageView.layer.shadowPath = UIBezierPath(rect: CGRect(origin: .zero, size: size)).cgPath
        }
        if contentSize != size { contentSize = size }
        if subviews.first !== pageImageView { sendSubviewToBack(pageImageView) }
    }
}
