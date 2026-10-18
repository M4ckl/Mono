import SwiftUI

/// The chart line: a monotone cubic spline through the points, so it never overshoots a day's value.
/// Shared by `SpendingLineChart` and the widget.
nonisolated enum MonotonePath {
    /// `damping` < 1 flattens the tangents for a calmer line.
    static func smooth(_ pts: [CGPoint], damping: CGFloat = 0.62) -> Path {
        var path = Path()
        guard let first = pts.first else { return path }
        path.move(to: first)
        let n = pts.count
        // Points at the same x (a zero-width canvas) would divide by zero below.
        guard n > 1, zip(pts, pts.dropFirst()).allSatisfy({ $0.x != $1.x }) else { return path }

        let slopes = (0..<n - 1).map { i in
            (pts[i + 1].y - pts[i].y) / (pts[i + 1].x - pts[i].x)
        }
        var tangents = [CGFloat](repeating: 0, count: n)
        tangents[0] = slopes[0]
        tangents[n - 1] = slopes[n - 2]
        for i in 1..<n - 1 {
            tangents[i] = slopes[i - 1] * slopes[i] <= 0 ? 0 : (slopes[i - 1] + slopes[i]) / 2
        }
        for i in 0..<n - 1 {
            guard slopes[i] != 0 else {
                tangents[i] = 0
                tangents[i + 1] = 0
                continue
            }
            let a = tangents[i] / slopes[i]
            let b = tangents[i + 1] / slopes[i]
            let h = a * a + b * b
            if h > 9 {
                let k = 3 / h.squareRoot()
                tangents[i] = k * a * slopes[i]
                tangents[i + 1] = k * b * slopes[i]
            }
        }

        for i in 0..<n - 1 {
            let p0 = pts[i], p1 = pts[i + 1]
            let dx = (p1.x - p0.x) / 3
            let t0 = tangents[i] * damping
            let t1 = tangents[i + 1] * damping
            path.addCurve(to: p1,
                          control1: CGPoint(x: p0.x + dx, y: p0.y + t0 * dx),
                          control2: CGPoint(x: p1.x - dx, y: p1.y - t1 * dx))
        }
        return path
    }
}
