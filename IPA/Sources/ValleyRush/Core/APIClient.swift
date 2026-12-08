import Foundation
import Security
import UIKit

enum ApiConstants {
    static let baseUrl = "https://api.valleyrush.shop"
    static let client  = "customer"

    // Auth
    static let register       = "/api/auth/register"
    static let login          = "/api/auth/login"
    static let googleLogin    = "/api/auth/google"
    static let appleLogin     = "/api/auth/apple"
    static let logout         = "/api/auth/logout"
    static let refresh        = "/api/auth/refresh"
    static let me             = "/api/auth/me"
    static let signupCheck    = "/api/auth/signup-check"
    static let verifyPhone    = "/api/auth/verify-phone"
    static let forgotPassword = "/api/auth/forgot-password"
    static let resetPassword  = "/api/auth/reset-password"

    // Public / Browse
    static let appConfig      = "/api/public/app-config"
    static let home           = "/api/home"
    static let categories     = "/api/categories"
    static let categoriesTree = "/api/categories/tree"
    static let products       = "/api/products"
    static let productFacets  = "/api/products/facets"
    static let shops          = "/api/shops"

    // Food
    static let foodHome        = "/api/food/home"
    static let foodRestaurants = "/api/food/restaurants"
    static let foodSearch      = "/api/food/search"

    // Commerce
    static let cart        = "/api/cart"
    static let addresses   = "/api/addresses"
    static let wishlist    = "/api/wishlist"
    static let orders      = "/api/orders"
    static let coupons     = "/api/coupons"
    static let profile     = "/api/profile"
    static let support     = "/api/support"
    static let deviceToken = "/api/devices/token"
    static let analytics   = "/api/analytics"
}

// MARK: - Keychain Token Storage

enum TokenStorage {
    private static let service = "com.valleyrush.customer.auth"
    private static let keyToken = "auth_token"
    private static let keyExpiry = "auth_expires_at"
    private static let keyRefreshedAt = "auth_refreshed_at"
    private static let keyName = "user_name"
    private static let keyEmail = "user_email"
    private static let keyRole = "user_role"
    private static let keyInstalled = "app_installed_v1"

    private static var ready = false
    private static var cachedToken: String?

    private static func ensureInit() {
        guard !ready else { return }
        let prefs = UserDefaults.standard
        if !prefs.bool(forKey: keyInstalled) {
            deleteKeychain(keyToken)
            prefs.set(true, forKey: keyInstalled)
        }
        cachedToken = readKeychain(keyToken)
        ready = true
    }

    static func save(token: String, name: String, email: String, role: String, expiresAt: String?) {
        ensureInit()
        cachedToken = token
        writeKeychain(keyToken, value: token)
        let prefs = UserDefaults.standard
        prefs.set(name, forKey: keyName)
        prefs.set(email, forKey: keyEmail)
        prefs.set(role, forKey: keyRole)
        if let expiresAt { prefs.set(expiresAt, forKey: keyExpiry) }
        prefs.set(ISO8601DateFormatter().string(from: Date()), forKey: keyRefreshedAt)
    }

    static func updateToken(_ token: String, expiresAt: String?) {
        ensureInit()
        cachedToken = token
        writeKeychain(keyToken, value: token)
        let prefs = UserDefaults.standard
        if let expiresAt { prefs.set(expiresAt, forKey: keyExpiry) }
        prefs.set(ISO8601DateFormatter().string(from: Date()), forKey: keyRefreshedAt)
    }

    static func getToken() -> String? {
        ensureInit()
        return cachedToken
    }

    static func getUser() -> (name: String, email: String, role: String)? {
        ensureInit()
        let prefs = UserDefaults.standard
        guard let email = prefs.string(forKey: keyEmail), !email.isEmpty else { return nil }
        return (
            name: prefs.string(forKey: keyName) ?? "",
            email: email,
            role: prefs.string(forKey: keyRole) ?? "CUSTOMER"
        )
    }

    static func hasUser() -> Bool {
        UserDefaults.standard.string(forKey: keyEmail) != nil
    }

    static func expiresAt() -> Date? {
        guard let raw = UserDefaults.standard.string(forKey: keyExpiry) else { return nil }
        return ISO8601DateFormatter().date(from: raw)
    }

    static func lastRefreshed() -> Date? {
        guard let raw = UserDefaults.standard.string(forKey: keyRefreshedAt) else { return nil }
        return ISO8601DateFormatter().date(from: raw)
    }

    static func clear() {
        ensureInit()
        cachedToken = nil
        deleteKeychain(keyToken)
        let prefs = UserDefaults.standard
        for k in [keyExpiry, keyRefreshedAt, keyName, keyEmail, keyRole] {
            prefs.removeObject(forKey: k)
        }
    }

    private static func writeKeychain(_ key: String, value: String) {
        deleteKeychain(key)
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    private static func readKeychain(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func deleteKeychain(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - API Errors & Session Events

struct APIError: LocalizedError, Sendable {
    let statusCode: Int?
    let code: String?
    let message: String
    let isNetworkError: Bool

    var errorDescription: String? { message }
}

func apiMessage(_ error: Error, fallback: String = "Something went wrong. Please try again.") -> String {
    if let api = error as? APIError { return api.message }
    let ns = error as NSError
    if ns.domain == NSURLErrorDomain {
        if ns.code == NSURLErrorTimedOut {
            return "The connection is slow right now. Please try again."
        }
        return "You're offline. Check your internet connection and try again."
    }
    return fallback
}

func isOfflineError(_ error: Error) -> Bool {
    if let api = error as? APIError { return api.isNetworkError }
    return (error as NSError).domain == NSURLErrorDomain
}

private let authPaths = [
    "/api/auth/login",
    "/api/auth/register",
    "/api/auth/google",
    "/api/auth/apple",
    "/api/auth/logout",
    "/api/auth/forgot-password",
    "/api/auth/reset-password",
]

func asciiHeader(_ value: String) -> String {
    let cleaned = value.unicodeScalars.filter { $0.value >= 0x20 && $0.value <= 0x7E }
    let s = String(String.UnicodeScalarView(cleaned))
        .replacingOccurrences(of: #" {2,}"#, with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    return s.count > 120 ? String(s.prefix(120)) : s
}

actor APICoordinator {
    static let shared = APICoordinator()

    private struct CacheEntry {
        let data: Data
        let expiresAt: Date
    }

    private var inFlight: [String: Task<Data, Error>] = [:]
    private var responseCache: [String: CacheEntry] = [:]

    func runDeduplicatedGet(
        key: String,
        ttl: TimeInterval,
        bypassCache: Bool,
        perform: @escaping @Sendable () async throws -> Data
    ) async throws -> Data {
        if !bypassCache, ttl > 0, let cached = responseCache[key] {
            if cached.expiresAt > Date() {
                return cached.data
            }
            responseCache.removeValue(forKey: key)
        }

        if let existing = inFlight[key] {
            return try await existing.value
        }

        let task = Task<Data, Error> {
            try await perform()
        }
        inFlight[key] = task
        do {
            let data = try await task.value
            inFlight.removeValue(forKey: key)
            if ttl > 0 {
                if responseCache.count > 120 {
                    let now = Date()
                    responseCache = responseCache.filter { $0.value.expiresAt > now }
                }
                responseCache[key] = CacheEntry(data: data, expiresAt: Date().addingTimeInterval(ttl))
            }
            return data
        } catch {
            inFlight.removeValue(forKey: key)
            throw error
        }
    }

    func invalidateAll() {
        responseCache.removeAll()
    }

    func invalidate(matching prefix: String) {
        responseCache = responseCache.filter { !$0.key.contains(prefix) }
    }
}

final class ApiClient: @unchecked Sendable {
    static let shared = ApiClient()

    var onSessionEnded: (@Sendable (String) -> Void)?

    private let session: URLSession
    private var cachedDeviceLabel: String?

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 25
        cfg.waitsForConnectivity = false
        cfg.httpMaximumConnectionsPerHost = 6
        cfg.urlCache = URLCache(
            memoryCapacity: 32 * 1024 * 1024,
            diskCapacity: 150 * 1024 * 1024,
            diskPath: "vr_http_cache"
        )
        cfg.httpAdditionalHeaders = [
            "Accept-Encoding": "br, gzip, deflate",
            "Accept": "application/json",
        ]
        self.session = URLSession(configuration: cfg)
    }

    @MainActor
    private func computeDeviceLabel() -> String {
        if let cachedDeviceLabel { return cachedDeviceLabel }
        var uts = utsname()
        uname(&uts)
        let machine = withUnsafePointer(to: &uts.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
        let sysVer = UIDevice.current.systemVersion
        let info = Bundle.main.infoDictionary
        let ver = info?["CFBundleShortVersionString"] as? String ?? "1.0.7"
        let build = info?["CFBundleVersion"] as? String ?? "11"
        let label = asciiHeader("\(machine) | iOS \(sysVer) | v\(ver) (\(build))")
        cachedDeviceLabel = label
        return label
    }

    func requestData(
        _ method: String,
        path: String,
        query: [String: String]? = nil,
        body: Any? = nil,
        extraHeaders: [String: String] = [:],
        timeout: TimeInterval? = nil,
        cacheTTL: TimeInterval = 0,
        bypassCache: Bool = false
    ) async throws -> Data {
        var components = URLComponents(string: ApiConstants.baseUrl + path)
        if let query, !query.isEmpty {
            components?.queryItems = query.keys.sorted().map { URLQueryItem(name: $0, value: query[$0]) }
        }
        guard let url = components?.url else {
            throw APIError(statusCode: nil, code: nil, message: "Invalid URL", isNetworkError: false)
        }

        let token = TokenStorage.getToken()
        let isGet = method.uppercased() == "GET" && body == nil && extraHeaders.isEmpty

        if isGet {
            let authTag = token.map { String($0.suffix(8)) } ?? "guest"
            let key = "\(authTag)|\(url.absoluteString)"
            return try await APICoordinator.shared.runDeduplicatedGet(
                key: key,
                ttl: cacheTTL,
                bypassCache: bypassCache
            ) { [self] in
                try await performRequest(
                    method,
                    url: url,
                    path: path,
                    body: nil,
                    token: token,
                    extraHeaders: [:],
                    timeout: timeout
                )
            }
        }

        // Invalidate relevant cached reads whenever a mutating request runs
        await invalidateCacheAfterMutation(path: path)
        return try await performRequest(
            method,
            url: url,
            path: path,
            body: body,
            token: token,
            extraHeaders: extraHeaders,
            timeout: timeout
        )
    }

    private func invalidateCacheAfterMutation(path: String) async {
        if path.contains("/auth/") {
            await APICoordinator.shared.invalidateAll()
        } else if path.contains("/cart") {
            await APICoordinator.shared.invalidate(matching: "/cart")
        } else if path.contains("/wishlist") {
            await APICoordinator.shared.invalidate(matching: "/wishlist")
        } else if path.contains("/addresses") {
            await APICoordinator.shared.invalidate(matching: "/addresses")
        } else if path.contains("/orders") || path.contains("/reviews") {
            await APICoordinator.shared.invalidate(matching: "/orders")
            await APICoordinator.shared.invalidate(matching: "/products")
        }
    }

    private func performRequest(
        _ method: String,
        url: URL,
        path: String,
        body: Any?,
        token: String?,
        extraHeaders: [String: String],
        timeout: TimeInterval?
    ) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = method
        if let timeout { req.timeoutInterval = timeout }
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("br, gzip, deflate", forHTTPHeaderField: "Accept-Encoding")
        req.setValue(ApiConstants.client, forHTTPHeaderField: "X-Client")
        let device = await computeDeviceLabel()
        req.setValue(device, forHTTPHeaderField: "X-Device")

        if let token, extraHeaders["Authorization"] == nil {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        for (k, v) in extraHeaders {
            req.setValue(v, forHTTPHeaderField: k)
        }
        if let body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            let msg = apiMessage(error)
            throw APIError(statusCode: nil, code: nil, message: msg, isNetworkError: true)
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIError(statusCode: nil, code: nil, message: "Unexpected server response.", isNetworkError: false)
        }

        if (200..<300).contains(http.statusCode) {
            return data
        }

        let map = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let code = map?["code"] as? String
        let serverMsg = map?["message"] as? String
        let reqId = map?["requestId"].map { " (ref \($0))" } ?? ""

        let isAuthCall = authPaths.contains { path.hasSuffix($0) }
        if !isAuthCall {
            if http.statusCode == 401 && (token != nil || TokenStorage.hasUser()) {
                TokenStorage.clear()
                let msg = token != nil
                    ? (serverMsg ?? "Your session has expired. Please sign in again.")
                    : "Please sign in again to continue."
                onSessionEnded?(msg)
            } else if http.statusCode == 403 && (code == "ACCOUNT_BLOCKED" || code == "WRONG_ACCOUNT") {
                TokenStorage.clear()
                onSessionEnded?(serverMsg ?? "Your account has been blocked. Please contact support.")
            }
        }

        let message: String
        if http.statusCode >= 500 {
            if http.statusCode == 502 || http.statusCode == 503 || http.statusCode == 504 {
                message = (serverMsg ?? "We're updating the service. Please try again in a minute.") + reqId
            } else {
                message = (serverMsg ?? "Something went wrong on our side. Please try again.") + reqId
            }
        } else if let serverMsg, !serverMsg.isEmpty {
            message = serverMsg
        } else {
            message = switch http.statusCode {
            case 401: "Please sign in again."
            case 403: "You don't have access to this."
            case 404: "We couldn't find that. It may have been removed."
            case 413: "That file is too large. Please choose a smaller one."
            case 429: "Too many attempts. Please wait a moment and try again."
            default: "Something went wrong. Please try again."
            }
        }

        throw APIError(statusCode: http.statusCode, code: code, message: message, isNetworkError: false)
    }

    func getJSON(
        _ path: String,
        query: [String: String]? = nil,
        timeout: TimeInterval? = nil,
        cacheTTL: TimeInterval = 0,
        bypassCache: Bool = false
    ) async throws -> Any {
        let data = try await requestData(
            "GET",
            path: path,
            query: query,
            timeout: timeout,
            cacheTTL: cacheTTL,
            bypassCache: bypassCache
        )
        return try JSONSerialization.jsonObject(with: data)
    }

    func postJSON(_ path: String, query: [String: String]? = nil, body: Any? = nil, headers: [String: String] = [:], timeout: TimeInterval? = nil) async throws -> Any {
        let data = try await requestData("POST", path: path, query: query, body: body, extraHeaders: headers, timeout: timeout)
        return data.isEmpty ? [:] : (try JSONSerialization.jsonObject(with: data))
    }

    func putJSON(_ path: String, query: [String: String]? = nil, body: Any? = nil) async throws -> Any {
        let data = try await requestData("PUT", path: path, query: query, body: body)
        return data.isEmpty ? [:] : (try JSONSerialization.jsonObject(with: data))
    }

    func patchJSON(_ path: String, body: Any? = nil) async throws -> Any {
        let data = try await requestData("PATCH", path: path, body: body)
        return data.isEmpty ? [:] : (try JSONSerialization.jsonObject(with: data))
    }

    func deleteJSON(_ path: String, body: Any? = nil) async throws -> Any {
        let data = try await requestData("DELETE", path: path, body: body)
        return data.isEmpty ? [:] : (try JSONSerialization.jsonObject(with: data))
    }
}
