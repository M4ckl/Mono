import SwiftUI

struct BackgroundView: View {
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        (colorScheme == .dark ? Color.black : Color(hex: "F1F1F1"))
            .overlay {
                if !currentTheme.bgImageName.isEmpty {
                    Image(currentTheme.bgImageName)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(1.05)
                }
            }
            .overlay {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .opacity(0.1)
            }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}
