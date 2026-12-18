import SwiftUI

// MARK: - Today

struct TodayView: View {
    @ObservedObject var model: UsageModel

    var body: some View {
        let today = model.today
        let yesterday = model.yesterday
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                HeroTotalCard(today: today, yesterday: yesterday)
                MetricCard(
                    title: "DEEP FOCUS",
                    value: Fmt.hm(today.focusSeconds),
                    caption: today.focusSeconds > 0 ? "uninterrupted runs" : "no long runs yet",
                    icon: "bolt.fill",
                    tint: .mint
                )
                MetricCard(
                    title: "APP SWITCHES",
                    value: "\(today.switches)",
                    caption: "context changes today",
                    icon: "arrow.left.arrow.right",
                    tint: .pink
                )
                LongestSessionCard(segment: today.longestSegment)
            }
            .frame(height: 160)

            HStack(spacing: 16) {
                DayDialCard(day: today)
                VStack(spacing: 16) {
                    HourlyCard(day: today)
                        .frame(height: 188)
                    TimelineCard(day: today)
                }
            }
            .frame(maxHeight: .infinity)

            TopAppsRow(apps: Array(today.apps.prefix(5)), total: today.totalSeconds)
                .frame(height: 122)
        }
    }
}

// MARK: - Hero

struct HeroTotalCard: View {
    let today: DayUsage
    let yesterday: DayUsage
    private let goal: Double = 6 * 3600

    var body: some View {
        GlassCard(padding: 22, radius: 28) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("SCREEN TIME TODAY")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.6)
                        .foregroundStyle(Color.textSecondary)
                    Spacer()
                    deltaBadge
                }
                Spacer(minLength: 0)
                DurationText(seconds: today.totalSeconds, size: 68)
                Spacer(minLength: 0)
                HStack(spacing: 12) {
                    GradientBar(fraction: today.totalSeconds / goal, colors: [.cyan, .violet], height: 5)
                        .frame(width: 150)
                    Text(goalText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.textTertiary)
                        .lineLimit(1)
                }
            }
        }
    }

    @ViewBuilder private var deltaBadge: some View {
        if yesterday.totalSeconds > 60 && today.totalSeconds > 0 {
            let delta = (today.totalSeconds - yesterday.totalSeconds) / yesterday.totalSeconds
            if delta <= 0 {
                Pill(text: "↓ \(Int((-delta * 100).rounded()))% vs yesterday", color: .mint, icon: "arrow.down.right")
            } else {
                Pill(text: "↑ \(Int((delta * 100).rounded()))% vs yesterday", color: .amber, icon: "arrow.up.right")
            }
        } else if today.totalSeconds > 0 {
            Pill(text: "First day on record", color: .cyan, icon: "sparkles")
        } else {
            Pill(text: "Waiting for activity", color: .violet, icon: "hourglass")
        }
    }

    private var goalText: String {
        let pct = Int((today.totalSeconds / goal * 100).rounded())
        return "Daily goal 6h · \(pct)%"
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let caption: String
    let icon: String
    let tint: Color

    var body: some View {
        GlassCard(padding: 17, radius: 26) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(Color.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    ZStack {
                        Circle().fill(tint.opacity(0.15)).frame(width: 28, height: 28)
                        Image(systemName: icon).font(.system(size: 11.5, weight: .bold)).foregroundStyle(tint)
                    }
                }
                Spacer(minLength: 0)
                Text(value)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                Text(caption)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(width: 186)
    }
}

struct LongestSessionCard: View {
    let segment: UsageSegment?

    var body: some View {
        GlassCard(padding: 17, radius: 26) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("LONGEST SESSION")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(Color.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    ZStack {
                        Circle().fill(Color.amber.opacity(0.15)).frame(width: 28, height: 28)
                        Image(systemName: "flame.fill").font(.system(size: 11.5, weight: .bold)).foregroundStyle(Color.amber)
                    }
                }
                Spacer(minLength: 0)
                if let s = segment, s.duration >= 60 {
                    HStack(spacing: 9) {
                        AppIconView(bundleID: s.bundleID, size: 32)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(s.name)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Color.textPrimary)
                                .lineLimit(1)
                            Text(Fmt.hm(s.duration))
                                .font(.system(size: 21, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(s.category.color)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                } else {
                    Text("—")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.textTertiary)
                }
                Text(segment.flatMap { $0.duration >= 60 ? Fmt.timeRange($0.start, $0.end) : nil } ?? "no sessions yet")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(width: 186)
    }
}

// MARK: - Day dial

struct DayDialCard: View {
    let day: DayUsage
    @State private var hoverHour: Int?

    var body: some View {
        GlassCard(padding: 20, radius: 28) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    Text("THE DAY, IN MOTION")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.6)
                        .foregroundStyle(Color.textSecondary)
                    Spacer()
                    HStack(spacing: 12) {
                        ForEach(Array(day.categoryTotals.prefix(3)), id: \.category) { item in
                            HStack(spacing: 5) {
                                Circle().fill(item.category.color).frame(width: 7, height: 7)
                                Text(item.category.title)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                    }
                }
                ZStack(alignment: .bottom) {
                    DayDial(day: day, hoverHour: $hoverHour)
                    if let h = hoverHour {
                        HStack(spacing: 6) {
                            Text(String(format: "%02d:00 – %02d:00", h, (h + 1) % 24))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(Color.textSecondary)
                            Text("· \(Fmt.hm(day.hourly[h]))")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color.cyan)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                        .padding(.bottom, 2)
                        .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

struct DayDial: View {
    let day: DayUsage
    @Binding var hoverHour: Int?

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let radius = max(60, side / 2 - 40)
            ZStack {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Canvas { context, _ in
                        DayDialRenderer.draw(&context, center: center, radius: radius, day: day, now: ctx.date, hoverHour: hoverHour)
                    }
                }
                .allowsHitTesting(false)

                VStack(spacing: 2) {
                    Text("TODAY")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(2.2)
                        .foregroundStyle(Color.textTertiary)
                    DurationText(seconds: day.totalSeconds, size: 42)
                    Text(centerSubtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, radius * 0.55)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let loc):
                    let dx = loc.x - center.x
                    let dy = loc.y - center.y
                    let dist = sqrt(dx * dx + dy * dy)
                    if dist > radius - 44 && dist < radius + 48 {
                        var a = atan2(dy, dx) + .pi / 2
                        if a < 0 { a += 2 * .pi }
                        let hour = min(23, max(0, Int(a / (2 * .pi) * 24)))
                        if hoverHour != hour { hoverHour = hour }
                    } else if hoverHour != nil {
                        hoverHour = nil
                    }
                case .ended:
                    hoverHour = nil
                }
            }
        }
    }

    private var centerSubtitle: String {
        if let top = day.topApp { return "\(top.name) leads today" }
        return "No activity yet"
    }
}

enum DayDialRenderer {
    static func angle(seconds: Double) -> Double {
        -.pi / 2 + 2 * .pi * (seconds / 86400.0)
    }

    static func point(_ center: CGPoint, _ radius: CGFloat, _ a: Double) -> CGPoint {
        CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius)
    }

    static func draw(_ ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, day: DayUsage, now: Date, hoverHour: Int?) {
        let ringWidth: CGFloat = 15

        // Base rings
        let outerRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        ctx.stroke(Path(ellipseIn: outerRect), with: .color(Color.white.opacity(0.055)), lineWidth: 1)
        let innerR = radius - 26
        let innerRect = CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)
        ctx.stroke(Path(ellipseIn: innerRect), with: .color(Color.white.opacity(0.035)), lineWidth: 1)

        // Hour ticks + labels
        for h in 0..<24 {
            let a = angle(seconds: Double(h) * 3600)
            let major = h % 6 == 0
            var p = Path()
            p.move(to: point(center, radius + 9, a))
            p.addLine(to: point(center, radius + (major ? 21 : 15), a))
            ctx.stroke(p, with: .color(Color.white.opacity(major ? 0.42 : 0.15)), lineWidth: major ? 1.5 : 1)
            if major {
                let label = String(format: "%02d", h)
                let text = Text(label)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.42))
                ctx.draw(text, at: point(center, radius + 35, a), anchor: .center)
            }
        }

        // Hovered hour highlight
        if let h = hoverHour {
            let a0 = angle(seconds: Double(h) * 3600) + 0.008
            let a1 = angle(seconds: Double(h + 1) * 3600) - 0.008
            var p = Path()
            p.addArc(center: center, radius: radius, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
            ctx.stroke(p, with: .color(Color.white.opacity(0.10)), style: StrokeStyle(lineWidth: ringWidth + 14, lineCap: .butt))
        }

        // Activity arcs
        let dayStart = day.date.timeIntervalSince1970
        for seg in day.segments {
            let s = max(0, seg.start.timeIntervalSince1970 - dayStart)
            let e = min(86400, seg.end.timeIntervalSince1970 - dayStart)
            guard e - s >= 25 else { continue }
            let a0 = angle(seconds: s) + 0.007
            let a1 = angle(seconds: e) - 0.007
            guard a1 > a0 else { continue }
            var p = Path()
            p.addArc(center: center, radius: radius, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
            var g = ctx
            g.addFilter(.shadow(color: seg.category.color.opacity(0.85), radius: 6, x: 0, y: 0))
            g.stroke(p, with: .color(seg.category.color), style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
        }

        // Current time marker
        if Calendar.current.isDate(now, inSameDayAs: day.date) {
            let secs = max(0, min(86400, now.timeIntervalSince(day.date)))
            let a = angle(seconds: secs)
            var p = Path()
            p.move(to: point(center, radius - 24, a))
            p.addLine(to: point(center, radius + 5, a))
            var g = ctx
            g.addFilter(.shadow(color: Color.white.opacity(0.9), radius: 5, x: 0, y: 0))
            g.stroke(p, with: .color(Color.white.opacity(0.95)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            let pt = point(center, radius, a)
            let dot = Path(ellipseIn: CGRect(x: pt.x - 4.5, y: pt.y - 4.5, width: 9, height: 9))
            g.fill(dot, with: .color(Color.white))
        }
    }
}

// MARK: - Hourly rhythm

struct HourlyCard: View {
    let day: DayUsage

    var body: some View {
        GlassCard(padding: 18, radius: 26) {
            VStack(alignment: .leading, spacing: 10) {
                CardTitle(text: "RHYTHM", trailing: peakText)
                GeometryReader { geo in
                    let maxVal = max(day.hourly.max() ?? 0, 60)
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(0..<24, id: \.self) { h in
                            let frac = day.hourly[h] / maxVal
                            let isNow = Calendar.current.isDateInToday(day.date) && Calendar.current.component(.hour, from: Date()) == h
                            ZStack(alignment: .bottom) {
                                if frac > 0.001 {
                                    Capsule()
                                        .fill(LinearGradient(
                                            colors: isNow ? [Color.white, Color.cyan] : [Color.cyan.opacity(0.95), Color.violet.opacity(0.6)],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ))
                                        .frame(height: max(4, geo.size.height * frac))
                                        .shadow(color: (isNow ? Color.cyan : Color.violet).opacity(0.55), radius: 5, x: 0, y: 0)
                                } else {
                                    Capsule().fill(Color.white.opacity(0.08)).frame(height: 3)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: geo.size.height, alignment: .bottom)
                        }
                    }
                }
                HStack(spacing: 0) {
                    Text("00")
                    Spacer()
                    Text("06")
                    Spacer()
                    Text("12")
                    Spacer()
                    Text("18")
                    Spacer()
                    Text("24")
                }
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(Color.textTertiary)
            }
        }
    }

    private var peakText: String {
        if let h = day.peakHour {
            return "peak \(String(format: "%02d", h)):00 · \(Fmt.hm(day.hourly[h]))"
        }
        return "minutes per hour"
    }
}

// MARK: - Day timeline

struct TimelineCard: View {
    let day: DayUsage

    var body: some View {
        GlassCard(padding: 18, radius: 26) {
            VStack(alignment: .leading, spacing: 10) {
                CardTitle(text: "DAY TIMELINE", trailing: day.segments.isEmpty ? "—" : "\(day.segments.count) sessions")
                if day.segments.isEmpty {
                    EmptyHint(icon: "waveform.path.ecg", title: "Quiet so far", subtitle: "Your app activity will draw itself here as you work.")
                } else {
                    DayRibbon(day: day)
                        .frame(height: 52)
                    HStack(spacing: 0) {
                        Text("00:00")
                        Spacer()
                        Text("06:00")
                        Spacer()
                        Text("12:00")
                        Spacer()
                        Text("18:00")
                        Spacer()
                        Text("24:00")
                    }
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(Color.textTertiary)
                    Spacer(minLength: 0)
                    HStack(spacing: 12) {
                        ForEach(Array(day.categoryTotals.prefix(4)), id: \.category) { item in
                            HStack(spacing: 5) {
                                RoundedRectangle(cornerRadius: 2).fill(item.category.color).frame(width: 8, height: 8)
                                Text(item.category.title)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                        Spacer()
                    }
                }
            }
        }
    }
}

struct DayRibbon: View {
    let day: DayUsage

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { ctx in
            Canvas { c, size in
                let w = size.width
                let midY = size.height / 2
                let track = Path(roundedRect: CGRect(x: 0, y: midY - 15, width: w, height: 30), cornerRadius: 11)
                c.fill(track, with: .color(Color.white.opacity(0.045)))
                c.stroke(track, with: .color(Color.white.opacity(0.06)), lineWidth: 1)

                let dayStart = day.date.timeIntervalSince1970
                for seg in day.segments {
                    let s = max(0, seg.start.timeIntervalSince1970 - dayStart) / 86400
                    let e = min(86400, seg.end.timeIntervalSince1970 - dayStart) / 86400
                    guard e - s > 0.0004 else { continue }
                    let x = s * w
                    let width = max(2.0, (e - s) * w)
                    let rect = CGRect(x: x, y: midY - 11, width: min(width, max(0, w - x)), height: 22)
                    guard rect.width > 0 else { continue }
                    let p = Path(roundedRect: rect, cornerRadius: 5)
                    var g = c
                    g.addFilter(.shadow(color: seg.category.color.opacity(0.55), radius: 4, x: 0, y: 0))
                    g.fill(p, with: .color(seg.category.color.opacity(0.92)))
                }

                if Calendar.current.isDate(ctx.date, inSameDayAs: day.date) {
                    let frac = ctx.date.timeIntervalSince(day.date) / 86400
                    let x = frac * w
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: 3))
                    p.addLine(to: CGPoint(x: x, y: size.height - 3))
                    var g = c
                    g.addFilter(.shadow(color: Color.white.opacity(0.8), radius: 4, x: 0, y: 0))
                    g.stroke(p, with: .color(Color.white.opacity(0.9)), lineWidth: 1.5)
                }
            }
        }
    }
}

// MARK: - Top apps row

struct TopAppsRow: View {
    let apps: [AppUsage]
    let total: Double

    var body: some View {
        HStack(spacing: 16) {
            if apps.isEmpty {
                GlassCard(padding: 18, radius: 24) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().fill(Color.cyan.opacity(0.12)).frame(width: 46, height: 46)
                            Image(systemName: "sparkles").font(.system(size: 18, weight: .medium)).foregroundStyle(Color.cyan)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Your top apps will land here")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color.textPrimary)
                            Text("Cadence watches quietly in the background. Keep working — this fills in automatically.")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color.textSecondary)
                        }
                        Spacer()
                    }
                }
            } else {
                ForEach(apps) { app in
                    TopAppCard(app: app, total: total)
                }
            }
        }
    }
}

struct TopAppCard: View {
    let app: AppUsage
    let total: Double
    @State private var hover = false

    var body: some View {
        GlassCard(padding: 14, radius: 22) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 9) {
                    AppIconView(bundleID: app.bundleID, size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(app.name)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(Color.textPrimary)
                            .lineLimit(1)
                        Text(app.category.title)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(app.category.color)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline) {
                    Text(Fmt.hm(app.seconds))
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    Text(Fmt.percent(app.seconds / max(total, 1)))
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.textSecondary)
                }
                GradientBar(fraction: app.seconds / max(total, 1), colors: [app.category.color, app.category.color.opacity(0.4)], height: 4)
            }
        }
        .frame(width: 222)
        .scaleEffect(hover ? 1.015 : 1.0)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.18), value: hover)
    }
}
