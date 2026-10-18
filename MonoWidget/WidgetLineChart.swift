import SwiftUI

/// The month's daily totals as the app's monotone line with a soft area, drawn up to `today`; flat when empty.
struct WidgetLineChart: View {
    let values: [Double]
    /// Index of today; later days aren't drawn. `nil` draws every day.
    let today: Int?

    private var drawn: [Double] {
        guard let today else { return values }
        return Array(values.prefix(today + 1))
    }

    var body: some View {
        Canvas { context, size in
            let peak = values.max() ?? 0
            let points = positions(in: size, peak: peak)
            guard let first = points.first, let last = points.last else { return }
            let line = MonotonePath.smooth(points)

            var area = line
            area.addLine(to: CGPoint(x: last.x, y: size.height))
            area.addLine(to: CGPoint(x: first.x, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .linearGradient(
                Gradient(colors: [Color.primary.opacity(0.2), Color.primary.opacity(0)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            context.stroke(line, with: .color(.primary),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(x: last.x - 3.5, y: last.y - 3.5, width: 7, height: 7)), with: .color(.primary))
        }
    }

    /// Days spread over the month's full width, so the line stops at today's position.
    private func positions(in size: CGSize, peak: Double) -> [CGPoint] {
        let step = values.count > 1 ? (size.width - 10) / CGFloat(values.count - 1) : 0
        let inset: CGFloat = 5
        return drawn.enumerated().map { index, value in
            // A month with nothing spent yet is a flat line along the bottom.
            let share = peak > 0 ? CGFloat(value / peak) : 0
            return CGPoint(x: inset + CGFloat(index) * step,
                           y: inset + (size.height - inset * 2) * (1 - share))
        }
    }
}
