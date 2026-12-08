import Foundation
import SwiftUI
import UIKit
import UserNotifications

enum DeepLinkDestination: Identifiable, Hashable, Sendable {
    case product(id: Int)
    case restaurant(id: Int, listingId: Int?)
    case order(id: Int)
    case ordersList
    case notifications
    case cart
    case tab(mode: AppMode, index: Int)
    case paymentReturn

    var id: String {
        switch self {
        case .product(let id): "product:\(id)"
        case .restaurant(let id, let listing): "restaurant:\(id):\(listing ?? 0)"
        case .order(let id): "order:\(id)"
        case .ordersList: "ordersList"
        case .notifications: "notifications"
        case .cart: "cart"
        case .tab(let mode, let index): "tab:\(mode.rawValue):\(index)"
        case .paymentReturn: "paymentReturn"
        }
    }
}

enum DeepLinkParser {
    private static let supportedHosts: Set<String> = [
        "valleyrush.shop",
        "www.valleyrush.shop",
        "api.valleyrush.shop",
    ]

    static func parse(url: URL) -> DeepLinkDestination? {
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "https" || scheme == "http" {
            guard let host = url.host?.lowercased(), supportedHosts.contains(host) else { return nil }
            let parts = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
            return parseRoute(parts: parts, queryItems: URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [])
        }
        guard scheme == "valleyrush" else { return nil }
        var parts: [String] = []
        if let host = url.host, !host.isEmpty {
            parts.append(host)
        }
        parts.append(contentsOf: url.pathComponents.filter { $0 != "/" && !$0.isEmpty })
        let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return parseRoute(parts: parts, queryItems: q)
    }

    static func parse(payload: [String: String]) -> DeepLinkDestination? {
        for key in ["deepLink", "url", "link", "route"] {
            if let raw = payload[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
                if let url = URL(string: raw), let dest = parse(url: url) {
                    return dest
                }
                let normalized = raw.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                let parts = normalized.split(separator: "/").map(String.init)
                if let dest = parseRoute(parts: parts, queryItems: []) {
                    return dest
                }
            }
        }
        if let rawOrderId = payload["orderId"] ?? payload["order_id"], let orderId = Int(rawOrderId) {
            return .order(id: orderId)
        }
        if let rawProductId = payload["productId"] ?? payload["product_id"], let productId = Int(rawProductId) {
            return .product(id: productId)
        }
        if let rawRestaurantId = payload["restaurantId"] ?? payload["restaurant_id"], let restaurantId = Int(rawRestaurantId) {
            let listing = (payload["listingId"] ?? payload["listing_id"]).flatMap(Int.init)
            return .restaurant(id: restaurantId, listingId: listing)
        }
        let kind = (payload["screen"] ?? payload["type"] ?? "").lowercased()
        switch kind {
        case "orders", "order":
            return .ordersList
        case "notifications", "notification":
            return .notifications
        case "cart":
            return .cart
        case "food":
            return .tab(mode: .food, index: 0)
        case "grocery":
            return .tab(mode: .grocery, index: 0)
        default:
            return nil
        }
    }

    private static func parseRoute(parts: [String], queryItems: [URLQueryItem]) -> DeepLinkDestination? {
        guard !parts.isEmpty else { return nil }
        let head = parts[0].lowercased()
        let listingParam = queryItems.first(where: { $0.name == "listingId" || $0.name == "dishId" })?.value.flatMap(Int.init)

        switch head {
        case "payment-return", "upi-return":
            return .paymentReturn
        case "checkout":
            if parts.count > 1 && parts[1].lowercased() == "return" {
                return .paymentReturn
            }
            return .cart
        case "product", "products":
            if parts.count > 1, let id = Int(parts[1]) {
                return .product(id: id)
            }
        case "restaurant", "restaurants":
            if parts.count > 1, let id = Int(parts[1]) {
                return .restaurant(id: id, listingId: listingParam)
            }
            return .tab(mode: .food, index: 0)
        case "food":
            if parts.count > 2, ["restaurant", "restaurants"].contains(parts[1].lowercased()), let id = Int(parts[2]) {
                return .restaurant(id: id, listingId: listingParam)
            }
            return .tab(mode: .food, index: 0)
        case "order", "orders":
            if parts.count > 1, let id = Int(parts[1]) {
                return .order(id: id)
            }
            return .ordersList
        case "cart":
            return .cart
        case "notifications":
            return .notifications
        case "categories":
            return .tab(mode: .grocery, index: 1)
        case "grocery", "home":
            return .tab(mode: .grocery, index: 0)
        default:
            break
        }
        return nil
    }
}

@MainActor
final class PushNotificationManager: ObservableObject {
    static let shared = PushNotificationManager()

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    var onDeepLink: ((DeepLinkDestination) -> Void)?
    var onForegroundPush: (() -> Void)?

    private var cachedToken: String?
    private var syncedToken: String?
    private var hasPromptedThisLaunch = false

    private init() {
        Task { await refreshAuthorizationStatus() }
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            UIApplication.shared.registerForRemoteNotifications()
            await syncTokenIfSignedIn()
        default:
            break
        }
    }

    func requestAuthorizationAndRegister(fromUserAction: Bool = false) {
        if !fromUserAction && hasPromptedThisLaunch {
            UIApplication.shared.registerForRemoteNotifications()
            return
        }
        hasPromptedThisLaunch = true
        Task {
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            authorizationStatus = settings.authorizationStatus
            switch settings.authorizationStatus {
            case .notDetermined:
                let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
                let updated = await center.notificationSettings()
                authorizationStatus = updated.authorizationStatus
                if granted {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            case .authorized, .provisional, .ephemeral:
                UIApplication.shared.registerForRemoteNotifications()
                await syncTokenIfSignedIn()
            case .denied:
                if fromUserAction {
                    openNotificationSettings()
                }
            @unknown default:
                break
            }
        }
    }

    func openNotificationSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    func didRegisterDeviceToken(_ tokenData: Data) {
        let hex = tokenData.map { String(format: "%02.2hhx", $0) }.joined()
        guard !hex.isEmpty else { return }
        cachedToken = hex
        Task { await syncTokenIfSignedIn() }
    }

    func syncTokenIfSignedIn() async {
        guard let token = cachedToken, TokenStorage.getToken() != nil else { return }
        guard syncedToken != token else { return }
        do {
            _ = try await ApiClient.shared.postJSON(
                ApiConstants.deviceToken,
                body: [
                    "token": token,
                    "platform": "IOS",
                    "app": ApiConstants.client,
                ]
            )
            syncedToken = token
        } catch {
            // Silent retry on next foreground / auth event so missing push backend endpoint never disrupts UI.
        }
    }

    func unregisterCurrentToken() async {
        guard let token = syncedToken ?? cachedToken, TokenStorage.getToken() != nil else {
            syncedToken = nil
            return
        }
        _ = try? await ApiClient.shared.requestData(
            "DELETE",
            path: ApiConstants.deviceToken,
            body: ["token": token, "platform": "IOS"]
        )
        syncedToken = nil
    }

    func clearSyncedTokenFlag() {
        syncedToken = nil
    }

    func handleNotificationPayload(_ payload: [String: String]) {
        if let dest = DeepLinkParser.parse(payload: payload) {
            onDeepLink?(dest)
        } else {
            onDeepLink?(.notifications)
        }
    }

    func handleForegroundNotification() {
        onForegroundPush?()
    }
}

final class ValleyRushAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { @MainActor in
            PushNotificationManager.shared.didRegisterDeviceToken(deviceToken)
        }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // Simulator / unsigned builds fail APNs registration cleanly without affecting app flows.
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        Task { @MainActor in
            PushNotificationManager.shared.handleForegroundNotification()
        }
        completionHandler([.banner, .sound, .badge])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let stringPayload = Self.stringify(response.notification.request.content.userInfo)
        Task { @MainActor in
            PushNotificationManager.shared.handleNotificationPayload(stringPayload)
        }
        completionHandler()
    }

    private nonisolated static func stringify(_ userInfo: [AnyHashable: Any]) -> [String: String] {
        var result: [String: String] = [:]
        for (k, v) in userInfo {
            let key = String(describing: k)
            if let s = v as? String {
                result[key] = s
            } else if let n = v as? NSNumber {
                result[key] = n.stringValue
            }
        }
        return result
    }
}
