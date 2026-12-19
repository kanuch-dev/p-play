import SwiftUI
import WebKit

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var confirmClear = false
    @State private var cleared = false

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Image("AppIconPreview")
                            .resizable()
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("P-Play").font(.title2.bold())
                            Label(L("set.allUnlocked"), systemImage: "checkmark.seal.fill")
                                .font(.footnote)
                                .foregroundStyle(.green)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(L("set.general")) {
                    Picker(selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { Text($0.label).tag($0) }
                    } label: {
                        Label(L("set.language"), systemImage: "globe")
                    }

                    Toggle(isOn: $settings.autoTheme) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label(L("set.autoTheme"), systemImage: "circle.lefthalf.filled")
                            Text(L("set.autoThemeSub")).font(.caption).foregroundStyle(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label(L("set.appearance"), systemImage: "circle.righthalf.filled")
                        Picker("", selection: $settings.appearance) {
                            Text(L("set.light")).tag(AppearanceMode.light)
                            Text(L("set.dark")).tag(AppearanceMode.dark)
                        }
                        .pickerStyle(.segmented)
                        .disabled(settings.autoTheme)
                    }
                    .padding(.vertical, 4)

                    VStack(alignment: .leading, spacing: 10) {
                        Label(L("set.carSize"), systemImage: "textformat.size")
                        Picker("", selection: $settings.carUISize) {
                            ForEach(CarUISize.allCases) { Text(L($0.titleKey)).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        Text(L("set.carSizeSub")).font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)

                    Toggle(isOn: $settings.desktopMode) {
                        Label(L("set.desktop"), systemImage: "desktopcomputer")
                    }

                    Button(role: .destructive) { confirmClear = true } label: {
                        Label(cleared ? L("set.cleared") : L("set.clear"), systemImage: "trash")
                    }
                }

                Section {
                    Label(L("set.safetyLock"), systemImage: "lock.shield")
                } header: {
                    Text(L("set.safety"))
                } footer: {
                    Text(L("set.safetySub"))
                }

                Section(L("set.favorites")) {
                    Button(L("set.resetFavs")) { FavoritesStore.shared.resetDefaults() }
                }

                Section {
                    LabeledContent(L("set.version"), value: version)
                }
            }
            .navigationTitle(L("tab.settings"))
            .confirmationDialog(L("set.clearConfirm"), isPresented: $confirmClear, titleVisibility: .visible) {
                Button(L("set.clear"), role: .destructive, action: clearData)
                Button(L("common.cancel"), role: .cancel) {}
            }
        }
    }

    private func clearData() {
        WKWebsiteDataStore.default().removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
            modifiedSince: .distantPast
        ) {
            cleared = true
        }
    }
}
