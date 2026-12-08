import SwiftUI

/// 私密选购：橱窗商品，可多选，提交后直接进入行程页。
struct PrivateShopView: View {
    @EnvironmentObject private var flow: AppFlow
    @State private var selected: Set<String> = []
    @State private var appeared = false

    private var items: [Product] { flow.products }

    var body: some View {
        GeometryReader { geo in
            let m = ScreenMetrics(width: geo.size.width, height: geo.size.height)
            ZStack {
                BrandBackground(showLogo: false)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // 顶部栏
                    HStack(spacing: m.s(10)) {
                        Button {
                            Haptics.tap()
                            flow.stage = flow.shopBack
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

                        if !selected.isEmpty {
                            Text("\(selected.count) selected")
                                .font(.system(size: m.f(11.5), weight: .medium))
                                .foregroundStyle(Color(red: 1, green: 0.62, blue: 0.70))
                        }
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.top, m.s(6))
                    .padding(.bottom, m.s(10))

                    VStack(spacing: m.s(5)) {
                        Text("Private Selection")
                            .font(.system(size: m.f(23), weight: .semibold, design: .serif))
                            .foregroundStyle(.white)
                        Text("Add discreet extras to your evening.")
                            .font(.system(size: m.f(12)))
                            .foregroundStyle(.white.opacity(0.45))
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.bottom, m.s(14))

                    if items.isEmpty {
                        VStack(spacing: m.s(12)) {
                            ProgressView().tint(.white.opacity(0.5))
                            Text("Loading collection…")
                                .font(.system(size: m.f(12.5)))
                                .foregroundStyle(.white.opacity(0.4))
                        }
                        .frame(maxHeight: .infinity)
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVStack(spacing: m.s(12)) {
                                ForEach(items) { product in
                                    card(product, m)
                                }
                            }
                            .padding(.horizontal, m.hPadding)
                            .padding(.bottom, m.s(18))
                        }
                        .opacity(appeared ? 1 : 0)
                    }

                    // 底部提交
                    VStack(spacing: m.s(8)) {
                        Button {
                            Task { await flow.submitOrder(Array(selected)) }
                        } label: {
                            HStack(spacing: 9) {
                                if flow.isBusy {
                                    ProgressView().tint(.white).scaleEffect(0.85)
                                }
                                Text(flow.isBusy
                                     ? "Submitting"
                                     : (selected.isEmpty ? "Continue to Itinerary"
                                                          : "Submit \(selected.count) Item\(selected.count > 1 ? "s" : "")"))
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(enabled: !flow.isBusy))
                        .disabled(flow.isBusy)

                        if let err = flow.errorText {
                            Text(err)
                                .font(.system(size: m.f(12)))
                                .foregroundStyle(Color(red: 1, green: 0.45, blue: 0.45))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, m.hPadding)
                    .padding(.top, m.s(10))
                    .padding(.bottom, m.s(10))
                }
            }
        }
        .task {
            if flow.products.isEmpty { await flow.loadProducts() }
            withAnimation(.easeOut(duration: 0.4)) { appeared = true }
        }
    }

    @ViewBuilder
    private func card(_ p: Product, _ m: ScreenMetrics) -> some View {
        let isOn = selected.contains(p.id)

        Button {
            if isOn { selected.remove(p.id) } else { selected.insert(p.id) }
            Haptics.select()
        } label: {
            HStack(alignment: .top, spacing: m.s(13)) {
                ZStack {
                    if let img = p.image, !img.isEmpty, let url = URL(string: img) {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFill()
                            default:
                                StepImagePlaceholder()
                            }
                        }
                    } else {
                        StepImagePlaceholder()
                    }
                }
                .frame(width: m.s(84), height: m.s(84))
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: m.s(5)) {
                    Text(p.name)
                        .font(.system(size: m.f(15), weight: .semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    if let d = p.desc, !d.isEmpty {
                        Text(d)
                            .font(.system(size: m.f(11.5)))
                            .foregroundStyle(.white.opacity(0.45))
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }

                    if let price = p.price, !price.isEmpty {
                        Text(price)
                            .font(.system(size: m.f(14), weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(red: 1, green: 0.62, blue: 0.70))
                            .padding(.top, m.s(2))
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: m.s(20), weight: .light))
                    .foregroundStyle(isOn ? Color(red: 0.98, green: 0.34, blue: 0.50) : .white.opacity(0.25))
            }
            .padding(m.s(13))
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isOn ? Color(red: 0.98, green: 0.34, blue: 0.50).opacity(0.07) : .clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(
                                isOn
                                ? Color(red: 0.98, green: 0.34, blue: 0.50).opacity(0.55)
                                : Color.white.opacity(0.12),
                                lineWidth: 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
    }
}
