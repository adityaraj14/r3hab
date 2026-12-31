import SwiftData
import SwiftUI

/// Home is the quote, today's step count, and one way into a session.
/// Nothing asks him to log. Steps stay read-only. Apple Health asks for access
/// once, the first time Home opens. Show stays as a fallback.
/// Refresh reads today's steps again and saves that count on today's sessions.
struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var theme = ThemeStore.shared
    @StateObject private var steps = TodayStepsReader()
    @State private var showLogger = false
    @State private var showSettings = false
    @State private var refreshingSteps = false

    private var quote: MotivationalQuote {
        MotivationalQuotes.quote(on: Date())
    }

    var body: some View {
        VStack(spacing: 20) {
            quoteCard
                .padding(.top, 36)

            stepsCard

            Spacer(minLength: 0)

            Button {
                showLogger = true
            } label: {
                Text("Log a session")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(AppTheme.gold)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("log-session-button")
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appCanvas()
        .overlay(alignment: .topTrailing) {
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppTheme.quiet)
                    .padding(12)
            }
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("home-settings")
        }
        .task {
            #if DEBUG
            await HealthKitStepSeed.seedIfRequested()
            #endif
            await loadTodaySteps()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await loadTodaySteps() }
        }
        .fullScreenCover(isPresented: $showLogger) {
            GuidedSessionFlow()
                .modelContainer(modelContext.container)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
    }

    /// The quote sits at the top in the accent color.
    private var quoteCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "quote.opening")
                .font(.title3.weight(.bold))
                .foregroundStyle(AppTheme.gold)
            Text(quote.text)
                .font(.system(size: 34, weight: .bold, design: .serif))
                .foregroundStyle(AppTheme.gold)
                .fixedSize(horizontal: false, vertical: true)
                .minimumScaleFactor(0.7)
            if let attribution = quote.attribution {
                Text(attribution)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.quiet)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppTheme.gold.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(AppTheme.gold.opacity(0.45), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home-quote")
    }

    /// Today's steps in a quiet card under the quote.
    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                Text(TodayStepsCopy.title)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.quiet)
                Spacer(minLength: 0)
                stepsAction
            }
            Text(TodayStepsCopy.value(steps.state))
                .font(.system(.title, design: .serif).monospacedDigit())
                .foregroundStyle(AppTheme.ivory)
                .lineLimit(1)
                .accessibilityIdentifier("home-steps-value")
            Text(TodayStepsCopy.detail(steps.state))
                .font(.subheadline)
                .foregroundStyle(AppTheme.quiet)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .posterCard(radius: 20)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home-steps")
    }

    /// Show asks once. Refresh reads today's steps again.
    @ViewBuilder
    private var stepsAction: some View {
        if refreshingSteps {
            ProgressView()
                .controlSize(.small)
                .tint(AppTheme.gold)
                .accessibilityLabel("Refreshing steps")
                .accessibilityIdentifier("home-steps-refreshing")
        } else if steps.state == .notAsked {
            Button("Show") {
                Task { await loadTodaySteps() }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppTheme.gold)
            .buttonStyle(.plain)
            .accessibilityIdentifier("home-steps-show")
        } else {
            Button("Refresh") {
                Task { await refreshTodaySteps() }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppTheme.gold)
            .buttonStyle(.plain)
            .accessibilityLabel("Refresh steps")
            .accessibilityIdentifier("home-steps-refresh")
        }
    }

    /// Reads today's steps. The first time, this also asks Apple Health.
    /// A failed read leaves the Home number and the stored counts as they are.
    private func loadTodaySteps() async {
        if let count = await steps.refresh() {
            storeTodaySteps(count)
            return
        }
        guard steps.state == .notAsked else { return }
        if let count = await steps.allowAndLoad() {
            storeTodaySteps(count)
        }
    }

    private func refreshTodaySteps() async {
        guard !refreshingSteps else { return }
        refreshingSteps = true
        defer { refreshingSteps = false }
        await loadTodaySteps()
    }

    /// Saves a successful read onto every session dated today, including drafts.
    private func storeTodaySteps(_ count: Int) {
        guard let sessions = try? modelContext.fetch(FetchDescriptor<TrainingSession>()) else { return }
        let updated = SessionStepRefresh.apply(
            steps: count,
            to: sessions.map(\.snapshot),
            on: Date()
        )
        var changed = false
        let now = Date()
        for session in sessions {
            guard let row = updated.first(where: { $0.id == session.id }) else { continue }
            guard session.stepCount != row.stepCount else { continue }
            session.stepCount = row.stepCount
            session.updatedAt = now
            changed = true
        }
        if changed {
            try? modelContext.save()
        }
    }
}

#Preview {
    HomeView()
        .modelContainer(for: [DailyCheckIn.self, TrainingSession.self, AppSettings.self], inMemory: true)
}
