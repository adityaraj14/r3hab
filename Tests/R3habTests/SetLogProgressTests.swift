import XCTest
#if canImport(R3hab)
@testable import R3hab
#else
@testable import R3habDomain
#endif

final class SetLogProgressTests: XCTestCase {
    func testDoneAsPlannedKeepsTheTarget() {
        var set = LoggedSetDraft(loadLbs: 100, reps: 8, holdSeconds: 45)
        set.reps = 6
        SetLogProgress.markDoneAsPlanned(&set)
        XCTAssertTrue(set.isDone)
        XCTAssertEqual(set.reps, 8)
        XCTAssertEqual(set.loadLbs, 100)
        XCTAssertTrue(SetLogProgress.matchesPlan(set, usesHold: false))
    }

    func testAdjustKeepsPlanAndStoresTheActual() {
        var set = LoggedSetDraft(loadLbs: 100, reps: 8, holdSeconds: 45)
        SetLogProgress.apply(repsDelta: 2, loadDelta: 5, holdDelta: 0, usesHold: false, to: &set)
        XCTAssertTrue(set.isDone)
        XCTAssertEqual(set.plannedReps, 8)
        XCTAssertEqual(set.plannedLoadLbs, 100)
        XCTAssertEqual(set.reps, 10)
        XCTAssertEqual(set.loadLbs, 105)
        XCTAssertFalse(SetLogProgress.matchesPlan(set, usesHold: false))
        XCTAssertEqual(SetLogProgress.targetLine(set, usesHold: false), "Target 8 × 100 lb")
        XCTAssertEqual(SetLogProgress.actualLine(set, usesHold: false), "10 × 105 lb")
    }

    func testCurrentIndexIsTheFirstUnfinishedSet() {
        var first = LoggedSetDraft(loadLbs: 100, reps: 8, holdSeconds: 45)
        let second = LoggedSetDraft(loadLbs: 100, reps: 8, holdSeconds: 45)
        SetLogProgress.markDoneAsPlanned(&first)
        XCTAssertEqual(SetLogProgress.currentIndex(in: [first, second]), 1)
        XCTAssertFalse(SetLogProgress.allDone([first, second]))
    }

    func testSliderIsTheDefaultAndCurrentIsALaunchFallback() {
        XCTAssertEqual(SetLogStyle.resolved(arguments: ["app"]), .slider)
        XCTAssertEqual(
            SetLogStyle.resolved(arguments: ["app", "-set-log-prototype", "current"]),
            .current
        )
        XCTAssertEqual(
            SetLogStyle.resolved(arguments: ["app", "-set-log-prototype", "slider"]),
            .slider
        )
    }

    func testUndoRestoresTheTargetAndClearsDone() {
        var set = LoggedSetDraft(loadLbs: 100, reps: 8, holdSeconds: 45)
        SetLogProgress.apply(repsDelta: 2, loadDelta: 5, holdDelta: 0, usesHold: false, to: &set)
        SetLogProgress.resetToTarget(&set)
        XCTAssertFalse(set.isDone)
        XCTAssertEqual(set.reps, 8)
        XCTAssertEqual(set.loadLbs, 100)
        XCTAssertTrue(SetLogProgress.matchesPlan(set, usesHold: false))
    }

    func testSavedRowsStayActualOnly() {
        var set = LoggedSetDraft(loadLbs: 100, reps: 8, holdSeconds: 45)
        SetLogProgress.apply(repsDelta: 2, loadDelta: 5, holdDelta: 0, usesHold: false, to: &set)
        let draft = ExerciseEntryDraft(
            kind: .legExtensionHeavy,
            included: true,
            sets: [set],
            pain: 2
        )
        let rows = ExerciseEntry.resistanceSets(for: draft)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].reps, 10)
        XCTAssertEqual(rows[0].loadLbs, 105)
    }
}
