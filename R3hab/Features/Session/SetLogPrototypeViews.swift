import SwiftUI

/// Review picker and the three set-log prototypes. Current logging stays on GuidedSessionFlow.
struct SetLogStylePicker: View {
    @Binding var style: SetLogStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(SetLogCopy.styleLabel)
                .font(.subheadline)
                .foregroundStyle(AppTheme.quiet)
            HStack(spacing: 6) {
                ForEach(SetLogStyle.allCases) { option in
                    Button {
                        style = option
                    } label: {
                        Text(option.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(style == option ? AppTheme.ink : AppTheme.ivory)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(style == option ? AppTheme.gold : AppTheme.quietFill)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("set-log-style-\(option.rawValue)")
                    .accessibilityAddTraits(style == option ? .isSelected : [])
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("set-log-style")
    }
}

struct PrototypeSetCard: View {
    let set: LoggedSetDraft
    let number: Int
    let usesHold: Bool
    let isCurrent: Bool
    let style: SetLogStyle
    let adjustOpen: Bool
    let onDoneAsPlanned: () -> Void
    let onToggleAdjust: () -> Void
    let onConfirmAdjust: (Int, Double, Int) -> Void
    let onRemove: () -> Void

    @State private var repsDelta = 0
    @State private var loadDelta = 0.0
    @State private var holdDelta = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            planLines
            if set.isDone || isCurrent {
                actionRow
            }
            if adjustOpen {
                adjustPanel
            }
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(AppTheme.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: isCurrent ? 2 : 1)
                }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guided-set-\(number - 1)")
        .onChange(of: adjustOpen) { _, open in
            if open { resetDeltas() }
        }
        .onAppear {
            if adjustOpen { resetDeltas() }
        }
    }

    private var borderColor: Color {
        if isCurrent { return AppTheme.gold }
        return AppTheme.cardHairline
    }

    private var header: some View {
        HStack {
            Text(headerTitle)
                .font(.headline)
                .foregroundStyle(AppTheme.ivory)
            Spacer()
            if set.isDone {
                Text(SetLogCopy.done)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.gold)
            }
            Button("Remove", action: onRemove)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.gold)
                .accessibilityIdentifier("guided-set-\(number - 1)-remove")
        }
    }

    private var headerTitle: String {
        if isCurrent { return "\(SetLogCopy.now) · Set \(number)" }
        return "Set \(number)"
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
                Text(SetLogProgress.actualLine(set, usesHold: usesHold))
                    .font(.title.weight(.semibold).monospacedDigit())
                    .foregroundStyle(AppTheme.ivory)
            }
        }
    }

    private var actionRow: some View {
        VStack(spacing: 8) {
            if !set.isDone {
                Button(SetLogCopy.doneAsPlanned, action: onDoneAsPlanned)
                    .buttonStyle(.secondaryAction)
                    .accessibilityIdentifier("guided-set-\(number - 1)-done")
            }
            Button(SetLogCopy.adjust, action: onToggleAdjust)
                .buttonStyle(.secondaryAction)
                .accessibilityIdentifier("guided-set-\(number - 1)-adjust")
        }
    }

    @ViewBuilder
    private var adjustPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch style {
            case .slider:
                sliderPanel
            case .chips:
                chipsPanel
            case .expand, .current:
                expandPanel
            }
            previewLine
            HStack(spacing: 10) {
                Button(SetLogCopy.cancel, action: onToggleAdjust)
                    .buttonStyle(.quietAction)
                    .accessibilityIdentifier("guided-set-\(number - 1)-cancel")
                Button(SetLogCopy.confirm) {
                    onConfirmAdjust(repsDelta, loadDelta, holdDelta)
                }
                .buttonStyle(.primaryAction)
                .accessibilityIdentifier("guided-set-\(number - 1)-confirm")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guided-set-\(number - 1)-adjust-panel")
    }

    private var sliderPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if usesHold {
                sliderRow(
                    title: SetLogCopy.secondsFromTarget,
                    label: SetLogProgress.holdDeltaLabel(holdDelta),
                    value: holdBinding,
                    range: Double(-SetLogProgress.holdSliderTicks)...Double(SetLogProgress.holdSliderTicks),
                    step: 1,
                    identifier: "guided-adjust-seconds"
                )
            } else {
                sliderRow(
                    title: SetLogCopy.repsFromTarget,
                    label: SetLogProgress.repsDeltaLabel(repsDelta),
                    value: repsBinding,
                    range: Double(-SetLogProgress.repsSliderLimit)...Double(SetLogProgress.repsSliderLimit),
                    step: 1,
                    identifier: "guided-adjust-reps"
                )
            }
            sliderRow(
                title: SetLogCopy.weightFromTarget,
                label: SetLogProgress.loadDeltaLabel(loadDelta),
                value: loadTickBinding,
                range: Double(-SetLogProgress.loadSliderTicks)...Double(SetLogProgress.loadSliderTicks),
                step: 1,
                identifier: "guided-adjust-load"
            )
        }
    }

    private var chipsPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if usesHold {
                chipRow(
                    title: SetLogCopy.secondsFromTarget,
                    values: SetLogProgress.chipHoldDeltas,
                    selected: holdDelta,
                    identifier: "guided-chip-seconds"
                ) { holdDelta = $0 }
            } else {
                chipRow(
                    title: SetLogCopy.repsFromTarget,
                    values: SetLogProgress.chipRepDeltas,
                    selected: repsDelta,
                    identifier: "guided-chip-reps"
                ) { repsDelta = $0 }
            }
            chipRow(
                title: SetLogCopy.weightFromTarget,
                values: SetLogProgress.chipLoadDeltas.map { Int($0) },
                selected: Int(loadDelta),
                identifier: "guided-chip-load"
            ) { loadDelta = Double($0) }
        }
    }

    private var expandPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if usesHold {
                stepperRow(
                    title: SetLogCopy.secondsFromTarget,
                    label: SetLogProgress.holdDeltaLabel(holdDelta),
                    identifier: "guided-expand-seconds"
                ) { holdDelta = clampHoldDelta(holdDelta + ($0 * 5)) }
            } else {
                stepperRow(
                    title: SetLogCopy.repsFromTarget,
                    label: SetLogProgress.repsDeltaLabel(repsDelta),
                    identifier: "guided-expand-reps"
                ) { repsDelta = clampRepDelta(repsDelta + $0) }
            }
            stepperRow(
                title: SetLogCopy.weightFromTarget,
                label: SetLogProgress.loadDeltaLabel(loadDelta),
                identifier: "guided-expand-load"
            ) { loadDelta = clampLoadDelta(loadDelta + Double($0) * ExerciseEntry.loadStep) }
        }
    }

    private var previewLine: some View {
        let preview = previewSet
        return Text("\(SetLogCopy.youDid) \(SetLogProgress.actualLine(preview, usesHold: usesHold))")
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
        return next
    }

    private func sliderRow(
        title: String,
        label: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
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
            Slider(value: value, in: range, step: step)
                .tint(AppTheme.gold)
                .accessibilityIdentifier(identifier)
        }
    }

    private func chipRow(
        title: String,
        values: [Int],
        selected: Int,
        identifier: String,
        pick: @escaping (Int) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppTheme.quiet)
            HStack(spacing: 6) {
                ForEach(values, id: \.self) { value in
                    Button {
                        pick(value)
                    } label: {
                        Text(SetLogProgress.signedChip(value))
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(selected == value ? AppTheme.ink : AppTheme.ivory)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(selected == value ? AppTheme.gold : AppTheme.quietFill)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(identifier)-\(value)")
                }
            }
        }
    }

    private func stepperRow(
        title: String,
        label: String,
        identifier: String,
        step: @escaping (Int) -> Void
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.quiet)
                Text(label)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundStyle(AppTheme.ivory)
            }
            Spacer()
            Button { step(-1) } label: {
                Image(systemName: "minus")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppTheme.ink)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(AppTheme.gold))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("\(identifier)-minus")
            Button { step(1) } label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppTheme.ink)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(AppTheme.gold))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("\(identifier)-plus")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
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

    private func resetDeltas() {
        repsDelta = set.reps - set.plannedReps
        loadDelta = set.loadLbs - set.plannedLoadLbs
        holdDelta = set.holdSeconds - set.plannedHoldSeconds
    }

    private func clampRepDelta(_ delta: Int) -> Int {
        SetLogProgress.clampedReps(set.plannedReps + delta) - set.plannedReps
    }

    private func clampLoadDelta(_ delta: Double) -> Double {
        SetLogProgress.clampedLoad(set.plannedLoadLbs + delta) - set.plannedLoadLbs
    }

    private func clampHoldDelta(_ delta: Int) -> Int {
        SetLogProgress.clampedHold(set.plannedHoldSeconds + delta) - set.plannedHoldSeconds
    }
}
