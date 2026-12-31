import Foundation
import SwiftData

/// Debug seed so Log charts have more than one day during theme review.
enum ReviewLogSeed {
    @MainActor
    static func seedIfRequested(context: ModelContext) {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-seed-review-log") else { return }
        let existing = (try? context.fetch(FetchDescriptor<TrainingSession>())) ?? []
        guard existing.isEmpty else { return }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let samples: [(offset: Int, kind: SessionExerciseKind, load: Double, reps: Int, hold: Int?, pain: Int)] = [
            (-6, .isometricLegExtension, 20, 1, 45, 2),
            (-6, .legExtensionHeavy, 40, 12, nil, 2),
            (-4, .isometricLegExtension, 25, 1, 45, 3),
            (-4, .legPress, 80, 10, nil, 3),
            (-2, .legExtensionHeavy, 45, 10, nil, 1),
            (-2, .legPress, 90, 8, nil, 4),
            (0, .isometricLegExtension, 25, 1, 45, 2),
            (0, .legExtensionHeavy, 50, 10, nil, 2)
        ]

        for sample in samples {
            guard let day = calendar.date(byAdding: .day, value: sample.offset, to: today) else { continue }
            let set = ResistanceSet(
                reps: sample.hold == nil ? sample.reps : 1,
                loadLbs: sample.load,
                holdSeconds: sample.hold
            )
            let session = TrainingSession(
                date: day,
                phase: .heavySlow,
                sessionType: sample.kind.sessionType,
                whatIDid: sample.kind.storedName,
                painDuring: sample.pain,
                resistanceSets: [set]
            )
            session.response24h = .notApplicable
            context.insert(session)
        }
        try? context.save()
        #endif
    }
}
