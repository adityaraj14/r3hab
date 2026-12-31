import SwiftUI

/// True black, white type, one electric lime pop. Color is a highlight —
/// the streak count, the chain, the next action — not a tint on every surface.
enum AppTheme {
    /// Volt. Next action, streak count, hard-chain beads. Matches AccentColor.
    static let gold = Color(red: 0.84, green: 1.0, blue: 0.18)
    /// Text on top of the lime fill.
    static let ink = Color(white: 0.05)
    static let canvas = Color.black
    /// Warm charcoal. Cards stay dark, with less of a cold gray wash.
    static let surface = Color(red: 0.118, green: 0.102, blue: 0.086)
    static let ivory = Color.white
    static let quiet = Color(white: 0.72)
    /// Ice. Charts and load totals, so progress is not the same lime as the next action.
    static let accent = Color(red: 0.494, green: 0.784, blue: 0.890)
    /// Pain bands. The number and the word stay on screen with the color.
    static let painLow = Color(red: 0.435, green: 0.796, blue: 0.592)
    static let painWatch = Color(red: 0.941, green: 0.706, blue: 0.161)
    static let painHigh = Color(red: 1.0, green: 0.541, blue: 0.502)
    static let onPainLow = Color(red: 0.063, green: 0.125, blue: 0.094)
    static let onPainWatch = Color(red: 0.165, green: 0.110, blue: 0.0)
    static let onPainHigh = Color(red: 0.165, green: 0.047, blue: 0.047)
    /// Rest-day bead. Neutral, so the only color on the chain is a hard day.
    static let rest = Color(white: 0.55)
    static let quietFill = Color.white.opacity(0.08)
    static let quietStroke = Color.white.opacity(0.18)
    static let cardHairline = Color.white.opacity(0.16)

    static func pain(_ score: Int) -> Color {
        if score <= 2 { return painLow }
        if score <= 5 { return painWatch }
        return painHigh
    }

    static func onPain(_ score: Int) -> Color {
        if score <= 2 { return onPainLow }
        if score <= 5 { return onPainWatch }
        return onPainHigh
    }

    static func painBandTitle(_ score: Int) -> String {
        if score <= 2 { return "Low" }
        if score <= 5 { return "Watch" }
        return "High"
    }

    static func painCaption(_ score: Int) -> String {
        "Pain \(score) · \(painBandTitle(score))"
    }
}

/// Lime fill. The default next action.
/// Disabled is unmistakable: dim fill, dim text, no shadow of "half gold".
struct PrimaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(isEnabled ? AppTheme.ink : Color.white.opacity(0.35))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isEnabled ? AppTheme.gold : Color.white.opacity(0.06))
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Neutral secondary. White text on a faint white fill — reads as "available,
/// not the default", and is visibly different from disabled.
struct QuietActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? .subheadline.weight(.semibold) : .headline.weight(.semibold))
            .foregroundStyle(isEnabled ? Color.white : Color.white.opacity(0.3))
            .padding(.vertical, compact ? 8 : 14)
            .padding(.horizontal, compact ? 12 : 16)
            .background(
                RoundedRectangle(cornerRadius: compact ? 10 : 14, style: .continuous)
                    .fill(isEnabled ? AppTheme.quietFill : Color.white.opacity(0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 10 : 14, style: .continuous)
                    .strokeBorder(isEnabled ? AppTheme.quietStroke : Color.clear, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Footer secondary. Lime label on a dark fill with a lime outline.
/// Same size as the primary, so the two sit side by side in one row.
struct SecondaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(isEnabled ? AppTheme.gold : Color.white.opacity(0.35))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(AppTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isEnabled ? AppTheme.gold.opacity(0.55) : Color.white.opacity(0.08), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == SecondaryActionButtonStyle {
    static var secondaryAction: SecondaryActionButtonStyle { SecondaryActionButtonStyle() }
}

extension ButtonStyle where Self == PrimaryActionButtonStyle {
    static var primaryAction: PrimaryActionButtonStyle { PrimaryActionButtonStyle() }
}

extension ButtonStyle where Self == QuietActionButtonStyle {
    static var quietAction: QuietActionButtonStyle { QuietActionButtonStyle() }
    static var quietCompact: QuietActionButtonStyle { QuietActionButtonStyle(compact: true) }
}

extension View {
    /// Root-screen background: soft canvas behind scroll content.
    func appCanvas() -> some View {
        background(AppTheme.canvas.ignoresSafeArea())
    }

    /// List/Form variant: hides the system grouped background first.
    func appListCanvas() -> some View {
        scrollContentBackground(.hidden)
            .background(AppTheme.canvas.ignoresSafeArea())
    }

    /// Surface card with a warm hairline. Padding stays with the caller.
    func posterCard(radius: CGFloat = 16) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(AppTheme.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(AppTheme.cardHairline, lineWidth: 1)
                }
        }
    }
}
