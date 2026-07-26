import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("appTheme") private var currentTheme: AppTheme = .mono

    @State private var isThemeExpanded = false

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundView()
                    .ignoresSafeArea(.all)

                VStack(spacing: 0) {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            themeSelectionSection
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                        .padding(.bottom, 40)
                    }

                    Spacer()
                }
            }
            .toolbar { topToolbar }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - UI Components
extension SettingsView {

    private var themeSelectionSection: some View {
        VStack(spacing: 0) {
            Button(action: toggleThemeMenu) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("APP THEME")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.primary)
                            .tracking(1)

                        Text(currentTheme.rawValue)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    Spacer()

                    Circle()
                        .fill(currentTheme.accentColor)
                        .frame(width: 16, height: 16)

                    Image(systemName: "chevron.down")
                        .foregroundColor(.secondary)
                        .font(.system(size: 14, weight: .bold))
                        .rotationEffect(.degrees(isThemeExpanded ? -180 : 0))
                }
                .padding(20)
                .background(colorScheme == .dark ? Color(white: 0.1) : Color.white)
            }

            if isThemeExpanded {
                VStack(spacing: 15) {
                    Divider()
                        .background(Color.primary.opacity(0.1))

                    HStack(spacing: 15) {
                        ForEach(AppTheme.allCases, id: \.self) { theme in
                            ThemeCircle(
                                themeColor: theme.accentColor,
                                isSelected: currentTheme == theme,
                                onTap: {
                                    withAnimation(.spring()) {
                                        currentTheme = theme
                                    }
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
                .background(colorScheme == .dark ? Color(white: 0.1) : Color.white)
            }
        }
        .cornerRadius(30)
        .clipped()
    }

    @ToolbarContentBuilder
    private var topToolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Text("SETTINGS")
                .font(.system(size: 16, weight: .bold))
                .tracking(2)
                .foregroundColor(.primary)
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button(action: { dismiss() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(currentTheme.accentColor)
            }
        }
    }
}

// MARK: - Logic
extension SettingsView {
    private func toggleThemeMenu() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            isThemeExpanded.toggle()
        }
    }
}
