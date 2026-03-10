import SwiftUI

struct BackgroundView: View {
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        let baseColor = colorScheme == .dark ? Color.black : Color(hex: "F1F1F1")
        ZStack{
            baseColor
                .ignoresSafeArea()
                .overlay(
                    Group {
                        if let imageName = currentTheme.bgImageName {
                            Image(imageName)
                                .resizable()
                                .scaledToFill()
                                .scaleEffect(1.05)
                            
                        }
                    }
                )
                .clipped()
                .ignoresSafeArea()
                .allowsHitTesting(false)
            
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
                .opacity(0.1)
        }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
