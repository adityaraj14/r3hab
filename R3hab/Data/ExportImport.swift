import Foundation
import SwiftData
import UniformTypeIdentifiers

/// JSON backup read/write and the merge/replace plan live in `BackupDocument`.
/// This type applies that plan to the on-device store.

enum ExportImportService {
    /// v6: multi-set resistance payload. `loadRegion` / `track` strings are
    /// carried through untouched for compatibility; the app is knee-only.
    static let schemaVersion = BackupDocument.schemaVersion
    static let minimumSupportedSchemaVersion = BackupDocument.minimumSupportedSchemaVersion
    static let utType = UTType.json

    @MainActor
    static func exportBackup(context: ModelContext) throws -> Data {
        let settings = try AppBootstrap.ensureSettings(context: context)
        let checkIns = try context.fetch(FetchDescriptor<DailyCheckIn>(sortBy: [SortDescriptor(\.date)]))
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>(sortBy: [SortDescriptor(\.date)]))

        let dto = R3habBackupDTO(
            schemaVersion: schemaVersion,
            exportedAt: Date(),
            settings: SettingsDTO(
                currentPhase: settings.currentPhaseRaw,
                phaseChangedAt: settings.phaseChangedAt,
                phaseAPainThreshold: settings.phaseAPainThreshold,
                phaseAStableDaysRequired: settings.phaseAStableDaysRequired,
                stepNearNormalMin: settings.stepNearNormalMin,
                stepBaselineTypical: settings.stepBaselineTypical,
                amReminderHour: settings.amReminderHour,
                amReminderMinute: settings.amReminderMinute,
                pmReminderHour: settings.pmReminderHour,
                pmReminderMinute: settings.pmReminderMinute,
                notificationsEnabled: settings.notificationsEnabled,
                protocolRevision: settings.protocolRevision,
                selectedInjuryID: settings.selectedInjuryID,
                primaryLoadID: settings.primaryLoadID,
                programStartDate: settings.programStartDate,
                planOverrides: settings.planOverrides
            ),
            dailyCheckIns: checkIns.map {
                DailyDTO(
                    dayKey: $0.dayKey,
                    date: $0.date,
                    restingPainAM: $0.restingPainAM,
                    dailyPainPM: $0.dailyPainPM,
                    lowerBackPainAM: $0.lowerBackPainAM,
                    lowerBackPainPM: $0.lowerBackPainPM,
                    steps: $0.steps,
                    phase: $0.phaseRaw,
                    notes: $0.notes,
                    declineSquatL: $0.declineSquatL,
                    declineSquatR: $0.declineSquatR
                )
            },
            trainingSessions: sessions.map {
                SessionDTO(
                    id: $0.id,
                    date: $0.date,
                    phase: $0.phaseRaw,
                    type: $0.typeRaw,
                    whatIDid: $0.whatIDid,
                    painDuring: $0.painDuring,
                    painAfter: $0.painAfter,
                    sets: $0.sets,
                    reps: $0.reps,
                    loadLbs: $0.loadLbs,
                    holdSeconds: $0.holdSeconds,
                    warmupReps: $0.warmupReps,
                    warmupHoldSeconds: $0.warmupHoldSeconds,
                    warmupLoadLbs: $0.warmupLoadLbs,
                    loadRegion: $0.loadRegionRaw,
                    track: $0.trackRaw,
                    resistanceSets: $0.resistanceSets(),
                    response24h: $0.response24hRaw,
                    decision: $0.decisionRaw,
                    notes: $0.notes,
                    snoozedUntil: $0.snoozedUntil,
                    snoozeUsed: $0.snoozeUsed,
                    resolvedAt: $0.resolvedAt,
                    createdAt: $0.createdAt,
                    isDraft: $0.isDraft,
                    guidedStepIndex: $0.guidedStepIndex,
                    stepCount: $0.stepCount
                )
            }
        )
        return try BackupDocument.encode(dto)
    }

    /// Replace saves the current log into `library` before it changes the store.
    /// A failed save leaves the store unchanged.
    @MainActor
    static func importConfirmed(
        data: Data,
        mode: ImportMode,
        context: ModelContext,
        library: BackupLibrary
    ) throws {
        if mode == .replace {
            let safety = try exportBackup(context: context)
            _ = try library.add(safety)
        }
        try importBackup(data: data, mode: mode, context: context)
    }

    @MainActor
    static func importBackup(data: Data, mode: ImportMode, context: ModelContext) throws {
        let backup = try BackupDocument.decode(data)
        if mode == .replace {
            let settings = try AppBootstrap.ensureSettings(context: context)
            applySettings(backup.settings, to: settings, mode: mode)
        }

        let existingDaily = try context.fetch(FetchDescriptor<DailyCheckIn>())
        let existingSessions = try context.fetch(FetchDescriptor<TrainingSession>())
        let plan = BackupChangePlanner.plan(
            localSessionIDs: existingSessions.map(\.id),
            localDayKeys: existingDaily.map(\.dayKey),
            backup: backup,
            mode: mode
        )

        var dailyByKey: [String: DailyCheckIn] = [:]
        for row in existingDaily { dailyByKey[row.dayKey] = row }
        var sessionById: [UUID: TrainingSession] = [:]
        for row in existingSessions { sessionById[row.id] = row }

        for key in plan.deleteDayKeys {
            if let row = dailyByKey[key] { context.delete(row) }
        }
        for id in plan.deleteSessionIDs {
            if let row = sessionById[id] { context.delete(row) }
        }
        for dto in plan.updateDaily {
            if let row = dailyByKey[dto.dayKey] { updateDaily(row, from: dto) }
        }
        for dto in plan.updateSessions {
            if let row = sessionById[dto.id] { updateSession(row, from: dto) }
        }
        for dto in plan.insertDaily {
            context.insert(makeDaily(from: dto))
        }
        for dto in plan.insertSessions {
            context.insert(makeSession(from: dto))
        }
        try context.save()
    }

    private static func applySettings(_ dto: SettingsDTO, to settings: AppSettings, mode: ImportMode) {
        // Old backups may carry the removed phases D / E; they read as C.
        settings.currentPhaseRaw = RehabPhase.normalizedRawValue(dto.currentPhase)
        settings.phaseChangedAt = dto.phaseChangedAt
        settings.phaseAPainThreshold = dto.phaseAPainThreshold
        settings.phaseAStableDaysRequired = dto.phaseAStableDaysRequired
        settings.stepNearNormalMin = dto.stepNearNormalMin
        settings.stepBaselineTypical = dto.stepBaselineTypical
        settings.amReminderHour = dto.amReminderHour
        settings.amReminderMinute = dto.amReminderMinute
        settings.pmReminderHour = dto.pmReminderHour
        settings.pmReminderMinute = dto.pmReminderMinute
        settings.notificationsEnabled = dto.notificationsEnabled
        settings.protocolRevision = dto.protocolRevision
        if let programStartDate = dto.programStartDate {
            settings.programStartDate = programStartDate
        } else {
            let phase = RehabPhase.normalized(rawValue: dto.currentPhase)
            settings.programStartDate = TwelveWeekPlan.startDate(
                landingTodayInWeek: TwelveWeekPlan.openingWeek(for: phase),
                today: Date()
            )
        }
        settings.currentPhaseRaw = TwelveWeekPlan.phase(on: Date(), start: settings.programStartDate).rawValue
        if let injuryID = dto.selectedInjuryID, !injuryID.isEmpty {
            settings.selectedInjury = InjuryCatalog.definition(for: injuryID)
        }
        // Retired knee primaries remap to seated extension. A QL backup keeps
        // ql-walk / ql-side-bend / ql-hip-thrust. A lift from the other injury
        // falls back to this injury’s default.
        let loadID = dto.primaryLoadID ?? settings.primaryLoadID
        settings.primaryLoadID = PrimaryLoadCatalog.normalizedID(loadID, injuryID: settings.selectedInjuryID)
        if let planOverrides = dto.planOverrides {
            settings.planOverrides = planOverrides
        } else if mode == .replace {
            settings.planOverrides = []
        }
    }

    private static func makeDaily(from dto: DailyDTO) -> DailyCheckIn {
        let row = DailyCheckIn(date: dto.date, phase: RehabPhase.normalized(rawValue: dto.phase))
        updateDaily(row, from: dto)
        return row
    }

    private static func updateDaily(_ row: DailyCheckIn, from dto: DailyDTO) {
        row.date = Calendar.current.startOfDay(for: dto.date)
        row.dayKey = dto.dayKey.isEmpty ? DailyCheckIn.dayKey(for: row.date) : dto.dayKey
        row.restingPainAM = dto.restingPainAM
        row.dailyPainPM = dto.dailyPainPM
        row.lowerBackPainAM = dto.lowerBackPainAM
        row.lowerBackPainPM = dto.lowerBackPainPM
        row.steps = dto.steps
        row.phaseRaw = RehabPhase.normalizedRawValue(dto.phase)
        row.notes = dto.notes
        row.declineSquatL = dto.declineSquatL
        row.declineSquatR = dto.declineSquatR
        row.updatedAt = Date()
    }

    private static func makeSession(from dto: SessionDTO) -> TrainingSession {
        let s = TrainingSession(
            id: dto.id,
            date: dto.date,
            phase: RehabPhase.normalized(rawValue: dto.phase),
            sessionType: SessionType(rawValue: dto.type) ?? .other,
            whatIDid: dto.whatIDid,
            painDuring: dto.painDuring,
            painAfter: dto.painAfter
        )
        updateSession(s, from: dto)
        return s
    }

    private static func updateSession(_ s: TrainingSession, from dto: SessionDTO) {
        s.date = Calendar.current.startOfDay(for: dto.date)
        s.phaseRaw = RehabPhase.normalizedRawValue(dto.phase)
        s.typeRaw = dto.type
        s.whatIDid = dto.whatIDid
        s.painDuring = dto.painDuring
        s.painAfter = dto.painAfter
        s.sets = dto.sets
        s.reps = dto.reps
        s.loadLbs = dto.loadLbs
        s.holdSeconds = dto.holdSeconds
        s.warmupReps = dto.warmupReps
        s.warmupHoldSeconds = dto.warmupHoldSeconds
        s.warmupLoadLbs = dto.warmupLoadLbs
        s.loadRegionRaw = dto.loadRegion
        s.trackRaw = dto.track
        if let sets = dto.resistanceSets, !sets.isEmpty {
            s.setResistanceSets(sets)
        }
        s.response24hRaw = dto.response24h
        s.decisionRaw = dto.decision
        s.notes = dto.notes
        s.snoozedUntil = dto.snoozedUntil
        s.snoozeUsed = dto.snoozeUsed
        s.resolvedAt = dto.resolvedAt
        s.createdAt = dto.createdAt
        s.isDraft = dto.isDraft
        s.guidedStepIndex = dto.isDraft ? dto.guidedStepIndex : nil
        s.stepCount = dto.mergedStepCount(keeping: s.stepCount)
        s.updatedAt = Date()
    }
}
