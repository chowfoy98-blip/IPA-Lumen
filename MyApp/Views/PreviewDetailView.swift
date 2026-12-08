import SwiftUI

/// 预选行程详情：顶部返回栏 + 单页内容 + 底部「查看套餐优惠」。
struct PreviewDetailView: View {
    @EnvironmentObject private var flow: AppFlow
    @Environment(\.dismiss) private var dismiss

    @State private var showOffers = false
    @State private var appeared = false

    private var plan: PreviewPlan? { flow.preview }
    private var packages: [OfferPackage] { plan?.packages ?? [] }

    var body: some View {
        GeometryReader { geo in
            let m = ScreenMetrics(width: geo.size.width, height: geo.size.height)
            ZStack {
                BrandBackground(showLogo: false)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // 顶部导航：始终可见，不被状态栏遮挡
                    HStack(spacing: m.s(10)) {
                        Button {
                            Haptics.tap()
                            dismiss()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: m.f(13), weight: .semibold))
                                Text("Back")
                                    .font(.system(size: m.f(14)))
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

                        if let v = plan?.version {
                            Text("v\(v)")
                                .font(.system(size: m.f(11), weight: .medium))
                                .foregroundStyle(.white.opacity(0.35))
                        }
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.top, m.s(6))
                    .padding(.bottom, m.s(8))

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 0) {
                            if let img = plan?.image, !img.isEmpty, let url = URL(string: img) {
                                AsyncImage(url: url) { phase in
                                    switch phase {
                                    case .success(let image):
                                        image.resizable().scaledToFill()
                                    default:
                                        StepImagePlaceholder()
                                    }
                                }
                                .frame(height: min(m.height * 0.26, 240))
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                                )
                                .padding(.horizontal, m.hPadding)
                                .padding(.bottom, m.s(18))
                            }

                            VStack(alignment: .center, spacing: m.s(13)) {
                                Text("PREVIEW")
                                    .font(.system(size: m.f(10), weight: .semibold))
                                    .kerning(m.f(2.4))
                                    .foregroundStyle(Color(red: 1, green: 0.5, blue: 0.6))
                                    .padding(.horizontal, m.s(9))
                                    .padding(.vertical, m.s(4))
                                    .background(
                                        Capsule().strokeBorder(
                                            Color(red: 1, green: 0.5, blue: 0.6).opacity(0.45),
                                            lineWidth: 1
                                        )
                                    )

                                Text(plan?.title ?? "")
                                    .font(.system(size: m.f(27), weight: .semibold, design: .serif))
                                    .foregroundStyle(.white)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text(plan?.subtitle ?? "")
                                    .font(.system(size: m.f(10.5), weight: .medium))
                                    .kerning(m.f(2.2))
                                    .foregroundStyle(.white.opacity(0.45))
                                    .multilineTextAlignment(.center)

                                Rectangle()
                                    .fill(
                                        LinearGradient(
                                            colors: [.clear,
                                                     Color(red: 0.98, green: 0.34, blue: 0.50).opacity(0.9),
                                                     .clear],
                                            startPoint: .leading, endPoint: .trailing
                                        )
                                    )
                                    .frame(width: m.s(110), height: 2)
                                    .padding(.vertical, m.s(2))

                                Text(plan?.body ?? "")
                                    .font(.system(size: m.f(15.5)))
                                    .lineSpacing(m.f(7))
                                    .foregroundStyle(.white.opacity(0.82))
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.top, 2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, m.hPadding)
                            .padding(.bottom, m.s(22))
                        }
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 12)
                    }

                    // 底部按钮：始终可见
                    VStack(spacing: m.s(9)) {
                        Button {
                            showOffers = true
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: "tag")
                                Text(packages.isEmpty ? "No Package Offers" : "View Package Offers")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(enabled: !packages.isEmpty))
                        .disabled(packages.isEmpty)
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.top, m.s(10))
                    .padding(.bottom, m.s(10))
                }
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.45)) { appeared = true }
        }
        .sheet(isPresented: $showOffers) {
            PackageOfferView(packages: packages, metricsSource: nil)
                .environmentObject(flow)
        }
    }
}

/// 套餐报价弹窗
struct PackageOfferView: View {
    @EnvironmentObject private var flow: AppFlow
    @Environment(\.dismiss) private var dismiss
    let packages: [OfferPackage]
    let metricsSource: ScreenMetrics?

    @State private var selecting: String?

    var body: some View {
        GeometryReader { geo in
            let m = metricsSource ?? ScreenMetrics(width: geo.size.width, height: geo.size.height)
            ZStack {
                Color(red: 0.07, green: 0.05, blue: 0.10).ignoresSafeArea()

                VStack(spacing: 0) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: m.s(3)) {
                            Text("Package Offers")
                                .font(.system(size: m.f(19), weight: .semibold))
                                .foregroundStyle(.white)
                            Text("Choose one to continue")
                                .font(.system(size: m.f(11.5)))
                                .foregroundStyle(.white.opacity(0.4))
                        }
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: m.f(12), weight: .semibold))
                                .foregroundStyle(.white.opacity(0.5))
                                .padding(m.s(8))
                                .background(Circle().fill(Color.white.opacity(0.06)))
                        }
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.top, m.s(16))
                    .padding(.bottom, m.s(12))

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: m.s(12)) {
                            ForEach(packages) { pkg in
                                packageCard(pkg, m)
                            }

                            if packages.isEmpty {
                                Text("No package offers yet.")
                                    .font(.system(size: m.f(13)))
                                    .foregroundStyle(.white.opacity(0.4))
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.vertical, m.s(30))
                            }
                        }
                        .padding(.horizontal, m.hPadding)
                        .padding(.bottom, m.s(24))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func packageCard(_ pkg: OfferPackage, _ m: ScreenMetrics) -> some View {
        VStack(alignment: .leading, spacing: m.s(9)) {
            HStack(alignment: .firstTextBaseline) {
                Text(pkg.name)
                    .font(.system(size: m.f(15.5), weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(pkg.price)
                    .font(.system(size: m.f(16), weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(red: 1, green: 0.62, blue: 0.70))
            }

            if let note = pkg.note, !note.isEmpty {
                Text(note)
                    .font(.system(size: m.f(11.5)))
                    .foregroundStyle(.white.opacity(0.45))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let items = pkg.items, !items.isEmpty {
                VStack(spacing: m.s(5)) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        HStack {
                            Text(item.label)
                                .font(.system(size: m.f(12)))
                                .foregroundStyle(.white.opacity(0.6))
                            Spacer()
                            Text(item.amount)
                                .font(.system(size: m.f(12), design: .rounded))
                                .foregroundStyle(.white.opacity(0.5))
                        }
                    }
                }
                .padding(.top, m.s(2))
            }

            Button {
                selecting = pkg.id
                Task {
                    await flow.choosePackage(pkg.id)
                    selecting = nil
                    dismiss()
                }
            } label: {
                HStack(spacing: 8) {
                    if selecting == pkg.id {
                        ProgressView().tint(.white).scaleEffect(0.8)
                    }
                    Text(selecting == pkg.id ? "Submitting" : "Confirm Selection")
                }
            }
            .buttonStyle(PrimaryButtonStyle(enabled: selecting == nil))
            .disabled(selecting != nil)
            .padding(.top, m.s(4))
        }
        .padding(m.s(15))
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
    }
}
