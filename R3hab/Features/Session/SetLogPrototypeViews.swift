import SwiftUI

/// Slider logger for one planned set. Save, Remove, and Undo sit in the top right.
struct PrototypeSetCard: View {
    let set: LoggedSetDraft
    let number: Int
    let usesHold: Bool
    let isCurrent: Bool
    let onSave: (Int, Double, Int) -> Void
    let onUndo: () -> Void
    let onRemove: () -> Void

    @State private var repsDelta = 0
    @State private var loadDelta = 0.0
    @State private var holdDelta = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            planLines
            if showsSliders {
                sliderPanel
                previewLine
            }
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AppTheme.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(isCurrent ? AppTheme.gold : AppTheme.cardHairline, lineWidth: isCurrent ? 2 : 1)
                }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guided-set-\(number - 1)")
        .onAppear { resetDeltasFromSet() }
        .onChange(of: set) { _, _ in
            if !showsSliders { resetDeltasFromSet() }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(headerTitle)
                .font(.headline)
                .foregroundStyle(AppTheme.ivory)
            Spacer(minLength: 8)
            if set.isDone {
                Text(SetLogCopy.done)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.gold)
            }
            iconGroup
        }
    }

    private var headerTitle: String {
        if isCurrent { return "\(SetLogCopy.now) · Set \(number)" }
        return "Set \(number)"
    }

    private var iconGroup: some View {
        HStack(spacing: 4) {
            if showsSave {
                iconButton(
                    systemName: "checkmark",
                    label: SetLogCopy.save,
                    identifier: "guided-set-\(number - 1)-save",
                    fill: AppTheme.gold,
                    ink: AppTheme.ink
                ) {
                    onSave(repsDelta, loadDelta, holdDelta)
                }
            }
            iconButton(
                systemName: "trash",
                label: SetLogCopy.remove,
                identifier: "guided-set-\(number - 1)-remove",
                fill: AppTheme.quietFill,
                ink: AppTheme.ivory
            ) {
                onRemove()
            }
            if showsUndo {
                iconButton(
                    systemName: "arrow.uturn.backward",
                    label: SetLogCopy.undo,
                    identifier: "guided-set-\(number - 1)-undo",
                    fill: AppTheme.quietFill,
                    ink: AppTheme.ivory
                ) {
                    resetDeltasToTarget()
                    onUndo()
                }
            }
        }
    }

    private var planLines: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(SetLogProgress.targetLine(set, usesHold: usesHold))
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundStyle(AppTheme.ivory)
            if set.isDone {
                Text("\(SetLogCopy.youDid) \(SetLogProgress.actualLine(set, usesHold: usesHold))")
                    .font(.body.monospacedDigit())
                    .foregroundStyle(AppTheme.ivory)
            } else if isCurrent {
                Text(SetLogProgress.actualLine(previewSet, usesHold: usesHold))
                    .font(.title.weight(.semibold).monospacedDigit())
                    .foregroundStyle(AppTheme.ivory)
            }
        }
    }

    private var sliderPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if usesHold {
                sliderRow(
                    title: SetLogCopy.secondsFromTarget,
                    label: SetLogProgress.holdDeltaLabel(holdDelta),
                    value: holdBinding,
                    range: Double(-SetLogProgress.holdSliderTicks)...Double(SetLogProgress.holdSliderTicks),
                    identifier: "guided-adjust-seconds"
                )
            } else {
                sliderRow(
                    title: SetLogCopy.repsFromTarget,
                    label: SetLogProgress.repsDeltaLabel(repsDelta),
                    value: repsBinding,
                    range: Double(-SetLogProgress.repsSliderLimit)...Double(SetLogProgress.repsSliderLimit),
                    identifier: "guided-adjust-reps"
                )
            }
            sliderRow(
                title: SetLogCopy.weightFromTarget,
                label: SetLogProgress.loadDeltaLabel(loadDelta),
                value: loadTickBinding,
                range: Double(-SetLogProgress.loadSliderTicks)...Double(SetLogProgress.loadSliderTicks),
                identifier: "guided-adjust-load"
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guided-set-\(number - 1)-adjust-panel")
    }

    private var previewLine: some View {
        Text("\(SetLogCopy.youDid) \(SetLogProgress.actualLine(previewSet, usesHold: usesHold))")
            .font(.body.weight(.semibold).monospacedDigit())
            .foregroundStyle(AppTheme.ivory)
    }

    private var previewSet: LoggedSetDraft {
        var next = set
        SetLogProgress.apply(
            repsDelta: repsDelta,
            loadDelta: loadDelta,
            holdDelta: holdDelta,
            usesHold: usesHold,
            to: &next
        )
        next.isDone = set.isDone
        return next
    }

    /// Current unfinished sets keep the sliders open. Save writes the values.
    private var showsSliders: Bool { isCurrent && !set.isDone }

    /// Save marks the current set done, as planned or after a slider change.
    private var showsSave: Bool { isCurrent && !set.isDone }

    /// Undo clears a done mark, or puts open sliders back on the target.
    private var showsUndo: Bool {
        if set.isDone { return true }
        return showsSliders && hasOpenDelta
    }

    private var hasOpenDelta: Bool {
        if usesHold {
            return holdDelta != 0 || abs(loadDelta) >= 0.001
        }
        return repsDelta != 0 || abs(loadDelta) >= 0.001
    }

    private func iconButton(
        systemName: String,
        label: String,
        identifier: String,
        fill: Color,
        ink: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.bold))
                .scaleEffect(0.75)
                .foregroundStyle(ink)
                .frame(width: 33, height: 33)
                .background(Circle().fill(fill))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    private func sliderRow(
        title: String,
        label: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        identifier: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.quiet)
                Spacer()
                Text(label)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(AppTheme.ivory)
            }
            Slider(value: value, in: range, step: 1)
                .tint(AppTheme.gold)
                .accessibilityIdentifier(identifier)
        }
    }

    private var repsBinding: Binding<Double> {
        Binding(
            get: { Double(repsDelta) },
            set: { repsDelta = Int($0.rounded()) }
        )
    }

    private var holdBinding: Binding<Double> {
        Binding(
            get: { Double(holdDelta / 5) },
            set: { holdDelta = Int($0.rounded()) * 5 }
        )
    }

    private var loadTickBinding: Binding<Double> {
        Binding(
            get: { loadDelta / ExerciseEntry.loadStep },
            set: { loadDelta = $0.rounded() * ExerciseEntry.loadStep }
        )
    }

    private func resetDeltasFromSet() {
        repsDelta = set.reps - set.plannedReps
        loadDelta = set.loadLbs - set.plannedLoadLbs
        holdDelta = set.holdSeconds - set.plannedHoldSeconds
    }

    private func resetDeltasToTarget() {
        repsDelta = 0
        loadDelta = 0
        holdDelta = 0
    }
}
