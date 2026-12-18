import Foundation
import SQLite3
import AppKit

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
private let coreDataEpoch: Double = 978307200.0 // 2001-01-01T00:00:00Z

struct RawSession {
    let bundle: String
    let name: String
    let start: Double // unix epoch seconds
    let end: Double
}

struct RawInterval {
    let start: Double
    let end: Double
}

final class UsageStore {
    private var db: OpaquePointer?
    private let lock = NSLock()
    let path: String

    init(path: String) {
        self.path = path
        let dir = (path as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        var handle: OpaquePointer?
        if sqlite3_open_v2(path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK {
            db = handle
            _ = exec("PRAGMA journal_mode=WAL;")
            _ = exec("PRAGMA synchronous=NORMAL;")
            _ = exec("PRAGMA busy_timeout=4000;")
            _ = exec("""
            CREATE TABLE IF NOT EXISTS sessions(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                source TEXT NOT NULL,
                bundle TEXT NOT NULL,
                name TEXT NOT NULL,
                start REAL NOT NULL,
                end REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_sessions_time ON sessions(start, end);
            CREATE TABLE IF NOT EXISTS focus(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                source TEXT NOT NULL,
                start REAL NOT NULL,
                end REAL NOT NULL
            );
            """)
        } else {
            if handle != nil { sqlite3_close(handle) }
            db = nil
        }
    }

    deinit {
        if let db { sqlite3_close(db) }
    }

    @discardableResult
    private func exec(_ sql: String) -> Bool {
        guard let db else { return false }
        return sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK
    }

    // MARK: - Live capture

    /// Extends the current local session when the same app is still frontmost, otherwise starts a new one.
    func recordTick(bundle: String, name: String, at: Date) {
        lock.lock(); defer { lock.unlock() }
        guard let db else { return }
        let t = at.timeIntervalSince1970

        var lastID: Int64 = 0
        var lastBundle = ""
        var lastEnd = 0.0
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, bundle, end FROM sessions WHERE source='local' ORDER BY end DESC LIMIT 1", -1, &stmt, nil) == SQLITE_OK {
            if sqlite3_step(stmt) == SQLITE_ROW {
                lastID = sqlite3_column_int64(stmt, 0)
                if let c = sqlite3_column_text(stmt, 1) { lastBundle = String(cString: c) }
                lastEnd = sqlite3_column_double(stmt, 2)
            }
            sqlite3_finalize(stmt)
        }

        if lastID != 0 && lastBundle == bundle && t >= lastEnd && t - lastEnd <= 20 {
            var up: OpaquePointer?
            if sqlite3_prepare_v2(db, "UPDATE sessions SET end=? WHERE id=?", -1, &up, nil) == SQLITE_OK {
                sqlite3_bind_double(up, 1, t)
                sqlite3_bind_int64(up, 2, lastID)
                sqlite3_step(up)
            }
            sqlite3_finalize(up)
        } else {
            var ins: OpaquePointer?
            if sqlite3_prepare_v2(db, "INSERT INTO sessions(source,bundle,name,start,end) VALUES('local',?,?,?,?)", -1, &ins, nil) == SQLITE_OK {
                sqlite3_bind_text(ins, 1, bundle, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(ins, 2, name, -1, SQLITE_TRANSIENT)
                sqlite3_bind_double(ins, 3, t)
                sqlite3_bind_double(ins, 4, t)
                sqlite3_step(ins)
            }
            sqlite3_finalize(ins)
        }
    }

    // MARK: - Screen Time import

    func replaceScreenTime(sessions: [RawSession], focus: [RawInterval]) {
        lock.lock(); defer { lock.unlock() }
        guard let db else { return }
        _ = exec("BEGIN IMMEDIATE;")
        _ = exec("DELETE FROM sessions WHERE source='st';")
        _ = exec("DELETE FROM focus WHERE source='st';")

        var ins: OpaquePointer?
        if sqlite3_prepare_v2(db, "INSERT INTO sessions(source,bundle,name,start,end) VALUES('st',?,?,?,?)", -1, &ins, nil) == SQLITE_OK {
            for s in sessions {
                sqlite3_reset(ins)
                sqlite3_clear_bindings(ins)
                sqlite3_bind_text(ins, 1, s.bundle, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(ins, 2, s.name, -1, SQLITE_TRANSIENT)
                sqlite3_bind_double(ins, 3, s.start)
                sqlite3_bind_double(ins, 4, s.end)
                sqlite3_step(ins)
            }
        }
        sqlite3_finalize(ins)

        var insF: OpaquePointer?
        if sqlite3_prepare_v2(db, "INSERT INTO focus(source,start,end) VALUES('st',?,?)", -1, &insF, nil) == SQLITE_OK {
            for f in focus {
                sqlite3_reset(insF)
                sqlite3_clear_bindings(insF)
                sqlite3_bind_double(insF, 1, f.start)
                sqlite3_bind_double(insF, 2, f.end)
                sqlite3_step(insF)
            }
        }
        sqlite3_finalize(insF)

        _ = exec("COMMIT;")
    }

    // MARK: - Queries

    private func fetchSessions(source: String, from: Double, to: Double) -> [RawSession] {
        guard let db else { return [] }
        var out: [RawSession] = []
        var stmt: OpaquePointer?
        let sql = "SELECT bundle, name, start, end FROM sessions WHERE source=? AND end >= ? AND start < ? ORDER BY start ASC"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, source, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 2, from)
            sqlite3_bind_double(stmt, 3, to)
            while sqlite3_step(stmt) == SQLITE_ROW {
                let bundle = sqlite3_column_text(stmt, 0).map { String(cString: $0) } ?? ""
                let name = sqlite3_column_text(stmt, 1).map { String(cString: $0) } ?? bundle
                let start = sqlite3_column_double(stmt, 2)
                let end = sqlite3_column_double(stmt, 3)
                if !bundle.isEmpty { out.append(RawSession(bundle: bundle, name: name, start: start, end: end)) }
            }
        }
        sqlite3_finalize(stmt)
        return out
    }

    private func fetchFocus(source: String, from: Double, to: Double) -> [RawInterval] {
        guard let db else { return [] }
        var out: [RawInterval] = []
        var stmt: OpaquePointer?
        let sql = "SELECT start, end FROM focus WHERE source=? AND end >= ? AND start < ? ORDER BY start ASC"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, source, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 2, from)
            sqlite3_bind_double(stmt, 3, to)
            while sqlite3_step(stmt) == SQLITE_ROW {
                out.append(RawInterval(start: sqlite3_column_double(stmt, 0), end: sqlite3_column_double(stmt, 1)))
            }
        }
        sqlite3_finalize(stmt)
        return out
    }

    func hasScreenTimeData() -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let db else { return false }
        var stmt: OpaquePointer?
        var found = false
        if sqlite3_prepare_v2(db, "SELECT 1 FROM sessions WHERE source='st' LIMIT 1", -1, &stmt, nil) == SQLITE_OK {
            found = sqlite3_step(stmt) == SQLITE_ROW
        }
        sqlite3_finalize(stmt)
        return found
    }

    func screenTimeLastEnd() -> Date? {
        lock.lock(); defer { lock.unlock() }
        guard let db else { return nil }
        var stmt: OpaquePointer?
        var result: Date?
        if sqlite3_prepare_v2(db, "SELECT MAX(end) FROM sessions WHERE source='st'", -1, &stmt, nil) == SQLITE_OK {
            if sqlite3_step(stmt) == SQLITE_ROW, sqlite3_column_type(stmt, 0) != SQLITE_NULL {
                result = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 0))
            }
        }
        sqlite3_finalize(stmt)
        return result
    }

    func localSessionCount() -> Int {
        lock.lock(); defer { lock.unlock() }
        guard let db else { return 0 }
        var stmt: OpaquePointer?
        var count = 0
        if sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM sessions WHERE source='local'", -1, &stmt, nil) == SQLITE_OK {
            if sqlite3_step(stmt) == SQLITE_ROW { count = Int(sqlite3_column_int64(stmt, 0)) }
        }
        sqlite3_finalize(stmt)
        return count
    }

    // MARK: - Aggregation

    func loadDay(_ day: Date) -> DayUsage {
        let cal = Calendar.current
        let dayStart = cal.startOfDay(for: day)
        guard let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart) else { return .empty(day: dayStart) }
        let s0 = dayStart.timeIntervalSince1970
        let s1 = dayEnd.timeIntervalSince1970

        lock.lock()
        let st = fetchSessions(source: "st", from: s0, to: s1)
        let local = fetchSessions(source: "local", from: s0, to: s1)
        let stFocus = fetchFocus(source: "st", from: s0, to: s1)
        lock.unlock()

        // Prefer Apple's Screen Time history; overlay live capture only after the last synced record.
        var effective: [RawSession]
        if !st.isEmpty {
            effective = st
            let stLast = st.map { $0.end }.max() ?? s0
            for l in local where l.end > stLast {
                let start = max(l.start, stLast)
                if l.end > start {
                    effective.append(RawSession(bundle: l.bundle, name: l.name, start: start, end: l.end))
                }
            }
        } else {
            effective = local
        }

        var clipped: [RawSession] = []
        for r in effective {
            let a = max(r.start, s0)
            let b = min(r.end, s1)
            if b - a >= 1 {
                clipped.append(RawSession(bundle: r.bundle, name: r.name, start: a, end: b))
            }
        }
        guard !clipped.isEmpty else {
            return DayUsage(date: dayStart, totalSeconds: 0, apps: [], segments: [], hourly: Array(repeating: 0, count: 24), focusSeconds: 0, switches: 0)
        }

        // Per-app merged intervals.
        let perBundle = Dictionary(grouping: clipped, by: { $0.bundle }).mapValues { mergeSessions($0, gap: 60) }
        var apps: [AppUsage] = perBundle.map { bundle, list in
            let secs = list.reduce(0.0) { $0 + ($1.end - $1.start) }
            let name = list.first?.name ?? AppNames.displayName(for: bundle)
            return AppUsage(bundleID: bundle, name: name, category: CategoryMap.category(for: bundle, name: name), seconds: secs)
        }.sorted { $0.seconds > $1.seconds }

        // Total screen time as a union of all intervals (no double counting).
        let union = unionIntervals(clipped.map { RawInterval(start: $0.start, end: $0.end) })
        let total = union.reduce(0.0) { $0 + ($1.end - $1.start) }

        // Timeline segments.
        var segments: [UsageSegment] = []
        for (bundle, list) in perBundle {
            for r in list {
                let name = r.name
                let cat = CategoryMap.category(for: bundle, name: name)
                segments.append(UsageSegment(
                    id: "\(bundle)-\(Int(r.start))-\(Int(r.end))",
                    bundleID: bundle,
                    name: name,
                    category: cat,
                    start: Date(timeIntervalSince1970: r.start),
                    end: Date(timeIntervalSince1970: r.end)
                ))
            }
        }
        segments.sort { $0.start < $1.start }

        // Hourly distribution from the union so overlapping apps never double count.
        var hourly = Array(repeating: 0.0, count: 24)
        for u in union {
            var t = u.start
            while t < u.end {
                let hour = min(23, max(0, Int((t - s0) / 3600)))
                let hourEnd = s0 + Double(hour + 1) * 3600
                let step = min(u.end, hourEnd) - t
                hourly[hour] += step
                t += step
            }
        }

        // Switches: app transitions without a long idle gap in between.
        var switches = 0
        for i in 1..<segments.count {
            let prev = segments[i - 1]
            let cur = segments[i]
            if prev.bundleID != cur.bundleID && cur.start.timeIntervalSince(prev.end) <= 900 {
                switches += 1
            }
        }

        // Deep focus: Apple's focus records when present, else uninterrupted single-app runs of 20+ minutes.
        var focusIntervals: [RawInterval]
        if !stFocus.isEmpty {
            focusIntervals = stFocus.map { RawInterval(start: max($0.start, s0), end: min($0.end, s1)) }.filter { $0.end > $0.start }
        } else {
            focusIntervals = perBundle.values.flatMap { $0 }
                .filter { $0.end - $0.start >= 1200 }
                .map { RawInterval(start: $0.start, end: $0.end) }
        }
        let focusUnion = unionIntervals(focusIntervals)
        let focusSeconds = focusUnion.reduce(0.0) { $0 + ($1.end - $1.start) }

        // Drop zero-second entries.
        apps = apps.filter { $0.seconds >= 1 }

        return DayUsage(
            date: dayStart,
            totalSeconds: total,
            apps: apps,
            segments: segments,
            hourly: hourly,
            focusSeconds: focusSeconds,
            switches: switches
        )
    }

    private func mergeSessions(_ list: [RawSession], gap: Double) -> [RawSession] {
        let sorted = list.sorted { $0.start < $1.start }
        var out: [RawSession] = []
        for r in sorted {
            if let last = out.last, r.start <= last.end + gap {
                out[out.count - 1] = RawSession(bundle: last.bundle, name: last.name, start: last.start, end: max(last.end, r.end))
            } else {
                out.append(r)
            }
        }
        return out
    }

    private func unionIntervals(_ list: [RawInterval]) -> [RawInterval] {
        let sorted = list.filter { $0.end > $0.start }.sorted { $0.start < $1.start }
        var out: [RawInterval] = []
        for r in sorted {
            if let last = out.last, r.start <= last.end {
                out[out.count - 1] = RawInterval(start: last.start, end: max(last.end, r.end))
            } else {
                out.append(r)
            }
        }
        return out
    }
}

// MARK: - Apple Screen Time (knowledgeC.db)

enum ScreenTimeImporter {
    static var databasePath: String {
        NSHomeDirectory() + "/Library/Application Support/Knowledge/knowledgeC.db"
    }

    static func isAvailable() -> Bool {
        var db: OpaquePointer?
        let rc = sqlite3_open_v2(databasePath, &db, SQLITE_OPEN_READONLY, nil)
        if let db { sqlite3_close(db) }
        return rc == SQLITE_OK
    }

    static func read(days: Int = 60, path: String? = nil) -> (sessions: [RawSession], focus: [RawInterval], error: String?) {
        let dbPath = path ?? databasePath
        var db: OpaquePointer?
        let rc = sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READONLY, nil)
        guard rc == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            return ([], [], "Screen Time data isn't readable. Grant Full Disk Access to Cadence to import Apple's Screen Time history.")
        }
        defer { sqlite3_close(db) }

        let sinceCD = Date().addingTimeInterval(-Double(days) * 86400).timeIntervalSince1970 - coreDataEpoch
        let sql = """
        SELECT ZSTREAMNAME, ZVALUESTRING, ZSTARTDATE, ZENDDATE
        FROM ZOBJECT
        WHERE ZSTREAMNAME IN ('/app/usage', '/app/inFocus')
          AND ZSTARTDATE IS NOT NULL AND ZENDDATE IS NOT NULL
          AND ZENDDATE >= ?
        ORDER BY ZSTARTDATE ASC
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let msg = String(cString: sqlite3_errmsg(db))
            return ([], [], "Unexpected Screen Time schema: \(msg)")
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_double(stmt, 1, sinceCD)

        var sessions: [RawSession] = []
        var focus: [RawInterval] = []
        let nowUnix = Date().timeIntervalSince1970
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let streamC = sqlite3_column_text(stmt, 0) else { continue }
            let stream = String(cString: streamC)
            let bundle = sqlite3_column_text(stmt, 1).map { String(cString: $0) } ?? ""
            let startCD = sqlite3_column_double(stmt, 2)
            let endCD = sqlite3_column_double(stmt, 3)
            let start = startCD + coreDataEpoch
            let end = min(endCD + coreDataEpoch, nowUnix)
            guard end > start, end - start < 6 * 3600 else { continue }
            if stream == "/app/usage" {
                guard !bundle.isEmpty else { continue }
                sessions.append(RawSession(bundle: bundle, name: AppNames.displayName(for: bundle), start: start, end: end))
            } else {
                focus.append(RawInterval(start: start, end: end))
            }
        }
        return (sessions, focus, nil)
    }

    static func sync(into store: UsageStore, days: Int = 60) -> (ok: Bool, sessions: Int, error: String?) {
        let result = read(days: days)
        if let error = result.error { return (false, 0, error) }
        store.replaceScreenTime(sessions: result.sessions, focus: result.focus)
        return (true, result.sessions.count, nil)
    }
}
