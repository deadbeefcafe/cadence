import SwiftUI
import AppKit

let openAmbientNotification = Notification.Name("dev.djs.cadence.openAmbient")

enum Tab: String, CaseIterable, Identifiable {
    case today, week, apps, focus

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Today"
        case .week: return "Week"
        case .apps: return "Apps"
        case .focus: return "Focus"
        }
    }

    var icon: String {
        switch self {
        case .today: return "sun.max.fill"
        case .week: return "chart.bar.xaxis"
        case .apps: return "square.stack.3d.up.fill"
        case .focus: return "bolt.fill"
        }
    }
}

struct RootView: View {
    @StateObject private var model = UsageModel.shared
    @State private var tab: Tab = Tab(rawValue: ProcessInfo.processInfo.environment["CADENCE_TAB"] ?? "") ?? .today
    @State private var appeared = false

    var body: some View {
        ZStack {
            AuroraBackground()

            HStack(spacing: 0) {
                Sidebar(tab: $tab, model: model)

                VStack(spacing: 0) {
                    TopBar(tab: tab, model: model)

                    Group {
                        switch tab {
                        case .today: TodayView(model: model)
                        case .week: WeekView(model: model)
                        case .apps: AppsView(model: model)
                        case .focus: FocusView(model: model)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 2)
                    .padding(.bottom, 22)
                }
            }
        }
        .frame(minWidth: 1180, minHeight: 780)
        .preferredColorScheme(.dark)
        .ignoresSafeArea()
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 10)
        .onAppear {
            withAnimation(.easeOut(duration: 0.55)) { appeared = true }
        }
    }
}

// MARK: - Sidebar

struct Sidebar: View {
    @Binding var tab: Tab
    @ObservedObject var model: UsageModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Spacer().frame(height: 44)

            HStack(spacing: 10) {
                LogoMark(size: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Cadence")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.textPrimary)
                    Text("YOUR DAY IN MOTION")
                        .font(.system(size: 8, weight: .bold))
                        .tracking(1.6)
                        .foregroundStyle(Color.textTertiary)
                }
            }
            .padding(.horizontal, 10)

            Spacer().frame(height: 26)

            ForEach(Tab.allCases) { t in
                NavButton(tab: t, selected: tab == t) {
                    withAnimation(.easeInOut(duration: 0.2)) { tab = t }
                }
            }

            Spacer(minLength: 12)

            SourceCard(model: model)
            AmbientButton()
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 18)
        .frame(width: 212)
    }
}

struct LogoMark: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            Circle()
                .fill(AngularGradient(
                    gradient: Gradient(colors: [.cyan, .violet, .pink, .cyan]),
                    center: .center
                ))
            Circle()
                .fill(RadialGradient(
                    colors: [Color.white.opacity(0.85), Color.white.opacity(0)],
                    center: UnitPoint(x: 0.34, y: 0.28),
                    startRadius: 0,
                    endRadius: size * 0.6
                ))
            Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
        }
        .frame(width: size, height: size)
        .shadow(color: Color.violet.opacity(0.65), radius: 10, x: 0, y: 0)
    }
}

struct NavButton: View {
    let tab: Tab
    let selected: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: tab.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selected ? Color.white : Color.textSecondary)
                    .frame(width: 20)
                Text(tab.title)
                    .font(.system(size: 13.5, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Color.textPrimary : Color.textSecondary)
                Spacer()
                if selected {
                    Circle()
                        .fill(Color.cyan)
                        .frame(width: 5, height: 5)
                        .shadow(color: Color.cyan, radius: 4)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                ZStack {
                    if selected {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(LinearGradient(
                                colors: [Color.violet.opacity(0.38), Color.cyan.opacity(0.16)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                            )
                    } else if hover {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                    }
                }
            )
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

struct SmallButton: View {
    let title: String
    let prominent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(prominent ? Color.ink : Color.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(prominent ? Color.cyan : Color.white.opacity(0.10))
                )
                .overlay(
                    Capsule().strokeBorder(Color.white.opacity(prominent ? 0.0 : 0.12), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

struct SourceCard: View {
    @ObservedObject var model: UsageModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                PulsingDot(color: model.screenTimeImported ? .mint : .amber, size: 4.5)
                Text(model.screenTimeImported ? "Screen Time connected" : "Live tracking")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
            }
            Text(statusLine)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !model.screenTimeImported {
                HStack(spacing: 6) {
                    SmallButton(title: model.importing ? "Importing…" : "Connect", prominent: true) {
                        model.openFullDiskAccessSettings()
                    }
                    SmallButton(title: "Recheck", prominent: false) {
                        model.recheckScreenTime()
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.045)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        .padding(.bottom, 10)
    }

    private var statusLine: String {
        if model.screenTimeImported {
            return "Apple's Screen Time history imported. Live capture fills the gaps."
        }
        if model.importing {
            return "Reading Apple's Screen Time database…"
        }
        return "Apple's Screen Time needs Full Disk Access. Live capture is already running."
    }
}

struct AmbientButton: View {
    @State private var hover = false

    var body: some View {
        Button {
            NotificationCenter.default.post(name: openAmbientNotification, object: nil)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles").font(.system(size: 12, weight: .bold))
                Text("Ambient Mode").font(.system(size: 12.5, weight: .semibold)).lineLimit(1).fixedSize()
                Spacer(minLength: 2)
                Text("⌘⇧A").font(.system(size: 9.5, weight: .medium)).foregroundStyle(Color.white.opacity(0.55)).lineLimit(1).fixedSize()
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(
                        colors: [Color.violet, Color(hex: 0x4A6BFF)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
            )
            .shadow(color: Color.violet.opacity(hover ? 0.75 : 0.45), radius: hover ? 18 : 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.2), value: hover)
    }
}

// MARK: - Top bar

struct TopBar: View {
    let tab: Tab
    @ObservedObject var model: UsageModel

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tab.title)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer()
            LiveNowPill(model: model)
            ClockPill()
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }

    private var subtitle: String {
        switch tab {
        case .today:
            return "\(Fmt.fullDate(Date())) · \(greeting)"
        case .week:
            return "Your last seven days at a glance"
        case .apps:
            return "Where the minutes actually went"
        case .focus:
            return "The uninterrupted stretches that matter"
        }
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 5..<12: return "good morning"
        case 12..<17: return "good afternoon"
        case 17..<22: return "good evening"
        default: return "still up?"
        }
    }
}

struct LiveNowPill: View {
    @ObservedObject var model: UsageModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            HStack(spacing: 8) {
                if let cur = model.currentApp {
                    PulsingDot(color: .mint, size: 4.5)
                    AppIconView(bundleID: cur.bundleID, size: 20)
                    Text(cur.name)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Color.textPrimary)
                        .lineLimit(1)
                    Text(Fmt.stopwatch(ctx.date.timeIntervalSince(cur.since)))
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color.mint)
                } else {
                    Circle().fill(Color.white.opacity(0.28)).frame(width: 6, height: 6)
                    Text("Away")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(Capsule().fill(Color.white.opacity(0.055)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
        }
    }
}

struct ClockPill: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            Text(Fmt.clock(ctx.date))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.white.opacity(0.055)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
        }
    }
}
