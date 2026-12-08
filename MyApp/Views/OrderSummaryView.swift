import SwiftUI

/// 已选购商品清单（首页「Private Additions」进入）
struct OrderSummaryView: View {
    @EnvironmentObject private var flow: AppFlow
    @State private var appeared = false

    private var items: [OrderItem] { flow.privateOrder?.items ?? [] }

    var body: some View {
        GeometryReader { geo in
            let m = ScreenMetrics(width: geo.size.width, height: geo.size.height)
            ZStack {
                BrandBackground(showLogo: false)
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

                    VStack(spacing: m.s(5)) {
                        Text("Private Additions")
                            .font(.system(size: m.f(23), weight: .semibold, design: .serif))
                            .foregroundStyle(.white)
                        Text(items.isEmpty ? "Nothing added yet" : "\(items.count) item\(items.count > 1 ? "s" : "")")
                            .font(.system(size: m.f(12)))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .padding(.top, m.s(10))
                    .padding(.bottom, m.s(16))

                    if items.isEmpty {
                        VStack(spacing: m.s(14)) {
                            Spacer()
                            Image(systemName: "bag")
                                .font(.system(size: m.s(36), weight: .light))
                                .foregroundStyle(.white.opacity(0.25))
                            Text("You haven't added anything yet.")
                                .font(.system(size: m.f(14)))
                                .foregroundStyle(.white.opacity(0.55))
                            Spacer()
                        }
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: m.s(10)) {
                                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                                    HStack {
                                        Text(item.name)
                                            .font(.system(size: m.f(14.5), weight: .medium))
                                            .foregroundStyle(.white)
                                        Spacer()
                                        Text(item.price)
                                            .font(.system(size: m.f(14), weight: .semibold, design: .rounded))
                                            .foregroundStyle(Color(red: 1, green: 0.62, blue: 0.70))
                                    }
                                    .padding(m.s(14))
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(.ultraThinMaterial)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                                            )
                                    )
                                }
                            }
                            .padding(.horizontal, m.hPadding)
                            .padding(.bottom, m.s(16))
                            .opacity(appeared ? 1 : 0)
                        }
                    }

                    Button {
                        flow.openShop(from: .order)
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: "sparkles")
                            Text(items.isEmpty ? "Browse Collection" : "Add More Items")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(enabled: true))
                    .padding(.horizontal, m.hPadding)
                    .padding(.top, m.s(10))
                    .padding(.bottom, m.s(10))
                }
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.4)) { appeared = true }
        }
    }
}
