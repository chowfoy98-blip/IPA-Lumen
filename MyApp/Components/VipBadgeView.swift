import SwiftUI

/// Membership tier badge shown on the home screen.
struct VipBadgeView: View {
    let vip: VipStatus
    let metrics: ScreenMetrics

    private var color: Color {
        switch vip.tier {
        case "Silver": return Color(red: 0.76, green: 0.82, blue: 0.88)
        case "Gold": return Color(red: 0.95, green: 0.72, blue: 0.28)
        case "Platinum": return Color(red: 0.47, green: 0.82, blue: 0.78)
        case "Diamond": return Color(red: 0.39, green: 0.73, blue: 0.95)
        case "Titanium": return Color(red: 0.79, green: 0.64, blue: 0.93)
        default: return Color.white.opacity(0.62)
        }
    }

    private static let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoPlain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private static let display: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMM d, yyyy"
        return f
    }()

    private var expiryText: String? {
        if vip.tier == "Titanium" { return "Lifetime member" }
        guard let raw = vip.expiresAt else { return nil }
        // 服务端返回带毫秒的 ISO8601，两种格式都要能解析
        let date = Self.isoFractional.date(from: raw) ?? Self.isoPlain.date(from: raw)
        guard let date else { return nil }
        return "Valid until " + Self.display.string(from: date)
    }

    var body: some View {
        HStack(spacing: metrics.s(8)) {
            Image(systemName: vip.tier == "Member" ? "person.crop.circle" : "crown.fill")
                .font(.system(size: metrics.f(13), weight: .semibold))

            VStack(alignment: .leading, spacing: 2) {
                Text(vip.tier)
                    .font(.system(size: metrics.f(14), weight: .semibold))
                if let expiryText {
                    Text(expiryText)
                        .font(.system(size: metrics.f(10), weight: .medium))
                        .foregroundStyle(.white.opacity(0.56))
                }
            }
        }
        .foregroundStyle(color)
        .padding(.horizontal, metrics.s(14))
        .padding(.vertical, metrics.s(8))
        .background(color.opacity(0.10))
        .overlay(Capsule().strokeBorder(color.opacity(0.34), lineWidth: 1))
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Membership: \(vip.tier)\(expiryText.map { ", \($0)" } ?? "")")
    }
}
