import XCTest
#if canImport(R3hab)
@testable import R3hab
#else
@testable import R3habDomain
#endif

/// Export shape, import plan, and older backup files. No SwiftData store.
final class BackupDocumentTests: XCTestCase {
    private let keptID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    private let sharedID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    private let incomingID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!

    func testExportRoundTripKeepsStepCount() throws {
        let backup = sampleBackup(sessions: [session(id: keptID, stepCount: 8421)])
        let data = try BackupDocument.encode(backup)
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.contains("\"stepCount\""))
        let decoded = try BackupDocument.decode(data)
        XCTAssertEqual(decoded.schemaVersion, BackupDocument.schemaVersion)
        XCTAssertEqual(decoded.trainingSessions.count, 1)
        XCTAssertEqual(decoded.trainingSessions[0].stepCount, 8421)
        XCTAssertTrue(decoded.trainingSessions[0].includesStepCount)
        XCTAssertEqual(decoded.trainingSessions[0].whatIDid, "Seated leg extension")
        let summary = try BackupSummary.read(data)
        XCTAssertEqual(summary.sessionCount, 1)
    }

    func testExportOmitsStepCountWhenTheSessionHasNone() throws {
        let data = try BackupDocument.encode(sampleBackup(sessions: [session(id: keptID, stepCount: nil)]))
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(text.contains("\"stepCount\""))
        let decoded = try BackupDocument.decode(data)
        XCTAssertNil(decoded.trainingSessions[0].stepCount)
        XCTAssertFalse(decoded.trainingSessions[0].includesStepCount)
        XCTAssertEqual(decoded.trainingSessions[0].mergedStepCount(keeping: 9000), 9000)
    }

    func testPreSimplificationBackupImportsWithoutStepCount() throws {
        let decoded = try BackupDocument.decode(Data(preSimplificationJSON.utf8))
        XCTAssertEqual(decoded.schemaVersion, 6)
        XCTAssertEqual(decoded.trainingSessions.count, 1)
        XCTAssertEqual(decoded.trainingSessions[0].id, sharedID)
        XCTAssertEqual(decoded.trainingSessions[0].whatIDid, "Seated leg extension")
        XCTAssertEqual(decoded.trainingSessions[0].painDuring, 2)
        XCTAssertEqual(decoded.trainingSessions[0].loadLbs, 40)
        XCTAssertNil(decoded.trainingSessions[0].stepCount)
        XCTAssertFalse(decoded.trainingSessions[0].includesStepCount)
        XCTAssertEqual(decoded.trainingSessions[0].mergedStepCount(keeping: 12000), 12000)
        XCTAssertEqual(decoded.dailyCheckIns.count, 1)
        let summary = try BackupSummary.read(Data(preSimplificationJSON.utf8))
        XCTAssertEqual(summary.sessionCount, 1)
        XCTAssertEqual(summary.checkInCount, 1)
    }

    func testLegacySchemaReadsLoadKgAndDoesNotDropTheSession() throws {
        let decoded = try BackupDocument.decode(Data(legacyV1JSON.utf8))
        XCTAssertEqual(decoded.schemaVersion, 1)
        XCTAssertEqual(decoded.trainingSessions.count, 1)
        XCTAssertEqual(decoded.trainingSessions[0].loadLbs, 45)
        XCTAssertEqual(decoded.trainingSessions[0].phase, "D")
        XCTAssertEqual(RehabPhase.normalizedRawValue(decoded.trainingSessions[0].phase), "C")
        XCTAssertFalse(decoded.trainingSessions[0].includesStepCount)
        XCTAssertEqual(decoded.dailyCheckIns[0].notes, "stiff")
    }

    func testExplicitNullStepCountClearsOnMerge() throws {
        var row = session(id: sharedID, stepCount: nil, includesStepCount: true)
        XCTAssertNil(row.mergedStepCount(keeping: 4000))
        row.stepCount = 15
        row.includesStepCount = true
        XCTAssertEqual(row.mergedStepCount(keeping: 4000), 15)
    }

    func testMergeUpdatesMatchAndKeepsLocalOnlyRows() {
        let plan = BackupChangePlanner.plan(
            localSessionIDs: [keptID, sharedID],
            localDayKeys: ["2026-10-01"],
            backup: sampleBackup(sessions: [
                session(id: sharedID, stepCount: 5000, pain: 4),
                session(id: incomingID, stepCount: 1000),
                session(id: incomingID, stepCount: 1001, pain: 9)
            ], checkIns: [daily(dayKey: "2026-10-02"), daily(dayKey: "2026-10-01")]),
            mode: .merge
        )
        XCTAssertEqual(plan.deleteSessionIDs, [])
        XCTAssertEqual(plan.deleteDayKeys, [])
        XCTAssertEqual(plan.updateSessions.map(\.id), [sharedID])
        XCTAssertEqual(plan.updateSessions[0].painDuring, 4)
        XCTAssertEqual(plan.insertSessions.map(\.id), [incomingID])
        XCTAssertEqual(plan.insertSessions[0].painDuring, 9)
        XCTAssertFalse(plan.insertSessions.map(\.id).contains(keptID))
        XCTAssertEqual(Set(plan.insertSessionIDsUnionLocal(local: [keptID, sharedID])), Set([keptID, sharedID, incomingID]))
        XCTAssertEqual(plan.updateDaily.map(\.dayKey), ["2026-10-01"])
        XCTAssertEqual(plan.insertDaily.map(\.dayKey), ["2026-10-02"])
    }

    func testReplaceDeletesLocalRowsAndInsertsEachBackupRowOnce() {
        let plan = BackupChangePlanner.plan(
            localSessionIDs: [keptID, sharedID],
            localDayKeys: ["2026-10-01"],
            backup: sampleBackup(sessions: [
                session(id: sharedID, pain: 1),
                session(id: incomingID, pain: 2),
                session(id: sharedID, pain: 8)
            ]),
            mode: .replace
        )
        XCTAssertEqual(plan.deleteSessionIDs, [keptID, sharedID])
        XCTAssertEqual(plan.updateSessions.map(\.id), [])
        XCTAssertEqual(plan.insertSessions.map(\.id), [sharedID, incomingID])
        XCTAssertEqual(plan.insertSessions[0].painDuring, 8)
        XCTAssertEqual(plan.deleteDayKeys, ["2026-10-01"])
        XCTAssertEqual(Set(plan.insertSessions.map(\.id)).count, plan.insertSessions.count)
    }

    func testUnreadableFileNamesTheFailure() {
        XCTAssertEqual(
            errorText(Data("{not json".utf8)),
            "R3hab cannot read this backup file."
        )
        XCTAssertEqual(
            errorText(Data("{\"schemaVersion\":6}".utf8)),
            "R3hab cannot read this backup file."
        )
    }

    func testEmptyFileNamesTheFailure() {
        XCTAssertEqual(errorText(Data()), "The backup file is empty.")
    }

    func testUnsupportedSchemaNamesTheVersion() throws {
        var backup = sampleBackup(sessions: [session(id: keptID)])
        backup.schemaVersion = 99
        let data = try BackupDocument.encode(backup)
        XCTAssertEqual(errorText(data), "R3hab does not support backup version 99. Update R3hab.")
        XCTAssertThrowsError(try BackupSummary.read(data)) { error in
            XCTAssertEqual(error.localizedDescription, "R3hab does not support backup version 99. Update R3hab.")
        }
    }

    func testImportChoiceNamesMergeAndReplace() {
        let summary = BackupSummary(
            exportedAt: Date(timeIntervalSince1970: 0),
            sessionCount: 3,
            checkInCount: 2,
            firstDay: nil,
            lastDay: nil
        )
        XCTAssertEqual(
            BackupCopy.importChoice(summary),
            "This file has 3 sessions, 2 check-ins. "
                + "Merge updates the matching sessions and check-ins. R3hab keeps the other records. "
                + "Replace removes the current sessions and check-ins. Then R3hab restores this file. "
                + "Replace also uses the settings in this file. "
                + "You cannot undo Replace. R3hab saves a copy of the current data before Replace."
        )
    }

    private func errorText(_ data: Data) -> String {
        do {
            _ = try BackupDocument.decode(data)
            return ""
        } catch {
            return error.localizedDescription
        }
    }

    private func sampleBackup(sessions: [SessionDTO], checkIns: [DailyDTO] = []) -> R3habBackupDTO {
        R3habBackupDTO(
            schemaVersion: BackupDocument.schemaVersion,
            exportedAt: Date(timeIntervalSince1970: 1_760_000_000),
            settings: SettingsDTO(
                currentPhase: "calm",
                phaseChangedAt: Date(timeIntervalSince1970: 1_750_000_000),
                phaseAPainThreshold: 2,
                phaseAStableDaysRequired: 3,
                stepNearNormalMin: 6000,
                stepBaselineTypical: 7500,
                amReminderHour: 8,
                amReminderMinute: 0,
                pmReminderHour: 18,
                pmReminderMinute: 30,
                notificationsEnabled: false,
                protocolRevision: "v1",
                selectedInjuryID: "patellar-tendinopathy",
                primaryLoadID: "seated-extension",
                programStartDate: Date(timeIntervalSince1970: 1_750_000_000),
                planOverrides: nil
            ),
            dailyCheckIns: checkIns,
            trainingSessions: sessions
        )
    }

    private func session(
        id: UUID,
        stepCount: Int? = nil,
        includesStepCount: Bool? = nil,
        pain: Int = 2
    ) -> SessionDTO {
        SessionDTO(
            id: id,
            date: Date(timeIntervalSince1970: 1_759_000_000),
            phase: "calm",
            type: "hsrStrength",
            whatIDid: "Seated leg extension",
            painDuring: pain,
            painAfter: 1,
            sets: 4,
            reps: 10,
            loadLbs: 40,
            holdSeconds: nil,
            warmupReps: nil,
            warmupHoldSeconds: nil,
            warmupLoadLbs: nil,
            loadRegion: "knee",
            track: "knee",
            resistanceSets: nil,
            response24h: "pending",
            decision: nil,
            notes: "",
            snoozedUntil: nil,
            snoozeUsed: false,
            resolvedAt: nil,
            createdAt: Date(timeIntervalSince1970: 1_759_000_000),
            isDraft: false,
            guidedStepIndex: nil,
            stepCount: stepCount,
            includesStepCount: includesStepCount
        )
    }

    private func daily(dayKey: String) -> DailyDTO {
        DailyDTO(
            dayKey: dayKey,
            date: Date(timeIntervalSince1970: 1_759_000_000),
            restingPainAM: 1,
            dailyPainPM: nil,
            lowerBackPainAM: nil,
            lowerBackPainPM: nil,
            steps: nil,
            phase: "calm",
            notes: "",
            declineSquatL: nil,
            declineSquatR: nil
        )
    }

    /// Schema 6 file from before stepCount existed (TestFlight 51 and earlier).
    private var preSimplificationJSON: String {
        """
        {"schemaVersion":6,"exportedAt":"2026-10-01T12:00:00Z","settings":{"currentPhase":"A","phaseChangedAt":"2026-09-01T12:00:00Z","phaseAPainThreshold":2,"phaseAStableDaysRequired":3,"stepNearNormalMin":6000,"stepBaselineTypical":7500,"amReminderHour":8,"amReminderMinute":0,"pmReminderHour":18,"pmReminderMinute":30,"notificationsEnabled":false,"protocolRevision":"v1"},"dailyCheckIns":[{"dayKey":"2026-10-01","date":"2026-10-01T04:00:00Z","phase":"A","notes":"","restingPainAM":1}],"trainingSessions":[{"id":"22222222-2222-2222-2222-222222222222","date":"2026-10-01T04:00:00Z","phase":"A","type":"hsrStrength","whatIDid":"Seated leg extension","painDuring":2,"painAfter":1,"loadLbs":40,"response24h":"pending","notes":"","snoozeUsed":false,"createdAt":"2026-10-01T15:00:00Z","isDraft":false}]}
        """
    }

    /// First backup schema. `loadKg` is the old load key. `morningStiffness` is an ignored extra.
    private var legacyV1JSON: String {
        """
        {"schemaVersion":1,"exportedAt":"2026-08-01T12:00:00Z","settings":{"currentPhase":"A","phaseChangedAt":"2026-07-01T12:00:00Z","phaseAPainThreshold":2,"phaseAStableDaysRequired":3,"stepNearNormalMin":6000,"stepBaselineTypical":7500,"amReminderHour":8,"amReminderMinute":0,"pmReminderHour":21,"pmReminderMinute":0,"notificationsEnabled":false,"protocolRevision":"v1"},"dailyCheckIns":[{"dayKey":"2026-08-01","date":"2026-08-01T04:00:00Z","phase":"A","notes":"stiff","morningStiffness":3,"restingPainAM":2}],"trainingSessions":[{"id":"44444444-4444-4444-4444-444444444444","date":"2026-08-01T04:00:00Z","phase":"D","type":"hsrStrength","whatIDid":"Seated leg extension","painDuring":3,"painAfter":2,"loadKg":45,"response24h":"pending","notes":"","snoozeUsed":false,"createdAt":"2026-08-01T15:00:00Z"}]}
        """
    }
}

private extension BackupChangePlan {
    func insertSessionIDsUnionLocal(local: [UUID]) -> [UUID] {
        local.filter { id in !insertSessions.contains { $0.id == id } && !updateSessions.contains { $0.id == id } }
            + updateSessions.map(\.id)
            + insertSessions.map(\.id)
    }
}
