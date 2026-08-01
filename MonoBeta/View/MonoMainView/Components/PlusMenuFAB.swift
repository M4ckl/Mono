import SwiftUI

struct PlusMenuFAB: View {
    @Binding var isExpanded: Bool
    var hasBlocks: Bool
    var canCreateMore: Bool
    var onCreateBlock: () -> Void
    var onAddExpense: () -> Void
    
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono
    @Environment(\.colorScheme) private var colorScheme
    
    private let size: CGFloat = 56
    
    private var fabBgColor: Color {
        colorScheme == .dark ? Color(white: 0.1).opacity(0.1) : Color.white
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            secondaryActionButtons

            mainToggleButton
        }
    }
}

// MARK: - UI Components & Builders
extension PlusMenuFAB {
    
    private var secondaryActionButtons: some View {
        ZStack(alignment: .bottom) {
            if canCreateMore {
                fabSecondaryButton(
                    icon: "square.grid.2x2",
                    iconColor: currentTheme.accentColor,
                    index: 2,
                    action: onCreateBlock
                )
            }

            fabSecondaryButton(
                icon: "creditcard",
                iconColor: hasBlocks ? currentTheme.accentColor : .gray,
                index: 1,
                action: onAddExpense
            )
            .disabled(!hasBlocks)
        }
    }
    
    private var mainToggleButton: some View {
        Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                isExpanded.toggle()
            }
        } label: {
            Circle()
                .fill(fabBgColor)
                .overlay(
                    Image(systemName: "plus")
                        .font(.system(size: 22))
                        .rotationEffect(.degrees(isExpanded ? 45 : 0))
                        .foregroundColor(currentTheme.accentColor)
                )
                .frame(width: size, height: size)
        }
        .glassEffect(.clear.interactive())
    }

    private func fabSecondaryButton(icon: String, iconColor: Color, index: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle()
                .fill(fabBgColor)
                .overlay(Image(systemName: icon).foregroundColor(iconColor))
                .frame(width: size, height: size)
        }
        .glassEffect(.clear.interactive())
        .offset(y: isExpanded ? -((size + 16) * CGFloat(index)) : 0)
        .scaleEffect(isExpanded ? 1 : 0.3)
        .opacity(isExpanded ? 1 : 0)
    }
}
