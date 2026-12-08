import SwiftUI
import Combine

/// 行程确认后的默认首页：两张状态卡 + 倒计时 + 三个入口。
struct HomeView: View {
    @EnvironmentObject private var flow: AppFlow
    @State private var appeared = false

    private var target: Date? { flow.schedule?.resolvedStartAt }
    private var stops: Int { flow.schedule?.steps.count ?? 0 }
    private var orderedCount: Int { flow.privateOrder?.items.count ?? 0 }

    var body: some View {
        ScreenContainer {
            BrandBackground(showLogo: true, logoOpacity: 0.05)
        } content: { m in
            VStack(spacing: m.s(18)) {
                Spacer(minLength: m.topInset)

                // 品牌 + 会员
                VStack(spacing: m.s(10)) {
                    Text("CIPHER")
                        .font(.system(size: m.f(11), weight: .medium))
                        .kerning(m.f(6))
                        .foregroundStyle(.white.opacity(0.5))

                    VipBadgeView(vip: flow.vip, metrics: m)
                }

                // 倒计时
                CountdownBlock(target: target, metrics: m)
                    .padding(.top, m.s(4))

                // 女方回执状态
                partnerAckBadge(m)

                // 两张状态卡
                VStack(spacing: m.s(11)) {
                    statusCard(
                        m,
                        icon: "checkmark.seal.fill",
                        accent: Color(red: 0.98, green: 0.34, blue: 0.50),
                        title: "Confirmed Itinerary",
                        detail: stops > 0 ? "\(stops) stops · curated for you" : "Your evening is confirmed"
                    ) {
                        Haptics.tap()
                        flow.openSchedule(from: .home)
                    }

                    statusCard(
                        m,
                        icon: "bag.fill",
                        accent: Color(red: 0.95, green: 0.72, blue: 0.28),
                        title: "Private Additions",
                        detail: orderedCount > 0
                            ? "\(orderedCount) item\(orderedCount > 1 ? "s" : "") added"
                            : "Nothing added yet"
                    ) {
                        Haptics.tap()
                        flow.stage = .order
                    }
                }
                .padding(.horizontal, m.hPadding)

                Spacer(minLength: m.s(20))

                // 三个入口
                HStack(spacing: m.s(9)) {
                    entryButton(m, title: "Itinerary", icon: "map") {
                        flow.openSchedule(from: .home)
                    }
                    entryButton(m, title: "Products", icon: "bag") {
                        flow.stage = .order
                    }
                    entryButton(m, title: "Membership", icon: "crown") {
                        flow.stage = .member
                    }
                }
                .padding(.horizontal, m.hPadding)
                .padding(.bottom, m.bottomInset)
            }
            .frame(maxWidth: m.contentMaxWidth)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 14)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.5)) { appeared = true }
        }
    }

    @ViewBuilder
    private func partnerAckBadge(_ m: ScreenMetrics) -> some View {
        let ack = flow.partnerAck ?? "未请求"
        let cfg: (text: String, dot: Color, fg: Color, border: Color, bg: Color) = {
            switch ack {
            case "已通过":
                return ("She has confirmed",
                        Color(red: 0.43, green: 0.91, blue: 0.58),
                        Color(red: 0.66, green: 0.94, blue: 0.77),
                        Color(red: 0.43, green: 0.91, blue: 0.58).opacity(0.42),
                        Color(red: 0.43, green: 0.91, blue: 0.58).opacity(0.09))
            case "已拒绝":
                return ("She has declined",
                        Color(red: 0.75, green: 0.22, blue: 0.17),
                        Color(red: 1.0, green: 0.60, blue: 0.56),
                        Color(red: 0.75, green: 0.22, blue: 0.17).opacity(0.5),
                        Color(red: 0.75, green: 0.22, blue: 0.17).opacity(0.1))
            default:
                return ("Awaiting her confirmation",
                        Color.white.opacity(0.35),
                        Color.white.opacity(0.65),
                        Color.white.opacity(0.16),
                        Color.white.opacity(0.05))
            }
        }()

        HStack(spacing: m.s(9)) {
            Circle().fill(cfg.dot).frame(width: m.s(8), height: m.s(8))
            Text(cfg.text)
                .font(.system(size: m.f(14), weight: .semibold))
                .foregroundStyle(cfg.fg)
        }
        .padding(.horizontal, m.s(20))
        .padding(.vertical, m.s(13))
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(cfg.bg)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(cfg.border, lineWidth: 1)
                )
        )
        .padding(.horizontal, m.hPadding)
    }

    @ViewBuilder
    private func statusCard(_ m: ScreenMetrics, icon: String, accent: Color, title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: m.s(13)) {
                ZStack {
                    Circle().fill(accent.opacity(0.13))
                        .frame(width: m.s(42), height: m.s(42))
                    Image(systemName: icon)
                        .font(.system(size: m.s(17), weight: .medium))
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: m.s(3)) {
                    Text(title)
                        .font(.system(size: m.f(15), weight: .semibold))
                        .foregroundStyle(.white)
                    Text(detail)
                        .font(.system(size: m.f(11.5)))
                        .foregroundStyle(.white.opacity(0.42))
                        .lineLimit(2)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: m.f(12), weight: .semibold))
                    .foregroundStyle(.white.opacity(0.28))
            }
            .padding(m.s(14))
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.11), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func entryButton(_ m: ScreenMetrics, title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: m.s(6)) {
                Image(systemName: icon)
                    .font(.system(size: m.s(17), weight: .light))
                Text(title)
                    .font(.system(size: m.f(11), weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(.white.opacity(0.78))
            .frame(maxWidth: .infinity)
            .padding(.vertical, m.s(12))
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

/// 内嵌倒计时块（与行程页遮罩用同一目标时间）
struct CountdownBlock: View {
    let target: Date?
    let metrics: ScreenMetrics

    @State private var now = Date()
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var remaining: (d: Int, h: Int, m: Int) {
        guard let target else { return (0, 0, 0) }
        let s = max(0, Int(target.timeIntervalSince(now)))
        return (s / 86400, (s % 86400) / 3600, (s % 3600) / 60)
    }

    private var text: String {
        let r = remaining
        if r.d > 0 { return "\(r.d)d \(r.h)h \(r.m)m" }
        if r.h > 0 { return "\(r.h)h \(r.m)m" }
        return "\(r.m)m"
    }

    private var targetText: String? {
        guard let target else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "EEE, MMM d"
        let t = DateFormatter()
        t.locale = Locale(identifier: "en_US")
        t.dateFormat = "h:mm a"
        return f.string(from: target) + " · " + t.string(from: target)
    }

    private var started: Bool {
        guard let target else { return false }
        return target.timeIntervalSince(now) <= 0
    }

    var body: some View {
        VStack(spacing: metrics.s(7)) {
            Text("STARTS IN")
                .font(.system(size: metrics.f(10.5), weight: .semibold))
                .kerning(metrics.f(3))
                .foregroundStyle(.white.opacity(0.5))

            if target == nil {
                Text("Time to be confirmed")
                    .font(.system(size: metrics.f(17), weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
            } else if started {
                Text("Your evening has begun")
                    .font(.system(size: metrics.f(18), weight: .semibold))
                    .foregroundStyle(.white)
            } else {
                Text(text)
                    .font(.system(size: metrics.f(32), weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .animation(.easeOut(duration: 0.25), value: text)
            }

            if let targetText {
                Text(targetText)
                    .font(.system(size: metrics.f(11)))
                    .foregroundStyle(.white.opacity(0.42))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, metrics.s(18))
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
        .padding(.horizontal, metrics.hPadding)
        .onReceive(tick) { now = $0 }
    }
}
