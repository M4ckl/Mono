import SwiftUI

struct SpendingCard: View {
    let block: SpendingBlock
    let today: Date
    let isEditMode: Bool

    var onEnterEditMode: () -> Void
    var onRemoveCompleted: () -> Void
    var onTapToEdit: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showDeleteAlert = false
    @State private var isJiggling = false
    @State private var jigglePhase = false
    @State private var isPressing = false
    @State private var longPressCount = 0

    var body: some View {
        cardContent
            .overlay(alignment: .topTrailing) {
                if isEditMode {
                    deleteBadge
                }
            }
            .animation(.snappy(duration: 0.25), value: isEditMode)
            .animation(jiggleAnimation) { view in
                view.rotationEffect(.degrees(jiggleAngle))
            }
            .onTapGesture(perform: openEditor)
            .onLongPressGesture(
                minimumDuration: 0.5,
                perform: handleLongPress,
                onPressingChanged: { pressing in
                    withAnimation(.smooth(duration: 0.2)) { isPressing = pressing && !isEditMode }
                }
            )
            .alert("Delete Block?", isPresented: $showDeleteAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) { onRemoveCompleted() }
            } message: {
                Text("Are you sure you want to delete '\(blockName)' and all its history?")
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: longPressCount)
            .task(id: isEditMode) { await runJiggle() }
    }
}

extension SpendingCard {

    private var cardContent: some View {
        SpendingCardContent(block: block, today: today)
            .equatable()
            .opacity(isPressing ? 0.6 : 1)
            .glassCard(isStatic: isEditMode)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isEditMode ? [] : .isButton)
            .accessibilityAction { openEditor() }
            .accessibilityAction(named: "Edit mode") {
                withAnimation(.spring(duration: 0.45, bounce: 0.2)) { onEnterEditMode() }
            }
    }

    private var deleteBadge: some View {
        Button(action: { showDeleteAlert = true }) {
            Image(systemName: "minus")
                .scaledFont(size: 16, weight: .bold)
                .foregroundStyle(colorScheme == .dark ? .black : .white)
                .frame(width: 32, height: 32)
                .background(colorScheme == .dark ? Color.white : Color.red)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.3), radius: 5, x: 0, y: 3)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .offset(x: 16, y: -16)
        .transition(.scale(scale: 0.6).combined(with: .opacity))
        .accessibilityLabel("Delete \(blockName)")
    }

    /// Empty once the block is deleted, while the card animates out.
    private var blockName: String {
        block.isAlive ? block.name : ""
    }

    private func openEditor() {
        guard !isEditMode else { return }
        onTapToEdit()
    }

    private func handleLongPress() {
        guard !isEditMode else { return }
        longPressCount += 1
        withAnimation(.spring(duration: 0.45, bounce: 0.2)) { onEnterEditMode() }
    }

    private var jiggleAngle: Double {
        guard isEditMode, isJiggling else { return 0 }
        return jigglePhase ? 0.9 : -0.9
    }

    private var jiggleAnimation: Animation {
        isEditMode && isJiggling && jigglePhase
            ? .easeInOut(duration: 0.24).repeatForever(autoreverses: true)
            : .smooth(duration: 0.15)
    }

    private func runJiggle() async {
        isJiggling = false
        jigglePhase = false
        guard isEditMode, !reduceMotion else { return }
        do {
            let fade = GlassCardTiming.fade
            try await Task.sleep(for: .seconds(Double.random(in: (fade + 0.05)...(fade + 0.2))))
            isJiggling = true
            try await Task.sleep(for: .seconds(0.15))
            jigglePhase = true
        } catch {
            return
        }
    }
}
