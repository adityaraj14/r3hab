import XCTest
import SwiftData
#if canImport(R3hab)
@testable import R3hab
#else
@testable import R3habDomain
#endif

/// Export → keep in the backup list → change the data → restore from the list.
/// Uses the same import path as the file picker (`ExportImportService.importBackup`, mode replace).
@MainActor
final class BackupRestoreRoundTripTests: XCTestCase {
    func testRestoreFromListReplacesCurrentData() throws {
        let container = try ModelContainer(
            for: AppSettings.self, DailyCheckIn.self, TrainingSession.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        _ = try AppBootstrap.ensureSettings(context: context)

        let calendar = Calendar.current
        let day1 = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_790_000_000))
        let day2 = calendar.date(byAdding: .day, value: 2, to: day1)!
        let checkIn = DailyCheckIn(date: day1, calendar: calendar)
        let kept1 = TrainingSession(
            date: day1, phase: .aFlareDeLoad, sessionType: .hsrStrength,
            whatIDid: "Seated leg extension", painDuring: 2, painAfter: 1, calendar: calendar
        )
        let kept2 = TrainingSession(
            date: day2, phase: .aFlareDeLoad, sessionType: .hsrStrength,
            whatIDid: "Seated leg extension", painDuring: 3, calendar: calendar
        )
        context.insert(checkIn)
        context.insert(kept1)
        context.insert(kept2)
        try context.save()

        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BackupRoundTrip-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let library = try BackupLibrary(directory: dir)
        let entry = try library.add(try ExportImportService.exportBackup(context: context))
        XCTAssertEqual(entry.summary.sessionCount, 2)
        XCTAssertEqual(entry.summary.checkInCount, 1)
        XCTAssertEqual(entry.summary.firstDay, day1)
        XCTAssertEqual(entry.summary.lastDay, day2)

        // Change the data after the backup.
        context.delete(kept2)
        context.delete(checkIn)
        let extra = TrainingSession(
            date: day2, phase: .aFlareDeLoad, sessionType: .hsrStrength,
            whatIDid: "Demo record", painDuring: 5, calendar: calendar
        )
        context.insert(extra)
        try context.save()

        let picked = try XCTUnwrap(library.entries().first)
        try ExportImportService.importBackup(data: try library.data(for: picked), mode: .replace, context: context)

        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(Set(sessions.map(\.id)), [kept1.id, kept2.id])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<DailyCheckIn>()), 1)
        XCTAssertFalse(sessions.contains { $0.whatIDid == "Demo record" })
        XCTAssertEqual(sessions.first { $0.id == kept1.id }?.painDuring, 2)
    }

    func testExportImportRoundTripKeepsStepCount() throws {
        let container = try ModelContainer(
            for: AppSettings.self, DailyCheckIn.self, TrainingSession.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        _ = try AppBootstrap.ensureSettings(context: context)
        let session = TrainingSession(
            date: Date(timeIntervalSince1970: 1_790_000_000),
            phase: .heavySlow,
            sessionType: .hsrStrength,
            whatIDid: "Seated leg extension",
            painDuring: 2,
            painAfter: 1
        )
        session.stepCount = 8421
        context.insert(session)
        try context.save()

        let data = try ExportImportService.exportBackup(context: context)
        let decoded = try BackupDocument.decode(data)
        XCTAssertEqual(decoded.trainingSessions.first { $0.id == session.id }?.stepCount, 8421)

        context.delete(session)
        let other = TrainingSession(
            date: Date(timeIntervalSince1970: 1_790_086_400),
            phase: .heavySlow,
            sessionType: .hsrStrength,
            whatIDid: "Leg press",
            painDuring: 4
        )
        context.insert(other)
        try context.save()

        try ExportImportService.importBackup(data: data, mode: .replace, context: context)
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.map(\.id), [session.id])
        XCTAssertEqual(sessions.first?.stepCount, 8421)
        XCTAssertFalse(sessions.contains { $0.whatIDid == "Leg press" })
    }

    func testMergeKeepsLocalStepCountWhenOlderBackupOmitsIt() throws {
        let container = try ModelContainer(
            for: AppSettings.self, DailyCheckIn.self, TrainingSession.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        _ = try AppBootstrap.ensureSettings(context: context)
        let shared = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let localOnly = TrainingSession(
            date: Date(timeIntervalSince1970: 1_790_000_000),
            phase: .heavySlow,
            sessionType: .hsrStrength,
            whatIDid: "Leg press",
            painDuring: 1
        )
        let matched = TrainingSession(
            id: shared,
            date: Date(timeIntervalSince1970: 1_790_000_000),
            phase: .heavySlow,
            sessionType: .hsrStrength,
            whatIDid: "Seated leg extension",
            painDuring: 2
        )
        matched.stepCount = 12000
        context.insert(localOnly)
        context.insert(matched)
        try context.save()

        try ExportImportService.importBackup(
            data: Data(olderBackupJSON.utf8),
            mode: .merge,
            context: context
        )

        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(Set(sessions.map(\.id)), Set([localOnly.id, shared]))
        XCTAssertEqual(sessions.first { $0.id == shared }?.stepCount, 12000)
        XCTAssertEqual(sessions.first { $0.id == shared }?.painDuring, 3)
        XCTAssertEqual(sessions.filter { $0.id == shared }.count, 1)
        XCTAssertEqual(sessions.filter { $0.id == localOnly.id }.count, 1)
    }

    func testReplaceSavesCurrentLogBeforeItRemovesRows() throws {
        let container = try ModelContainer(
            for: AppSettings.self, DailyCheckIn.self, TrainingSession.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        _ = try AppBootstrap.ensureSettings(context: context)
        let current = TrainingSession(
            date: Date(timeIntervalSince1970: 1_790_000_000),
            phase: .heavySlow,
            sessionType: .hsrStrength,
            whatIDid: "Keep me",
            painDuring: 2
        )
        current.stepCount = 3333
        context.insert(current)
        try context.save()

        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BackupSafety-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let library = try BackupLibrary(directory: dir)
        let incoming = Data(olderBackupJSON.utf8)

        try ExportImportService.importConfirmed(
            data: incoming,
            mode: .replace,
            context: context,
            library: library
        )

        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.map(\.whatIDid), ["Seated leg extension"])
        XCTAssertFalse(sessions.contains { $0.whatIDid == "Keep me" })
        let saved = try XCTUnwrap(library.entries().first)
        let safety = try BackupDocument.decode(try library.data(for: saved))
        XCTAssertEqual(safety.trainingSessions.first?.whatIDid, "Keep me")
        XCTAssertEqual(safety.trainingSessions.first?.stepCount, 3333)
    }

    func testReplaceDoesNotRemoveRowsWhenTheSafetyCopyFails() throws {
        let container = try ModelContainer(
            for: AppSettings.self, DailyCheckIn.self, TrainingSession.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        _ = try AppBootstrap.ensureSettings(context: context)
        let current = TrainingSession(
            date: Date(timeIntervalSince1970: 1_790_000_000),
            phase: .heavySlow,
            sessionType: .hsrStrength,
            whatIDid: "Still here",
            painDuring: 2
        )
        context.insert(current)
        try context.save()

        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BackupBlocked-\(UUID().uuidString)", isDirectory: true)
        let library = try BackupLibrary(directory: dir)
        try FileManager.default.removeItem(at: dir)
        try Data("not a folder".utf8).write(to: dir)
        defer { try? FileManager.default.removeItem(at: dir) }

        XCTAssertThrowsError(
            try ExportImportService.importConfirmed(
                data: Data(olderBackupJSON.utf8),
                mode: .replace,
                context: context,
                library: library
            )
        )
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.map(\.whatIDid), ["Still here"])
    }

    /// Schema 6 session with no stepCount key. Same id as `testMergeKeepsLocalStepCountWhenOlderBackupOmitsIt`.
    private var olderBackupJSON: String {
        """
        {"schemaVersion":6,"exportedAt":"2026-10-01T12:00:00Z","settings":{"currentPhase":"A","phaseChangedAt":"2026-09-01T12:00:00Z","phaseAPainThreshold":2,"phaseAStableDaysRequired":3,"stepNearNormalMin":6000,"stepBaselineTypical":7500,"amReminderHour":8,"amReminderMinute":0,"pmReminderHour":18,"pmReminderMinute":30,"notificationsEnabled":false,"protocolRevision":"v1"},"dailyCheckIns":[],"trainingSessions":[{"id":"22222222-2222-2222-2222-222222222222","date":"2026-10-01T04:00:00Z","phase":"A","type":"hsrStrength","whatIDid":"Seated leg extension","painDuring":3,"painAfter":1,"loadLbs":40,"response24h":"pending","notes":"","snoozeUsed":false,"createdAt":"2026-10-01T15:00:00Z","isDraft":false}]}
        """
    }
}
