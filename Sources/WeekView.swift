import SwiftUI

struct StatCard: View {
    let title: String
    let big: String
    let caption: String
    let tint: Color
    let icon: String

    var body: some View {
        GlassCard(padding: 18, radius: 26) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                        .font(.system(size: 10.5, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(Color.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    ZStack {
                        Circle().fill(tint.opacity(0.15)).frame(width: 30, height: 30)
                        Image(systemName: icon).font(.system(size: 12, weight: .bold)).foregroundStyle(tint)
                    }
                }
                Spacer(minLength: 0)
                Text(big)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                Text(caption)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.textTertiary)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Week

struct WeekView: View {
    @ObservedObject var model: UsageModel

    var body: some View {
        let week = model.week
        let total = model.weekTotal
        let prevTotal = model.prevWeekTotal
        let delta: Double? = prevTotal > 60 ? (total - prevTotal) / prevTotal : nil
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                StatCard(
                    title: "THIS WEEK",
                    big: Fmt.hm(total),
                    caption: "\(Fmt.shortDate(week.first?.date ?? Date())) – \(Fmt.shortDate(week.last?.date ?? Date()))",
                    tint: .cyan,
                    icon: "calendar"
                )
                StatCard(
                    title: "DAILY AVERAGE",
                    big: Fmt.hm(model.dailyAverage),
                    caption: "across active days",
                    tint: .violet,
                    icon: "chart.bar.fill"
                )
                StatCard(
                    title: "VS LAST WEEK",
                    big: delta.map { String(format: "%@%.0f%%", $0 <= 0 ? "↓ " : "↑ ", abs($0 * 100)) } ?? "—",
                    caption: delta == nil ? "not enough history yet" : (delta! <= 0 ? "less time than last week" : "more time than last week"),
                    tint: (delta ?? 0) <= 0 ? .mint : .amber,
                    icon: (delta ?? 0) <= 0 ? "arrow.down.right" : "arrow.up.right"
                )
                StatCard(
                    title: "DEEP FOCUS",
                    big: Fmt.hm(model.weekFocus),
                    caption: "uninterrupted this week",
                    tint: .mint,
                    icon: "bolt.fill"
                )
            }
            .frame(height: 116)

            HStack(spacing: 16) {
                StackedWeekCard(week: week)
                InsightsCard(week: week, apps: model.weekApps)
                    .frame(width: 320)
            }
            .frame(maxHeight: .infinity)

            RhythmMapCard(week: week)
                .frame(height: 196)
        }
    }
}

// MARK: - Stacked weekly bars

struct StackedWeekCard: View {
    let week: [DayUsage]

    var body: some View {
        GlassCard(padding: 20, radius: 28) {
            VStack(alignment: .leading, spacing: 12) {
                CardTitle(text: "LAST 7 DAYS", trailing: "stacked by category")
                GeometryReader { geo in
                    let maxTotal = max(week.map { $0.totalSeconds }.max() ?? 0, 1800)
                    let labelH: CGFloat = 42
                    let barH = max(60, geo.size.height - labelH)
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(week) { day in
                            VStack(spacing: 6) {
                                Text(day.isEmpty ? "—" : Fmt.hmShort(day.totalSeconds))
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(day.date.isToday ? Color.textPrimary : Color.textSecondary)
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.white.opacity(0.035))
                                        .frame(width: 42, height: barH)
                                    VStack(spacing: 3) {
                                        ForEach(Array(day.categoryTotals.enumerated()), id: \.offset) { _, item in
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .fill(LinearGradient(
                                                    colors: [item.category.color, item.category.color.opacity(0.55)],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                ))
                                                .frame(width: 42, height: max(4, CGFloat(item.seconds / maxTotal) * barH))
                                                .shadow(color: item.category.color.opacity(0.35), radius: 6, x: 0, y: 2)
                                        }
                                    }
                                    .frame(height: barH, alignment: .bottom)
                                }
                                .frame(height: barH, alignment: .bottom)
                                VStack(spacing: 1) {
                                    Text(Fmt.weekdayShort(day.date))
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(day.date.isToday ? Color.textPrimary : Color.textSecondary)
                                    Text(Fmt.dayNumber(day.date))
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(Color.textTertiary)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: geo.size.height, alignment: .bottom)
                }
            }
        }
    }
}

// MARK: - Insights

struct InsightItem: Identifiable {
    let id = UUID()
    let icon: String?
    let bundleID: String?
    let title: String
    let value: String
    let sub: String
    let tint: Color
}

struct InsightsCard: View {
    let week: [DayUsage]
    let apps: [AppUsage]

    var body: some View {
        GlassCard(padding: 20, radius: 28) {
            VStack(alignment: .leading, spacing: 12) {
                CardTitle(text: "INSIGHTS", trailing: "from your week")
                VStack(spacing: 12) {
                    ForEach(insights) { item in
                        HStack(spacing: 12) {
                            if let bundle = item.bundleID {
                                AppIconView(bundleID: bundle, size: 32)
                            } else {
                                ZStack {
                                    Circle().fill(item.tint.opacity(0.14)).frame(width: 32, height: 32)
                                    Image(systemName: item.icon ?? "sparkle")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(item.tint)
                                }
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(.system(size: 9.5, weight: .bold))
                                    .tracking(1.2)
                                    .foregroundStyle(Color.textTertiary)
                                Text(item.value)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(Color.textPrimary)
                                    .lineLimit(1)
                                Text(item.sub)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(Color.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var insights: [InsightItem] {
        var items: [InsightItem] = []

        // Peak hour across the week
        var summed = Array(repeating: 0.0, count: 24)
        for d in week { for h in 0..<24 { summed[h] += d.hourly[h] } }
        if let maxVal = summed.max(), maxVal > 0, let h = summed.firstIndex(of: maxVal) {
            items.append(InsightItem(
                icon: "sun.max.fill",
                bundleID: nil,
                title: "PEAK HOUR",
                value: String(format: "%02d:00 – %02d:00", h, (h + 1) % 24),
                sub: "\(Fmt.hm(maxVal)) across the week",
                tint: .amber
            ))
        }

        // Most used app
        if let top = apps.first {
            items.append(InsightItem(
                icon: nil,
                bundleID: top.bundleID,
                title: "MOST-USED APP",
                value: top.name,
                sub: "\(Fmt.hm(top.seconds)) · \(top.category.title)",
                tint: top.category.color
            ))
        }

        // Busiest day
        if let busiest = week.max(by: { $0.totalSeconds < $1.totalSeconds }), busiest.totalSeconds > 0 {
            let f = DateFormatter()
            f.dateFormat = "EEEE d MMM"
            items.append(InsightItem(
                icon: "flame.fill",
                bundleID: nil,
                title: "BUSIEST DAY",
                value: f.string(from: busiest.date),
                sub: "\(Fmt.hm(busiest.totalSeconds)) on screen",
                tint: .coral
            ))
        }

        // Average session
        let allSegs = week.flatMap { $0.segments }
        if !allSegs.isEmpty {
            let avg = allSegs.reduce(0.0) { $0 + $1.duration } / Double(allSegs.count)
            items.append(InsightItem(
                icon: "timer",
                bundleID: nil,
                title: "AVERAGE SESSION",
                value: Fmt.hm(avg),
                sub: "\(allSegs.count) sessions this week",
                tint: .cyan
            ))
        }

        return items
    }
}

// MARK: - Rhythm heatmap

struct RhythmMapCard: View {
    let week: [DayUsage]

    var body: some View {
        GlassCard(padding: 20, radius: 28) {
            VStack(alignment: .leading, spacing: 10) {
                CardTitle(text: "RHYTHM MAP", trailing: "intensity by hour · last 7 days")
                let maxVal = max(week.flatMap { $0.hourly }.max() ?? 1, 60)
                VStack(spacing: 5) {
                    ForEach(week) { day in
                        HStack(spacing: 8) {
                            Text(Fmt.weekdayShort(day.date))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(day.date.isToday ? Color.textPrimary : Color.textTertiary)
                                .frame(width: 32, alignment: .leading)
                            HStack(spacing: 3) {
                                ForEach(0..<24, id: \.self) { h in
                                    let v = day.hourly[h] / maxVal
                                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                        .fill(cellColor(v))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 13)
                                }
                            }
                        }
                    }
                    HStack(spacing: 8) {
                        Color.clear.frame(width: 32, height: 1)
                        HStack(spacing: 0) {
                            ForEach(0..<24, id: \.self) { h in
                                Text(h % 6 == 0 ? String(format: "%02d", h) : "")
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundStyle(Color.textTertiary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func cellColor(_ v: Double) -> Color {
        if v <= 0.002 { return Color.white.opacity(0.04) }
        if v < 0.4 { return Color(hex: 0x8B6CFF).opacity(0.22 + v * 1.7) }
        return Color(hex: 0x4BE1FF).opacity(0.55 + (v - 0.4) * 0.75)
    }
}
