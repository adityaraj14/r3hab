import Foundation

/// Review styles for marking a planned set done, or adjusting it from the target.
enum SetLogStyle: String, CaseIterable, Identifiable, Sendable {
    case current
    case slider
    case chips
    case expand

    var id: String { rawValue }

    var title: String {
        switch self {
        case .current: return "Current"
        case .slider: return "Slider"
        case .chips: return "Chips"
        case .expand: return "Expand"
        }
    }

    var usesPrototype: Bool { self != .current }

    static let storageKey = "setLogPrototype"
    static let launchPrefix = "-set-log-prototype"

    /// Launch argument wins, then the stored review choice, then Current.
    static func resolved(stored: String, arguments: [String] = ProcessInfo.processInfo.arguments) -> SetLogStyle {
        if let index = arguments.firstIndex(of: launchPrefix),
           arguments.indices.contains(index + 1),
           let style = SetLogStyle(rawValue: arguments[index + 1]) {
            return style
        }
        return SetLogStyle(rawValue: stored) ?? .current
    }
}

enum SetLogCopy {
    static let styleLabel = "Set log"
    static let now = "Now"
    static let done = "Done"
    static let doneAsPlanned = "Done as planned"
    static let adjust = "Adjust"
    static let confirm = "Confirm"
    static let cancel = "Cancel"
    static let target = "Target"
    static let youDid = "You did"
    static let repsFromTarget = "Reps from the target"
    static let weightFromTarget = "Weight from the target"
    static let secondsFromTarget = "Seconds from the target"
    static let markEachSet = "Mark each set as done before you continue."
}

/// In-session plan versus actual. Nothing here changes the stored set format.
enum SetLogProgress {
    static let repsSliderLimit = 6
    static let loadSliderTicks = 4
    static let holdSliderTicks = 4
    static let chipRepDeltas = [-2, -1, 0, 1, 2]
    static let chipLoadDeltas = [-10.0, -5.0, 0.0, 5.0, 10.0]
    static let chipHoldDeltas = [-10, -5, 0, 5, 10]

    static func currentIndex(in sets: [LoggedSetDraft]) -> Int? {
        sets.firstIndex { !$0.isDone }
    }

    static func allDone(_ sets: [LoggedSetDraft]) -> Bool {
        !sets.isEmpty && sets.allSatisfy(\.isDone)
    }

    static func matchesPlan(_ set: LoggedSetDraft, usesHold: Bool) -> Bool {
        if abs(set.loadLbs - set.plannedLoadLbs) >= 0.001 { return false }
        if usesHold { return set.holdSeconds == set.plannedHoldSeconds }
        return set.reps == set.plannedReps
    }

    static func markDoneAsPlanned(_ set: inout LoggedSetDraft) {
        set.loadLbs = set.plannedLoadLbs
        set.reps = set.plannedReps
        set.holdSeconds = set.plannedHoldSeconds
        set.isDone = true
    }

    static func apply(
        repsDelta: Int,
        loadDelta: Double,
        holdDelta: Int,
        usesHold: Bool,
        to set: inout LoggedSetDraft
    ) {
        set.loadLbs = clampedLoad(set.plannedLoadLbs + loadDelta)
        if usesHold {
            set.holdSeconds = clampedHold(set.plannedHoldSeconds + holdDelta)
        } else {
            set.reps = clampedReps(set.plannedReps + repsDelta)
        }
        set.isDone = true
    }

    static func clampedReps(_ reps: Int) -> Int {
        min(max(reps, 1), ExerciseEntry.maxReps)
    }

    static func clampedLoad(_ load: Double) -> Double {
        min(max(load, 0), ExerciseEntry.maxLoad)
    }

    static func clampedHold(_ seconds: Int) -> Int {
        min(max(seconds, 5), ExerciseEntry.maxHoldSeconds)
    }

    static func doseLine(reps: Int, loadLbs: Double, holdSeconds: Int, usesHold: Bool) -> String {
        if usesHold {
            return "\(holdSeconds)s · \(LoadCopy.labeled(loadLbs))"
        }
        return "\(reps) × \(LoadCopy.labeled(loadLbs))"
    }

    static func targetLine(_ set: LoggedSetDraft, usesHold: Bool) -> String {
        "\(SetLogCopy.target) \(doseLine(reps: set.plannedReps, loadLbs: set.plannedLoadLbs, holdSeconds: set.plannedHoldSeconds, usesHold: usesHold))"
    }

    static func actualLine(_ set: LoggedSetDraft, usesHold: Bool) -> String {
        doseLine(reps: set.reps, loadLbs: set.loadLbs, holdSeconds: set.holdSeconds, usesHold: usesHold)
    }

    /// "+2 reps", "−1 rep", or "Target".
    static func repsDeltaLabel(_ delta: Int) -> String {
        if delta == 0 { return SetLogCopy.target }
        let sign = delta > 0 ? "+" : "\u{2212}"
        let noun = abs(delta) == 1 ? "rep" : "reps"
        return "\(sign)\(abs(delta)) \(noun)"
    }

    /// "+5 lb", "−10 lb", or "Target".
    static func loadDeltaLabel(_ delta: Double) -> String {
        if abs(delta) < 0.001 { return SetLogCopy.target }
        let sign = delta > 0 ? "+" : "\u{2212}"
        return "\(sign)\(LoadCopy.labeled(abs(delta)))"
    }

    /// "+5 s", "−10 s", or "Target".
    static func holdDeltaLabel(_ delta: Int) -> String {
        if delta == 0 { return SetLogCopy.target }
        let sign = delta > 0 ? "+" : "\u{2212}"
        return "\(sign)\(abs(delta)) s"
    }

    static func signedChip(_ delta: Int) -> String {
        if delta == 0 { return "0" }
        let sign = delta > 0 ? "+" : "\u{2212}"
        return "\(sign)\(abs(delta))"
    }

    static func signedLoadChip(_ delta: Double) -> String {
        if abs(delta) < 0.001 { return "0" }
        let sign = delta > 0 ? "+" : "\u{2212}"
        return "\(sign)\(LoadCopy.formatted(abs(delta)))"
    }
}
