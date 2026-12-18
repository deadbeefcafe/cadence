import SwiftUI

struct AppsView: View {
    @ObservedObject var model: UsageModel
    @State private var scope: Scope = .today

    enum Scope: String, CaseIterable {
        case today = "Today"
        case week = "7 days"
    }

    private var apps: [AppUsage] {
        scope == .today ? model.today.apps : model.weekApps
    }

    private var total: Double {
        apps.reduce(0.0) { $0 + $1.seconds }
    }

    private var cats: [(category: AppCategory, seconds: Double)] {
        var catMap: [AppCategory: Double] = [:]
        for a in apps { catMap[a.category, default: 0] += a.seconds }
        return catMap.map { (category: $0.key, seconds: $0.value) }.sorted { $0.seconds > $1.seconds }
    }

    var body: some View {
        let apps = self.apps
        let total = self.total
        let cats = self.cats

        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Spacer()
                ForEach(Scope.allCases, id: \.self) { s in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { scope = s }
                    } label: {
                        Text(s.rawValue)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(scope == s ? Color.textPrimary : Color.textSecondary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(scope == s ? Color.white.opacity(0.12) : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.trailing, 4)

            HStack(spacing: 16) {
                CategoryDonutCard(categories: cats, total: total, appCount: apps.count)
                    .frame(width: 350)
                AppListCard(apps: apps, total: total)
            }
            .frame(maxHeight: .infinity)
        }
    }
}

struct CategoryDonutCard: View {
    let categories: [(category: AppCategory, seconds: Double)]
    let total: Double
    let appCount: Int

    var body: some View {
        GlassCard(padding: 20, radius: 28) {
            VStack(alignment: .leading, spacing: 12) {
                CardTitle(text: "BY CATEGORY", trailing: "\(appCount) apps")
                if total < 1 {
                    EmptyHint(icon: "circle.dashed", title: "Nothing to slice yet", subtitle: "Once you use apps, their categories show up here.")
                } else {
                    CategoryDonut(slices: categories, total: total)
                        .frame(height: 208)
                        .frame(maxWidth: .infinity)
                    VStack(spacing: 9) {
                        ForEach(Array(categories.prefix(6)), id: \.category) { item in
                            HStack(spacing: 9) {
                                Circle().fill(item.category.color).frame(width: 8, height: 8)
                                Text(item.category.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color.textPrimary)
                                Spacer()
                                Text(Fmt.hm(item.seconds))
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.textSecondary)
                                Text(Fmt.percent(item.seconds / max(total, 1)))
                                    .font(.system(size: 11, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.textTertiary)
                                    .frame(width: 36, alignment: .trailing)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }
}

struct CategoryDonut: View {
    let slices: [(category: AppCategory, seconds: Double)]
    let total: Double

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                Canvas { ctx, _ in
                    let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
                    let r = side / 2 - 14
                    let lineW: CGFloat = 22
                    let gap: Double = slices.count > 1 ? 0.035 : 0

                    // faint track
                    let track = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
                    ctx.stroke(track, with: .color(Color.white.opacity(0.045)), lineWidth: lineW)

                    var start = -Double.pi / 2
                    for s in slices {
                        let frac = s.seconds / max(total, 1)
                        let sweep = frac * 2 * .pi
                        guard sweep > 0.01 else { start += sweep; continue }
                        let a0 = start + gap / 2
                        let a1 = start + sweep - gap / 2
                        if a1 > a0 {
                            var p = Path()
                            p.addArc(center: center, radius: r, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
                            var g = ctx
                            g.addFilter(.shadow(color: s.category.color.opacity(0.65), radius: 8, x: 0, y: 0))
                            g.stroke(p, with: .color(s.category.color), style: StrokeStyle(lineWidth: lineW, lineCap: .round))
                        }
                        start += sweep
                    }
                }
                VStack(spacing: 2) {
                    Text("TOTAL")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(Color.textTertiary)
                    DurationText(seconds: total, size: 30)
                    Text("screen time")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
    }
}

struct AppListCard: View {
    let apps: [AppUsage]
    let total: Double

    var body: some View {
        GlassCard(padding: 18, radius: 28) {
            VStack(alignment: .leading, spacing: 10) {
                CardTitle(text: "RANKED APPS", trailing: apps.isEmpty ? "—" : "\(apps.count) apps")
                if apps.isEmpty {
                    EmptyHint(icon: "square.stack.3d.up", title: "No apps yet", subtitle: "Cadence will rank everything you use, largest first.")
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(apps.enumerated()), id: \.element.id) { idx, app in
                                AppRankRow(rank: idx + 1, app: app, total: total)
                            }
                        }
                        .padding(.trailing, 4)
                    }
                }
            }
        }
    }
}

struct AppRankRow: View {
    let rank: Int
    let app: AppUsage
    let total: Double
    @State private var hover = false

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.textTertiary)
                .frame(width: 18, alignment: .trailing)
            AppIconView(bundleID: app.bundleID, size: 34)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(app.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.textPrimary)
                        .lineLimit(1)
                    Text(app.category.title)
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(app.category.color)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(app.category.color.opacity(0.12)))
                    Spacer(minLength: 6)
                    Text(Fmt.hm(app.seconds))
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.textPrimary)
                    Text(Fmt.percent(app.seconds / max(total, 1)))
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.textSecondary)
                        .frame(width: 38, alignment: .trailing)
                }
                GradientBar(fraction: app.seconds / max(total, 1), colors: [app.category.color, app.category.color.opacity(0.4)], height: 4)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(hover ? 0.055 : 0.0))
        )
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.15), value: hover)
    }
}
