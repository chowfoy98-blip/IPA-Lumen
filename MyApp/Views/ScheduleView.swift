import SwiftUI

/// Itinerary: one card per page, horizontal paging.
struct ScheduleView: View {
    @EnvironmentObject private var flow: AppFlow
    @State private var index = 0

    private var steps: [ScheduleStep] { flow.schedule?.steps ?? [] }

    /// 倒计时目标：优先用后台填的 startAt，否则按第一项的时间推算
    private var target: Date? {
        flow.schedule?.resolvedStartAt
    }

    var body: some View {
        GeometryReader { geo in
            let m = ScreenMetrics(width: geo.size.width, height: geo.size.height)
            ZStack {
                BrandBackground(showLogo: false)

                if steps.isEmpty {
                    EmptyScheduleView(metrics: m)
                } else {
                    TabView(selection: $index) {
                        ForEach(Array(steps.enumerated()), id: \.element.id) { idx, step in
                            StepPageView(step: step, index: idx, total: steps.count, metrics: m)
                                .tag(idx)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .ignoresSafeArea(edges: .bottom)

                    // 半透明倒计时遮罩：覆盖整页，底层行程文字仍可见
                    CountdownOverlay(target: target, metrics: m)
                        .transition(.opacity)

                    VStack {
                        Spacer()
                        PageIndicator(count: steps.count, current: index, metrics: m)
                            .padding(.bottom, m.s(24))
                    }
                }

                // 返回：行程页不再是终点，需要回到首页或等待页
                VStack {
                    HStack {
                        Button {
                            Haptics.tap()
                            flow.stage = flow.scheduleBack
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: m.f(13), weight: .semibold))
                                Text("Back")
                                    .font(.system(size: m.f(13)))
                            }
                            .foregroundStyle(.white.opacity(0.75))
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.35))
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                            )
                        }
                        Spacer()
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.top, m.s(6))
                    Spacer()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea(edges: .bottom)
        .onChange(of: index) { _ in
            Haptics.select()
        }
        .onAppear {
            if index >= steps.count { index = max(0, steps.count - 1) }
        }
    }

}

/// One itinerary page.
struct StepPageView: View {
    let step: ScheduleStep
    let index: Int
    let total: Int
    let metrics: ScreenMetrics

    @State private var appeared = false
    @State private var imageLoaded = false

    var body: some View {
        let m = metrics
        // 图片高度跟随屏幕，避免小屏把正文挤到屏幕外
        let imageHeight = min(m.height * 0.34, 320)

        ZStack {
            BrandBackground(showLogo: false)

            Text(String(format: "%02d", index + 1))
                .font(.system(size: min(m.width * 0.56, 240), weight: .ultraLight, design: .serif))
                .foregroundStyle(Color.white.opacity(0.035))
                .offset(x: m.width * 0.20, y: -m.height * 0.20)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    if let img = step.image, !img.isEmpty, let url = URL(string: img) {
                        ZStack {
                            StepImageSkeleton()
                                .opacity(imageLoaded ? 0 : 1)

                            AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.35))) { phase in
                                switch phase {
                                case .success(let image):
                                    image.resizable().scaledToFill()
                                        .transition(.opacity)
                                        .onAppear {
                                            withAnimation(.easeOut(duration: 0.35)) { imageLoaded = true }
                                        }
                                case .empty:
                                    StepImageSkeleton()
                                default:
                                    StepImagePlaceholder()
                                }
                            }
                        }
                        .frame(height: imageHeight)
                        .clipped()
                        .overlay(
                            LinearGradient(colors: [.clear, Color(red: 0.05, green: 0.04, blue: 0.08)],
                                           startPoint: .center, endPoint: .bottom)
                        )
                        .padding(.bottom, m.s(24))
                    }

                    VStack(alignment: .leading, spacing: m.s(15)) {
                        HStack(spacing: 10) {
                            Text(String(format: "%02d", index + 1))
                                .font(.system(size: m.f(12), weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(red: 1, green: 0.5, blue: 0.6))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule().strokeBorder(
                                        Color(red: 1, green: 0.5, blue: 0.6).opacity(0.45),
                                        lineWidth: 1
                                    )
                                )

                            Text(step.subtitle)
                                .font(.system(size: m.f(11.5), weight: .medium))
                                .kerning(m.f(2.6))
                                .foregroundStyle(.white.opacity(0.45))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }

                        Text(step.title)
                            .font(.system(size: m.f(32), weight: .semibold, design: .serif))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)

                        Rectangle()
                            .fill(
                                LinearGradient(colors: [Color(red: 0.98, green: 0.34, blue: 0.50).opacity(0.9), .clear],
                                               startPoint: .leading, endPoint: .trailing)
                            )
                            .frame(width: 90, height: 2)

                        if let time = step.displayTime, !time.isEmpty {
                            Label(time, systemImage: "clock")
                                .font(.system(size: m.f(14)))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        if let loc = step.location, !loc.isEmpty {
                            Label(loc, systemImage: "mappin.and.ellipse")
                                .font(.system(size: m.f(14)))
                                .foregroundStyle(.white.opacity(0.6))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let addr = step.addressLine, !addr.isEmpty {
                            Label(addr, systemImage: "map")
                                .font(.system(size: m.f(14)))
                                .foregroundStyle(.white.opacity(0.6))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let dress = step.dressCode, !dress.isEmpty {
                            Label(dress, systemImage: "tshirt")
                                .font(.system(size: m.f(14)))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        if let menu = step.menuRange, !menu.isEmpty {
                            Label(menu, systemImage: "fork.knife")
                                .font(.system(size: m.f(14)))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        if let spend = step.spendEst, !spend.isEmpty {
                            Label("Est. $\(spend) per person", systemImage: "creditcard")
                                .font(.system(size: m.f(14), weight: .medium))
                                .foregroundStyle(Color(red: 1, green: 0.62, blue: 0.72))
                        }

                        Text(step.body)
                            .font(.system(size: m.f(16)))
                            .lineSpacing(m.f(8))
                            .foregroundStyle(.white.opacity(0.82))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 6)
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.bottom, m.s(100))
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 18)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.55)) { appeared = true }
        }
    }
}

struct StepImageSkeleton: View {
    @State private var shimmer = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.13, green: 0.09, blue: 0.15),
                         Color(red: 0.07, green: 0.05, blue: 0.09)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )

            GeometryReader { geo in
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, Color.white.opacity(0.06), .clear],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )
                    .offset(x: shimmer ? geo.size.width : -geo.size.width)
                    .blur(radius: 18)
            }

            ProgressView()
                .tint(.white.opacity(0.35))
                .scaleEffect(0.9)
        }
        .clipped()
        .onAppear {
            withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
                shimmer = true
            }
        }
    }
}

struct StepImagePlaceholder: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.16, green: 0.08, blue: 0.16),
                         Color(red: 0.08, green: 0.05, blue: 0.10)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            VStack(spacing: 10) {
                Image(systemName: "photo")
                    .font(.system(size: 28, weight: .light))
                Text("Image unavailable")
                    .font(.system(size: 12))
            }
            .foregroundStyle(.white.opacity(0.25))
        }
    }
}

struct PageIndicator: View {
    let count: Int
    let current: Int
    let metrics: ScreenMetrics

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == current
                          ? Color(red: 0.98, green: 0.34, blue: 0.50)
                          : Color.white.opacity(0.22))
                    .frame(width: i == current ? metrics.s(22) : metrics.s(7), height: metrics.s(7))
                    .animation(.spring(response: 0.35, dampingFraction: 0.75), value: current)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            Capsule().fill(.ultraThinMaterial)
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        )
    }
}

struct EmptyScheduleView: View {
    let metrics: ScreenMetrics

    var body: some View {
        VStack(spacing: metrics.s(15)) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: metrics.s(40), weight: .light))
                .foregroundStyle(.white.opacity(0.3))
            Text("Your itinerary is being prepared")
                .font(.system(size: metrics.f(17), weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
            Text("Your concierge is filling in the details.")
                .font(.system(size: metrics.f(13)))
                .foregroundStyle(.white.opacity(0.35))
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, metrics.hPadding)
    }
}
