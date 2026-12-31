import SwiftUI

/// View-facing tokens. Each value comes from the current review theme.
enum AppTheme {
    @MainActor
    private static var palette: ThemePalette { ThemeStore.shared.palette }

    /// Next action, chart line, and selected controls.
    @MainActor static var gold: Color { palette.primary }
    /// Second highlight. Distinct from the primary action.
    @MainActor static var accent: Color { palette.accent }
    /// Text on top of the primary fill.
    @MainActor static var ink: Color { palette.onPrimary }
    @MainActor static var canvas: Color { palette.canvas }
    @MainActor static var surface: Color { palette.surface }
    @MainActor static var ivory: Color { palette.text }
    @MainActor static var quiet: Color { palette.quiet }
    @MainActor static var rest: Color { palette.rest }
    @MainActor static var success: Color { palette.success }
    @MainActor static var quietFill: Color { palette.quietFill }
    @MainActor static var quietStroke: Color { palette.quietStroke }
    @MainActor static var cardHairline: Color { palette.cardHairline }

    @MainActor
    static func pain(_ score: Int) -> Color { palette.pain(score) }

    @MainActor
    static func onPain(_ score: Int) -> Color { palette.onPain(score) }

    static func painBandTitle(_ score: Int) -> String {
        PainBand.band(for: score).title
    }

    static func painCaption(_ score: Int) -> String {
        "Pain \(score) · \(painBandTitle(score))"
    }
}

/// Primary fill. The default next action.
/// Disabled is unmistakable: dim fill, dim text.
struct PrimaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(isEnabled ? AppTheme.ink : AppTheme.quiet)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isEnabled ? AppTheme.gold : AppTheme.quietFill)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Neutral secondary. Text on a faint fill — reads as "available,
/// not the default", and is visibly different from disabled.
struct QuietActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? .subheadline.weight(.semibold) : .headline.weight(.semibold))
            .foregroundStyle(isEnabled ? AppTheme.ivory : AppTheme.quiet)
            .padding(.vertical, compact ? 8 : 14)
            .padding(.horizontal, compact ? 12 : 16)
            .background(
                RoundedRectangle(cornerRadius: compact ? 10 : 14, style: .continuous)
                    .fill(isEnabled ? AppTheme.quietFill : AppTheme.quietFill.opacity(0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 10 : 14, style: .continuous)
                    .strokeBorder(isEnabled ? AppTheme.quietStroke : Color.clear, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Footer secondary. Primary label on a surface fill with a primary outline.
/// Same size as the primary, so the two sit side by side in one row.
struct SecondaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(isEnabled ? AppTheme.gold : AppTheme.quiet)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(AppTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isEnabled ? AppTheme.gold.opacity(0.55) : AppTheme.quietStroke, lineWidth: 1)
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
    /// Root-screen background: canvas behind scroll content.
    func appCanvas() -> some View {
        background(AppTheme.canvas.ignoresSafeArea())
    }

    /// List/Form variant: hides the system grouped background first.
    func appListCanvas() -> some View {
        scrollContentBackground(.hidden)
            .background(AppTheme.canvas.ignoresSafeArea())
    }

    /// Surface card with a hairline. Padding stays with the caller.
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
