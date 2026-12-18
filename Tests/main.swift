import Foundation
import SQLite3

// Headless verification for the Screen Time importer, local capture, and day aggregation.

@main
struct StoreTests {
    static func main() {
        var failures = 0
        func check(_ cond: Bool, _ msg: String) {
            if cond {
                print("PASS  \(msg)")
            } else {
                failures += 1
                print("FAIL  \(msg)")
            }
        }
        func approx(_ a: Double, _ b: Double, _ tol: Double = 2.0) -> Bool { abs(a - b) <= tol }

        let tmpDir = NSTemporaryDirectory() + "cadence-tests-\(UUID().uuidString)"
        try! FileManager.default.createDirectory(atPath: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: tmpDir) }

        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let epochCD = 978307200.0
        func unix(_ dayStart: Date, _ hour: Double) -> Double { dayStart.timeIntervalSince1970 + hour * 3600 }

        // MARK: - Build a synthetic knowledgeC.db

        let fixturePath = tmpDir + "/knowledgeC.db"
        var fdb: OpaquePointer?
        check(sqlite3_open(fixturePath, &fdb) == SQLITE_OK, "open fixture knowledgeC.db")
        sqlite3_exec(fdb, "CREATE TABLE ZOBJECT(Z_PK INTEGER PRIMARY KEY, ZSTREAMNAME TEXT, ZVALUESTRING TEXT, ZSTARTDATE REAL, ZENDDATE REAL);", nil, nil, nil)

        func addRow(_ stream: String, _ value: String?, _ start: Double, _ end: Double) {
            var st: OpaquePointer?
            sqlite3_prepare_v2(fdb, "INSERT INTO ZOBJECT(ZSTREAMNAME,ZVALUESTRING,ZSTARTDATE,ZENDDATE) VALUES(?,?,?,?)", -1, &st, nil)
            sqlite3_bind_text(st, 1, stream, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            if let value { sqlite3_bind_text(st, 2, value, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self)) } else { sqlite3_bind_null(st, 2) }
            sqlite3_bind_double(st, 3, start - epochCD)
            sqlite3_bind_double(st, 4, end - epochCD)
            sqlite3_step(st)
            sqlite3_finalize(st)
        }

        // Today (well in the past relative to now): Safari 07:00-07:30, Xcode 07:30-08:30, Safari 08:30-08:45, focus 07:30-08:30
        addRow("/app/usage", "com.apple.Safari", unix(todayStart, 7.0), unix(todayStart, 7.5))
        addRow("/app/usage", "com.apple.dt.Xcode", unix(todayStart, 7.5), unix(todayStart, 8.5))
        addRow("/app/usage", "com.apple.Safari", unix(todayStart, 8.5), unix(todayStart, 8.75))
        addRow("/app/inFocus", nil, unix(todayStart, 7.5), unix(todayStart, 8.5))
        // Old row outside the 60-day window
        addRow("/app/usage", "com.apple.Safari", unix(todayStart, 0) - 70 * 86400, unix(todayStart, 0) - 70 * 86400 + 3600)
        sqlite3_close(fdb)

        // MARK: - Importer read

        let read = ScreenTimeImporter.read(days: 60, path: fixturePath)
        check(read.error == nil, "import reads synthetic Screen Time db without error")
        check(read.sessions.count == 3, "import keeps 3 in-window usage rows (got \(read.sessions.count))")
        check(read.focus.count == 1, "import reads 1 focus row (got \(read.focus.count))")
        check(read.sessions.first?.name.isEmpty == false, "import resolves app display names")

        // MARK: - Store + aggregation

        let storePath = tmpDir + "/store.sqlite"
        let store = UsageStore(path: storePath)
        store.replaceScreenTime(sessions: read.sessions, focus: read.focus)

        var day = store.loadDay(todayStart)
        check(approx(day.totalSeconds, 6300), "day total = 1h45m from Screen Time (got \(Int(day.totalSeconds))s)")
        check(day.apps.count == 2, "two apps aggregated (got \(day.apps.count))")
        check(day.apps.first?.bundleID == "com.apple.dt.Xcode", "Xcode is top app by time")
        check(approx(day.apps.first?.seconds ?? 0, 3600), "Xcode time = 1h (got \(Int(day.apps.first?.seconds ?? 0))s)")
        check(approx(day.hourly[7], 3600), "hour 7 = 1h (got \(Int(day.hourly[7]))s)")
        check(approx(day.hourly[8], 2700), "hour 8 = 45m (got \(Int(day.hourly[8]))s)")
        check(approx(day.hourly.reduce(0, +), day.totalSeconds), "hourly buckets sum to total")
        check(approx(day.focusSeconds, 3600), "focus uses /app/inFocus = 1h (got \(Int(day.focusSeconds))s)")
        check(day.switches == 2, "switches = Safari→Xcode→Safari = 2 (got \(day.switches))")

        // MARK: - Local-only day and deep focus derivation

        let localDay = cal.date(byAdding: .day, value: -3, to: todayStart)!
        store.recordTick(bundle: "dev.zed.Zed", name: "Zed", at: Date(timeIntervalSince1970: unix(localDay, 12.0)))
        store.recordTick(bundle: "dev.zed.Zed", name: "Zed", at: Date(timeIntervalSince1970: unix(localDay, 12.0) + 20))
        store.recordTick(bundle: "com.apple.Safari", name: "Safari", at: Date(timeIntervalSince1970: unix(localDay, 12.1)))
        store.recordTick(bundle: "com.apple.Safari", name: "Safari", at: Date(timeIntervalSince1970: unix(localDay, 12.1) + 15))
        let local = store.loadDay(localDay)
        check(approx(local.totalSeconds, 35), "local-only day sums ticks (got \(Int(local.totalSeconds))s)")
        check(local.apps.count == 2, "local-only day has two apps (got \(local.apps.count))")
        check(local.switches == 1, "local-only day counts one switch (got \(local.switches))")
        check(local.focusSeconds == 0, "short local sessions are not deep focus")

        // Insert a 30-minute local run directly to verify focus derivation
        var sdb: OpaquePointer?
        sqlite3_open(storePath, &sdb)
        sqlite3_exec(sdb, "INSERT INTO sessions(source,bundle,name,start,end) VALUES('local','com.apple.dt.Xcode','Xcode',\(unix(localDay, 14.0)),\(unix(localDay, 14.5)));", nil, nil, nil)
        sqlite3_close(sdb)
        let local2 = store.loadDay(localDay)
        check(approx(local2.totalSeconds, 35 + 1800), "local day includes inserted 30m session (got \(Int(local2.totalSeconds))s)")
        check(approx(local2.focusSeconds, 1800), "local 30m run counts as deep focus (got \(Int(local2.focusSeconds))s)")

        // MARK: - Live capture overlay on a Screen Time day

        store.recordTick(bundle: "com.apple.Safari", name: "Safari", at: Date(timeIntervalSince1970: unix(todayStart, 9.0)))
        store.recordTick(bundle: "com.apple.Safari", name: "Safari", at: Date(timeIntervalSince1970: unix(todayStart, 9.0) + 10))
        day = store.loadDay(todayStart)
        check(approx(day.totalSeconds, 6310), "live capture appends after last Screen Time record (got \(Int(day.totalSeconds))s)")

        // Local session that overlaps Screen Time history must be ignored
        sqlite3_open(storePath, &sdb)
        sqlite3_exec(sdb, "INSERT INTO sessions(source,bundle,name,start,end) VALUES('local','com.apple.Safari','Safari',\(unix(todayStart, 7.166)),\(unix(todayStart, 7.333)));", nil, nil, nil)
        sqlite3_close(sdb)
        day = store.loadDay(todayStart)
        check(approx(day.totalSeconds, 6310), "overlapping local session does not double count (got \(Int(day.totalSeconds))s)")
        check(approx(day.apps.first(where: { $0.bundleID == "com.apple.Safari" })?.seconds ?? 0, 2700 + 10), "Safari time = Screen Time + live tail (got \(Int(day.apps.first(where: { $0.bundleID == "com.apple.Safari" })?.seconds ?? 0))s)")

        // MARK: - Empty day

        let emptyDay = store.loadDay(cal.date(byAdding: .day, value: -20, to: todayStart)!)
        check(emptyDay.totalSeconds == 0 && emptyDay.apps.isEmpty && emptyDay.segments.isEmpty, "day with no data is empty")

        print("")
        print(failures == 0 ? "ALL TESTS PASSED" : "\(failures) TEST(S) FAILED")
        exit(failures == 0 ? 0 : 1)
    }
}
