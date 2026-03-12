import SwiftUI

struct HyperspaceBackground: View {
    @Environment(\.colorScheme) private var colorScheme: ColorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    private let lineCount: Int = 40
    private let speed: Double = 1
    
    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let centerX: CGFloat = size.width / 2.0
                let centerY: CGFloat = size.height / 2.0
                let center = CGPoint(x: centerX, y: centerY)
                
                let now: TimeInterval = timeline.date.timeIntervalSinceReferenceDate
                let currentSpeed: Double = speed
                
                let isMono: Bool = (currentTheme == .mono)
                let monoColor: Color = (colorScheme == .dark) ? .white : .black
                let baseStrokeColor: Color = isMono ? monoColor : currentTheme.accentColor
                
                let maxRadiusDouble: Double = Double(max(size.width, size.height) / 2)
                
                for i in 0..<lineCount {
                    let iDouble: Double = Double(i)
                    let angleStep: Double = (2.0 * .pi) / Double(lineCount)
                    let angleBase: Double = iDouble * angleStep
                    let angleOffset: Double = sin(iDouble)
                    let angle: Double = angleBase + angleOffset
                    
                    let randomOffset: Double = sin(iDouble * 123.45)
                    let progressRaw: Double = (now * currentSpeed) + randomOffset
                    let progress: Double = progressRaw.truncatingRemainder(dividingBy: 1.0)
                    
                    let startRadiusDouble: Double = 10.0 + progress * (maxRadiusDouble * 0.8)
                    let lengthDouble: Double = 5.0 + progress * progress * (maxRadiusDouble * 0.6)
                    let endRadiusDouble: Double = startRadiusDouble + lengthDouble
                    
                    let startRadius: CGFloat = CGFloat(startRadiusDouble)
                    let endRadius: CGFloat = CGFloat(endRadiusDouble)
                    
                    let cosAngle: Double = cos(angle)
                    let sinAngle: Double = sin(angle)
                    
                    let startX: CGFloat = center.x + CGFloat(cosAngle) * startRadius
                    let startY: CGFloat = center.y + CGFloat(sinAngle) * startRadius
                    let endX: CGFloat = center.x + CGFloat(cosAngle) * endRadius
                    let endY: CGFloat = center.y + CGFloat(sinAngle) * endRadius
                    
                    let startPoint = CGPoint(x: startX, y: startY)
                    let endPoint = CGPoint(x: endX, y: endY)
                    
                    let lineWidth: CGFloat = 0.5 + CGFloat(progress * 2.5)
                    let opacityDouble: Double = sin(progress * .pi)
                    let finalOpacity: Double = opacityDouble * 0.4
                    
                    var path = Path()
                    path.move(to: startPoint)
                    path.addLine(to: endPoint)
                    
                    let strokeColor: Color = baseStrokeColor.opacity(finalOpacity)
                    context.stroke(path, with: .color(strokeColor), lineWidth: lineWidth)
                }
            }
        }
        .mask(
            RadialGradient(
                gradient: Gradient(colors: [Color.black, Color.black, Color.clear]),
                center: .center,
                startRadius: 20,
                endRadius: 400
            )
        )
    }
}
