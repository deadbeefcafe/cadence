import SwiftUI

struct FocusView: View {
    @ObservedObject var model: UsageModel

    var body: some View {
        let today = model.today
        let deepSegments = today.segments.filter { $0.duration >= 1200 }.sorted { $0.duration > $1.duration }
        let longest = today.segments.max(by: { $0.duration < $1.duration })
        let ratio = today.totalSeconds > 0 ? today.focusSeconds / today.totalSeconds : 0

        VStack(spacing: 16) {
            HStack(spacing: 16) {
                StatCard(
                    title: "DEEP FOCUS TODAY",
                    big: Fmt.hm(today.focusSeconds),
                    caption: "uninterrupted runs of 20m+",
                    tint: .mint,
                    icon: "bolt.fill"
                )
                StatCard(
                    title: "LONGEST FLOW",
                    big: longest.map { Fmt.hm($0.duration) } ?? "—",
                    caption: longest.map { "\($0.name) · \(Fmt.timeRange($0.start, $0.end))" } ?? "no sessions yet",
                    tint: .cyan,
                    icon: "waveform.path"
                )
                StatCard(
                    title: "FOCUS RATIO",
                    big: Fmt.percent(ratio),
                    caption: "of screen time in flow",
                    tint: .violet,
                    icon: "target"
                )
                StatCard(
                    title: "FOCUS THIS WEEK",
                    big: Fmt.hm(model.weekFocus),
                    caption: "across the last 7 days",
                    tint: .amber,
                    icon: "flame.fill"
                )
            }
            .frame(height: 116)

            HStack(spacing: 16) {
                FocusSessionsCard(segments: deepSegments)
                WeeklyFocusCard(week: model.week)
                    .frame(width: 430)
            }
            .frame(maxHeight: .infinity)
        }
    }
}

struct FocusSessionsCard: View {
    let segments: [UsageSegment]

    var body: some View {
        GlassCard(padding: 20, radius: 28) {
            VStack(alignment: .leading, spacing: 12) {
                CardTitle(text: "DEEP FOCUS SESSIONS", trailing: segments.isEmpty ? "—" : "\(segments.count) today")
                if segments.isEmpty {
                    EmptyHint(
                        icon: "bolt.slash",
                        title: "No deep focus runs yet today",
                        subtitle: "Stay in one app for 20 uninterrupted minutes and it will light up here."
                    )
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 10) {
                            ForEach(segments) { seg in
                                HStack(spacing: 14) {
                                    AppIconView(bundleID: seg.bundleID, size: 38)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(seg.name)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(Color.textPrimary)
                                        Text(Fmt.timeRange(seg.start, seg.end))
                                            .font(.system(size: 11.5, weight: .medium))
                                            .monospacedDigit()
                                            .foregroundStyle(Color.textSecondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 3) {
                                        Text(Fmt.hm(seg.duration))
                                            .font(.system(size: 17, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(seg.category.color)
                                        Text(seg.category.title)
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(Color.textTertiary)
                                    }
                                }
                                .padding(14)
                                .background(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(LinearGradient(
                                            colors: [seg.category.color.opacity(0.10), Color.white.opacity(0.025)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .strokeBorder(seg.category.color.opacity(0.18), lineWidth: 1)
                                )
                            }
                        }
                        .padding(.trailing, 4)
                    }
                }
                Spacer(minLength: 0)
                Text("A deep focus run is 20+ uninterrupted minutes in a single app. Apple Focus sessions are included automatically when Screen Time is connected.")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct WeeklyFocusCard: View {
    let week: [DayUsage]

    var body: some View {
        GlassCard(padding: 20, radius: 28) {
            VStack(alignment: .leading, spacing: 14) {
                CardTitle(text: "FOCUS BY DAY", trailing: "last 7 days")
                GeometryReader { geo in
                    let maxVal = max(week.map { $0.focusSeconds }.max() ?? 0, 600)
                    let labelH: CGFloat = 40
                    let barH = max(60, geo.size.height - labelH)
                    HStack(alignment: .bottom, spacing: 12) {
                        ForEach(week) { day in
                            VStack(spacing: 6) {
                                Text(day.focusSeconds >= 60 ? Fmt.hmShort(day.focusSeconds) : "—")
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(day.date.isToday ? Color.textPrimary : Color.textSecondary)
                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(Color.white.opacity(0.035))
                                        .frame(width: 34, height: barH)
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(LinearGradient(
                                            colors: [Color.mint, Color.cyan.opacity(0.65)],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ))
                                        .frame(width: 34, height: max(day.focusSeconds > 0 ? 5 : 0, CGFloat(day.focusSeconds / maxVal) * barH))
                                        .shadow(color: Color.mint.opacity(0.4), radius: 6, x: 0, y: 2)
                                }
                                .frame(height: barH, alignment: .bottom)
                                VStack(spacing: 1) {
                                    Text(Fmt.weekdayShort(day.date))
                                        .font(.system(size: 11, weight: .semibold))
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
