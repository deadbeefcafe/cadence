import SwiftUI
import AppKit

// MARK: - Categories

enum AppCategory: String, CaseIterable, Identifiable {
    case development, browsing, communication, productivity, design, media, utilities, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .development: return "Development"
        case .browsing: return "Browsing"
        case .communication: return "Communication"
        case .productivity: return "Productivity"
        case .design: return "Design"
        case .media: return "Media"
        case .utilities: return "Utilities"
        case .other: return "Other"
        }
    }

    var color: Color {
        switch self {
        case .development: return Color(hex: 0x4BE1FF)
        case .browsing: return Color(hex: 0x8B6CFF)
        case .communication: return Color(hex: 0xFF6AD5)
        case .productivity: return Color(hex: 0x4CF2B2)
        case .design: return Color(hex: 0xFFB45C)
        case .media: return Color(hex: 0xFF7A6B)
        case .utilities: return Color(hex: 0x9AA8FF)
        case .other: return Color(hex: 0x8A93A8)
        }
    }
}

enum CategoryMap {
    private static let exact: [String: AppCategory] = [
        "com.apple.Safari": .browsing,
        "com.google.Chrome": .browsing,
        "com.brave.Browser": .browsing,
        "org.mozilla.firefox": .browsing,
        "company.thebrowser.Browser": .browsing,
        "com.microsoft.edgemac": .browsing,
        "com.operasoftware.Opera": .browsing,
        "com.kagi.kagimacOS": .browsing,
        "com.apple.Terminal": .development,
        "com.googlecode.iterm2": .development,
        "com.mitchellh.ghostty": .development,
        "dev.zed.Zed": .development,
        "com.microsoft.VSCode": .development,
        "com.todesktop.230313mzl4w4u92": .development,
        "com.apple.dt.Xcode": .development,
        "dev.warp.Warp-Stable": .development,
        "com.apple.mail": .communication,
        "com.apple.MobileSMS": .communication,
        "com.hnc.Discord": .communication,
        "com.tinyspeck.slackmacgap": .communication,
        "com.microsoft.teams2": .communication,
        "com.microsoft.teams": .communication,
        "net.whatsapp.WhatsApp": .communication,
        "ru.keepcoder.Telegram": .communication,
        "org.telegram.desktop": .communication,
        "org.whispersystems.signal-desktop": .communication,
        "com.apple.FaceTime": .communication,
        "us.zoom.xos": .communication,
        "com.apple.Notes": .productivity,
        "md.obsidian": .productivity,
        "com.apple.iCal": .productivity,
        "com.apple.reminders": .productivity,
        "notion.id": .productivity,
        "com.apple.iWork.Pages": .productivity,
        "com.apple.iWork.Numbers": .productivity,
        "com.apple.iWork.Keynote": .productivity,
        "com.figma.Desktop": .design,
        "com.bohemiancoding.sketch3": .design,
        "com.apple.Preview": .design,
        "com.apple.Photos": .design,
        "com.apple.Music": .media,
        "com.spotify.client": .media,
        "com.apple.TV": .media,
        "org.videolan.vlc": .media,
        "com.colliderli.iina": .media,
        "com.apple.QuickTimePlayerX": .media,
        "com.apple.podcasts": .media,
        "com.apple.finder": .utilities,
        "com.apple.systempreferences": .utilities,
        "com.apple.ActivityMonitor": .utilities,
        "com.apple.calculator": .utilities,
        "com.apple.Preferences": .utilities,
    ]

    static func category(for bundleID: String, name: String) -> AppCategory {
        if let c = exact[bundleID] { return c }
        let lower = (bundleID + " " + name).lowercased()
        let rules: [(AppCategory, [String])] = [
            (.browsing, ["safari", "chrome", "firefox", "brave", "arc", "edge", "opera", "browser", "vivaldi", "orion", "kagi"]),
            (.development, ["xcode", "terminal", "iterm", "ghostty", "zed", "vscode", "cursor", "warp", "alacritty", "kitty", "vim", "studio", "docker", "postman", "github", "sourcetree", "hex"]),
            (.communication, ["mail", "message", "discord", "slack", "teams", "whatsapp", "telegram", "signal", "facetime", "zoom", "mattermost", "element", "irc", "wechat", "messenger"]),
            (.media, ["music", "spotify", "vlc", "iina", "video", "film", "sound", "podcast", "quicktime", "youtube", "mpv", "plex", "audacity", "freetube"]),
            (.design, ["figma", "sketch", "photo", "art", "design", "vector", "pixelmator", "affinity", "blender", "preview", "paint", "draw", "cad", "kicad", "freecad"]),
            (.productivity, ["notes", "obsidian", "notion", "calendar", "reminder", "pages", "numbers", "keynote", "word", "excel", "powerpoint", "todo", "things", "craft", "task", "mailcraft", "wordcraft"]),
            (.utilities, ["finder", "settings", "preference", "monitor", "utility", "console", "calculator", "disk", "screenshot", "herdr"]),
        ]
        for (cat, keys) in rules {
            if keys.contains(where: { lower.contains($0) }) { return cat }
        }
        return .other
    }
}

// MARK: - Usage models

struct AppUsage: Identifiable, Hashable {
    let bundleID: String
    let name: String
    let category: AppCategory
    let seconds: Double
    var id: String { bundleID }
}

struct UsageSegment: Identifiable, Hashable {
    let id: String
    let bundleID: String
    let name: String
    let category: AppCategory
    let start: Date
    let end: Date
    var duration: Double { max(0, end.timeIntervalSince(start)) }
}

struct DayUsage: Identifiable {
    let date: Date
    let totalSeconds: Double
    let apps: [AppUsage]
    let segments: [UsageSegment]
    let hourly: [Double]
    let focusSeconds: Double
    let switches: Int

    var id: Date { date }
    var isEmpty: Bool { totalSeconds < 1 }

    var topApp: AppUsage? { apps.first }

    var longestSegment: UsageSegment? {
        segments.max(by: { $0.duration < $1.duration })
    }

    var peakHour: Int? {
        guard let m = hourly.max(), m > 0 else { return nil }
        return hourly.firstIndex(of: m)
    }

    var categoryTotals: [(category: AppCategory, seconds: Double)] {
        var map: [AppCategory: Double] = [:]
        for a in apps { map[a.category, default: 0] += a.seconds }
        return map.map { (category: $0.key, seconds: $0.value) }
            .sorted { $0.seconds > $1.seconds }
    }

    static func empty(day: Date) -> DayUsage {
        DayUsage(date: day, totalSeconds: 0, apps: [], segments: [], hourly: Array(repeating: 0, count: 24), focusSeconds: 0, switches: 0)
    }
}

func aggregateApps(_ days: [DayUsage]) -> [AppUsage] {
    var map: [String: (name: String, category: AppCategory, seconds: Double)] = [:]
    for d in days {
        for a in d.apps {
            var cur = map[a.bundleID] ?? (a.name, a.category, 0)
            cur.seconds += a.seconds
            map[a.bundleID] = cur
        }
    }
    return map.map { AppUsage(bundleID: $0.key, name: $0.value.name, category: $0.value.category, seconds: $0.value.seconds) }
        .sorted { $0.seconds > $1.seconds }
}

// MARK: - Formatting

enum Fmt {
    static func hm(_ seconds: Double) -> String {
        let s = max(0, seconds)
        let totalMinutes = Int((s / 60).rounded())
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if h > 0 { return m > 0 ? "\(h)h \(m)m" : "\(h)h" }
        if totalMinutes > 0 { return "\(totalMinutes)m" }
        return s > 0 ? "<1m" : "0m"
    }

    static func hmShort(_ seconds: Double) -> String {
        let s = max(0, seconds)
        let totalMinutes = Int((s / 60).rounded())
        if totalMinutes >= 60 { return "\(totalMinutes / 60)h" }
        return "\(totalMinutes)m"
    }

    static func stopwatch(_ seconds: Double) -> String {
        let s = max(0, Int(seconds))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, sec) }
        return String(format: "%d:%02d", m, sec)
    }

    static func percent(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }

    static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    static func timeRange(_ start: Date, _ end: Date) -> String {
        clock(start) + " – " + clock(end)
    }

    static func weekdayShort(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f.string(from: date)
    }

    static func dayNumber(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f.string(from: date)
    }

    static func fullDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEE, d MMMM"
        return f.string(from: date)
    }

    static func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "d MMM"
        return f.string(from: date)
    }
}

extension Date {
    var startOfDay: Date { Calendar.current.startOfDay(for: self) }
    func adding(days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: self) ?? self
    }
    var isToday: Bool { Calendar.current.isDateInToday(self) }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }

    static let ink = Color(hex: 0x06070C)
    static let inkDeep = Color(hex: 0x04050A)
    static let textPrimary = Color(hex: 0xF4F6FF)
    static let textSecondary = Color(hex: 0xF4F6FF, alpha: 0.60)
    static let textTertiary = Color(hex: 0xF4F6FF, alpha: 0.38)
    static let violet = Color(hex: 0x8B6CFF)
    static let cyan = Color(hex: 0x4BE1FF)
    static let pink = Color(hex: 0xFF6AD5)
    static let amber = Color(hex: 0xFFB45C)
    static let mint = Color(hex: 0x4CF2B2)
    static let blue = Color(hex: 0x5A9CFF)
    static let coral = Color(hex: 0xFF7A6B)
    static let success = Color(hex: 0x4CF2B2)
    static let danger = Color(hex: 0xFF6A6A)
}

// MARK: - App metadata

enum AppNames {
    private static var cache: [String: String] = [:]
    private static let lock = NSLock()

    static func displayName(for bundleID: String) -> String {
        lock.lock()
        if let cached = cache[bundleID] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        var name: String?
        let resolve: () -> String? = {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                let n = FileManager.default.displayName(atPath: url.path)
                return n.hasSuffix(".app") ? String(n.dropLast(4)) : n
            }
            return nil
        }
        if Thread.isMainThread {
            name = resolve()
        } else {
            name = DispatchQueue.main.sync { resolve() }
        }
        if name == nil || name?.isEmpty == true {
            let last = bundleID.split(separator: ".").last.map(String.init) ?? bundleID
            name = last.replacingOccurrences(of: "-", with: " ").capitalized
        }
        let result = name ?? bundleID

        lock.lock()
        cache[bundleID] = result
        lock.unlock()
        return result
    }
}
