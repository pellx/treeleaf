# 核对记录

每轮核对追加在下面。

## 第 1 轮：T0 + T1（代码阅读核对，未编译）

> 本机没有 Xcode / Swift 编译器，以下结论全部来自逐行阅读。编译相关检查（API 名称与签名、`PKCanvasView` 子类的 init、`UIViewRepresentable`、`@ToolbarContentBuilder`、`ContentUnavailableView`、`fileImporter`、XcodeGen 键名）**没有发现会导致编译失败的问题**。最终仍以 Mac 上 `xcodebuild build` 为准。

### 问题列表

1. **必须修**：在第 0 页时再导入一个新文件，画布不会刷新，旧题目和旧笔迹都还留在画面上。
   - 位置：`PageCanvasView.swift:35`，`ContentView.swift:17-21`、`ContentView.swift:100-103`
   - 原因：`updateUIView` 只比较 `pageKey`（即页码）。从第 0 页导入新文件后 `pageIndex` 仍是 0，于是不会调用 `load`。结果是背景还是旧图，画布里还是旧笔迹；下一笔写下去，旧笔迹会被一起存进新文件的 `drawings[0]`。单张图片永远在第 0 页，所以连续导入两张图片**一定**会出这个问题。
   - 修法（二选一）：
     - 在 `PageCanvasView(...)` 上加 `.id(ObjectIdentifier(document))`，换文件时整个画布连同 Coordinator 和 ToolPicker 一起重建；
     - 或者把 `pageKey` 改成包含文件身份的 `Hashable` 值，例如 `struct PageKey: Hashable { let doc: ObjectIdentifier; let page: Int }`。
2. **必须修**：iPad 处于深色模式时，墨迹在白色题目页上看不见。
   - 位置：`PageCanvasView.swift:84-97`
   - 原因：深色模式下 PencilKit 会把墨迹颜色自动反转（黑笔显示成白色），而背景页始终是白底。
   - 修法：在 `PageCanvas.init` 里加 `overrideUserInterfaceStyle = .light`；在 `makeUIView` 里加 `picker.colorUserInterfaceStyle = .light`。
3. **建议**：切换页面后，撤销栈里还留着上一页的操作，此时撤销可能改动当前页，或者出现异常行为。
   - 位置：`PageCanvasView.swift:55-61`
   - 修法：在 `load` 里设置完 `canvas.drawing` 之后，调用 `canvas.undoManager?.removeAllActions()`。
4. **建议**：给 T3 打基础，载入笔迹时的保护要更稳。
   - 位置：`PageCanvasView.swift:55-67`
   - 原因：`isLoading` 只有在 `canvasViewDrawingDidChange` 被**同步**回调时才有效。如果回调是异步发出的，程序载入笔迹会被误记成"新的一笔"，进而把最后一笔时间算错。
   - 修法：在 Coordinator 里记下 `loadedDrawing`；在回调里先判断 `canvasView.drawing == loadedDrawing`，相等就直接 return（`PKDrawing` 本身是 `Equatable`）。
5. **建议**：第一响应者只在 `didMoveToWindow` 时申请一次。弹出文件选择器或提示框后，焦点可能没有还给画布，工具栏就不再出现。
   - 位置：`PageCanvasView.swift:121-126`、`PageCanvasView.swift:33-38`
   - 修法：在 `updateUIView` 末尾加一行：`if canvas.window != nil, !canvas.isFirstResponder { canvas.becomeFirstResponder() }`。
6. **建议**：PDF 渲染图可能非常占内存。
   - 位置：`ImportedDocument.swift:79-88`、`ImportedDocument.swift:34`
   - 原因：`PDFPage.thumbnail(of:)` 很可能按屏幕倍率（2x）渲染，那样一页就是 4000×5600 像素，约 90 MB；缓存最多保留 6 页，`countLimit` 只限制张数，不限制字节数。
   - 修法：改用 `UIGraphicsImageRenderer` 自己渲染，并设置 `format.scale = 1`（先填白底，再 `ctx.cgContext` 翻转坐标后调用 `page.draw(with: .cropBox, to:)`）；另外用 `totalCostLimit` 按字节数限制缓存。
7. **建议**：工具栏停靠在底部时会挡住页面底部，而且因为设置了 `contentInsetAdjustmentBehavior = .never`，被挡住的部分滚不上来。
   - 位置：`PageCanvasView.swift:88`
   - 修法：让 Coordinator 实现 `PKToolPickerObserver`，在 `toolPickerFramesObscuredDidChange` 里根据 `toolPicker.frameObscured(in: canvas)` 设置 `contentInset.bottom`。
8. **建议**：页面阴影没有设置 `shadowPath`，缩放时会触发离屏渲染，可能掉帧。
   - 位置：`PageCanvasView.swift:92-95`
   - 修法：在 `layoutPage()` 里设置 `pageImageView.layer.shadowPath = UIBezierPath(rect: CGRect(origin: .zero, size: size)).cgPath`。
9. **建议**：判断文件是不是 PDF 只看扩展名。
   - 位置：`ImportedDocument.swift:67`
   - 影响：没有扩展名的 PDF 会被当成图片，结果是提示导入失败（不会闪退）。另外，加密 PDF 能打开，但页面是空白的。
   - 修法：改成检查数据开头是否为 `%PDF`；对 `pdf.isLocked` 抛出一个单独的错误。
10. **建议**：`project.yml` 没有声明 scheme，只能靠 Xcode / xcodebuild 自动生成。
    - 位置：`project.yml:18`
    - 修法：在 target 下加 `scheme: {}`，这样生成的工程会带上共享 scheme，README 里的 `xcodebuild -scheme IPadExercise` 也就更可靠。
11. **无需修改**：以下几处已经核对过，没有问题：
    - 背景 `UIImageView` 与笔迹的对齐方式：两者都以原点为起点，并按 `pageSize × zoomScale` 缩放，与 Apple PencilKit 示例的做法一致；
    - `contentSize` 的维护；
    - 旋转时保持相对缩放比例（`fitToWidth`）；
    - `PKToolPicker` 由 Coordinator 强引用，生命周期正确，在 `dismantleUIView` 里也正确地移除了 observer；
    - 安全作用域 URL 的处理：先 `start`，`defer` 里 `stop`，数据读进内存后才离开作用域，是正确的；
    - 损坏文件会走 `throw`，然后弹出提示框。

### T0 验收

- `xcodegen generate` / `xcodebuild build` / 启动到空白首页：**阅读判断可通过**。键名都合法，`GENERATE_INFOPLIST_FILE` 和 `INFOPLIST_KEY_*` 的写法正确，首页是 `ContentUnavailableView`。仍需要在 Mac 上实际编译确认。

### T1 验收

| # | 标准 | 结论 |
|---|---|---|
| 1 | 多页 PDF 页码正确、前后翻页正常 | 达标。页码显示为 `pageIndex + 1 / pageCount`，上一页/下一页在首页和末页会正确禁用 |
| 2 | 放大后写字，缩回去仍然对齐 | 阅读判断达标，需真机确认 |
| 3 | 手指拖动只滚动、不留笔迹（真机） | 阅读判断达标（真机为 `.pencilOnly`），需真机确认 |
| 4 | 旋转后仍然对齐 | 阅读判断达标。笔迹坐标固定在 1000 宽的逻辑坐标系里，旋转只改变 `zoomScale` |
| 5 | 单张图片也能书写 | **部分达标**。第一次导入没问题；连续导入第二个文件时会出现问题 1 |
| 6 | 损坏或不支持的文件提示"导入失败"，不闪退 | 达标。加密 PDF 不会闪退，但会显示空白页（见问题 9） |
| — | 每页笔迹分开保存，翻回来还在 | 达标（在同一个文件内） |
| — | 预留 `onDrawingChanged` 回调 | 达标（建议按问题 4 加固） |

**结论**：修完问题 1 和问题 2 后，再进行 Mac 编译和真机确认。

### 第 1 轮处理结果（编码方）
- 已修：1（换文件用 `.id` 重建画布）、2（画布与工具栏固定浅色）、3（换页清空撤销栈）、5（每次更新时补回第一响应者）、6（按 point 宽度渲染，缓存降到 3 页）、7（工具栏遮挡时加底部 inset）、8（设置 shadowPath）、10（project.yml 加 scheme）。
- 推迟：4 → 放到 T3 处理（停顿检测接入时确认回调时机）；9 → 暂不处理（无扩展名 PDF、加密 PDF 少见，目前会提示导入失败或显示空白，不会闪退）。

## 第 2 轮：真机反馈「导入 PDF 后只有灰色背景」
- 原因：`PKCanvasView` 把 `backgroundColor` 画在内部笔迹层上，盖住了插在最底层的页面图片。
- 修复：画布改为透明，灰色底改由 SwiftUI 外层 `.background` 提供（commit「修复 PDF/图片页面不显示」）。
- 验证：CI 新增 iPad 模拟器截图任务（调试版 `--demo-file` 启动参数自动打开示例文件，并在页面坐标 (80,80)–(580,240) 画红框）。
  截图 `docs/screenshots/t1-pdf.png`：PDF 内容正常显示，页码 1 / 2，红框落在预期位置；图片导入同样正常。
- 待真机确认：Pencil 书写手感、手指只滚动不留笔迹、缩放与旋转后对齐。
