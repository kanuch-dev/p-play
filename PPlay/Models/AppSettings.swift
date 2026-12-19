import SwiftUI
import Combine

enum SettingsKey {
    static let language = "language"
    static let autoTheme = "autoTheme"
    static let appearance = "appearance"
    static let carUISize = "carUISize"
    static let desktopMode = "desktopMode"
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case th, en
    var id: String { rawValue }
    var label: String { self == .th ? "ไทย" : "English" }
}

enum AppearanceMode: String, CaseIterable {
    case light, dark
}

enum CarUISize: String, CaseIterable, Identifiable {
    case standard, large, extraLarge
    var id: String { rawValue }
    var scale: CGFloat {
        switch self {
        case .standard: return 1.0
        case .large: return 1.25
        case .extraLarge: return 1.5
        }
    }
    var titleKey: String {
        switch self {
        case .standard: return "size.standard"
        case .large: return "size.large"
        case .extraLarge: return "size.xl"
        }
    }
}

/// All settings. Everything is unlocked — there is no Pro tier in P-Play.
@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    @Published var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: SettingsKey.language) }
    }
    @Published var autoTheme: Bool {
        didSet { defaults.set(autoTheme, forKey: SettingsKey.autoTheme); refreshScheme() }
    }
    @Published var appearance: AppearanceMode {
        didSet { defaults.set(appearance.rawValue, forKey: SettingsKey.appearance); refreshScheme() }
    }
    @Published var carUISize: CarUISize {
        didSet { defaults.set(carUISize.rawValue, forKey: SettingsKey.carUISize) }
    }
    @Published var desktopMode: Bool {
        didSet { defaults.set(desktopMode, forKey: SettingsKey.desktopMode) }
    }
    @Published private(set) var colorScheme: ColorScheme = .dark

    private var timer: AnyCancellable?

    private init() {
        let d = UserDefaults.standard
        language = AppLanguage(rawValue: d.string(forKey: SettingsKey.language) ?? "") ?? .th
        autoTheme = d.object(forKey: SettingsKey.autoTheme) as? Bool ?? false
        appearance = AppearanceMode(rawValue: d.string(forKey: SettingsKey.appearance) ?? "") ?? .dark
        carUISize = CarUISize(rawValue: d.string(forKey: SettingsKey.carUISize) ?? "") ?? .standard
        desktopMode = d.object(forKey: SettingsKey.desktopMode) as? Bool ?? true
        refreshScheme()
        timer = Timer.publish(every: 60, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.refreshScheme() }
    }

    /// Light 06:00–18:00, dark 18:00–06:00 when auto theme is on.
    func refreshScheme() {
        let newValue: ColorScheme
        if autoTheme {
            let hour = Calendar.current.component(.hour, from: Date())
            newValue = (6..<18).contains(hour) ? .light : .dark
        } else {
            newValue = appearance == .light ? .light : .dark
        }
        if newValue != colorScheme { colorScheme = newValue }
    }
}
