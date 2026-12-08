import UIKit

/// 统一的触觉反馈封装。
/// 集中管理可以避免在视图里散落 UIImpactFeedbackGenerator 的初始化开销，
/// 并保证所有页面的反馈强度一致。
enum Haptics {
    /// 轻点：按钮、切换页
    static func tap() {
        let g = UIImpactFeedbackGenerator(style: .soft)
        g.prepare()
        g.impactOccurred()
    }

    /// 选择变化：翻页
    static func select() {
        let g = UISelectionFeedbackGenerator()
        g.prepare()
        g.selectionChanged()
    }

    /// 成功：激活通过、行程确认
    static func success() {
        let g = UINotificationFeedbackGenerator()
        g.prepare()
        g.notificationOccurred(.success)
    }

    /// 失败：激活码错误、网络异常
    static func error() {
        let g = UINotificationFeedbackGenerator()
        g.prepare()
        g.notificationOccurred(.error)
    }
}
