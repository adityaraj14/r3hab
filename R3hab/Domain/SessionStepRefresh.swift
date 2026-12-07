import Foundation

/// Writes a fresh Apple Health step total onto the sessions for one day.
/// The HealthKit read stays in the app. This only decides which rows change.
enum SessionStepRefresh {
    /// `steps` is the total from a successful read.
    /// Nil means the read failed. Every stored count stays as it is.
    /// A number replaces the count on each session dated `day`, including drafts.
    /// Sessions on other days stay as they are.
    static func apply(
        steps: Int?,
        to sessions: [TrainingSessionSnapshot],
        on day: Date,
        calendar: Calendar = .current
    ) -> [TrainingSessionSnapshot] {
        guard let steps else { return sessions }
        let count = max(steps, 0)
        return sessions.map { session in
            guard calendar.isDate(session.date, inSameDayAs: day) else { return session }
            var updated = session
            updated.stepCount = count
            return updated
        }
    }
}
