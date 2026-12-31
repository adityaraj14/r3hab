import SwiftUI

/// Review themes. Harbor is the default calm look.
enum ThemeID: String, CaseIterable, Identifiable {
    case harbor
    case court
    case dusk
    case paper

    var id: String { rawValue }

    var title: String {
        switch self {
        case .harbor: return "Harbor"
        case .court: return "Court"
        case .dusk: return "Dusk"
        case .paper: return "Paper"
        }
    }

    var blurb: String {
        switch self {
        case .harbor: return "Calm blue on warm sand."
        case .court: return "Rose, cream, and court blue."
        case .dusk: return "Clay and evening plum."
        case .paper: return "Ink, cream, and rust."
        }
    }
}

enum AppearanceChoice: String, CaseIterable, Identifiable {
    case light
    case dark
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Dark"
        case .system: return "System"
        }
    }
}

enum PainBand: String {
    case low
    case watch
    case high

    var title: String {
        switch self {
        case .low: return "Low"
        case .watch: return "Watch"
        case .high: return "High"
        }
    }

    var rangeLabel: String {
        switch self {
        case .low: return "0 to 2"
        case .watch: return "3 to 5"
        case .high: return "6 to 10"
        }
    }

    static func band(for score: Int) -> PainBand {
        if score <= 2 { return .low }
        if score <= 5 { return .watch }
        return .high
    }
}

/// One resolved palette. Views read these tokens through `AppTheme`.
struct ThemePalette {
    var canvas: Color
    var surface: Color
    var primary: Color
    var accent: Color
    var text: Color
    var quiet: Color
    var onPrimary: Color
    var success: Color
    var painLow: Color
    var painWatch: Color
    var painHigh: Color
    var onPainLow: Color
    var onPainWatch: Color
    var onPainHigh: Color
    var quietFill: Color
    var quietStroke: Color
    var cardHairline: Color
    var rest: Color

    func pain(_ score: Int) -> Color {
        switch PainBand.band(for: score) {
        case .low: return painLow
        case .watch: return painWatch
        case .high: return painHigh
        }
    }

    func onPain(_ score: Int) -> Color {
        switch PainBand.band(for: score) {
        case .low: return onPainLow
        case .watch: return onPainWatch
        case .high: return onPainHigh
        }
    }
}

enum ThemeCatalog {
    static func palette(theme: ThemeID, dark: Bool) -> ThemePalette {
        dark ? darkPalette(theme) : lightPalette(theme)
    }

    private static func lightPalette(_ theme: ThemeID) -> ThemePalette {
        let pain = lightPain
        switch theme {
        case .harbor:
            return make(
                canvas: 0xF4F1EA, surface: 0xFFFCF7, primary: 0x1E4D6B, accent: 0x9A4E1A,
                text: 0x1C2830, quiet: 0x4A5A64, onPrimary: 0xFFFCF7, success: 0x1B6B45,
                pain: pain, dark: false
            )
        case .court:
            return make(
                canvas: 0xFFF4EC, surface: 0xFFFCF9, primary: 0xBE185D, accent: 0x1D4ED8,
                text: 0x2A1814, quiet: 0x6B4540, onPrimary: 0xFFFCF9, success: 0x1B6B45,
                pain: pain, dark: false
            )
        case .dusk:
            return make(
                canvas: 0xF6EFE8, surface: 0xFFFAF6, primary: 0x8A3E28, accent: 0x4E3F78,
                text: 0x2A211C, quiet: 0x5C4E46, onPrimary: 0xFFFAF6, success: 0x1B6B45,
                pain: pain, dark: false
            )
        case .paper:
            return make(
                canvas: 0xF3EEE4, surface: 0xFFFCF6, primary: 0x1C3358, accent: 0x9A3F1C,
                text: 0x1C1915, quiet: 0x5A534A, onPrimary: 0xFFFCF6, success: 0x1B6B45,
                pain: pain, dark: false
            )
        }
    }

    private static func darkPalette(_ theme: ThemeID) -> ThemePalette {
        let pain = darkPain
        switch theme {
        case .harbor:
            return make(
                canvas: 0x101820, surface: 0x1A2530, primary: 0x8EC4E0, accent: 0xE0A06A,
                text: 0xF3F6F8, quiet: 0xB4C2CC, onPrimary: 0x102028, success: 0x6FCB97,
                pain: pain, dark: true
            )
        case .court:
            return make(
                canvas: 0x1A1014, surface: 0x2A1A22, primary: 0xF9A8D4, accent: 0x93C5FD,
                text: 0xFFF6F8, quiet: 0xD4B8C4, onPrimary: 0x2A1018, success: 0x6FCB97,
                pain: pain, dark: true
            )
        case .dusk:
            return make(
                canvas: 0x161018, surface: 0x241C28, primary: 0xF0B090, accent: 0xCDB8F0,
                text: 0xF8F2F6, quiet: 0xC8B8C4, onPrimary: 0x2A1810, success: 0x6FCB97,
                pain: pain, dark: true
            )
        case .paper:
            return make(
                canvas: 0x12151A, surface: 0x1C2128, primary: 0x9BB8DC, accent: 0xE8A06A,
                text: 0xF4F1EA, quiet: 0xB8B2A8, onPrimary: 0x121820, success: 0x6FCB97,
                pain: pain, dark: true
            )
        }
    }

    private struct PainSet {
        var low: UInt32
        var watch: UInt32
        var high: UInt32
        var onLow: UInt32
        var onWatch: UInt32
        var onHigh: UInt32
    }

    private static let lightPain = PainSet(
        low: 0x1B6B45, watch: 0x8A4B00, high: 0xA31D1D,
        onLow: 0xFFFFFF, onWatch: 0xFFFFFF, onHigh: 0xFFFFFF
    )

    private static let darkPain = PainSet(
        low: 0x6FCB97, watch: 0xF0B429, high: 0xFF8A80,
        onLow: 0x102018, onWatch: 0x2A1C00, onHigh: 0x2A0C0C
    )

    private static func make(
        canvas: UInt32,
        surface: UInt32,
        primary: UInt32,
        accent: UInt32,
        text: UInt32,
        quiet: UInt32,
        onPrimary: UInt32,
        success: UInt32,
        pain: PainSet,
        dark: Bool
    ) -> ThemePalette {
        ThemePalette(
            canvas: Color(hex: canvas),
            surface: Color(hex: surface),
            primary: Color(hex: primary),
            accent: Color(hex: accent),
            text: Color(hex: text),
            quiet: Color(hex: quiet),
            onPrimary: Color(hex: onPrimary),
            success: Color(hex: success),
            painLow: Color(hex: pain.low),
            painWatch: Color(hex: pain.watch),
            painHigh: Color(hex: pain.high),
            onPainLow: Color(hex: pain.onLow),
            onPainWatch: Color(hex: pain.onWatch),
            onPainHigh: Color(hex: pain.onHigh),
            quietFill: Color(hex: text).opacity(dark ? 0.10 : 0.06),
            quietStroke: Color(hex: text).opacity(dark ? 0.22 : 0.16),
            cardHairline: Color(hex: text).opacity(dark ? 0.18 : 0.12),
            rest: Color(hex: quiet)
        )
    }
}

/// Holds the review theme. Launch arguments `-theme` and `-appearance` override the saved choice.
@MainActor
final class ThemeStore: ObservableObject {
    static let shared = ThemeStore()

    @Published var themeID: ThemeID {
        didSet { UserDefaults.standard.set(themeID.rawValue, forKey: Self.themeKey) }
    }

    @Published var appearance: AppearanceChoice {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: Self.appearanceKey) }
    }

    /// System light or dark. RootView writes this from the environment.
    @Published var systemIsDark = false

    var isDark: Bool {
        switch appearance {
        case .light: return false
        case .dark: return true
        case .system: return systemIsDark
        }
    }

    var palette: ThemePalette {
        ThemeCatalog.palette(theme: themeID, dark: isDark)
    }

    var preferredColorScheme: ColorScheme? {
        switch appearance {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }

    private static let themeKey = "r3hab.theme"
    private static let appearanceKey = "r3hab.appearance"

    private init() {
        let args = ProcessInfo.processInfo.arguments
        if let raw = Self.argumentValue("-theme", in: args), let id = ThemeID(rawValue: raw) {
            themeID = id
        } else if let raw = UserDefaults.standard.string(forKey: Self.themeKey), let id = ThemeID(rawValue: raw) {
            themeID = id
        } else {
            themeID = .harbor
        }

        if let raw = Self.argumentValue("-appearance", in: args), let choice = AppearanceChoice(rawValue: raw) {
            appearance = choice
        } else if let raw = UserDefaults.standard.string(forKey: Self.appearanceKey), let choice = AppearanceChoice(rawValue: raw) {
            appearance = choice
        } else {
            appearance = .light
        }
    }

    private static func argumentValue(_ flag: String, in args: [String]) -> String? {
        guard let index = args.firstIndex(of: flag) else { return nil }
        let next = args.index(after: index)
        guard next < args.endIndex else { return nil }
        return args[next]
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
