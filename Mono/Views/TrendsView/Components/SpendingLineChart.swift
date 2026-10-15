import SwiftUI

struct SpendingLineChart: View {
    let points: [DayPoint]
    /// Spoken with each amount; `nil` for an unknown currency.
    let currency: Currency?
    @Binding var selectedDay: Int?
    private let lineColor: Color = .primary

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    private let plotH: CGFloat = 180
    private let labelH: CGFloat = 20
    private let topInset: CGFloat = 24
    private let baseInset: CGFloat = 36
    private let unitW: CGFloat = 44
    private let amplitude: CGFloat = 0.75
    private static let tangentDamping: CGFloat = 0.62
    private let overrun: CGFloat = 400

    private var baselineY: CGFloat { topInset + (plotH - topInset - baseInset) }
    private var dataW: CGFloat { CGFloat(points.count) * unitW }
    private var contentW: CGFloat { dataW + overrun * 2 }
    private var focusIndex: Int { points.lastIndex { !$0.isFuture } ?? max(0, points.count - 1) }
    private var selectedIndex: Int? {
        selectedDay.flatMap { day in points.firstIndex { $0.day == day } }
    }

    var body: some View {
        let peak = points.map(\.plotValue).max() ?? 0

        if peak <= 0 {
            Text("No spending this month yet")
                .scaledFont(size: 14, weight: .medium)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: plotH * 0.6)
                .padding(.horizontal, 20)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    chart(maxV: peak)
                }
                .frame(height: plotH + labelH + 12)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Daily spending")
                .accessibilityValue(accessibilityValue)
                .accessibilityHint("Swipe up or down to step through the days")
                .accessibilityAdjustableAction(stepSelection)
                .task {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    proxy.scrollTo(focusIndex, anchor: .center)
                }
                .onChange(of: selectedDay) {
                    guard voiceOverEnabled, let index = selectedIndex else { return }
                    withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(index, anchor: .center) }
                }
            }
        }
    }

    private func chart(maxV: Double) -> some View {
        let pts = positions(maxV: maxV)
        let sel = selectedIndex

        return VStack(spacing: 10) {
            Canvas { ctx, _ in
                drawGuidelines(&ctx)
                if let sel { drawColumnGlow(&ctx, atX: pts[sel].x) }
                drawArea(&ctx, points: pts)
                ctx.stroke(edgeExtended(pts),
                           with: .color(lineColor),
                           style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                if let sel { drawMarker(&ctx, at: pts[sel]) }
            }
            .frame(width: contentW, height: plotH)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { location in
                let idx = min(max(Int((location.x - overrun) / unitW), 0), points.count - 1)
                let day = points[idx].day
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    selectedDay = (selectedDay == day) ? nil : day
                }
            }

            axisLabels(selected: sel)
        }
        .frame(width: contentW)
        .padding(.horizontal, -overrun)
    }

    private var accessibilityValue: String {
        guard let index = selectedIndex ?? (points.isEmpty ? nil : focusIndex) else { return "" }
        let point = points[index]
        let amount = "\(point.amount.amountText) \(currency?.rawValue ?? "")".trimmingCharacters(in: .whitespaces)
        return String(localized: "Day \(point.day), \(amount)")
    }

    private func stepSelection(_ direction: AccessibilityAdjustmentDirection) {
        guard !points.isEmpty else { return }
        let current = selectedIndex ?? focusIndex
        let next: Int
        switch direction {
        case .increment: next = min(current + 1, points.count - 1)
        case .decrement: next = max(current - 1, 0)
        @unknown default: return
        }
        selectedDay = points[next].day
    }

    private func drawGuidelines(_ ctx: inout GraphicsContext) {
        let color = Color.primary.opacity(colorScheme == .dark ? 0.22 : 0.05)
        let top: CGFloat = 8
        let bottom = plotH - 2
        let gradient = Gradient(stops: [
            .init(color: color.opacity(0), location: 0),
            .init(color: color, location: 0.35),
            .init(color: color, location: 0.65),
            .init(color: color.opacity(0), location: 1)
        ])

        for i in points.indices {
            let x = overrun + (CGFloat(i) + 0.5) * unitW
            var g = Path()
            g.move(to: CGPoint(x: x, y: top))
            g.addLine(to: CGPoint(x: x, y: bottom))
            ctx.stroke(g, with: .linearGradient(
                gradient,
                startPoint: CGPoint(x: x, y: top),
                endPoint: CGPoint(x: x, y: bottom)), lineWidth: 1)
        }
    }

    private func drawColumnGlow(_ ctx: inout GraphicsContext, atX x: CGFloat) {
        let width: CGFloat = 56
        let rect = CGRect(x: x - width / 2, y: 0, width: width, height: plotH)
        let gradient = Gradient(stops: [
            .init(color: Color.primary.opacity(0), location: 0),
            .init(color: Color.primary.opacity(0.16), location: 0.5),
            .init(color: Color.primary.opacity(0), location: 1)
        ])
        ctx.fill(Path(rect), with: .linearGradient(
            gradient,
            startPoint: CGPoint(x: x, y: 0),
            endPoint: CGPoint(x: x, y: plotH)))
    }

    private func edgeExtended(_ pts: [CGPoint]) -> Path {
        guard let first = pts.first, let last = pts.last else { return Path() }
        var p = Path()
        p.move(to: CGPoint(x: 0, y: first.y))
        p.addLine(to: first)
        p.addPath(Self.smooth(pts))
        p.addLine(to: CGPoint(x: contentW, y: last.y))
        return p
    }

    private func drawArea(_ ctx: inout GraphicsContext, points: [CGPoint]) {
        guard let first = points.first, let last = points.last else { return }
        var area = Self.smooth(points)
        area.addLine(to: CGPoint(x: contentW, y: last.y))
        area.addLine(to: CGPoint(x: contentW, y: plotH))
        area.addLine(to: CGPoint(x: 0, y: plotH))
        area.addLine(to: CGPoint(x: 0, y: first.y))
        area.closeSubpath()

        let crest = (points.map(\.y).min() ?? topInset) - 6
        ctx.fill(area, with: .linearGradient(
            Gradient(stops: [
                .init(color: lineColor.opacity(0.22), location: 0.0),
                .init(color: lineColor.opacity(0.10), location: 0.5),
                .init(color: lineColor.opacity(0.0), location: 1.0)
            ]),
            startPoint: CGPoint(x: 0, y: crest),
            endPoint: CGPoint(x: 0, y: plotH)))
    }

    private func drawMarker(_ ctx: inout GraphicsContext, at p: CGPoint) {
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18)),
                 with: .color(lineColor.opacity(0.25)))
        let dot = Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10))
        ctx.fill(dot, with: .color(lineColor))
        ctx.stroke(dot, with: .color(colorScheme == .dark ? .black : .white), lineWidth: 2)
    }
    
    private func axisLabels(selected: Int?) -> some View {
        HStack(spacing: 0) {
            ForEach(points.indices, id: \.self) { i in
                Text(verbatim: "\(points[i].day)")
                    .scaledFont(size: 10, weight: i == selected ? .bold : .medium)
                    .foregroundStyle(labelColor(i, selected: selected))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: unitW)
                    .id(i)
            }
        }
        .padding(.leading, overrun)
        .frame(width: contentW, alignment: .leading)
    }

    private func labelColor(_ i: Int, selected: Int?) -> Color {
        if i == selected { return .primary }
        let muted = Color.mutedText(for: colorScheme)
        return points[i].isFuture ? muted.opacity(0.45) : muted
    }

    private func positions(maxV: Double) -> [CGPoint] {
        let span = (plotH - topInset - baseInset) * amplitude
        return points.enumerated().map { i, point in
            CGPoint(x: overrun + (CGFloat(i) + 0.5) * unitW,
                    y: baselineY - CGFloat(point.plotValue / maxV) * span)
        }
    }

    private static func smooth(_ pts: [CGPoint]) -> Path {
        var path = Path()
        guard let first = pts.first else { return path }
        path.move(to: first)
        let n = pts.count
        guard n > 1 else { return path }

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
            let t0 = tangents[i] * tangentDamping
            let t1 = tangents[i + 1] * tangentDamping
            path.addCurve(to: p1,
                          control1: CGPoint(x: p0.x + dx, y: p0.y + t0 * dx),
                          control2: CGPoint(x: p1.x - dx, y: p1.y - t1 * dx))
        }
        return path
    }
}
