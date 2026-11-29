import SwiftUI

struct ThemePickerView: View {
    @AppStorage(KeyboardSettings.Key.selectedTheme.rawValue, store: KeyboardSettings.defaults)
    private var selectedTheme: String = KeyboardSettings.Default.theme

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(KeyboardTheme.all, id: \.id) { theme in
                    ThemeCard(theme: theme, isSelected: theme.id == selectedTheme) {
                        selectedTheme = theme.id
                    }
                }
            }
            .padding()
        }
        .navigationTitle("থিম")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ThemeCard: View {
    let theme: KeyboardTheme
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 10) {
                miniKeyboard
                HStack(spacing: 6) {
                    Text(theme.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.accentColor)
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2.5)
            )
        }
        .buttonStyle(.plain)
    }

    private var miniKeyboard: some View {
        VStack(spacing: 4) {
            Capsule()
                .fill(Color(uiColor: theme.toolbarBackground))
                .frame(height: 8)
            miniRow(count: 10)
            miniRow(count: 9)
            HStack(spacing: 3) {
                miniKey(special: true).frame(width: 20)
                ForEach(0..<6, id: \.self) { _ in miniKey(special: false) }
                miniKey(special: true).frame(width: 20)
            }
            HStack(spacing: 3) {
                miniKey(special: true).frame(width: 24)
                miniKey(special: false)
                miniKey(special: true).frame(width: 34)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(uiColor: theme.background)))
    }

    private func miniRow(count: Int) -> some View {
        HStack(spacing: 3) {
            ForEach(0..<count, id: \.self) { _ in miniKey(special: false) }
        }
    }

    private func miniKey(special: Bool) -> some View {
        RoundedRectangle(cornerRadius: 2.5)
            .fill(Color(uiColor: special ? theme.specialKeyBackground : theme.keyBackground))
            .frame(height: 12)
    }
}
