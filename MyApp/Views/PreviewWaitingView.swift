import SwiftUI
import Combine

/// 预选行程等待页：
/// - preview_waiting / preview：查看预选 + 刷新
/// - package_pending：查看行程（待管理员确认）+ 私密选购
struct PreviewWaitingView: View {
    @EnvironmentObject private var flow: AppFlow
    @State private var spin = false
    @State private var dots = 0
    @State private var appeared = false
    @State private var showDetail = false

    private let dotTick = Timer.publish(every: 0.45, on: .main, in: .common).autoconnect()

    private var phase: String { flow.phase }

    private var headline: String {
        switch phase {
        case "preview": return "Your Itinerary Is Ready"
        case "package_pending": return "Awaiting Itinerary Confirmation"
        case "schedule": return "Your Itinerary Is Confirmed"
        case "rejected": return "Request Declined"
        default: return "Preparing Your Itinerary"
        }
    }

    private var detailText: String {
        if phase == "rejected" {
            return flow.statusMessage.isEmpty ? "Please contact your concierge." : flow.statusMessage
        }
        if phase == "schedule" {
            return "Your itinerary is ready. Tap View Itinerary to open it."
        }
        if phase == "package_pending" {
            if let id = flow.selectedPackage,
               let pkg = flow.preview?.packages?.first(where: { $0.id == id }) {
                return "Your selection: \(pkg.name) · \(pkg.price)\nPlease wait for your concierge to confirm your itinerary."
            }
            return "Please wait for your concierge to confirm your itinerary."
        }
        if flow.hasNewerVersion {
            return "A new itinerary is available.\nTap Refresh to load the latest version."
        }
        if phase == "preview" {
            return "Tap View to browse your itinerary and package offers."
        }
        return "Your itinerary and pre-selected services are being prepared.\nPlease wait for your concierge to confirm."
    }

    /// 行程是否已被管理员确认
    private var tripConfirmed: Bool { phase == "schedule" }

    var body: some View {
        ScreenContainer {
            BrandBackground(showLogo: true, logoOpacity: 0.05)
        } content: { m in
            VStack(spacing: m.vSpacing) {
                Spacer(minLength: m.topInset)

                if phase == "rejected" {
                    Image(systemName: "exclamationmark.circle")
                        .font(.system(size: m.s(46), weight: .light))
                        .foregroundStyle(Color(red: 1, green: 0.5, blue: 0.5).opacity(0.75))
                } else {
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.10), lineWidth: 2)
                            .frame(width: m.s(88), height: m.s(88))
                        Circle()
                            .trim(from: 0, to: 0.25)
                            .stroke(
                                LinearGradient(colors: [Color(red: 0.98, green: 0.34, blue: 0.50), .clear],
                                               startPoint: .top, endPoint: .bottom),
                                style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                            )
                            .frame(width: m.s(88), height: m.s(88))
                            .rotationEffect(.degrees(spin ? 360 : 0))
                    }
                }

                VStack(spacing: m.s(11)) {
                    Text(headline)
                        .font(Typo.headline(m))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, m.hPadding)

                    Text(String(repeating: "·", count: dots % 4 + 1))
                        .font(.system(size: m.f(17), weight: .bold))
                        .foregroundStyle(Color(red: 1, green: 0.55, blue: 0.65))
                        .animation(.easeInOut(duration: 0.3), value: dots)
                        .opacity(phase == "preview" || phase == "rejected" ? 0 : 1)

                    Text(detailText)
                        .font(Typo.caption(m))
                        .foregroundStyle(.white.opacity(0.45))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, m.hPadding)
                        .padding(.top, 2)
                }

                if phase == "preview" || phase == "package_pending" {
                    HStack(spacing: m.s(8)) {
                        Label(flow.serviceType == "vip" ? "VIP Service" : "Concierge Service",
                              systemImage: flow.serviceType == "vip" ? "crown.fill" : "bell.badge")
                            .font(.system(size: m.f(11.5), weight: .medium))
                            .foregroundStyle(.white.opacity(0.5))

                        if let v = flow.preview?.version {
                            Text("v\(v)")
                                .font(.system(size: m.f(10.5), weight: .medium))
                                .foregroundStyle(.white.opacity(0.3))
                        }
                    }
                    .padding(.top, m.s(2))
                }

                Spacer(minLength: m.s(20))

                VStack(spacing: m.s(12)) {
                    if phase == "package_pending" || phase == "schedule" {
                        // 确认套餐后：查看行程（需管理员确认）+ 私密选购
                        Button {
                            if tripConfirmed {
                                Haptics.success()
                                flow.openSchedule(from: .preview)
                            } else {
                                Haptics.error()
                            }
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: "map")
                                Text(tripConfirmed ? "View Itinerary" : "View Itinerary (Pending)")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(enabled: tripConfirmed))
                        .disabled(!tripConfirmed)
                        .opacity(tripConfirmed ? 1 : 0.55)

                        Button {
                            flow.openShop(from: .preview)
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: "bag")
                                Text("Private Selection")
                            }
                            .font(.system(size: m.f(15), weight: .medium))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, m.s(14))
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color(red: 0.98, green: 0.34, blue: 0.50).opacity(0.45), lineWidth: 1)
                            )
                        }

                        // 等待管理员确认行程时，同样需要刷新
                        Button {
                            Task { await flow.refreshStatus() }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.clockwise")
                                Text("Refresh")
                            }
                            .font(.system(size: m.f(15), weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, m.s(14))
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                            )
                        }
                    } else {
                        // 预选阶段：查看预选 + 刷新
                        Button {
                            Task {
                                await flow.markPreviewViewed()
                                showDetail = true
                            }
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: "doc.text.magnifyingglass")
                                Text("View Itinerary")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(enabled: flow.canViewPreview))
                        .disabled(!flow.canViewPreview)
                        .opacity(flow.canViewPreview ? 1 : 0.55)

                        Button {
                            Task { await flow.refreshPreview() }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.clockwise")
                                Text("Refresh")
                            }
                            .font(.system(size: m.f(15), weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, m.s(14))
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                            )
                        }
                    }

                    Button("Change access code") {
                        Haptics.tap()
                        flow.reset()
                    }
                    .font(.system(size: m.f(13)))
                    .foregroundStyle(.white.opacity(0.3))
                }
                .padding(.horizontal, m.hPadding)
                .padding(.bottom, m.bottomInset)
            }
            .frame(maxWidth: m.contentMaxWidth)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 16)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.55)) { appeared = true }
            withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) { spin = true }
        }
        .onReceive(dotTick) { _ in dots += 1 }
        .fullScreenCover(isPresented: $showDetail) {
            PreviewDetailView()
                .environmentObject(flow)
        }
    }
}
