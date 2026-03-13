import SwiftUI

struct HyperspaceBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    
    private let lineCount: Int = 40
    private let speed: Double = 1
    
    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2.0, y: size.height / 2.0)
                let now = timeline.date.timeIntervalSinceReferenceDate
                
                let isMono = (currentTheme == .mono)
                let monoColor: Color = (colorScheme == .dark) ? .white : .black
                let baseStrokeColor: Color = isMono ? monoColor : currentTheme.accentColor
                
                let maxRadius = Double(max(size.width, size.height) / 2)
                let angleStep = (2.0 * .pi) / Double(lineCount)
                
                for i in 0..<lineCount {
                    let iDouble = Double(i)
                    let angle = (iDouble * angleStep) + sin(iDouble)
                    
                    let randomOffset = sin(iDouble * 123.45)
                    let progress = ((now * speed) + randomOffset).truncatingRemainder(dividingBy: 1.0)
                    
                    let startRadiusDouble = 10.0 + progress * (maxRadius * 0.8)
                    let lengthDouble = 5.0 + progress * progress * (maxRadius * 0.6)
                    let endRadiusDouble = startRadiusDouble + lengthDouble
                    
                    let cosAngle = cos(angle)
                    let sinAngle = sin(angle)
                    
                    let startPoint = CGPoint(
                        x: center.x + CGFloat(cosAngle * startRadiusDouble),
                        y: center.y + CGFloat(sinAngle * startRadiusDouble)
                    )
                    let endPoint = CGPoint(
                        x: center.x + CGFloat(cosAngle * endRadiusDouble),
                        y: center.y + CGFloat(sinAngle * endRadiusDouble)
                    )
                    
                    let lineWidth: CGFloat = 0.5 + CGFloat(progress * 2.5)
                    let finalOpacity = sin(progress * .pi) * 0.4
                    
                    var path = Path()
                    path.move(to: startPoint)
                    path.addLine(to: endPoint)
                    
                    context.stroke(path, with: .color(baseStrokeColor.opacity(finalOpacity)), lineWidth: lineWidth)
                }
            }
        }
        .mask(
            RadialGradient(
                gradient: Gradient(colors: [.black, .black, .clear]),
                center: .center,
                startRadius: 20,
                endRadius: 400
            )
        )
    }
}
