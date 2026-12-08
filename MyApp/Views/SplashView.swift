import SwiftUI
import Foundation
import Combine

/// Splash: logo fades in, halo breathes, ring rotates, then auto-advances after 3s.
struct SplashView: View {
    @EnvironmentObject private var flow: AppFlow

    @State private var appeared = false
    @State private var breathe = false
    @State private var ringRotation = 0.0
    @State private var textReveal = false
    @State private var exitFade = false
    @State private var shimmer = false

    private let shimmerTick = Timer.publish(every: 2.2, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            let m = ScreenMetrics(width: geo.size.width, height: geo.size.height)
            // Logo 宽度跟随屏幕：小屏不再顶满，大屏也不会显得空
            let logoW = min(geo.size.width * 0.58, geo.size.height * 0.34)
            let halo = logoW * 1.75
            let ringOuter = logoW * 1.46
            let ringInner = logoW * 1.18

            ZStack {
                BrandBackground(showLogo: false)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(red: 0.98, green: 0.72, blue: 0.58).opacity(0.22),
                                     Color(red: 0.95, green: 0.34, blue: 0.50).opacity(0.10),
                                     .clear],
                            center: .center,
                            startRadius: 10,
                            endRadius: halo * 0.54
                        )
                    )
                    .frame(width: halo, height: halo)
                    .scaleEffect(breathe ? 1.12 : 0.90)
                    .opacity(breathe ? 0.95 : 0.45)
                    .blur(radius: 6)

                Circle()
                    .trim(from: 0, to: 0.30)
                    .stroke(
                        AngularGradient(
                            colors: [.white.opacity(0), .white.opacity(0.55), .white.opacity(0)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
                    )
                    .frame(width: ringOuter, height: ringOuter)
                    .rotationEffect(.degrees(ringRotation))
                    .opacity(appeared ? 0.55 : 0)

                Circle()
                    .trim(from: 0.5, to: 0.72)
                    .stroke(Color.white.opacity(0.14),
                            style: StrokeStyle(lineWidth: 0.8, lineCap: .round))
                    .frame(width: ringInner, height: ringInner)
                    .rotationEffect(.degrees(-ringRotation * 0.6))
                    .opacity(appeared ? 0.8 : 0)

                VStack(spacing: m.s(26)) {
                    LogoMark(size: logoW, opacity: appeared ? 1 : 0, glow: appeared)
                        .scaleEffect(appeared ? 1 : 0.74)
                        .overlay(
                            LinearGradient(
                                colors: [.clear, .white.opacity(shimmer ? 0.28 : 0.0), .clear],
                                startPoint: shimmer ? .topLeading : .bottomTrailing,
                                endPoint: shimmer ? .bottomTrailing : .topLeading
                            )
                            .mask(LogoMark(size: logoW, opacity: 1))
                            .allowsHitTesting(false)
                        )

                    VStack(spacing: m.s(13)) {
                        Rectangle()
                            .fill(
                                LinearGradient(colors: [.clear, .white.opacity(0.42), .clear],
                                               startPoint: .leading, endPoint: .trailing)
                            )
                            .frame(width: textReveal ? logoW * 0.52 : 0, height: 0.8)

                        Text("CIPHER")
                            .font(.system(size: m.f(12), weight: .regular))
                            .kerning(m.f(7))
                            .foregroundStyle(.white.opacity(0.58))

                        Text("PRIVATE ITINERARY")
                            .font(.system(size: m.f(9), weight: .regular))
                            .kerning(m.f(3.4))
                            .foregroundStyle(.white.opacity(0.28))
                    }
                    .opacity(textReveal ? 1 : 0)
                    .offset(y: textReveal ? 0 : 12)
                }
                .opacity(exitFade ? 0 : 1)
                .offset(y: exitFade ? -14 : 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .onAppear { runAnimation() }
        .onReceive(shimmerTick) { _ in
            shimmer = false
            withAnimation(.easeInOut(duration: 1.0)) { shimmer = true }
        }
    }

    private func runAnimation() {
        withAnimation(.easeOut(duration: 1.0)) { appeared = true }
        withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { breathe = true }
        withAnimation(.linear(duration: 4.2).repeatForever(autoreverses: false)) { ringRotation = 360 }
        withAnimation(.easeOut(duration: 0.9).delay(0.5)) { textReveal = true }

        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            withAnimation(.easeInOut(duration: 0.45)) { exitFade = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                flow.finishSplash()
            }
        }
    }
}
