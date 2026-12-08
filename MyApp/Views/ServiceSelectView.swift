import SwiftUI

/// 激活后的第一屏：选择礼宾服务或贵宾服务（贵宾仅限会员）。
struct ServiceSelectView: View {
    @EnvironmentObject private var flow: AppFlow
    @State private var appeared = false
    @State private var deniedHint: String?

    private var isMember: Bool { flow.vip.tier != "Member" }

    var body: some View {
        ScreenContainer {
            BrandBackground(showLogo: true, logoOpacity: 0.06)
        } content: { m in
            VStack(spacing: m.vSpacing) {
                Spacer(minLength: m.topInset)

                VStack(spacing: m.s(11)) {
                    Text("Choose Your Service")
                        .font(Typo.title(m))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Select how you would like to be looked after this evening.")
                        .font(Typo.caption(m))
                        .foregroundStyle(.white.opacity(0.45))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, m.hPadding)

                    VipBadgeView(vip: flow.vip, metrics: m)
                        .padding(.top, m.s(6))
                }

                VStack(spacing: m.s(13)) {
                    ServiceCard(
                        metrics: m,
                        title: "Concierge Service",
                        subtitle: "CONCIERGE",
                        detail: "A dedicated concierge handles every detail of your evening.",
                        icon: "bell.badge",
                        accent: Color(red: 0.98, green: 0.34, blue: 0.50),
                        locked: false,
                        badge: nil
                    ) {
                        Task { await flow.selectService("concierge") }
                    }

                    ServiceCard(
                        metrics: m,
                        title: "VIP Service",
                        subtitle: "VIP",
                        detail: isMember
                            ? "Priority handling and reserved access for members."
                            : "Reserved for members only.",
                        icon: "crown.fill",
                        accent: Color(red: 0.95, green: 0.72, blue: 0.28),
                        locked: !isMember,
                        badge: isMember ? flow.vip.tier : "Members Only"
                    ) {
                        guard isMember else {
                            deniedHint = "VIP service is reserved for members (Silver and above). Please choose Concierge Service."
                            Haptics.error()
                            return
                        }
                        deniedHint = nil
                        Task { await flow.selectService("vip") }
                    }
                }
                .padding(.horizontal, m.hPadding)
                .padding(.top, m.s(6))
                .disabled(flow.isBusy)

                if let hint = deniedHint ?? flow.errorText {
                    Text(hint)
                        .font(Typo.caption(m))
                        .foregroundStyle(Color(red: 1, green: 0.45, blue: 0.45))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, m.hPadding)
                        .transition(.opacity)
                }

                if flow.isBusy {
                    ProgressView().tint(.white.opacity(0.7)).scaleEffect(0.9)
                }

                Spacer(minLength: m.s(24))

                Button("Change access code") {
                    Haptics.tap()
                    flow.reset()
                }
                .font(.system(size: m.f(13)))
                .foregroundStyle(.white.opacity(0.3))
                .padding(.bottom, m.bottomInset)
            }
            .frame(maxWidth: m.contentMaxWidth)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 16)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.55)) { appeared = true }
            flow.errorText = nil
        }
    }
}

/// 服务卡片
private struct ServiceCard: View {
    let metrics: ScreenMetrics
    let title: String
    let subtitle: String
    let detail: String
    let icon: String
    let accent: Color
    let locked: Bool
    let badge: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: metrics.s(14)) {
                ZStack {
                    Circle()
                        .fill(accent.opacity(locked ? 0.08 : 0.14))
                        .frame(width: metrics.s(48), height: metrics.s(48))
                    Image(systemName: locked ? "lock.fill" : icon)
                        .font(.system(size: metrics.s(19), weight: .medium))
                        .foregroundStyle(accent.opacity(locked ? 0.55 : 1))
                }

                VStack(alignment: .leading, spacing: metrics.s(5)) {
                    HStack(spacing: metrics.s(7)) {
                        Text(title)
                            .font(.system(size: metrics.f(17), weight: .semibold))
                            .foregroundStyle(.white.opacity(locked ? 0.55 : 1))
                        if let badge {
                            Text(badge.uppercased())
                                .font(.system(size: metrics.f(9), weight: .semibold))
                                .kerning(metrics.f(1.1))
                                .foregroundStyle(accent)
                                .padding(.horizontal, metrics.s(6))
                                .padding(.vertical, metrics.s(3))
                                .overlay(
                                    Capsule().strokeBorder(accent.opacity(0.4), lineWidth: 1)
                                )
                        }
                    }

                    Text(subtitle)
                        .font(.system(size: metrics.f(10), weight: .medium))
                        .kerning(metrics.f(2.2))
                        .foregroundStyle(.white.opacity(0.3))

                    Text(detail)
                        .font(Typo.caption(metrics))
                        .foregroundStyle(.white.opacity(locked ? 0.34 : 0.52))
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                        .padding(.top, metrics.s(2))
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: metrics.f(12), weight: .semibold))
                    .foregroundStyle(.white.opacity(locked ? 0.16 : 0.35))
                    .padding(.top, metrics.s(6))
            }
            .padding(metrics.s(16))
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(accent.opacity(locked ? 0.02 : 0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(accent.opacity(locked ? 0.12 : 0.28), lineWidth: 1)
                    )
            )
            .opacity(locked ? 0.78 : 1)
        }
        .buttonStyle(.plain)
    }
}
