import SwiftUI

/// 通用背景：深色渐变 + 可选 Logo 淡化水印。
/// 水印尺寸默认随屏幕自动计算，避免固定值在大屏上空旷、小屏上溢出。
struct BrandBackground: View {
    var showLogo: Bool = true
    var logoOpacity: Double = 0.06
    /// 传入 0 表示按屏幕自动计算
    var logoSize: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let auto = min(geo.size.width * 1.02, geo.size.height * 0.60)
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.07, green: 0.05, blue: 0.09),
                        Color(red: 0.12, green: 0.06, blue: 0.12),
                        Color(red: 0.05, green: 0.04, blue: 0.08)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [Color(red: 0.95, green: 0.30, blue: 0.45).opacity(0.18), .clear],
                    center: .topTrailing,
                    startRadius: 10,
                    endRadius: max(geo.size.width, geo.size.height) * 0.72
                )

                if showLogo {
                    LogoMark(size: logoSize > 0 ? logoSize : auto, opacity: logoOpacity)
                        .blur(radius: 1.2)
                        .offset(y: -geo.size.height * 0.028)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }
}

/// 主按钮样式
struct PrimaryButtonStyle: ButtonStyle {
    var enabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: enabled
                            ? [Color(red: 0.98, green: 0.34, blue: 0.50),
                               Color(red: 0.90, green: 0.18, blue: 0.38)]
                            : [Color.white.opacity(0.12), Color.white.opacity(0.08)],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 玻璃卡片
struct GlassCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color.white.opacity(0.04))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                    )
            )
    }
}
