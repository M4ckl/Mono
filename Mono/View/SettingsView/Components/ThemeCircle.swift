import SwiftUI

struct ThemeCircle: View {
    let themeColor: Color
    let isSelected: Bool
    let onTap: () -> Void
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(themeColor)
                    .frame(width: 36, height: 36)
                    .overlay(
                        Circle()
                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                    )
                
                if isSelected {
                    Circle()
                        .stroke(themeColor, lineWidth: 3)
                        .frame(width: 46, height: 46)
                }
            }
        }
        .animation(.spring(response: 0.3), value: isSelected)
    }
}
