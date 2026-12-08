import SwiftUI

/// 屏幕尺寸令牌：所有布局尺寸都从这里派生，
/// 保证 iPhone SE（375×667）到 iPad（1024×1366）之间比例一致、不溢出也不空旷。
struct ScreenMetrics {
    let width: CGFloat
    let height: CGFloat

    /// 以 iPhone 14（390×844）为基准的缩放系数，上下夹紧避免极端设备失真
    var scale: CGFloat {
        let byWidth = width / 390
        let byHeight = height / 844
        let blended = (byWidth * 0.72) + (byHeight * 0.28)
        return min(max(blended, 0.80), 1.22)
    }

    /// 高度很紧凑的设备（SE / 带键盘时）需要压缩纵向留白
    var isCompactHeight: Bool { height < 720 }

    /// 左右安全边距：窄屏用固定值，宽屏按比例但不超过 44
    var hPadding: CGFloat {
        min(max(width * 0.062, 20), 44)
    }

    /// 内容最大宽度：iPad 上不要让卡片拉满整屏
    var contentMaxWidth: CGFloat {
        min(width - hPadding * 2, 520)
    }

    /// 纵向留白：紧凑屏压缩
    var vSpacing: CGFloat { isCompactHeight ? 16 : 30 }
    var topInset: CGFloat { isCompactHeight ? 24 : 56 }
    var bottomInset: CGFloat { isCompactHeight ? 20 : 38 }

    func s(_ value: CGFloat) -> CGFloat { value * scale }
    func f(_ value: CGFloat) -> CGFloat { value * scale }
}

/// 全屏容器：背景铺满，内容可滚动并始终垂直居中。
/// 键盘弹出时 ScrollView 自动避让，小屏不会顶出屏幕。
struct ScreenContainer<Background: View, Content: View>: View {
    @ViewBuilder var background: Background
    @ViewBuilder var content: (ScreenMetrics) -> Content

    var body: some View {
        GeometryReader { geo in
            let m = ScreenMetrics(width: geo.size.width, height: geo.size.height)
            ZStack {
                // 只有背景铺满全屏，内容遵守安全区，避免顶部被状态栏/刘海遮挡
                background
                    .ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    content(m)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: geo.size.height, alignment: .center)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .scrollDismissesKeyboard(.interactively)
            }
        }
    }
}

/// 常用排版 token，避免各页面字号各自为政
enum Typo {
    static func title(_ m: ScreenMetrics) -> Font { .system(size: m.f(27), weight: .semibold) }
    static func headline(_ m: ScreenMetrics) -> Font { .system(size: m.f(21), weight: .semibold) }
    static func body(_ m: ScreenMetrics) -> Font { .system(size: m.f(15)) }
    static func caption(_ m: ScreenMetrics) -> Font { .system(size: m.f(13)) }
    static func label(_ m: ScreenMetrics) -> Font { .system(size: m.f(11.5), weight: .medium) }
    static func mono(_ m: ScreenMetrics, size: CGFloat) -> Font {
        .system(size: m.f(size), weight: .medium, design: .monospaced)
    }
}
