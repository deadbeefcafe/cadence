import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Ambient aurora background

struct AuroraBackground: View {
    var intensity: Double = 1.0
    var showStars: Bool = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                AuroraRenderer.draw(&ctx, size: size, t: t, intensity: intensity, showStars: showStars)
            }
        }
        .ignoresSafeArea()
    }
}

enum AuroraRenderer {
    static func blob(_ ctx: inout GraphicsContext, size: CGSize, t: Double, intensity: Double, cx: Double, cy: Double, radiusFraction: Double, color: Color, phase: Double, strength: Double) {
        let x = size.width * cx + sin(t * 0.06 + phase) * size.width * 0.055
        let y = size.height * cy + cos(t * 0.045 + phase * 1.37) * size.height * 0.075
        let r = size.width * radiusFraction
        let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
        ctx.fill(Path(ellipseIn: rect), with: .radialGradient(
            Gradient(stops: [
                .init(color: color.opacity(0.36 * intensity * strength), location: 0.0),
                .init(color: color.opacity(0.14 * intensity * strength), location: 0.45),
                .init(color: color.opacity(0.0), location: 1.0)
            ]),
            center: CGPoint(x: x, y: y),
            startRadius: 0,
            endRadius: r
        ))
    }

    static func draw(_ ctx: inout GraphicsContext, size: CGSize, t: Double, intensity: Double, showStars: Bool) {
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color.ink))

        // Deep vignette gradient
        let full = Path(CGRect(origin: .zero, size: size))
        ctx.fill(full, with: .linearGradient(
            Gradient(colors: [Color(hex: 0x0B0D1C).opacity(0.9), Color.ink.opacity(0.0), Color(hex: 0x080612).opacity(0.85)]),
            startPoint: .zero,
            endPoint: CGPoint(x: size.width, y: size.height)
        ))

        blob(&ctx, size: size, t: t, intensity: intensity, cx: 0.14, cy: 0.08, radiusFraction: 0.42, color: .violet, phase: 0.0, strength: 1.0)
        blob(&ctx, size: size, t: t, intensity: intensity, cx: 0.86, cy: 0.18, radiusFraction: 0.36, color: .cyan, phase: 1.7, strength: 0.85)
        blob(&ctx, size: size, t: t, intensity: intensity, cx: 0.62, cy: 0.96, radiusFraction: 0.46, color: .pink, phase: 3.1, strength: 0.7)
        blob(&ctx, size: size, t: t, intensity: intensity, cx: 0.02, cy: 0.86, radiusFraction: 0.32, color: .blue, phase: 4.4, strength: 0.7)
        blob(&ctx, size: size, t: t, intensity: intensity, cx: 0.42, cy: 0.42, radiusFraction: 0.30, color: Color(hex: 0x3D2BFF), phase: 2.2, strength: 0.5)

        if showStars {
            for i in 0..<110 {
                let px = pseudo(i * 7 + 3) * size.width
                let py = pseudo(i * 13 + 5) * size.height
                let speed = 0.25 + pseudo(i * 5 + 1) * 0.6
                let tw = 0.5 + 0.5 * sin(t * speed + Double(i) * 1.7)
                let r = 0.45 + pseudo(i * 3 + 2) * 1.05
                let rect = CGRect(x: px, y: py, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity((0.06 + 0.20 * tw) * intensity)))
            }
        }
    }
}

func pseudo(_ n: Int) -> Double {
    let x = sin(Double(n) * 12.9898 + 4.1414) * 43758.5453
    return x - floor(x)
}

// MARK: - Glass surfaces

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 20
    var radius: CGFloat = 26
    var expand: Bool = true
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: expand ? .infinity : nil, maxHeight: expand ? .infinity : nil, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(LinearGradient(
                        colors: [Color.white.opacity(0.085), Color.white.opacity(0.032)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(LinearGradient(
                        colors: [Color.white.opacity(0.20), Color.white.opacity(0.045)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.35), radius: 22, x: 0, y: 12)
    }
}

// MARK: - Section header

struct CardTitle: View {
    let text: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.6)
                .foregroundStyle(Color.textSecondary)
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.textTertiary)
            }
        }
    }
}

// MARK: - Typographic duration

struct DurationText: View {
    let seconds: Double
    var size: CGFloat = 64
    var weight: Font.Weight = .bold
    var gradient: Bool = true

    private var parts: (hours: Int, minutes: Int, underMinute: Bool, zero: Bool) {
        let s = max(0, seconds)
        let totalMinutes = Int((s / 60).rounded())
        return (totalMinutes / 60, totalMinutes % 60, s > 0 && totalMinutes == 0, totalMinutes == 0 && s <= 0)
    }

    var body: some View {
        let p = parts
        let unitSize = size * 0.46
        HStack(alignment: .firstTextBaseline, spacing: size * 0.045) {
            if p.zero {
                Text("0").font(.system(size: size, weight: weight, design: .rounded))
                    .foregroundStyle(fill)
                Text("m").font(.system(size: unitSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(fill.opacity(0.72))
            } else if p.underMinute {
                Text("<1").font(.system(size: size, weight: weight, design: .rounded))
                    .foregroundStyle(fill)
                Text("m").font(.system(size: unitSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(fill.opacity(0.72))
            } else {
                if p.hours > 0 {
                    Text("\(p.hours)")
                        .font(.system(size: size, weight: weight, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(fill)
                    Text("h")
                        .font(.system(size: unitSize, weight: .semibold, design: .rounded))
                        .foregroundStyle(fill.opacity(0.72))
                        .padding(.trailing, size * 0.05)
                }
                Text("\(p.minutes)")
                    .font(.system(size: size, weight: weight, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(fill)
                Text("m")
                    .font(.system(size: unitSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(fill.opacity(0.72))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private var fill: AnyShapeStyle {
        if gradient {
            return AnyShapeStyle(LinearGradient(
                colors: [Color.white, Color(hex: 0xCFE8FF)],
                startPoint: .top,
                endPoint: .bottom
            ))
        }
        return AnyShapeStyle(Color.textPrimary)
    }
}

// MARK: - App icons

final class IconCache {
    static let shared = IconCache()
    private var cache: [String: NSImage] = [:]
    private let lock = NSLock()

    func icon(for bundleID: String) -> NSImage {
        lock.lock()
        if let img = cache[bundleID] {
            lock.unlock()
            return img
        }
        lock.unlock()

        var image: NSImage?
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            image = NSWorkspace.shared.icon(forFile: url.path)
        }
        if image == nil {
            image = NSWorkspace.shared.icon(for: .application)
        }
        let result = image ?? NSImage()
        result.size = NSSize(width: 64, height: 64)

        lock.lock()
        cache[bundleID] = result
        lock.unlock()
        return result
    }
}

struct AppIconView: View {
    let bundleID: String
    var size: CGFloat = 34

    var body: some View {
        Image(nsImage: IconCache.shared.icon(for: bundleID))
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
    }
}

// MARK: - Progress bar

struct GradientBar: View {
    var fraction: Double
    var colors: [Color]
    var height: CGFloat = 5

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.07))
                Capsule()
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, geo.size.width * min(1, max(0, fraction))))
                    .shadow(color: (colors.last ?? .cyan).opacity(0.5), radius: 5, x: 0, y: 0)
            }
        }
        .frame(height: height)
    }
}

// MARK: - Small pieces

struct Pill: View {
    let text: String
    var color: Color = .cyan
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon).font(.system(size: 9, weight: .bold))
            }
            Text(text).font(.system(size: 11, weight: .semibold)).monospacedDigit()
        }
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.13)))
        .overlay(Capsule().strokeBorder(color.opacity(0.25), lineWidth: 1))
    }
}

struct PulsingDot: View {
    var color: Color = .mint
    var size: CGFloat = 7

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let phase = (t.truncatingRemainder(dividingBy: 1.6)) / 1.6
            ZStack {
                Circle()
                    .fill(color.opacity(0.45 * (1 - phase)))
                    .frame(width: size * (1 + phase * 2.6), height: size * (1 + phase * 2.6))
                Circle()
                    .fill(color)
                    .frame(width: size, height: size)
                    .shadow(color: color.opacity(0.8), radius: 4)
            }
            .frame(width: size * 3.6, height: size * 3.6)
        }
    }
}

struct EmptyHint: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Color.textTertiary)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.textSecondary)
            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(18)
    }
}

extension View {
    func glow(_ color: Color, radius: CGFloat = 12, opacity: Double = 0.5) -> some View {
        shadow(color: color.opacity(opacity), radius: radius, x: 0, y: 0)
    }
}
