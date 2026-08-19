import SwiftUI

struct BlockSelectionChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let block: SpendingBlock
    let isSelected: Bool
    
    var body: some View {
        HStack {
            Circle()
                .fill(isSelected ? (colorScheme == .dark ? .black : .white) : .gray)
                .frame(width: 8, height: 8)
            
            Text(block.name)
                .font(.system(size: 14, weight: .medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(isSelected ? (colorScheme == .dark ? .white : .black) : (colorScheme == .dark ? Color(white: 0.15) : Color.black.opacity(0.05)))
        .foregroundColor(isSelected ? (colorScheme == .dark ? .black : .white) : .primary)
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.clear, lineWidth: 1)
        )
    }
}
