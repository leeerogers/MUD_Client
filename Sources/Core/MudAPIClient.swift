import Foundation

/// 武神传说2 HTTP 登录、区服、SVG 验证码与注册客户端
/// 使用共享 CookieStorage 以保持 `/api/user/validimage` 与 `/api/user/regist` 的 Express Session (`connect.sid`) 一致
public final class MudAPIClient: Sendable {
    public enum APIError: Error, LocalizedError {
        case invalidBaseURL(String)
        case serverMessage(String)
        case invalidResponse

        public var errorDescription: String? {
            switch self {
            case let .invalidBaseURL(url): return "无效的服务器地址：\(url)"
            case let .serverMessage(msg): return msg
            case .invalidResponse: return "服务器响应格式异常"
            }
        }
    }

    public struct LoginCertificate: Sendable {
        public let u: String
        public let p: String
    }

    private let session: URLSession

    public init() {
        let config = URLSessionConfiguration.default
        config.httpCookieAcceptPolicy = .always
        config.httpShouldSetCookies = true
        config.httpCookieStorage = HTTPCookieStorage.shared
        config.timeoutIntervalForRequest = 12
        self.session = URLSession(configuration: config)
    }

    private func endpointURL(_ path: String, base: String) throws -> URL {
        let cleanBase = base.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(cleanBase)\(path)") else {
            throw APIError.invalidBaseURL(base)
        }
        return url
    }

    /// 拉取区服列表：`GET /api/game/servers`
    public func fetchServers(baseURL: String) async throws -> [MudRemoteServerNode] {
        let url = try endpointURL("/api/game/servers", base: baseURL)
        let (data, _) = try await session.data(from: url)
        if let decoded = try? JSONDecoder().decode([MudRemoteServerNode].self, from: data) {
            return decoded
        }
        if let text = String(data: data, encoding: .utf8),
           let json = try? JSON5Parser.parse(text),
           let arr = json.array {
            return arr.map { item in
                MudRemoteServerNode(
                    id: item["id"].int ?? 100,
                    name: item["name"].string ?? "默认区服",
                    ip: item["ip"].string ?? "127.0.0.1",
                    port: item["port"].int ?? 31300,
                    isdef: item["isdef"].int ?? 1,
                    istest: item["istest"].int ?? 0
                )
            }
        }
        throw APIError.invalidResponse
    }

    /// 账号登录：`POST /api/user/login` (`code`, `pwd`)
    public func login(username: String, password: String, baseURL: String) async throws -> LoginCertificate {
        let url = try endpointURL("/api/user/login", base: baseURL)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.httpBody = formURLEncoded([
            "code": username,
            "pwd": password
        ])

        let (data, _) = try await session.data(for: req)
        guard let text = String(data: data, encoding: .utf8),
              let json = try? JSON5Parser.parse(text) else {
            throw APIError.invalidResponse
        }
        if json["code"].intValue == 1 {
            var u = json["u"].stringValue
            var p = json["p"].stringValue
            // 兼容从 Set-Cookie 回退提取 u/p
            if (u.isEmpty || p.isEmpty), let cookies = HTTPCookieStorage.shared.cookies(for: url) {
                for c in cookies {
                    if c.name == "u" && u.isEmpty { u = c.value }
                    if c.name == "p" && p.isEmpty { p = c.value.removingPercentEncoding ?? c.value }
                }
            }
            guard !u.isEmpty, !p.isEmpty else {
                throw APIError.serverMessage("登录凭证下发缺失")
            }
            return LoginCertificate(u: u, p: p)
        }
        let reason = json["result"].string ?? json["error"].string ?? "账号或密码错误"
        throw APIError.serverMessage(reason)
    }

    /// 拉取图形验证码（返回 Base64 编码的 SVG 字符串）：`GET /api/user/validimage`
    public func fetchCaptchaSVGBase64(baseURL: String) async throws -> String {
        let url = try endpointURL("/api/user/validimage?t=\(Int(Date().timeIntervalSince1970 * 1000))", base: baseURL)
        let (data, _) = try await session.data(from: url)
        guard let rawText = String(data: data, encoding: .utf8) else {
            throw APIError.invalidResponse
        }
        if let parsed = try? JSON5Parser.parse(rawText), let str = parsed.string, !str.isEmpty {
            return str
        }
        return rawText.trimmingCharacters(in: CharacterSet(charactersIn: "\"' \n\r\t"))
    }

    /// 注册新账号：`POST /api/user/regist` (`name`, `pwd`, `valno`, `guider=0`)
    public func register(username: String, password: String, captcha: String, baseURL: String) async throws {
        let url = try endpointURL("/api/user/regist", base: baseURL)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.httpBody = formURLEncoded([
            "name": username,
            "pwd": password,
            "valno": captcha,
            "guider": "0"
        ])

        let (data, _) = try await session.data(for: req)
        guard let text = String(data: data, encoding: .utf8),
              let json = try? JSON5Parser.parse(text) else {
            throw APIError.invalidResponse
        }
        if json["code"].intValue == 1 {
            return
        }
        let reason = json["result"].string ?? json["error"].string ?? "注册失败"
        throw APIError.serverMessage(reason)
    }

    /// 修改账号密码：`POST /api/user/changepassword`
    public func changePassword(oldPassword: String, newPassword: String, baseURL: String) async throws {
        let url = try endpointURL("/api/user/changepassword", base: baseURL)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        req.httpBody = formURLEncoded([
            "oldpwd": oldPassword,
            "pwd": newPassword,
            "no": ""
        ])

        let (data, _) = try await session.data(for: req)
        guard let text = String(data: data, encoding: .utf8),
              let json = try? JSON5Parser.parse(text) else {
            throw APIError.invalidResponse
        }
        if json["code"].intValue == 1 {
            return
        }
        let reason = json["result"].string ?? json["error"].string ?? "修改密码失败"
        throw APIError.serverMessage(reason)
    }

    private func formURLEncoded(_ params: [String: String]) -> Data? {
        var comps = URLComponents()
        comps.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        return comps.percentEncodedQuery?.data(using: .utf8)
    }
}
