import SwiftUI
import PencilKit
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var document: ImportedDocument?
    @State private var pageIndex = 0
    /// 每页的笔迹（任务 1 只保存在内存中；持久化在任务 7）。
    @State private var drawings: [Int: PKDrawing] = [:]
    @State private var showImporter = false
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            Group {
                if let document {
                    PageCanvasView(
                        pageImage: document.image(at: pageIndex),
                        pageKey: pageIndex,
                        drawing: drawingBinding(for: pageIndex)
                    )
                    .ignoresSafeArea(edges: .bottom)
                    // 换文件时重建画布，避免沿用上一个文件的背景和笔迹。
                    .id(ObjectIdentifier(document))
                } else {
                    emptyState
                }
            }
            .navigationTitle(document?.name ?? "做题")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .fileImporter(isPresented: $showImporter,
                      allowedContentTypes: [.pdf, .image],
                      allowsMultipleSelection: false) { result in
            handleImport(result)
        }
        .alert("导入失败",
               isPresented: Binding(get: { importError != nil },
                                    set: { if !$0 { importError = nil } })) {
            Button("好", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("还没有题目", systemImage: "doc.richtext")
        } description: {
            Text("导入 PDF 或图片后，就可以用 Apple Pencil 在题目上直接书写。")
        } actions: {
            Button("导入题目") { showImporter = true }
                .buttonStyle(.borderedProminent)
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if let document, document.pageCount > 1 {
                Button {
                    pageIndex -= 1
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(pageIndex == 0)
                .accessibilityLabel("上一页")

                Text("\(pageIndex + 1) / \(document.pageCount)")
                    .monospacedDigit()

                Button {
                    pageIndex += 1
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(pageIndex >= document.pageCount - 1)
                .accessibilityLabel("下一页")
            }

            Button {
                showImporter = true
            } label: {
                Label("导入题目", systemImage: "square.and.arrow.down")
            }
        }
    }

    private func drawingBinding(for page: Int) -> Binding<PKDrawing> {
        Binding(
            get: { drawings[page] ?? PKDrawing() },
            set: { drawings[page] = $0 }
        )
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let loaded = try ImportedDocument.load(from: url)
                drawings = [:]
                pageIndex = 0
                document = loaded
            } catch {
                importError = error.localizedDescription
            }
        case .failure(let error):
            importError = error.localizedDescription
        }
    }
}
