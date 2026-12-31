import Foundation
import SwiftData

#if DEBUG
/// Simulator review only. Writes one prior session so the logger opens on a 3 × 8 plan.
enum SetPlanSeed {
    static let argument = "-seed-set-plan"

    static var isRequested: Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }

    @MainActor
    static func seedIfRequested(context: ModelContext) {
        guard isRequested else { return }
        let existing = (try? context.fetch(FetchDescriptor<TrainingSession>())) ?? []
        if existing.contains(where: { $0.whatIDid == "Seated leg extension" && !$0.isDraft }) {
            return
        }
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: -3, to: calendar.startOfDay(for: Date())) ?? Date()
        insert(
            context: context,
            day: day,
            type: .isometrics,
            name: "Seated leg extension hold",
            sets: (0..<3).map { _ in
                ResistanceSet(reps: 1, loadLbs: 60, holdSeconds: 45, isWarmup: false)
            }
        )
        insert(
            context: context,
            day: day,
            type: .hsrStrength,
            name: "Seated leg extension",
            sets: (0..<3).map { _ in
                ResistanceSet(reps: 8, loadLbs: 100, holdSeconds: nil, isWarmup: false)
            }
        )
        insert(
            context: context,
            day: day,
            type: .hsrStrength,
            name: "Leg press",
            sets: (0..<3).map { _ in
                ResistanceSet(reps: 8, loadLbs: 100, holdSeconds: nil, isWarmup: false)
            }
        )
        try? context.save()
    }

    @MainActor
    private static func insert(
        context: ModelContext,
        day: Date,
        type: SessionType,
        name: String,
        sets: [ResistanceSet]
    ) {
        let session = TrainingSession(
            date: day,
            phase: .heavySlow,
            sessionType: type,
            whatIDid: name,
            painDuring: 2,
            resistanceSets: sets
        )
        session.response24h = .notApplicable
        context.insert(session)
    }
}
#endif
