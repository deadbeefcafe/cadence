import SwiftUI

struct AmbientView: View {
    @ObservedObject var model: UsageModel
    let onClose: () -> Void
    @State private var appeared = false

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let w = geo.size.width
            ZStack {
                AuroraBackground(intensity: 1.7)

                VStack(spacing: 0) {
                    HStack {
                        HStack(spacing: 12) {
                            LogoMark(size: 26)
                            Text("CADENCE")
                                .font(.system(size: max(13, h * 0.0075), weight: .bold))
                                .tracking(5)
                                .foregroundStyle(Color.textSecondary)
                        }
                        Spacer()
                        Text("ESC TO RETURN")
                            .font(.system(size: max(11, h * 0.006), weight: .bold))
                            .tracking(3)
                            .foregroundStyle(Color.textTertiary)
                    }
                    .padding(.horizontal, h * 0.036)
                    .padding(.top, h * 0.032)

                    Spacer(minLength: 0)

                    ZStack {
                        TimelineView(.periodic(from: .now, by: 1)) { ctx in
                            Canvas { context, size in
                                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                                let radius = min(size.width, size.height) / 2 - 112
                                AmbientDialRenderer.draw(&context, center: center, radius: radius, day: model.today, now: ctx.date)
                            }
                        }
                        .allowsHitTesting(false)

                        VStack(spacing: h * 0.008) {
                            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                                Text(Fmt.clock(ctx.date))
                                    .font(.system(size: h * 0.235, weight: .thin, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(LinearGradient(
                                        colors: [Color.white, Color(hex: 0xB8E2FF)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ))
                                    .shadow(color: Color.cyan.opacity(0.35), radius: 44, x: 0, y: 0)
                            }
                            Text(Fmt.fullDate(Date()))
                                .font(.system(size: max(16, h * 0.0185), weight: .medium))
                                .tracking(3)
                                .foregroundStyle(Color.textSecondary)
                            HStack(spacing: h * 0.03) {
                                ambientStat(label: "SCREEN TIME", value: Fmt.hm(model.today.totalSeconds), tint: .cyan)
                                ambientDivider
                                ambientStat(label: "DEEP FOCUS", value: Fmt.hm(model.today.focusSeconds), tint: .mint)
                                ambientDivider
                                ambientStat(label: "TOP APP", value: model.today.topApp?.name ?? "—", tint: .violet)
                            }
                            .padding(.top, h * 0.018)
                        }
                    }
                    .frame(height: h * 0.78)

                    Spacer(minLength: 0)

                    HStack {
                        if let cur = model.currentApp {
                            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                                HStack(spacing: 10) {
                                    PulsingDot(color: .mint, size: 5)
                                    AppIconView(bundleID: cur.bundleID, size: 30)
                                    Text(cur.name)
                                        .font(.system(size: max(14, h * 0.0085), weight: .semibold))
                                        .foregroundStyle(Color.textPrimary)
                                    Text(Fmt.stopwatch(ctx.date.timeIntervalSince(cur.since)))
                                        .font(.system(size: max(13, h * 0.008), weight: .medium, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundStyle(Color.mint)
                                }
                            }
                        } else {
                            HStack(spacing: 8) {
                                Circle().fill(Color.white.opacity(0.3)).frame(width: 6, height: 6)
                                Text("Away")
                                    .font(.system(size: max(14, h * 0.0085), weight: .medium))
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                        Spacer()
                        Text("\(model.streak)-day streak · \(model.week.filter { !$0.isEmpty }.count) active days this week")
                            .font(.system(size: max(12, h * 0.0065), weight: .medium))
                            .foregroundStyle(Color.textTertiary)
                    }
                    .padding(.horizontal, h * 0.036)
                    .padding(.bottom, h * 0.032)
                }
            }
            .frame(width: w, height: h)
            .opacity(appeared ? 1 : 0)
            .onAppear {
                withAnimation(.easeOut(duration: 0.8)) { appeared = true }
            }
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .onExitCommand { onClose() }
    }

    private var ambientDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.14))
            .frame(width: 1, height: 44)
    }

    private func ambientStat(label: String, value: String, tint: Color) -> some View {
        VStack(spacing: 5) {
            Text(label)
                .font(.system(size: 15, weight: .bold))
                .tracking(2.8)
                .foregroundStyle(Color.textTertiary)
            Text(value)
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
        }
    }
}

enum AmbientDialRenderer {
    static func draw(_ ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, day: DayUsage, now: Date) {
        let ringWidth = max(24, radius * 0.052)

        // Faint rings
        let outerRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        ctx.stroke(Path(ellipseIn: outerRect), with: .color(Color.white.opacity(0.16)), lineWidth: 3)
        let innerR = radius - ringWidth * 2.3
        let innerRect = CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)
        ctx.stroke(Path(ellipseIn: innerRect), with: .color(Color.white.opacity(0.08)), lineWidth: 2)

        // Hour ticks
        for h in 0..<24 {
            let a = DayDialRenderer.angle(seconds: Double(h) * 3600)
            let major = h % 6 == 0
            let mid = h % 3 == 0
            var p = Path()
            p.move(to: DayDialRenderer.point(center, radius + radius * 0.03, a))
            p.addLine(to: DayDialRenderer.point(center, radius + radius * (major ? 0.078 : (mid ? 0.062 : 0.05)), a))
            ctx.stroke(p, with: .color(Color.white.opacity(major ? 0.62 : (mid ? 0.32 : 0.18))), lineWidth: major ? 3.4 : 2)
            if major {
                let label = String(format: "%02d", h)
                let text = Text(label)
                    .font(.system(size: max(18, radius * 0.042), weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.5))
                ctx.draw(text, at: DayDialRenderer.point(center, radius + radius * 0.125, a), anchor: .center)
            }
        }

        // Activity arcs
        let dayStart = day.date.timeIntervalSince1970
        for seg in day.segments {
            let s = max(0, seg.start.timeIntervalSince1970 - dayStart)
            let e = min(86400, seg.end.timeIntervalSince1970 - dayStart)
            guard e - s >= 20 else { continue }
            let a0 = DayDialRenderer.angle(seconds: s) + 0.006
            let a1 = DayDialRenderer.angle(seconds: e) - 0.006
            guard a1 > a0 else { continue }
            var p = Path()
            p.addArc(center: center, radius: radius, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
            var g = ctx
            g.addFilter(.shadow(color: seg.category.color.opacity(0.95), radius: 18, x: 0, y: 0))
            g.stroke(p, with: .color(seg.category.color), style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
        }

        // Now marker
        if Calendar.current.isDate(now, inSameDayAs: day.date) {
            let secs = max(0, min(86400, now.timeIntervalSince(day.date)))
            let a = DayDialRenderer.angle(seconds: secs)
            var p = Path()
            p.move(to: DayDialRenderer.point(center, radius - ringWidth * 1.9, a))
            p.addLine(to: DayDialRenderer.point(center, radius + radius * 0.02, a))
            var g = ctx
            g.addFilter(.shadow(color: Color.white.opacity(0.9), radius: 10, x: 0, y: 0))
            g.stroke(p, with: .color(Color.white.opacity(0.95)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            let pt = DayDialRenderer.point(center, radius, a)
            let dot = Path(ellipseIn: CGRect(x: pt.x - 8, y: pt.y - 8, width: 16, height: 16))
            g.fill(dot, with: .color(Color.white))
        }
    }
}
