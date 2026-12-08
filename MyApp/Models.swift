import Foundation

// MARK: - 服务端数据模型（与 server/server.js 保持一致）

/// 请求体：只需编码
struct ActivateRequest: Encodable {
    let code: String
}

/// 激活响应：只需解码
struct ActivateResponse: Decodable {
    let ok: Bool
    let token: String?
    let vip: VipStatus?
    let message: String?
}

/// 状态响应：只需解码
struct StatusResponse: Decodable {
    let state: String          // idle | pending | confirmed | rejected | unknown
    let phase: String?         // service | preview_waiting | preview | package_pending | schedule | rejected
    let vip: VipStatus?
    let serviceType: String?
    let selectedPackage: String?
    let privateOrder: PrivateOrder?
    let vipRequest: VipRequest?
    let preview: PreviewPlan?
    let message: String?
    let schedule: Schedule?
    /// 女方回执：未请求 / 已通过 / 已拒绝
    let partnerAck: String?

    enum CodingKeys: String, CodingKey {
        case state, phase, vip, serviceType, selectedPackage, privateOrder
        case vipRequest, preview, message, schedule, partnerAck
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        state = (try? c.decode(String.self, forKey: .state)) ?? "unknown"
        phase = try? c.decodeIfPresent(String.self, forKey: .phase)
        vip = try? c.decodeIfPresent(VipStatus.self, forKey: .vip)
        serviceType = try? c.decodeIfPresent(String.self, forKey: .serviceType)
        selectedPackage = try? c.decodeIfPresent(String.self, forKey: .selectedPackage)
        privateOrder = try? c.decodeIfPresent(PrivateOrder.self, forKey: .privateOrder)
        vipRequest = try? c.decodeIfPresent(VipRequest.self, forKey: .vipRequest)
        preview = try? c.decodeIfPresent(PreviewPlan.self, forKey: .preview)
        message = try? c.decodeIfPresent(String.self, forKey: .message)
        schedule = try? c.decodeIfPresent(Schedule.self, forKey: .schedule)
        partnerAck = try? c.decodeIfPresent(String.self, forKey: .partnerAck)
    }
}

struct VipStatus: Codable, Equatable {
    let tier: String
    let grantedAt: String?
    let expiresAt: String?
    let expired: Bool?
}

/// 行程。后台只返回 title / subtitle / steps，
/// 所有字段容错解码，避免因缺字段整页失败。
/// 同时支持编码，用于本地离线缓存。
struct Schedule: Codable, Identifiable, Hashable {
    var id = UUID()
    let title: String
    let subtitle: String
    let steps: [ScheduleStep]
    /// 行程开始时间（ISO8601）。为空时 App 按第一项的时间自动推算。
    let startAt: String?

    enum CodingKeys: String, CodingKey {
        case title, subtitle, steps, startAt
    }

    init(title: String, subtitle: String, steps: [ScheduleStep], startAt: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.steps = steps
        self.startAt = startAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = (try? c.decode(String.self, forKey: .title)) ?? "Your Private Itinerary"
        subtitle = (try? c.decode(String.self, forKey: .subtitle)) ?? ""
        steps = (try? c.decode([ScheduleStep].self, forKey: .steps)) ?? []
        startAt = try? c.decodeIfPresent(String.self, forKey: .startAt)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(title, forKey: .title)
        try c.encode(subtitle, forKey: .subtitle)
        try c.encode(steps, forKey: .steps)
        try c.encodeIfPresent(startAt, forKey: .startAt)
    }
}

/// 单个行程页
struct ScheduleStep: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let body: String
    let image: String?
    let time: String?
    let location: String?
    /// 完整地址（客户端直接展示，可点开地图）
    let addressLine: String?
    let mapUrl: String?
    /// 着装要求
    let dressCode: String?
    /// 菜单价位（如 $$$ · mains 40-60）
    let menuRange: String?
    /// 消费金额（人均，美元）
    let spendEst: String?

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, body, image, time, location
        case addressLine, mapUrl, dressCode, menuRange, spendEst
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        subtitle = (try? c.decode(String.self, forKey: .subtitle)) ?? ""
        body = (try? c.decode(String.self, forKey: .body)) ?? ""
        image = try? c.decodeIfPresent(String.self, forKey: .image)
        time = try? c.decodeIfPresent(String.self, forKey: .time)
        location = try? c.decodeIfPresent(String.self, forKey: .location)
        addressLine = try? c.decodeIfPresent(String.self, forKey: .addressLine)
        mapUrl = try? c.decodeIfPresent(String.self, forKey: .mapUrl)
        dressCode = try? c.decodeIfPresent(String.self, forKey: .dressCode)
        menuRange = try? c.decodeIfPresent(String.self, forKey: .menuRange)
        spendEst = try? c.decodeIfPresent(String.self, forKey: .spendEst)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(subtitle, forKey: .subtitle)
        try c.encode(body, forKey: .body)
        try c.encodeIfPresent(image, forKey: .image)
        try c.encodeIfPresent(time, forKey: .time)
        try c.encodeIfPresent(location, forKey: .location)
        try c.encodeIfPresent(addressLine, forKey: .addressLine)
        try c.encodeIfPresent(mapUrl, forKey: .mapUrl)
        try c.encodeIfPresent(dressCode, forKey: .dressCode)
        try c.encodeIfPresent(menuRange, forKey: .menuRange)
        try c.encodeIfPresent(spendEst, forKey: .spendEst)
    }

    /// 时间统一转成 12 小时制（h:mm a）。后台可能存 "19:00" 或 "7:30 PM"。
    var displayTime: String? {
        guard let raw = time, !raw.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let s = raw.trimmingCharacters(in: .whitespaces)
        let inFmt = DateFormatter()
        inFmt.locale = Locale(identifier: "en_US_POSIX")
        for f in ["HH:mm", "H:mm", "HH:mm:ss"] {
            inFmt.dateFormat = f
            if let d = inFmt.date(from: s) {
                let out = DateFormatter()
                out.locale = Locale(identifier: "en_US")
                out.dateFormat = "h:mm a"
                return out.string(from: d)
            }
        }
        return s
    }
}

struct APIError: LocalizedError {
    let message: String
    /// 是否值得重试（网络类错误可重试，业务错误不重试）
    var retriable: Bool = false
    var errorDescription: String? { message }
}

// MARK: - 服务选择 / 预选行程 / 套餐

struct ServiceRequest: Encodable {
    let code: String
    let service: String
}

struct PreviewRequest: Encodable {
    let code: String
}

struct ViewRequest: Encodable {
    let code: String
    let version: Int
}

struct PackageSelectRequest: Encodable {
    let code: String
    let packageId: String
}

struct PackageLine: Codable, Hashable {
    let label: String
    let amount: String
}

struct OfferPackage: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let price: String
    let note: String?
    let items: [PackageLine]?
}

struct PreviewPlan: Codable, Equatable {
    let version: Int
    let confirmed: Bool
    let title: String
    let subtitle: String
    let body: String
    let image: String?
    let packages: [OfferPackage]?
    let viewed: Bool?

    enum CodingKeys: String, CodingKey {
        case version, confirmed, title, subtitle, body, image, packages, viewed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = (try? c.decode(Int.self, forKey: .version)) ?? 1
        confirmed = (try? c.decode(Bool.self, forKey: .confirmed)) ?? false
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        subtitle = (try? c.decode(String.self, forKey: .subtitle)) ?? ""
        body = (try? c.decode(String.self, forKey: .body)) ?? ""
        image = try? c.decodeIfPresent(String.self, forKey: .image)
        packages = try? c.decodeIfPresent([OfferPackage].self, forKey: .packages)
        viewed = try? c.decodeIfPresent(Bool.self, forKey: .viewed)
    }
}

/// 服务选择 / 预选 / 套餐接口的宽松响应
struct SimpleResponse: Decodable {
    let ok: Bool?
    let phase: String?
    let serviceType: String?
    let selectedPackage: String?
    let preview: PreviewPlan?
    let message: String?
    let code: String?
    let vip: VipStatus?
}
// MARK: - 私密商品橱窗

struct Product: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let desc: String?
    let price: String?
    let image: String?
    let active: Bool?

    enum CodingKeys: String, CodingKey {
        case id, name, desc, price, image, active
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        desc = try? c.decodeIfPresent(String.self, forKey: .desc)
        price = try? c.decodeIfPresent(String.self, forKey: .price)
        image = try? c.decodeIfPresent(String.self, forKey: .image)
        active = try? c.decodeIfPresent(Bool.self, forKey: .active)
    }
}

struct ProductsResponse: Decodable {
    let ok: Bool?
    let products: [Product]?
}

struct OrderItem: Codable, Hashable {
    let id: String
    let name: String
    let price: String
}

struct PrivateOrder: Codable, Equatable {
    let items: [OrderItem]
    let submittedAt: String?
}

struct OrderRequest: Encodable {
    let code: String
    let items: [String]
}

struct OrderResponse: Decodable {
    let ok: Bool?
    let phase: String?
    let privateOrder: PrivateOrder?
    let schedule: Schedule?
    let message: String?
}
// MARK: - 行程开始时间解析（首页与行程页共用）

extension Schedule {
    /// 约定行程时间：优先用后台填的 startAt，否则按第一项时间推算今天/明天
    var resolvedStartAt: Date? {
        if let raw = startAt, !raw.isEmpty {
            if let d = Schedule.isoFractional.date(from: raw) ?? Schedule.isoPlain.date(from: raw) {
                return d
            }
        }
        guard let t = steps.first?.time, !t.isEmpty else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "h:mm a"
        guard let parsed = f.date(from: t) else { return nil }

        let cal = Calendar.current
        let comps = cal.dateComponents([.hour, .minute], from: parsed)
        guard let base = cal.date(bySettingHour: comps.hour ?? 18, minute: comps.minute ?? 0, second: 0, of: Date()) else { return nil }
        if base <= Date() {
            return cal.date(byAdding: .day, value: 1, to: base)
        }
        return base
    }

    static let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static let isoPlain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
}
// MARK: - 会员认证申请

struct VipRequest: Codable, Equatable {
    let tier: String
    let status: String          // pending | approved | rejected
    let requestedAt: String?
    let reviewedAt: String?
}

struct VipRequestBody: Encodable {
    let code: String
    let tier: String
}

struct VipRequestResponse: Decodable {
    let ok: Bool?
    let vipRequest: VipRequest?
    let message: String?
}