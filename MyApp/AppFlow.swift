import SwiftUI
import Combine

enum FlowStage: Equatable {
    case splash          // 开屏 3s
    case activation      // 输入 6 位数字激活码
    case service         // 选择服务（礼宾 / 贵宾）
    case preview         // 预选行程等待 → 查看 → 选套餐 → 等确认
    case shop            // 私密选购橱窗
    case order           // 已选购商品清单
    case member          // 会员认证
    case home            // 已确认后的默认首页
    case schedule        // 行程页
}

@MainActor
final class AppFlow: ObservableObject {
    @Published var stage: FlowStage = .splash
    @Published var code: String = ""

    /// 服务端计算的阶段：service | preview_waiting | preview | package_pending | schedule | rejected
    @Published var phase: String = "service"
    @Published var serviceType: String?
    @Published var preview: PreviewPlan?
    @Published var selectedPackage: String?
    /// 用户最近一次「刷新」拿到的版本号；小于服务端版本说明有新版未加载
    @Published var knownVersion: Int = 0

    @Published var vip: VipStatus = VipStatus(tier: "Member", grantedAt: nil, expiresAt: nil, expired: false)
    @Published var products: [Product] = []
    @Published var privateOrder: PrivateOrder?
    /// 进入行程页 / 橱窗前的来源页，用于返回
    @Published var scheduleBack: FlowStage = .home
    @Published var shopBack: FlowStage = .home
    @Published var vipRequest: VipRequest?
    @Published var schedule: Schedule?
    /// 女方回执：未请求 / 已通过 / 已拒绝（后台设置）
    @Published var partnerAck: String?
    @Published var statusMessage: String = ""
    @Published var errorText: String?
    @Published var isBusy = false
    @Published var networkHint: String?

    private var pollTask: Task<Void, Never>?
    private let codeKey = "yuehui.code.v1"
    private let scheduleKey = "yuehui.schedule.v1"
    private let vipKey = "yuehui.vip.v1"
    private let knownVersionKey = "yuehui.knownVersion.v1"

    init() {
        code = UserDefaults.standard.string(forKey: codeKey) ?? ""
        knownVersion = UserDefaults.standard.integer(forKey: knownVersionKey)
        if let data = UserDefaults.standard.data(forKey: vipKey),
           let cachedVip = try? JSONDecoder().decode(VipStatus.self, from: data) {
            vip = cachedVip
        }
        if let data = UserDefaults.standard.data(forKey: scheduleKey),
           let cached = try? JSONDecoder().decode(Schedule.self, from: data) {
            schedule = cached
        }
    }

    // MARK: - 开屏

    func finishSplash() {
        guard !code.isEmpty else {
            stage = .activation
            return
        }
        Task {
            await refreshStatus()
            // 冷启动时，行程已确认则进入新的默认首页
            if phase == "schedule", schedule != nil {
                stage = .home
            }
        }
    }

    // MARK: - 激活

    func activate(input: String) async {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorText = "Please enter your access code"
            return
        }
        guard !isBusy else { return }
        isBusy = true
        errorText = nil
        defer { isBusy = false }

        do {
            let res = try await API.shared.activate(code: trimmed)
            if let remoteVip = res.vip { setVip(remoteVip) }
            guard res.ok else {
                errorText = res.message ?? "That access code isn’t valid"
                Haptics.error()
                return
            }
            code = trimmed
            UserDefaults.standard.set(trimmed, forKey: codeKey)
            knownVersion = 0
            UserDefaults.standard.set(0, forKey: knownVersionKey)
            Haptics.success()
            await refreshStatus()
        } catch {
            errorText = error.localizedDescription
            Haptics.error()
        }
    }

    // MARK: - 选择服务

    func selectService(_ service: String) async {
        guard !code.isEmpty, !isBusy else { return }
        isBusy = true
        errorText = nil
        defer { isBusy = false }

        do {
            let res = try await API.shared.selectService(code: code, service: service)
            if let remoteVip = res.vip { setVip(remoteVip) }
            guard res.ok == true else {
                errorText = res.message ?? "Couldn’t select this service"
                Haptics.error()
                return
            }
            serviceType = res.serviceType ?? service
            Haptics.success()
            await refreshStatus()
        } catch let e as APIError {
            errorText = e.message
            Haptics.error()
        } catch {
            errorText = error.localizedDescription
            Haptics.error()
        }
    }

    // MARK: - 预选行程

    /// 用户点「刷新」：拉取最新版本并把 knownVersion 对齐
    func refreshPreview() async {
        guard !code.isEmpty else { return }
        do {
            let res = try await API.shared.refreshPreview(code: code)
            applyPreviewResponse(res, alignVersion: true)
            Haptics.tap()
        } catch {
            networkHint = "Connection unstable. Retrying…"
        }
    }

    /// 用户点「查看」：标记已查看该版本
    func markPreviewViewed() async {
        guard !code.isEmpty, let pv = preview else { return }
        do {
            _ = try await API.shared.markPreviewViewed(code: code, version: pv.version)
            await refreshStatus()
        } catch {
            networkHint = "Connection unstable. Retrying…"
        }
    }

    /// 选择套餐
    func choosePackage(_ packageId: String) async {
        guard !code.isEmpty, !isBusy else { return }
        isBusy = true
        errorText = nil
        defer { isBusy = false }

        do {
            let res = try await API.shared.selectPackage(code: code, packageId: packageId)
            guard res.ok == true else {
                errorText = res.message ?? "Couldn’t select this package"
                Haptics.error()
                return
            }
            selectedPackage = res.selectedPackage ?? packageId
            if let p = res.phase { phase = p }
            statusMessage = res.message ?? "Waiting for itinerary confirmation"
            Haptics.success()
            await refreshStatus()
        } catch let e as APIError {
            errorText = e.message
            Haptics.error()
        } catch {
            errorText = error.localizedDescription
            Haptics.error()
        }
    }

    /// 查看按钮是否可用：已确认 + 本地版本是最新
    var canViewPreview: Bool {
        guard let pv = preview else { return false }
        return pv.confirmed && knownVersion >= pv.version
    }

    /// 是否有新版未刷新
    var hasNewerVersion: Bool {
        guard let pv = preview else { return false }
        return knownVersion < pv.version
    }

    // MARK: - 状态同步

    @discardableResult
    func refreshStatus() async -> Bool {
        guard !code.isEmpty else { return false }
        do {
            let res = try await API.shared.status(code: code)
            networkHint = nil
            if let remoteVip = res.vip { setVip(remoteVip) }
            if let st = res.serviceType { serviceType = st }
            if let sp = res.selectedPackage { selectedPackage = sp }
            if let msg = res.message, !msg.isEmpty { statusMessage = msg }

            if let pv = res.preview {
                preview = pv
                // 首次对齐：如果本地还没记录过版本，直接采用服务端版本，避免立刻要求刷新
                if knownVersion == 0 {
                    setKnownVersion(pv.version)
                }
            }

            if let po = res.privateOrder { privateOrder = po }
            if let vr = res.vipRequest { vipRequest = vr }

            if let pa = res.partnerAck { partnerAck = pa }

            // 始终覆盖：服务端没有行程时清空，避免不同客户之间串数据
            if let s = res.schedule {
                cacheSchedule(s)
            } else {
                schedule = nil
                UserDefaults.standard.removeObject(forKey: scheduleKey)
            }

            applyPhase(res.phase ?? phase, state: res.state)

            if phase == "package_pending" || phase == "preview_waiting" {
                startPolling()
            } else if phase == "schedule" {
                stopPolling()
            }
            return true
        } catch {
            networkHint = "Connection unstable. Retrying…"
            return false
        }
    }

    private func applyPreviewResponse(_ res: SimpleResponse, alignVersion: Bool) {
        if let pv = res.preview {
            preview = pv
            if alignVersion { setKnownVersion(pv.version) }
            if knownVersion == 0 { setKnownVersion(pv.version) }
        }
        if let sp = res.selectedPackage { selectedPackage = sp }
        if let p = res.phase { phase = p }
    }

    private func applyPhase(_ newPhase: String, state: String?) {
        phase = newPhase
        switch newPhase {
        case "service":
            stage = .service
        case "preview_waiting", "preview", "package_pending", "rejected":
            stage = .preview
        case "schedule":
            // 用户正停在等待页/橱窗时不要强跳，让他自己点「查看行程」
            if stage == .preview || stage == .shop || stage == .member {
                break
            }
            stage = .schedule
        default:
            if state == "confirmed", schedule != nil {
                stage = .schedule
            } else {
                stage = .service
            }
        }
    }

    private func setKnownVersion(_ v: Int) {
        knownVersion = v
        UserDefaults.standard.set(v, forKey: knownVersionKey)
    }

    private func setVip(_ value: VipStatus) {
        vip = value
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: vipKey)
        }
    }

    // MARK: - 会员申请

    func requestVip(_ tier: String) async {
        guard !code.isEmpty, !isBusy else { return }
        isBusy = true
        errorText = nil
        defer { isBusy = false }
        do {
            let res = try await API.shared.requestVip(code: code, tier: tier)
            guard res.ok == true else {
                errorText = res.message ?? "Couldn’t submit your request"
                Haptics.error()
                return
            }
            vipRequest = res.vipRequest
            Haptics.success()
            await refreshStatus()
        } catch let e as APIError {
            errorText = e.message
            Haptics.error()
        } catch {
            errorText = error.localizedDescription
            Haptics.error()
        }
    }

    // MARK: - 页面跳转（记录来源，保证能返回）

    func openSchedule(from: FlowStage) {
        scheduleBack = from
        stage = .schedule
    }

    func openShop(from: FlowStage) {
        shopBack = from
        stage = .shop
        Task { await loadProducts() }
    }

    // MARK: - 私密商品

    func loadProducts() async {
        do {
            let res = try await API.shared.fetchProducts()
            products = res.products ?? []
        } catch {
            networkHint = "Connection unstable. Retrying…"
        }
    }

    /// 提交私密选购，成功后直接进入行程页
    func submitOrder(_ ids: [String]) async {
        guard !code.isEmpty, !isBusy else { return }
        isBusy = true
        errorText = nil
        defer { isBusy = false }

        do {
            let res = try await API.shared.submitOrder(code: code, items: ids)
            guard res.ok == true else {
                errorText = res.message ?? "Couldn’t submit your order"
                Haptics.error()
                return
            }
            if let o = res.privateOrder { privateOrder = o }
            if let s = res.schedule { cacheSchedule(s) }
            phase = res.phase ?? "schedule"
            Haptics.success()
            scheduleBack = .home
            stage = .schedule
        } catch let e as APIError {
            errorText = e.message
            Haptics.error()
        } catch {
            errorText = error.localizedDescription
            Haptics.error()
        }
    }

    // MARK: - 轮询（5s 起，网络差时退避到 20s）

    private func startPolling() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            var backoff: UInt64 = 5
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: backoff * 1_000_000_000)
                guard let self, !Task.isCancelled else { return }
                await self.refreshStatus()
                if self.stage == .schedule { break }
                if self.networkHint != nil {
                    backoff = min(backoff + 3, 20)
                } else {
                    backoff = 5
                }
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    func refreshOnForeground() {
        guard !code.isEmpty else { return }
        guard stage == .preview || stage == .schedule || stage == .home else { return }
        Task { await refreshStatus() }
    }

    // MARK: - 缓存

    private func cacheSchedule(_ s: Schedule) {
        schedule = s
        if let data = try? JSONEncoder().encode(s) {
            UserDefaults.standard.set(data, forKey: scheduleKey)
        }
    }

    func reset() {
        stopPolling()
        code = ""
        phase = "service"
        serviceType = nil
        preview = nil
        selectedPackage = nil
        knownVersion = 0
        schedule = nil
        statusMessage = ""
        errorText = nil
        networkHint = nil
        vip = VipStatus(tier: "Member", grantedAt: nil, expiresAt: nil, expired: false)
        products = []
        privateOrder = nil
        vipRequest = nil
        UserDefaults.standard.removeObject(forKey: codeKey)
        UserDefaults.standard.removeObject(forKey: scheduleKey)
        UserDefaults.standard.removeObject(forKey: vipKey)
        UserDefaults.standard.removeObject(forKey: knownVersionKey)
        stage = .activation
    }
}
