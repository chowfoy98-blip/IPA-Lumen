import SwiftUI

@main
struct MyAppApp: App {
    @StateObject private var flow = AppFlow()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(flow)
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                flow.refreshOnForeground()
            }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var flow: AppFlow

    var body: some View {
        ZStack {
            switch flow.stage {
            case .splash:
                SplashView()
                    .transition(.opacity)
            case .activation:
                ActivationView()
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            case .service:
                ServiceSelectView()
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            case .preview:
                PreviewWaitingView()
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            case .shop:
                PrivateShopView()
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            case .order:
                OrderSummaryView()
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            case .member:
                MemberView()
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            case .home:
                HomeView()
                    .transition(.opacity)
            case .schedule:
                ScheduleView()
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }

            // 顶部网络提示横幅：不阻塞操作，2.5s 自动消失
            if let hint = flow.networkHint {
                VStack {
                    NetworkBanner(text: hint)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    Spacer()
                }
                .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.45), value: flow.stage)
        .animation(.easeInOut(duration: 0.3), value: flow.networkHint)
    }
}

/// 顶部轻提示横幅
struct NetworkBanner: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 12, weight: .medium))
            Text(text)
                .font(.system(size: 12, weight: .medium))
        }
        .foregroundStyle(.white.opacity(0.85))
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            Capsule().fill(Color.black.opacity(0.55))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        )
    }
}
