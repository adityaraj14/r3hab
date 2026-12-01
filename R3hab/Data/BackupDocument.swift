import Foundation

enum ExportImportError: LocalizedError {
    case unsupportedSchema(Int)
    case decodeFailed
    case emptyFile

    var errorDescription: String? {
        switch self {
        case .unsupportedSchema(let v):
            return "R3hab does not support backup version \(v). Update R3hab."
        case .decodeFailed:
            return "R3hab cannot read this backup file."
        case .emptyFile:
            return "The backup file is empty."
        }
    }
}

enum ImportMode: String, CaseIterable, Identifiable {
    case replace
    case merge
    var id: String { rawValue }
    var title: String { self == .replace ? "Replace all records" : "Merge with current records" }
    var detail: String {
        switch self {
        case .replace: return "Replace removes the current check-ins and sessions. Then R3hab restores the file."
        case .merge: return "Merge updates the matching days and sessions. R3hab keeps the other records."
        }
    }
}

struct R3habBackupDTO: Codable {
    var schemaVersion: Int
    var exportedAt: Date
    var settings: SettingsDTO
    var dailyCheckIns: [DailyDTO]
    var trainingSessions: [SessionDTO]
}

struct SettingsDTO: Codable {
    var currentPhase: String
    var phaseChangedAt: Date
    var phaseAPainThreshold: Int
    var phaseAStableDaysRequired: Int
    var stepNearNormalMin: Int
    var stepBaselineTypical: Int
    var amReminderHour: Int
    var amReminderMinute: Int
    var pmReminderHour: Int
    var pmReminderMinute: Int
    var notificationsEnabled: Bool
    var protocolRevision: String
    var selectedInjuryID: String?
    var primaryLoadID: String?
    /// Absent in backups from before the 12-week plan.
    var programStartDate: Date?
    /// Planned sessions done on a different day. Absent in older backups.
    var planOverrides: [PlanSessionOverride]?
}

struct DailyDTO: Codable {
    var dayKey: String
    var date: Date
    var restingPainAM: Int?
    var dailyPainPM: Int?
    var lowerBackPainAM: Int?
    var lowerBackPainPM: Int?
    var steps: Int?
    var phase: String
    var notes: String
    var declineSquatL: Int?
    var declineSquatR: Int?
}

struct SessionDTO: Codable {
    var id: UUID
    var date: Date
    var phase: String
    var type: String
    var whatIDid: String
    var painDuring: Int
    var painAfter: Int
    var sets: Int?
    var reps: Int?
    var loadLbs: Double?
    var holdSeconds: Int?
    var warmupReps: Int?
    var warmupHoldSeconds: Int?
    var warmupLoadLbs: Double?
    var loadRegion: String?
    var track: String?
    var resistanceSets: [ResistanceSet]?
    var response24h: String
    var decision: String?
    var notes: String
    var snoozedUntil: Date?
    var snoozeUsed: Bool
    var resolvedAt: Date?
    var createdAt: Date
    var isDraft: Bool
    /// Guided form step of a draft. Absent in older backups.
    var guidedStepIndex: Int?
    /// Apple Health steps for the session day. Absent in older backups.
    var stepCount: Int?
    /// True when the file has a `stepCount` key, including an explicit null.
    /// A missing key must not clear a step count already on the phone.
    var includesStepCount: Bool

    enum CodingKeys: String, CodingKey {
        case id, date, phase, type, whatIDid, painDuring, painAfter
        case sets, reps, loadLbs, holdSeconds, loadRegion, track, resistanceSets
        case warmupReps, warmupHoldSeconds, warmupLoadLbs
        case response24h, decision, notes, snoozedUntil, snoozeUsed, resolvedAt, createdAt
        case isDraft, guidedStepIndex, stepCount
        case loadKg // legacy key
    }

    init(
        id: UUID,
        date: Date,
        phase: String,
        type: String,
        whatIDid: String,
        painDuring: Int,
        painAfter: Int,
        sets: Int?,
        reps: Int?,
        loadLbs: Double?,
        holdSeconds: Int?,
        warmupReps: Int?,
        warmupHoldSeconds: Int?,
        warmupLoadLbs: Double?,
        loadRegion: String?,
        track: String?,
        resistanceSets: [ResistanceSet]?,
        response24h: String,
        decision: String?,
        notes: String,
        snoozedUntil: Date?,
        snoozeUsed: Bool,
        resolvedAt: Date?,
        createdAt: Date,
        isDraft: Bool = false,
        guidedStepIndex: Int? = nil,
        stepCount: Int? = nil,
        includesStepCount: Bool? = nil
    ) {
        self.id = id
        self.date = date
        self.phase = phase
        self.type = type
        self.whatIDid = whatIDid
        self.painDuring = painDuring
        self.painAfter = painAfter
        self.sets = sets
        self.reps = reps
        self.loadLbs = loadLbs
        self.holdSeconds = holdSeconds
        self.warmupReps = warmupReps
        self.warmupHoldSeconds = warmupHoldSeconds
        self.warmupLoadLbs = warmupLoadLbs
        self.loadRegion = loadRegion
        self.track = track
        self.resistanceSets = resistanceSets
        self.response24h = response24h
        self.decision = decision
        self.notes = notes
        self.snoozedUntil = snoozedUntil
        self.snoozeUsed = snoozeUsed
        self.resolvedAt = resolvedAt
        self.createdAt = createdAt
        self.isDraft = isDraft
        self.guidedStepIndex = guidedStepIndex
        self.stepCount = stepCount
        self.includesStepCount = includesStepCount ?? (stepCount != nil)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        date = try c.decode(Date.self, forKey: .date)
        phase = try c.decode(String.self, forKey: .phase)
        type = try c.decode(String.self, forKey: .type)
        whatIDid = try c.decode(String.self, forKey: .whatIDid)
        painDuring = try c.decode(Int.self, forKey: .painDuring)
        painAfter = try c.decodeIfPresent(Int.self, forKey: .painAfter) ?? PainScore.notLogged
        sets = try c.decodeIfPresent(Int.self, forKey: .sets)
        reps = try c.decodeIfPresent(Int.self, forKey: .reps)
        loadLbs = try c.decodeIfPresent(Double.self, forKey: .loadLbs)
            ?? c.decodeIfPresent(Double.self, forKey: .loadKg)
        holdSeconds = try c.decodeIfPresent(Int.self, forKey: .holdSeconds)
        warmupReps = try c.decodeIfPresent(Int.self, forKey: .warmupReps)
        warmupHoldSeconds = try c.decodeIfPresent(Int.self, forKey: .warmupHoldSeconds)
        warmupLoadLbs = try c.decodeIfPresent(Double.self, forKey: .warmupLoadLbs)
        loadRegion = try c.decodeIfPresent(String.self, forKey: .loadRegion)
        track = try c.decodeIfPresent(String.self, forKey: .track)
        resistanceSets = try c.decodeIfPresent([ResistanceSet].self, forKey: .resistanceSets)
        response24h = try c.decode(String.self, forKey: .response24h)
        decision = try c.decodeIfPresent(String.self, forKey: .decision)
        notes = try c.decode(String.self, forKey: .notes)
        snoozedUntil = try c.decodeIfPresent(Date.self, forKey: .snoozedUntil)
        snoozeUsed = try c.decode(Bool.self, forKey: .snoozeUsed)
        resolvedAt = try c.decodeIfPresent(Date.self, forKey: .resolvedAt)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        isDraft = try c.decodeIfPresent(Bool.self, forKey: .isDraft) ?? false
        guidedStepIndex = try c.decodeIfPresent(Int.self, forKey: .guidedStepIndex)
        includesStepCount = c.contains(.stepCount)
        stepCount = try c.decodeIfPresent(Int.self, forKey: .stepCount)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(date, forKey: .date)
        try c.encode(phase, forKey: .phase)
        try c.encode(type, forKey: .type)
        try c.encode(whatIDid, forKey: .whatIDid)
        try c.encode(painDuring, forKey: .painDuring)
        try c.encode(painAfter, forKey: .painAfter)
        try c.encodeIfPresent(sets, forKey: .sets)
        try c.encodeIfPresent(reps, forKey: .reps)
        try c.encodeIfPresent(loadLbs, forKey: .loadLbs)
        try c.encodeIfPresent(holdSeconds, forKey: .holdSeconds)
        try c.encodeIfPresent(warmupReps, forKey: .warmupReps)
        try c.encodeIfPresent(warmupHoldSeconds, forKey: .warmupHoldSeconds)
        try c.encodeIfPresent(warmupLoadLbs, forKey: .warmupLoadLbs)
        try c.encodeIfPresent(loadRegion, forKey: .loadRegion)
        try c.encodeIfPresent(track, forKey: .track)
        try c.encodeIfPresent(resistanceSets, forKey: .resistanceSets)
        try c.encode(response24h, forKey: .response24h)
        try c.encodeIfPresent(decision, forKey: .decision)
        try c.encode(notes, forKey: .notes)
        try c.encodeIfPresent(snoozedUntil, forKey: .snoozedUntil)
        try c.encode(snoozeUsed, forKey: .snoozeUsed)
        try c.encodeIfPresent(resolvedAt, forKey: .resolvedAt)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(isDraft, forKey: .isDraft)
        try c.encodeIfPresent(guidedStepIndex, forKey: .guidedStepIndex)
        try c.encodeIfPresent(stepCount, forKey: .stepCount)
    }

    /// Merge rule for the session-day step count.
    /// A backup that omits `stepCount` keeps the count already on the phone.
    func mergedStepCount(keeping local: Int?) -> Int? {
        includesStepCount ? stepCount : local
    }
}

/// Read and write of one backup file. No store access, so domain tests can run it.
enum BackupDocument {
    /// v6: multi-set resistance payload. `loadRegion` / `track` strings are
    /// carried through untouched for compatibility; the app is knee-only.
    static let schemaVersion = 6
    static let minimumSupportedSchemaVersion = 1

    static func makeEncoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }

    static func makeDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    static func encode(_ backup: R3habBackupDTO) throws -> Data {
        try makeEncoder().encode(backup)
    }

    static func decode(_ data: Data) throws -> R3habBackupDTO {
        guard !data.isEmpty else { throw ExportImportError.emptyFile }
        let backup: R3habBackupDTO
        do {
            backup = try makeDecoder().decode(R3habBackupDTO.self, from: data)
        } catch let error as ExportImportError {
            throw error
        } catch {
            throw ExportImportError.decodeFailed
        }
        guard (minimumSupportedSchemaVersion...schemaVersion).contains(backup.schemaVersion) else {
            throw ExportImportError.unsupportedSchema(backup.schemaVersion)
        }
        return backup
    }
}

/// Which rows an import will delete, update, or insert.
/// Sessions match on id. Check-ins match on day key.
/// Incoming duplicates collapse to the last copy, so an import cannot insert the same row twice.
struct BackupChangePlan {
    var deleteSessionIDs: [UUID]
    var updateSessions: [SessionDTO]
    var insertSessions: [SessionDTO]
    var deleteDayKeys: [String]
    var updateDaily: [DailyDTO]
    var insertDaily: [DailyDTO]
}

enum BackupChangePlanner {
    static func plan(
        localSessionIDs: [UUID],
        localDayKeys: [String],
        backup: R3habBackupDTO,
        mode: ImportMode
    ) -> BackupChangePlan {
        let incomingSessions = deduped(backup.trainingSessions, id: \.id)
        let incomingDaily = deduped(backup.dailyCheckIns, id: \.dayKey)
        let localSessions = Set(localSessionIDs)
        let localDays = Set(localDayKeys)

        switch mode {
        case .merge:
            return BackupChangePlan(
                deleteSessionIDs: [],
                updateSessions: incomingSessions.filter { localSessions.contains($0.id) },
                insertSessions: incomingSessions.filter { !localSessions.contains($0.id) },
                deleteDayKeys: [],
                updateDaily: incomingDaily.filter { localDays.contains($0.dayKey) },
                insertDaily: incomingDaily.filter { !localDays.contains($0.dayKey) }
            )
        case .replace:
            return BackupChangePlan(
                deleteSessionIDs: localSessionIDs,
                updateSessions: [],
                insertSessions: incomingSessions,
                deleteDayKeys: localDayKeys,
                updateDaily: [],
                insertDaily: incomingDaily
            )
        }
    }

    /// Last copy wins. The first position stays, so the file order is stable.
    private static func deduped<Row, ID: Hashable>(_ rows: [Row], id: (Row) -> ID) -> [Row] {
        var order: [ID] = []
        var byID: [ID: Row] = [:]
        for row in rows {
            let key = id(row)
            if byID[key] == nil { order.append(key) }
            byID[key] = row
        }
        return order.compactMap { byID[$0] }
    }
}
