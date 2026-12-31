import SwiftUI

/// Review screen for the four looks. Open it from Home.
struct SettingsView: View {
    @ObservedObject private var theme = ThemeStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(ThemeID.allCases) { id in
                        Button {
                            theme.themeID = id
                        } label: {
                            themeRow(id)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("theme-\(id.rawValue)")
                        .accessibilityAddTraits(theme.themeID == id ? .isSelected : [])
                        .listRowBackground(AppTheme.surface)
                    }
                } header: {
                    Text("Look")
                        .foregroundStyle(AppTheme.quiet)
                } footer: {
                    Text("Pick a look to review. The choice stays on this iPhone.")
                        .foregroundStyle(AppTheme.quiet)
                }

                Section {
                    Picker("Appearance", selection: $theme.appearance) {
                        ForEach(AppearanceChoice.allCases) { choice in
                            Text(choice.title).tag(choice)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("appearance-picker")
                    .listRowBackground(AppTheme.surface)
                } header: {
                    Text("Appearance")
                        .foregroundStyle(AppTheme.quiet)
                }

                Section {
                    painLegendRow(.low, color: AppTheme.pain(1))
                    painLegendRow(.watch, color: AppTheme.pain(4))
                    painLegendRow(.high, color: AppTheme.pain(8))
                    HStack {
                        Text("Saved")
                            .foregroundStyle(AppTheme.ivory)
                        Spacer()
                        Text("Ready")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.success)
                    }
                    .listRowBackground(AppTheme.surface)
                    .accessibilityIdentifier("settings-success-sample")
                } header: {
                    Text("Pain")
                        .foregroundStyle(AppTheme.quiet)
                } footer: {
                    Text("Each pain score shows a number and a word. Color is not the only cue.")
                        .foregroundStyle(AppTheme.quiet)
                }

                Section {
                    Text(BrandCopy.settingsBlurb)
                        .font(.body)
                        .foregroundStyle(AppTheme.quiet)
                        .fixedSize(horizontal: false, vertical: true)
                        .listRowBackground(AppTheme.surface)
                } header: {
                    Text(BrandCopy.settingsSectionTitle)
                        .foregroundStyle(AppTheme.quiet)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .appListCanvas()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("settings-close")
                }
            }
        }
        .tint(AppTheme.gold)
        .accessibilityIdentifier("settings-screen")
    }

    private func themeRow(_ id: ThemeID) -> some View {
        let preview = ThemeCatalog.palette(theme: id, dark: theme.isDark)
        return HStack(spacing: 12) {
            HStack(spacing: 4) {
                swatch(preview.canvas)
                swatch(preview.primary)
                swatch(preview.accent)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(id.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppTheme.ivory)
                Text(id.blurb)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.quiet)
            }
            Spacer(minLength: 8)
            if theme.themeID == id {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppTheme.gold)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func swatch(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(color)
            .frame(width: 16, height: 16)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(AppTheme.cardHairline, lineWidth: 1)
            )
    }

    private func painLegendRow(_ band: PainBand, color: Color) -> some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 12, height: 12)
            Text(band.title)
                .foregroundStyle(AppTheme.ivory)
            Spacer()
            Text(band.rangeLabel)
                .foregroundStyle(AppTheme.quiet)
        }
        .listRowBackground(AppTheme.surface)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(band.title), \(band.rangeLabel)")
    }
}

#Preview {
    SettingsView()
}
