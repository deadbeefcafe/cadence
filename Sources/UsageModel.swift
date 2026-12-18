import SwiftUI
import AppKit
import CoreGraphics

struct CurrentApp: Equatable {
    let bundleID: String
    let name: String
    let since: Date
}

enum IdleMonitor {
    /// Seconds since the last human input event, or 0 if the system reports no useful value.
    static func secondsSinceLastInput() -> Double {
        let types: [CGEventType] = [.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown, .scrollWheel, .leftMouseDragged, .rightMouseDragged, .flagsChanged]
        var best = Double.greatestFiniteMagnitude
        for t in types {
            let s = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: t)
            if s >= 0 && s < best { best = s }
        }
        if best == .greatestFiniteMagnitude || best > 12 * 3600 { return 0 }
        return best
    }

    static func isScreenLocked() -> Bool {
        if let dict = CGSessionCopyCurrentDictionary() as? [String: Any] {
            if let locked = dict["CGSSessionScreenIsLocked"] as? Bool, locked { return true }
            if let onConsole = dict["kCGSSessionOnConsoleKey"] as? Bool, !onConsole { return true }
        }
        return false
    }
}

@MainActor
final class UsageModel: ObservableObject {
    static let shared = UsageModel()

    let store: UsageStore

    @Published var today: DayUsage
    @Published var week: [DayUsage] = []
    @Published var prevWeek: [DayUsage] = []
    @Published var currentApp: CurrentApp?
    @Published var screenTimeAvailable = false
    @Published var screenTimeImported = false
    @Published var importing = false
    @Published var importError: String?
    @Published var lastImportCount = 0
    @Published var streak = 0

    var onStatusUpdate: (() -> Void)?

    private var trackTimer: Timer?
    private var refreshTimer: Timer?
    private var importTimer: Timer?
    private var started = false

    private init() {
        let dir = NSHomeDirectory() + "/Library/Application Support/Cadence"
        let path = ProcessInfo.processInfo.environment["CADENCE_DB_PATH"] ?? (dir + "/cadence.sqlite")
        store = UsageStore(path: path)
        today = .empty(day: Calendar.current.startOfDay(for: Date()))
        refreshAll()
    }

    func start() {
        guard !started else { return }
        started = true

        let t1 = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(t1, forMode: .common)
        trackTimer = t1

        let t2 = Timer(timeInterval: 10, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshToday() }
        }
        RunLoop.main.add(t2, forMode: .common)
        refreshTimer = t2

        tick()

        screenTimeAvailable = ScreenTimeImporter.isAvailable()
        importScreenTime()

        let t3 = Timer(timeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.importScreenTime() }
        }
        RunLoop.main.add(t3, forMode: .common)
        importTimer = t3
    }

    // MARK: - Live capture

    private func tick() {
        let now = Date()

        if IdleMonitor.isScreenLocked() {
            if currentApp != nil { currentApp = nil }
            return
        }
        let idle = IdleMonitor.secondsSinceLastInput()
        guard idle <= 180, let front = NSWorkspace.shared.frontmostApplication else {
            if currentApp != nil { currentApp = nil }
            return
        }

        let bundle = front.bundleIdentifier ?? "unknown"
        let name = front.localizedName ?? bundle
        let ownBundle = Bundle.main.bundleIdentifier ?? "dev.djs.cadence"

        // Don't let the dashboard count itself.
        if bundle == ownBundle {
            if currentApp != nil { currentApp = nil }
            return
        }

        store.recordTick(bundle: bundle, name: name, at: now)

        if currentApp?.bundleID != bundle {
            currentApp = CurrentApp(bundleID: bundle, name: name, since: now)
            refreshToday()
            onStatusUpdate?()
        }
    }

    // MARK: - Refresh

    func refreshToday() {
        let cal = Calendar.current
        let day = cal.startOfDay(for: Date())
        let fresh = store.loadDay(day)
        today = fresh

        if let last = week.last, cal.isDate(last.date, inSameDayAs: day) {
            week[week.count - 1] = fresh
        } else {
            refreshAll()
            return
        }
        onStatusUpdate?()
    }

    func refreshAll() {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        var w: [DayUsage] = []
        for i in stride(from: 6, through: 0, by: -1) {
            if let d = cal.date(byAdding: .day, value: -i, to: todayStart) {
                w.append(store.loadDay(d))
            }
        }
        var pw: [DayUsage] = []
        for i in stride(from: 13, through: 7, by: -1) {
            if let d = cal.date(byAdding: .day, value: -i, to: todayStart) {
                pw.append(store.loadDay(d))
            }
        }
        week = w
        prevWeek = pw
        if let last = w.last { today = last }

        // Consecutive active days ending today or yesterday.
        var s = 0
        var cursor = todayStart
        if (w.last?.totalSeconds ?? 0) < 60 { cursor = todayStart.adding(days: -1) }
        for _ in 0..<60 {
            if store.loadDay(cursor).totalSeconds >= 60 {
                s += 1
                cursor = cursor.adding(days: -1)
            } else {
                break
            }
        }
        streak = s
        onStatusUpdate?()
    }

    // MARK: - Screen Time import

    func importScreenTime() {
        guard !importing else { return }
        importing = true
        let store = self.store
        Task.detached(priority: .utility) {
            let result = ScreenTimeImporter.sync(into: store, days: 60)
            await MainActor.run {
                self.importing = false
                self.screenTimeAvailable = result.ok
                self.screenTimeImported = result.ok
                self.importError = result.error
                self.lastImportCount = result.sessions
                if result.ok { self.refreshAll() }
            }
        }
    }

    func recheckScreenTime() {
        screenTimeAvailable = ScreenTimeImporter.isAvailable()
        if screenTimeAvailable {
            importScreenTime()
        } else {
            importError = "Still no access. Toggle Cadence on in System Settings › Privacy & Security › Full Disk Access, then recheck."
        }
    }

    func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Derived metrics

    var yesterday: DayUsage {
        prevWeek.last ?? .empty(day: Date().adding(days: -1).startOfDay)
    }

    var weekTotal: Double { week.reduce(0) { $0 + $1.totalSeconds } }
    var prevWeekTotal: Double { prevWeek.reduce(0) { $0 + $1.totalSeconds } }
    var weekFocus: Double { week.reduce(0) { $0 + $1.focusSeconds } }
    var weekApps: [AppUsage] { aggregateApps(week) }

    var dailyAverage: Double {
        let active = week.filter { !$0.isEmpty }
        guard !active.isEmpty else { return 0 }
        return active.reduce(0) { $0 + $1.totalSeconds } / Double(active.count)
    }
}
