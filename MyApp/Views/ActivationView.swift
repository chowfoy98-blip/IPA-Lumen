import SwiftUI
import UIKit

/// Access code entry screen.
struct ActivationView: View {
    @EnvironmentObject private var flow: AppFlow
    @FocusState private var focused: Bool
    @State private var shake: CGFloat = 0
    @State private var appeared = false
    /// Read once on appear so we don't trigger the paste banner every frame.
    @State private var clipboardCode: String?

    var body: some View {
        ScreenContainer {
            BrandBackground(showLogo: true, logoOpacity: 0.07)
        } content: { m in
            ZStack {
                // 点空白收起键盘
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { focused = false }

            VStack(spacing: 0) {
                Spacer(minLength: m.topInset)

                LogoMark(size: min(m.width * 0.30, 132), opacity: 0.95, glow: true)
                    .padding(.bottom, m.s(26))

                VStack(spacing: m.s(9)) {
                    Text("Enter Your Access Code")
                        .font(Typo.title(m))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Provided by your dedicated concierge")
                        .font(Typo.body(m))
                        .foregroundStyle(.white.opacity(0.5))
                        .multilineTextAlignment(.center)
                }
                .padding(.bottom, m.s(30))

                GlassCard {
                    VStack(alignment: .leading, spacing: m.s(12)) {
                        Text("ACCESS CODE")
                            .font(Typo.label(m))
                            .kerning(m.f(1.8))
                            .foregroundStyle(.white.opacity(0.45))

                        TextField("000000", text: $flow.code)
                            .keyboardType(.numberPad)
                            .textContentType(.oneTimeCode)
                            .submitLabel(.go)
                            .focused($focused)
                            .font(Typo.mono(m, size: 21))
                            .kerning(m.f(4))
                            .foregroundStyle(.white)
                            .tint(Color(red: 0.98, green: 0.34, blue: 0.50))
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                            .padding(.vertical, m.s(8))
                            .onChange(of: flow.code) { newValue in
                                // 只接受 6 位纯数字
                                let digits = newValue.filter { $0.isNumber }
                                if digits != newValue || digits.count > 6 {
                                    flow.code = String(digits.prefix(6))
                                }
                                // 输满 6 位自动提交，同时收起键盘
                                if digits.count == 6, !flow.isBusy {
                                    focused = false
                                    Task { await submit() }
                                }
                            }
                            .onSubmit {
                                guard !flow.code.isEmpty, !flow.isBusy else { return }
                                Task { await submit() }
                            }

                        Rectangle()
                            .fill(Color.white.opacity(0.18))
                            .frame(height: 1)

                        if let err = flow.errorText {
                            Text(err)
                                .font(Typo.caption(m))
                                .foregroundStyle(Color(red: 1, green: 0.45, blue: 0.45))
                                .fixedSize(horizontal: false, vertical: true)
                                .transition(.opacity)
                        }
                    }
                }
                .offset(x: shake)
                .padding(.horizontal, m.hPadding)

                if let c = clipboardCode {
                    Button {
                        flow.code = c
                        Haptics.tap()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.on.clipboard")
                            Text("Use code from clipboard")
                        }
                        .font(.system(size: m.f(12)))
                        .foregroundStyle(.white.opacity(0.5))
                    }
                    .padding(.top, m.s(11))
                    .transition(.opacity)
                }

                Button {
                    Task { await submit() }
                } label: {
                    HStack(spacing: 10) {
                        if flow.isBusy {
                            ProgressView().tint(.white).scaleEffect(0.85)
                        }
                        Text(flow.isBusy ? "Verifying" : "Continue")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(enabled: !flow.code.isEmpty && !flow.isBusy))
                .disabled(flow.code.isEmpty || flow.isBusy)
                .padding(.horizontal, m.hPadding)
                .padding(.top, m.s(18))

                Spacer(minLength: m.s(20))

                Text("Need a code? Contact your concierge.")
                    .font(.system(size: m.f(12)))
                    .foregroundStyle(.white.opacity(0.3))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, m.hPadding)
                    .padding(.bottom, m.bottomInset)
            }
            .frame(maxWidth: m.contentMaxWidth)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 16)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.6)) { appeared = true }
            clipboardCode = readClipboardCode()
            if flow.code.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { focused = true }
            }
        }
        .onChange(of: flow.errorText) { newValue in
            guard newValue != nil else { return }
            runShake()
        }
    }

    private func readClipboardCode() -> String? {
        guard let s = UIPasteboard.general.string else { return nil }
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard (4...32).contains(t.count), t != flow.code else { return nil }
        let ok = t.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
        return ok ? t : nil
    }

    private func submit() async {
        focused = false
        await flow.activate(input: flow.code)
    }

    private func runShake() {
        withAnimation(.easeInOut(duration: 0.08)) { shake = 8 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(.easeInOut(duration: 0.08)) { shake = -8 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { shake = 0 }
        }
    }
}
