import SwiftUI
import Combine

/// 行程页上的半透明倒计时遮罩：
/// 覆盖层本身半透明，底层行程文字仍然可见；只显示「天 / 时 / 分」。
struct CountdownOverlay: View {
    let target: Date?
    let metrics: ScreenMetrics

    @State private var now = Date()
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var remaining: (d: Int, h: Int, m: Int) {
        guard let target else { return (0, 0, 0) }
        let seconds = max(0, Int(target.timeIntervalSince(now)))
        return (seconds / 86400, (seconds % 86400) / 3600, (seconds % 3600) / 60)
    }

    private var remainingText: String {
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
        let time = DateFormatter()
        time.locale = Locale(identifier: "en_US")
        time.dateFormat = "h:mm a"
        return f.string(from: target) + " · " + time.string(from: target)
    }

    private var hasStarted: Bool {
        guard let target else { return false }
        return target.timeIntervalSince(now) <= 0
    }

    var body: some View {
        ZStack {
            // 中间更透，保证底层行程文字看得见；上下压暗，保证倒计时可读
            LinearGradient(
                colors: [
                    Color.black.opacity(0.66),
                    Color.black.opacity(0.30),
                    Color.black.opacity(0.66)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(spacing: metrics.s(10)) {
                Text("STARTS IN")
                    .font(.system(size: metrics.f(11), weight: .semibold))
                    .kerning(metrics.f(3.2))
                    .foregroundStyle(.white.opacity(0.62))

                if target == nil {
                    Text("Time to be confirmed")
                        .font(.system(size: metrics.f(19), weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                } else if hasStarted {
                    Text("Your evening has begun")
                        .font(.system(size: metrics.f(21), weight: .semibold))
                        .foregroundStyle(.white)
                } else {
                    Text(remainingText)
                        .font(.system(size: metrics.f(38), weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.55), radius: 8, y: 2)
                        .animation(.easeOut(duration: 0.25), value: remainingText)
                }

                if let targetText {
                    Text(targetText)
                        .font(.system(size: metrics.f(12)))
                        .foregroundStyle(.white.opacity(0.5))
                }

                // 每秒推进的细线，体现倒计时在走
                GeometryReader { geo in
                    Capsule()
                        .fill(Color.white.opacity(0.18))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(Color(red: 0.98, green: 0.34, blue: 0.50).opacity(0.9))
                                .frame(width: geo.size.width * tickProgress)
                        }
                }
                .frame(width: metrics.s(96), height: 2)
                .padding(.top, metrics.s(4))
                .opacity(target == nil || hasStarted ? 0 : 1)
            }
            .padding(.horizontal, metrics.hPadding)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
        .onReceive(tick) { now = $0 }
    }

    /// 当前分钟内走过的比例（每秒更新，细线持续移动）
    private var tickProgress: CGFloat {
        guard let target else { return 0 }
        let seconds = Int(target.timeIntervalSince(now))
        guard seconds > 0 else { return 1 }
        let inMinute = seconds % 60
        return CGFloat(60 - inMinute) / 60.0
    }
}
