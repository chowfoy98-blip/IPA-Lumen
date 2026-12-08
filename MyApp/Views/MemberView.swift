import SwiftUI

/// 会员认证：展示等级 + 申请认证（选择等级 → 提交 → 等待后台确认）
struct MemberView: View {
    @EnvironmentObject private var flow: AppFlow
    @State private var appeared = false
    @State private var showRequest = false
    @State private var chosen = "Gold"

    private let tiers = ["Member", "Silver", "Gold", "Platinum", "Diamond", "Titanium"]
    private let requestable = ["Silver", "Gold", "Platinum", "Diamond", "Titanium"]

    private var currentIndex: Int {
        tiers.firstIndex(of: flow.vip.tier) ?? 0
    }

    private var isPending: Bool {
        flow.vipRequest?.status == "pending"
    }

    private var expiryText: String {
        if flow.vip.tier == "Titanium" { return "Lifetime membership" }
        guard let raw = flow.vip.expiresAt else { return "No expiry on record" }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let d = f.date(from: raw) ?? ISO8601DateFormatter().date(from: raw)
        guard let d else { return raw }
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US")
        out.dateFormat = "MMM d, yyyy"
        return "Valid until " + out.string(from: d)
    }

    var body: some View {
        GeometryReader { geo in
            let m = ScreenMetrics(width: geo.size.width, height: geo.size.height)
            ZStack {
                BrandBackground(showLogo: true, logoOpacity: 0.05)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    HStack {
                        Button {
                            Haptics.tap()
                            flow.stage = .home
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: m.f(13), weight: .semibold))
                                Text("Back").font(.system(size: m.f(14)))
                            }
                            .foregroundStyle(.white.opacity(0.7))
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            .background(
                                Capsule().fill(Color.white.opacity(0.06))
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
                            )
                        }
                        Spacer()
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.top, m.s(6))

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: m.s(18)) {
                            VStack(spacing: m.s(12)) {
                                Image(systemName: flow.vip.tier == "Member" ? "person.crop.circle" : "crown.fill")
                                    .font(.system(size: m.s(38), weight: .light))
                                    .foregroundStyle(.white.opacity(0.85))

                                Text(flow.vip.tier.uppercased())
                                    .font(.system(size: m.f(26), weight: .semibold, design: .serif))
                                    .kerning(m.f(3))
                                    .foregroundStyle(.white)

                                Text(expiryText)
                                    .font(.system(size: m.f(12.5)))
                                    .foregroundStyle(.white.opacity(0.5))
                            }
                            .padding(.top, m.s(16))

                            // 申请状态 / 申请入口
                            if isPending, let req = flow.vipRequest {
                                HStack(spacing: m.s(9)) {
                                    ProgressView().tint(.white.opacity(0.7)).scaleEffect(0.85)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Verification in progress")
                                            .font(.system(size: m.f(13.5), weight: .semibold))
                                            .foregroundStyle(.white.opacity(0.9))
                                        Text("Requested \(req.tier) · awaiting concierge approval")
                                            .font(.system(size: m.f(11.5)))
                                            .foregroundStyle(.white.opacity(0.45))
                                    }
                                    Spacer()
                                }
                                .padding(m.s(14))
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(Color.white.opacity(0.05))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                                        )
                                )
                                .padding(.horizontal, m.hPadding)
                            }

                            // 等级阶梯
                            VStack(spacing: m.s(8)) {
                                ForEach(Array(tiers.enumerated()), id: \.offset) { idx, t in
                                    HStack(spacing: m.s(10)) {
                                        Circle()
                                            .fill(idx <= currentIndex
                                                  ? Color(red: 0.98, green: 0.34, blue: 0.50)
                                                  : Color.white.opacity(0.15))
                                            .frame(width: m.s(7), height: m.s(7))

                                        Text(t)
                                            .font(.system(size: m.f(14), weight: idx == currentIndex ? .semibold : .regular))
                                            .foregroundStyle(idx <= currentIndex
                                                             ? .white.opacity(0.95)
                                                             : .white.opacity(0.35))

                                        Spacer()

                                        if idx == currentIndex {
                                            Text("CURRENT")
                                                .font(.system(size: m.f(9), weight: .semibold))
                                                .kerning(m.f(1.2))
                                                .foregroundStyle(Color(red: 1, green: 0.62, blue: 0.70))
                                                .padding(.horizontal, m.s(7))
                                                .padding(.vertical, m.s(3))
                                                .overlay(
                                                    Capsule().strokeBorder(
                                                        Color(red: 1, green: 0.62, blue: 0.70).opacity(0.45),
                                                        lineWidth: 1
                                                    )
                                                )
                                        }
                                    }
                                    .padding(.vertical, m.s(5))
                                }
                            }
                            .padding(m.s(16))
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(.ultraThinMaterial)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.11), lineWidth: 1)
                                    )
                            )
                            .padding(.horizontal, m.hPadding)

                            Button {
                                showRequest = true
                            } label: {
                                HStack(spacing: 9) {
                                    Image(systemName: "checkmark.shield")
                                    Text(isPending ? "Verification Pending" : "Apply for Verification")
                                }
                            }
                            .buttonStyle(PrimaryButtonStyle(enabled: !isPending))
                            .disabled(isPending)
                            .opacity(isPending ? 0.55 : 1)
                            .padding(.horizontal, m.hPadding)

                            if let reason = flow.errorText, !reason.isEmpty {
                                Text(reason)
                                    .font(.system(size: m.f(12)))
                                    .foregroundStyle(Color(red: 1, green: 0.45, blue: 0.45))
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, m.hPadding)
                            }

                            Text("Membership is verified by your concierge.\nChoose a level and apply — approval is manual.")
                                .font(.system(size: m.f(12)))
                                .foregroundStyle(.white.opacity(0.35))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, m.hPadding)
                                .padding(.bottom, m.s(24))
                        }
                        .opacity(appeared ? 1 : 0)
                    }
                }
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.45)) { appeared = true }
            flow.errorText = nil
        }
        .sheet(isPresented: $showRequest) {
            MemberRequestSheet(
                levels: requestable,
                current: flow.vip.tier,
                chosen: $chosen,
                isBusy: flow.isBusy
            ) {
                Task { await flow.requestVip(chosen) }
            }
            .environmentObject(flow)
        }
    }
}

/// 申请认证弹窗
struct MemberRequestSheet: View {
    @EnvironmentObject private var flow: AppFlow
    @Environment(\.dismiss) private var dismiss

    let levels: [String]
    let current: String
    @Binding var chosen: String
    let isBusy: Bool
    let onSubmit: () -> Void

    var body: some View {
        GeometryReader { geo in
            let m = ScreenMetrics(width: geo.size.width, height: geo.size.height)
            ZStack {
                Color(red: 0.07, green: 0.05, blue: 0.10).ignoresSafeArea()

                VStack(spacing: 0) {
                    HStack {
                        VStack(alignment: .leading, spacing: m.s(3)) {
                            Text("Apply for Verification")
                                .font(.system(size: m.f(18), weight: .semibold))
                                .foregroundStyle(.white)
                            Text("Current level: \(current)")
                                .font(.system(size: m.f(11.5)))
                                .foregroundStyle(.white.opacity(0.4))
                        }
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: m.f(12), weight: .semibold))
                                .foregroundStyle(.white.opacity(0.5))
                                .padding(m.s(8))
                                .background(Circle().fill(Color.white.opacity(0.06)))
                        }
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.top, m.s(16))
                    .padding(.bottom, m.s(10))

                    Picker("Level", selection: $chosen) {
                        ForEach(levels, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxHeight: m.s(170))
                    .padding(.horizontal, m.hPadding)

                    Text("Your request is reviewed manually. Your level updates once approved.")
                        .font(.system(size: m.f(11.5)))
                        .foregroundStyle(.white.opacity(0.35))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, m.hPadding)
                        .padding(.top, m.s(8))

                    Spacer(minLength: m.s(12))

                    VStack(spacing: m.s(6)) {
                        if let err = flow.errorText, !err.isEmpty {
                            Text(err)
                                .font(.system(size: m.f(12)))
                                .foregroundStyle(Color(red: 1, green: 0.45, blue: 0.45))
                                .multilineTextAlignment(.center)
                        }

                        Button {
                            onSubmit()
                        } label: {
                            HStack(spacing: 8) {
                                if isBusy { ProgressView().tint(.white).scaleEffect(0.85) }
                                Text(isBusy ? "Submitting" : "Submit Application")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(enabled: !isBusy))
                        .disabled(isBusy)
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.bottom, m.s(16))
                }
            }
        }
        .onChange(of: flow.vipRequest?.status) { status in
            if status == "pending" { dismiss() }
        }
    }
}
