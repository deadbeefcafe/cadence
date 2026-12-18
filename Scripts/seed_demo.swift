import Foundation
import SQLite3

// Seeds a realistic local-usage database for visual QA (not used by the real app unless pointed at it).

let args = CommandLine.arguments
let path = args.count > 1 ? args[1] : "build/demo/demo.sqlite"
try? FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
try? FileManager.default.removeItem(atPath: path)

var db: OpaquePointer?
guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK else {
    print("cannot open db"); exit(1)
}
defer { sqlite3_close(db) }

sqlite3_exec(db, """
CREATE TABLE sessions(id INTEGER PRIMARY KEY AUTOINCREMENT, source TEXT NOT NULL, bundle TEXT NOT NULL, name TEXT NOT NULL, start REAL NOT NULL, end REAL NOT NULL);
CREATE INDEX idx_sessions_time ON sessions(start, end);
CREATE TABLE focus(id INTEGER PRIMARY KEY AUTOINCREMENT, source TEXT NOT NULL, start REAL NOT NULL, end REAL NOT NULL);
""", nil, nil, nil)

var state: UInt64 = 0x9E3779B97F4A7C15
func rnd() -> Double {
    state = state &* 6364136223846793005 &+ 1442695040888963407
    return Double((state >> 11) & 0xFFFFFFFF) / Double(0xFFFFFFFF)
}
func between(_ a: Double, _ b: Double) -> Double { a + (b - a) * rnd() }

let apps: [(String, String, Double)] = [
    ("com.apple.dt.Xcode", "Xcode", 1.0),
    ("com.apple.Safari", "Safari", 0.8),
    ("com.mitchellh.ghostty", "Ghostty", 0.6),
    ("com.tinyspeck.slackmacgap", "Slack", 0.45),
    ("com.figma.Desktop", "Figma", 0.45),
    ("md.obsidian", "Obsidian", 0.35),
    ("com.apple.Notes", "Notes", 0.3),
    ("com.apple.mail", "Mail", 0.3),
    ("com.hnc.Discord", "Discord", 0.4),
    ("com.apple.MobileSMS", "Messages", 0.25),
    ("com.spotify.client", "Spotify", 0.35),
    ("com.apple.Photos", "Photos", 0.2),
    ("com.apple.finder", "Finder", 0.15),
]

var insertStmt: OpaquePointer?
sqlite3_prepare_v2(db, "INSERT INTO sessions(source,bundle,name,start,end) VALUES('local',?,?,?,?)", -1, &insertStmt, nil)
func insert(_ app: (String, String, Double), start: Double, end: Double) {
    guard end - start > 30 else { return }
    sqlite3_reset(insertStmt)
    sqlite3_clear_bindings(insertStmt)
    sqlite3_bind_text(insertStmt, 1, app.0, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    sqlite3_bind_text(insertStmt, 2, app.1, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    sqlite3_bind_double(insertStmt, 3, start)
    sqlite3_bind_double(insertStmt, 4, end)
    sqlite3_step(insertStmt)
}

let cal = Calendar.current
let now = Date()
let todayStart = cal.startOfDay(for: now)

func generateDay(_ dayStart: Date, isToday: Bool) {
    let weekday = cal.component(.weekday, from: dayStart) // 1 Sun, 7 Sat
    let weekend = weekday == 1 || weekday == 7
    let endLimit = isToday ? now.timeIntervalSince1970 : dayStart.timeIntervalSince1970 + 23.5 * 3600
    let base = dayStart.timeIntervalSince1970

    // Three working blocks: morning, afternoon, evening.
    let blocks: [(Double, Double)] = isToday
        ? [(7.0, 12.5)]
        : (weekend
            ? [(10.0, 12.0), (14.0, 16.5), (20.0, 22.0)]
            : [(8.6, 11.8), (13.6, 17.6), (20.5, 22.3)])

    for (bi, block) in blocks.enumerated() {
        var cursor = base + block.0 * 3600 + between(0, 12) * 60
        let blockEnd = base + block.1 * 3600
        if cursor >= endLimit { break }
        if isToday && bi >= 1 { break }

        // Ensure a deep-focus run in the morning for weekdays.
        var first = true
        while cursor < min(blockEnd, endLimit) {
            var pick: (String, String, Double)
            if first && !weekend && bi == 0 {
                pick = apps[0] // Xcode deep work
                first = false
            } else {
                // weighted pick
                let totalW = apps.reduce(0.0) { $0 + $1.2 }
                var r = rnd() * totalW
                var chosen = apps[0]
                for a in apps {
                    r -= a.2
                    if r <= 0 { chosen = a; break }
                }
                pick = chosen
            }
            var minutes: Double
            if pick.0 == "com.apple.dt.Xcode" && !weekend && bi == 0 {
                minutes = between(55, 95)
            } else if pick.0 == "com.spotify.client" {
                minutes = between(25, 55)
            } else if pick.0 == "com.apple.dt.Xcode" {
                minutes = between(20, 60)
            } else {
                minutes = between(8, 32)
            }
            let remaining = (min(blockEnd, endLimit) - cursor) / 60
            if remaining < 3 { break }
            minutes = min(minutes, remaining)
            let end = cursor + minutes * 60
            insert(pick, start: cursor, end: end)
            // short break between sessions
            cursor = end + between(1.5, 6) * 60
        }
    }
}

for offset in stride(from: -13, through: 0, by: 1) {
    guard let d = cal.date(byAdding: .day, value: offset, to: todayStart) else { continue }
    generateDay(d, isToday: offset == 0)
}

sqlite3_finalize(insertStmt)
print("demo database seeded at \(path)")
