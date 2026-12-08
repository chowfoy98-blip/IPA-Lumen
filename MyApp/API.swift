import Foundation

/// 后台 API 客户端。把 baseURL 换成你自己的服务器地址即可。
final class API {
    static let shared = API()

    /// 部署后改成 https://your-domain.com
    /// 当前指向开发机的局域网地址，真机调试时手机需与电脑在同一 WiFi
    var baseURL = URL(string: "https://lumendate.online/lc")!

    private let session: URLSession
    private let decoder: JSONDecoder

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 25
        cfg.waitsForConnectivity = true
        // 激活/申请/状态都是实时数据，禁止任何层级缓存
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        self.session = URLSession(configuration: cfg)
        self.decoder = JSONDecoder()
    }

    // MARK: - 激活码校验

    func activate(code: String) async throws -> ActivateResponse {
        var req = request(path: "/api/activate", method: "POST")
        req.httpBody = try JSONEncoder().encode(ActivateRequest(code: code))
        let (data, resp) = try await send(req)
        let body = try decode(data: data, resp: resp, as: ActivateResponse.self)
        if !body.ok { throw APIError(message: body.message ?? "Invalid access code") }
        return body
    }

    // MARK: - 申请行程（触发后台人工确认）

    func applySchedule(code: String) async throws -> StatusResponse {
        var req = request(path: "/api/apply", method: "POST")
        req.httpBody = try JSONEncoder().encode(ActivateRequest(code: code))
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: StatusResponse.self)
    }

    // MARK: - 轮询确认状态

    func status(code: String) async throws -> StatusResponse {
        var comps = URLComponents(url: baseURL.appendingPathComponent("/api/status"),
                                  resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "code", value: code)]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: StatusResponse.self)
    }


    // MARK: - 服务选择 / 预选行程 / 套餐

    func selectService(code: String, service: String) async throws -> SimpleResponse {
        var req = request(path: "/api/service", method: "POST")
        req.httpBody = try JSONEncoder().encode(ServiceRequest(code: code, service: service))
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: SimpleResponse.self)
    }

    func fetchPreview(code: String) async throws -> SimpleResponse {
        var comps = URLComponents(url: baseURL.appendingPathComponent("/api/preview"),
                                  resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "code", value: code)]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: SimpleResponse.self)
    }

    func refreshPreview(code: String) async throws -> SimpleResponse {
        var req = request(path: "/api/preview/refresh", method: "POST")
        req.httpBody = try JSONEncoder().encode(PreviewRequest(code: code))
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: SimpleResponse.self)
    }

    func markPreviewViewed(code: String, version: Int) async throws -> SimpleResponse {
        var req = request(path: "/api/preview/view", method: "POST")
        req.httpBody = try JSONEncoder().encode(ViewRequest(code: code, version: version))
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: SimpleResponse.self)
    }

    func selectPackage(code: String, packageId: String) async throws -> SimpleResponse {
        var req = request(path: "/api/package", method: "POST")
        req.httpBody = try JSONEncoder().encode(PackageSelectRequest(code: code, packageId: packageId))
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: SimpleResponse.self)
    }
    // MARK: - 会员认证申请

    func requestVip(code: String, tier: String) async throws -> VipRequestResponse {
        var req = request(path: "/api/vip/request", method: "POST")
        req.httpBody = try JSONEncoder().encode(VipRequestBody(code: code, tier: tier))
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: VipRequestResponse.self)
    }

    // MARK: - 私密商品

    func fetchProducts() async throws -> ProductsResponse {
        var req = URLRequest(url: baseURL.appendingPathComponent("/api/products"))
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: ProductsResponse.self)
    }

    func submitOrder(code: String, items: [String]) async throws -> OrderResponse {
        var req = request(path: "/api/order", method: "POST")
        req.httpBody = try JSONEncoder().encode(OrderRequest(code: code, items: items))
        let (data, resp) = try await send(req)
        return try decode(data: data, resp: resp, as: OrderResponse.self)
    }

    // MARK: - 内部

    private func request(path: String, method: String) -> URLRequest {
        var req = URLRequest(url: baseURL.appendingPathComponent(path))
        req.httpMethod = method
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        return req
    }

    private func send(_ req: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else {
                throw APIError(message: "Unexpected network response", retriable: true)
            }
            return (data, http)
        } catch let e as APIError {
            throw e
        } catch let e as URLError {
            throw APIError(message: message(for: e), retriable: isRetriable(e))
        } catch {
            throw APIError(message: "Connection failed: \(error.localizedDescription)", retriable: true)
        }
    }

    /// 把 URLError 翻译成用户能看懂的中文，而不是直接抛系统英文
    private func message(for error: URLError) -> String {
        switch error.code {
        case .notConnectedToInternet:
            return "No internet connection. Check your network and try again."
        case .timedOut:
            return "Request timed out. Please try again."
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return "Can't reach the server. Check the server address."
        case .networkConnectionLost:
            return "Connection lost. Please try again."
        case .secureConnectionFailed, .serverCertificateUntrusted:
            return "Secure connection failed. Check the server certificate."
        case .cancelled:
            return "Request cancelled"
        default:
            return "Connection failed: \(error.localizedDescription)"
        }
    }

    private func isRetriable(_ error: URLError) -> Bool {
        switch error.code {
        case .cancelled, .badURL, .unsupportedURL:
            return false
        default:
            return true
        }
    }

    private func decode<T: Decodable>(data: Data, resp: HTTPURLResponse, as type: T.Type) throws -> T {
        if resp.statusCode >= 500 {
            throw APIError(message: "Server temporarily unavailable (\(resp.statusCode)). Try again shortly.", retriable: true)
        }
        if resp.statusCode >= 400 {
            if let err = try? decoder.decode(ErrorBody.self, from: data) {
                throw APIError(message: err.message)
            }
            throw APIError(message: "Server returned \(resp.statusCode)")
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError(message: "Couldn't read the server response", retriable: true)
        }
    }

    private struct ErrorBody: Decodable {
        let message: String
    }
}
