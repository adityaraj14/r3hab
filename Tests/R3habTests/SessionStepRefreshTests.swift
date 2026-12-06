import XCTest
#if canImport(R3hab)
@testable import R3hab
#else
@testable import R3habDomain
#endif

final class SessionStepRefreshTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    /// 2026-05-12 00:00 UTC.
    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 5, day: 12))!
    }

    private func session(
        on date: Date,
        stepCount: Int?,
        isDraft: Bool = false,
        painDuring: Int = 2
    ) -> TrainingSessionSnapshot {
        TrainingSessionSnapshot(
            date: date,
            createdAt: date,
            sessionType: .hsrStrength,
            response24h: .pending,
            decision: nil,
            resolvedAt: nil,
            snoozedUntil: nil,
            phase: .cHeavySlowResistance,
            painDuring: painDuring,
            isDraft: isDraft,
            whatIDid: "Seated leg extension",
            stepCount: stepCount
        )
    }

    func testTodaySessionsTakeTheNewCountIncludingDrafts() {
        let saved = session(on: today, stepCount: 1_200)
        let draft = session(on: today, stepCount: 1_200, isDraft: true)
        let missing = session(on: today, stepCount: nil)
        let afternoon = today.addingTimeInterval(18 * 3_600)

        let result = SessionStepRefresh.apply(
            steps: 9_412,
            to: [saved, draft, missing],
            on: afternoon,
            calendar: calendar
        )

        XCTAssertEqual(result.map(\.stepCount), [9_412, 9_412, 9_412])
        XCTAssertEqual(result.map(\.id), [saved.id, draft.id, missing.id])
        XCTAssertTrue(result[1].isDraft)
        var expected = saved
        expected.stepCount = 9_412
        XCTAssertEqual(result[0], expected)
    }

    func testOtherDaysStayUntouched() {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        let older = session(on: yesterday, stepCount: 8_000)
        let newer = session(on: tomorrow, stepCount: nil)
        let current = session(on: today, stepCount: 1_200)

        let result = SessionStepRefresh.apply(
            steps: 9_412,
            to: [older, current, newer],
            on: today,
            calendar: calendar
        )

        XCTAssertEqual(result[0], older)
        XCTAssertEqual(result[2], newer)
        XCTAssertEqual(result[1].stepCount, 9_412)
    }

    func testFailedReadLeavesValuesIntact() {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let sessions = [
            session(on: today, stepCount: 1_200),
            session(on: today, stepCount: nil, isDraft: true),
            session(on: yesterday, stepCount: 4_000)
        ]

        let result = SessionStepRefresh.apply(
            steps: nil,
            to: sessions,
            on: today,
            calendar: calendar
        )

        XCTAssertEqual(result, sessions)
    }

    func testSuccessfulZeroReplacesTodayAndDoesNotMeanFailure() {
        let current = session(on: today, stepCount: 400)
        let result = SessionStepRefresh.apply(
            steps: 0,
            to: [current],
            on: today,
            calendar: calendar
        )
        XCTAssertEqual(result[0].stepCount, 0)
    }
}
