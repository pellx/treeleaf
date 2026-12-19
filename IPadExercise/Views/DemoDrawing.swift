#if DEBUG
import PencilKit
import UIKit

/// 调试用：生成固定位置的笔迹，检查笔迹与题目页面是否对齐。
enum DemoDrawing {
    static func rectangle(_ rect: CGRect) -> PKDrawing {
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.minY),
        ]
        // 每条边插值多个点，让笔迹是直线。
        var points: [PKStrokePoint] = []
        var t: TimeInterval = 0
        for (a, b) in zip(corners, corners.dropFirst()) {
            for step in 0..<20 {
                let f = CGFloat(step) / 20
                let p = CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
                points.append(PKStrokePoint(location: p, timeOffset: t, size: CGSize(width: 6, height: 6),
                                            opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2))
                t += 0.01
            }
        }
        let path = PKStrokePath(controlPoints: points, creationDate: Date())
        let stroke = PKStroke(ink: PKInk(.pen, color: .systemRed), path: path)
        return PKDrawing(strokes: [stroke])
    }
}
#endif
