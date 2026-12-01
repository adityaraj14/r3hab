import Foundation
import SwiftData

/// The one restore path. The file picker and the backup list both use it.
@MainActor
enum BackupRestore {
    struct Result: Equatable {
        var checkIns: Int
        var sessions: Int
    }

    /// Confirmed import. Replace first saves the current log into the backup list.
    /// If that save fails, the current log stays as it is.
    static func importConfirmed(
        _ data: Data,
        mode: ImportMode,
        context: ModelContext,
        library: BackupLibrary? = nil
    ) throws -> Result {
        if mode == .replace {
            let store = try library ?? BackupLibrary.app()
            try ExportImportService.importConfirmed(data: data, mode: mode, context: context, library: store)
        } else {
            try ExportImportService.importBackup(data: data, mode: mode, context: context)
        }
        return try restoreCounts(context: context)
    }

    static func restore(_ data: Data, mode: ImportMode, context: ModelContext) throws -> Result {
        try ExportImportService.importBackup(data: data, mode: mode, context: context)
        return try restoreCounts(context: context)
    }

    private static func restoreCounts(context: ModelContext) throws -> Result {
        let checkInRows = (try? context.fetch(FetchDescriptor<DailyCheckIn>())) ?? []
        let sessions = (try? context.fetch(FetchDescriptor<TrainingSession>())) ?? []
        if let settings = try? context.fetch(FetchDescriptor<AppSettings>()).first {
            let snapshot = LogStore.notificationSnapshot(
                settings: settings,
                sessions: sessions,
                checkIns: checkInRows
            )
            Task {
                await LogStore.reconcileNotifications(snapshot)
            }
        }
        return Result(checkIns: checkInRows.count, sessions: sessions.count)
    }
}
