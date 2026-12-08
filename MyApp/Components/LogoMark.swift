import SwiftUI
import UIKit

/// 品牌 Logo 组件。
/// - 有 `logo` 图片资源时按原始宽高比自适应（横版标识不会变形）
/// - 没有图片资源时回退到占位图形
struct LogoMark: View {
    /// 宽度基准（高度按图片比例自动换算）
    var size: CGFloat = 160
    var opacity: Double = 1.0
    var glow: Bool = false

    /// 实际图片的宽高比（宽 / 高）；没有图片时为 1
    private var aspect: CGFloat {
        guard let img = UIImage(named: "logo"), img.size.height > 0 else { return 1 }
        return img.size.width / img.size.height
    }

    var body: some View {
        Group {
            if UIImage(named: "logo") != nil {
                Image("logo")
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size / aspect)
            } else {
                PlaceholderLogo()
                    .frame(width: size, height: size)
            }
        }
        .opacity(opacity)
        .shadow(color: glow ? Color.white.opacity(0.32) : .clear,
                radius: glow ? 26 : 0)
    }
}

/// 占位 Logo：心形 + 双环，纯 SwiftUI 绘制，不依赖图片资源
struct PlaceholderLogo: View {
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                Circle()
                    .strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.85), .white.opacity(0.25)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: s * 0.035
                    )
                Circle()
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: s * 0.012)
                    .padding(s * 0.12)
                HeartShape()
                    .fill(
                        LinearGradient(colors: [Color(red: 1, green: 0.45, blue: 0.55),
                                                Color(red: 0.95, green: 0.18, blue: 0.38)],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .frame(width: s * 0.42, height: s * 0.40)
                    .offset(y: -s * 0.01)
                Text("C")
                    .font(.system(size: s * 0.15, weight: .semibold, design: .serif))
                    .foregroundStyle(.white.opacity(0.9))
                    .offset(y: s * 0.24)
            }
        }
    }
}

struct HeartShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: w * 0.5, y: h * 0.95))
        p.addCurve(to: CGPoint(x: 0, y: h * 0.33),
                   control1: CGPoint(x: w * 0.18, y: h * 0.78),
                   control2: CGPoint(x: 0, y: h * 0.55))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.22),
                   control1: CGPoint(x: 0, y: h * 0.02),
                   control2: CGPoint(x: w * 0.30, y: -h * 0.02))
        p.addCurve(to: CGPoint(x: w, y: h * 0.33),
                   control1: CGPoint(x: w * 0.70, y: -h * 0.02),
                   control2: CGPoint(x: w, y: h * 0.02))
        p.addCurve(to: CGPoint(x: w * 0.5, y: h * 0.95),
                   control1: CGPoint(x: w, y: h * 0.55),
                   control2: CGPoint(x: w * 0.82, y: h * 0.78))
        p.closeSubpath()
        return p
    }
}
