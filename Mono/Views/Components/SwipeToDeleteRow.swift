import SwiftUI

/// Row with an in-block red delete button revealed by a swipe (used instead of `.swipeActions`); tap it, swipe again or
/// long-swipe to delete. `onDelete` commits at once, only the collapse waits for the red fill; the row restores itself when
/// it returns `false`. Use with `.transition(.swipeDeleteRow)`; don't wrap `onDelete` in an animation.
struct SwipeToDeleteRow<Content: View>: View {
    let onDelete: () -> Bool
    @ViewBuilder let content: Content

    @State private var offset: CGFloat = 0
    @State private var rowWidth: CGFloat = 0
    @State private var isOpen = false
    @State private var isDeleting = false
    @State private var deleteCount = 0

    private let height: CGFloat = 58
    private let cornerRadius: CGFloat = 18
    private let inset: CGFloat = 6
    private let buttonWidth: CGFloat = 70
    private let revealThreshold: CGFloat = 40
    private var revealedOffset: CGFloat { -(buttonWidth + inset) }
    
    private var redWidth: CGFloat {
        isDeleting ? rowWidth : min(max(-offset - inset, 0), max(rowWidth - inset * 2, 0))
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack(alignment: .trailing) {
            deleteButton

            content
                .frame(maxWidth: .infinity)
                .frame(minHeight: height)
                .contentShape(Rectangle())
                .offset(x: offset)
                .opacity(isDeleting ? 0 : 1)
                .onTapGesture { if isOpen { close() } }
        }
        .frame(minHeight: height)
        .secondaryBlock(cornerRadius: cornerRadius)
        .clipShape(shape)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
        .simultaneousGesture(dragGesture)
        .sensoryFeedback(.impact(weight: .medium), trigger: deleteCount)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Delete", delete)
    }
}

extension SwipeToDeleteRow {

    private var deleteButton: some View {
        let padding = isDeleting ? 0 : inset

        return Button(action: delete) {
            Image(systemName: "trash.fill")
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(.white)
                .opacity(redWidth > 30 ? 1 : 0)
                .frame(width: redWidth)
                .frame(maxHeight: .infinity)
                .background(Color.red, in: RoundedRectangle(cornerRadius: cornerRadius - padding, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.vertical, padding)
        .padding(.trailing, padding)
        .accessibilityHidden(true)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard !isDeleting, abs(value.translation.width) > abs(value.translation.height) else { return }
                let base = isOpen ? revealedOffset : 0
                offset = min(base + value.translation.width, 0)
            }
            .onEnded { value in
                guard !isDeleting else { return }
                guard abs(value.translation.width) > abs(value.translation.height) else {
                    if isOpen {
                        withAnimation(.smooth(duration: 0.45)) { offset = revealedOffset }
                    } else {
                        close()
                    }
                    return
                }
                let swipedFar = offset < -rowWidth * 0.55
                let swipedAgain = isOpen && value.translation.width < -revealThreshold
                if swipedFar || swipedAgain {
                    delete()
                } else if offset < -revealThreshold {
                    withAnimation(.smooth(duration: 0.45)) { offset = revealedOffset }
                    isOpen = true
                } else {
                    close()
                }
            }
    }

    private func close() {
        withAnimation(.smooth(duration: 0.45)) { offset = 0 }
        isOpen = false
    }

    private func delete() {
        guard !isDeleting else { return }
        withAnimation(.smooth(duration: 0.55)) {
            isDeleting = true
            offset = -rowWidth
        }
        let deleted = withAnimation(.smooth(duration: 0.45).delay(0.6)) { onDelete() }
        guard !deleted else {
            deleteCount += 1
            return
        }
        withAnimation(.smooth(duration: 0.45)) {
            isDeleting = false
            offset = 0
        }
        isOpen = false
    }
}
