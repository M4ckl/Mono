import SwiftUI

/// A Settings section: header and its rows on one glass card.
struct SettingsCard<Content: View>: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingsSectionHeader(title: title, detail: detail)
            VStack(spacing: 8) { content }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}

/// Gray row: title on the left, the current value and an accessory on the right.
struct SettingsValueRow: View {
    enum Accessory {
        case chevron, menu, none
    }

    let title: LocalizedStringKey
    var value: Text? = nil
    var systemImage: String? = nil
    var accessory: Accessory = .chevron
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// At accessibility text sizes the value moves under the title instead of clipping it.
    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 12))
        HStack(spacing: 12) {
            layout {
                titleAndValue
            }
            if let accessoryImage {
                Image(systemName: accessoryImage)
                    .scaledFont(size: 13, weight: .bold)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 10 : 0)
        .frame(maxWidth: .infinity, minHeight: 52)
        .contentShape(.rect)
        .secondaryBlock()
    }

    @ViewBuilder
    private var titleAndValue: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        HStack(spacing: 12) {
            if let systemImage {
                Image(systemName: systemImage)
                    .scaledFont(size: 16, weight: .semibold)
                    .accessibilityHidden(true)
            }
            Text(title)
                .scaledFont(size: 16, weight: .semibold)
                .lineLimit(isLarge ? nil : 1)
                .layoutPriority(1)
        }
        if !isLarge {
            Spacer(minLength: 8)
        }
        if let value {
            value
                .scaledFont(size: 15, weight: .medium)
                .foregroundStyle(.secondary)
                .lineLimit(isLarge ? nil : 1)
                .truncationMode(.tail)
        }
    }

    private var accessoryImage: String? {
        switch accessory {
        case .chevron: "chevron.right"
        case .menu: "chevron.up.chevron.down"
        case .none: nil
        }
    }
}

/// A gray row with the system menu of every option (the standard iOS look). A menu's label flies back to the row
/// as the menu closes; scrolling then, or the language re-rendering the sheet, left it stuck in mid-air. So the
/// choice is applied only once the menu has closed, and the enclosing `settlesMenus()` scroll view holds still
/// until then.
struct SettingsMenuPicker<Value: Hashable>: View {
    let title: LocalizedStringKey
    let options: [Value]
    @Binding var selection: Value
    let label: (Value) -> Text

    /// The tapped option, shown as checked while the menu closes.
    @State private var pending: Value?
    @State private var applyTask: Task<Void, Never>?
    /// About the system menu's close animation.
    private static var closeDuration: Duration { .milliseconds(450) }

    var body: some View {
        Menu {
            Picker(selection: Binding(get: { pending ?? selection }, set: choose)) {
                ForEach(options, id: \.self) { option in
                    label(option).tag(option)
                }
            } label: {
                Text(title)
            }
            .pickerStyle(.inline)
        } label: {
            SettingsValueRow(title: title, value: label(pending ?? selection), accessory: .menu)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .preference(key: MenuSettlingKey.self, value: pending != nil)
        .sensoryFeedback(.selection, trigger: pending ?? selection)
        // Closing the screen within the delay still keeps the choice.
        .onDisappear {
            applyTask?.cancel()
            if let pending {
                selection = pending
                self.pending = nil
            }
        }
    }

    private func choose(_ value: Value) {
        guard value != (pending ?? selection) else { return }
        pending = value
        applyTask?.cancel()
        applyTask = Task {
            do { try await Task.sleep(for: Self.closeDuration) } catch { return }
            selection = value
            pending = nil
        }
    }
}

/// `true` while a `SettingsMenuPicker`'s menu is closing or a row is being dragged: the scroll view holds still.
struct MenuSettlingKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension View {
    /// For the scroll view around `SettingsMenuPicker`s: stops scrolling while a menu closes.
    func settlesMenus() -> some View {
        modifier(MenuSettlingModifier())
    }
}

private struct MenuSettlingModifier: ViewModifier {
    @State private var isSettling = false

    func body(content: Content) -> some View {
        content
            .scrollDisabled(isSettling)
            .onPreferenceChange(MenuSettlingKey.self) { [$isSettling] in $isSettling.wrappedValue = $0 }
    }
}
