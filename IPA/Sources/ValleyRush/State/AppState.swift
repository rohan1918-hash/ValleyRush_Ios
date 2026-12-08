import CoreLocation
import Foundation
import SwiftUI

enum AppMode: String, Sendable {
    case grocery, food
}

enum AreaStatus: Sendable {
    case open, outside, noLocation
}

struct AreaAccess: Sendable {
    let status: AreaStatus
    let distanceKm: Double?
    let place: String?

    var isOpen: Bool { status == .open }
    static let open = AreaAccess(status: .open, distanceKm: nil, place: nil)
}

enum AppRouteState: Equatable {
    case splash
    case onboarding
    case login
    case home
}

@MainActor
final class AppState: ObservableObject {
    static let onboardingSeenKey = "onboarding_seen"
    private static let appModeKey = "app_mode"

    @Published var route: AppRouteState = .splash
    @Published var user: AuthUser? = nil
    @Published var endedMessage: String? = nil

    @Published var appConfig: AppConfig? = nil
    @Published var serviceArea: ServiceArea? = nil
    @Published var areaAccess: AreaAccess = .open
    @Published var checkingArea: Bool = false

    @Published var appMode: AppMode = .grocery
    @Published var selectedTab: Int = 0
    @Published var catalogEpoch: Int = 0
    private var lastCatalogLoad: Date = Date()

    let tabBarChrome = TabBarChromeState()
    let wishlistStore = WishlistState()

    var tabBarAllowed: Bool {
        get { tabBarChrome.allowed }
        set { tabBarChrome.allowed = newValue }
    }
    var isTabBarVisible: Bool { tabBarChrome.isVisible }

    @Published var cart: CartData = .empty
    @Published var cartLoaded: Bool = false
    @Published var cartLoadFailed: Bool = false
    @Published var addresses: [AddressModel] = []
    @Published var wishlist: [WishlistItem] = [] {
        didSet { wishlistStore.ids = Set(wishlist.map(\.productId)) }
    }
    @Published var unreadCount: Int = 0

    @Published var authPromptAction: String? = nil
    @Published var toastMessage: String? = nil
    @Published var toastIsError: Bool = false
    @Published var presentedDeepLink: DeepLinkDestination? = nil
    @Published var paymentReturnTick: Int = 0
    private var pendingDeepLinkAfterBootstrap: DeepLinkDestination? = nil

    private let locationFetcher = DeviceLocationFetcher()

    var wishlistIds: Set<Int> { wishlistStore.ids }
    var cartCount: Int { cart.totalItems }

    init() {
        if let savedMode = UserDefaults.standard.string(forKey: Self.appModeKey),
           let parsed = AppMode(rawValue: savedMode) {
            appMode = parsed
        }
        ApiClient.shared.onSessionEnded = { [weak self] msg in
            Task { @MainActor [weak self] in
                await self?.sessionEnded(msg)
            }
        }
        wishlistStore.toggleHandler = { [weak self] productId in
            guard let self else { return }
            guard self.requireAuth("save items to your wishlist") else { return }
            do {
                _ = try await self.toggleWishlist(productId: productId)
            } catch {
                self.showToast("Could not update wishlist", isError: true)
            }
        }
        PushNotificationManager.shared.onDeepLink = { [weak self] dest in
            self?.handleDeepLinkDestination(dest)
        }
        PushNotificationManager.shared.onForegroundPush = { [weak self] in
            Task { @MainActor [weak self] in
                await self?.refreshUnreadCount()
            }
        }
    }

    func handleDeepLink(_ url: URL) {
        if let dest = DeepLinkParser.parse(url: url) {
            handleDeepLinkDestination(dest)
        }
    }

    func handleDeepLinkDestination(_ dest: DeepLinkDestination) {
        if dest == .paymentReturn {
            paymentReturnTick += 1
            return
        }
        if route == .splash {
            pendingDeepLinkAfterBootstrap = dest
            return
        }
        switch dest {
        case .cart:
            setAppMode(.grocery)
            selectedTab = 2
            presentedDeepLink = nil
            route = .home
        case .tab(let mode, let index):
            setAppMode(mode)
            selectedTab = index
            presentedDeepLink = nil
            route = .home
        case .product, .restaurant, .order, .ordersList, .notifications:
            route = .home
            presentedDeepLink = dest
        case .paymentReturn:
            paymentReturnTick += 1
        }
    }

    func setAppMode(_ mode: AppMode) {
        appMode = mode
        selectedTab = 0
        showTabBar()
        UserDefaults.standard.set(mode.rawValue, forKey: Self.appModeKey)
    }

    func goShopping() {
        selectedTab = 0
        showTabBar()
        route = .home
    }

    func showTabBar() {
        tabBarChrome.show()
    }

    func resetTabBarScrollAnchor() {
        tabBarChrome.resetScrollAnchor()
    }

    func showToast(_ message: String, isError: Bool = false) {
        toastMessage = message
        toastIsError = isError
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if self.toastMessage == message {
                self.toastMessage = nil
            }
        }
    }

    func requireAuth(_ action: String = "continue") -> Bool {
        if user != nil { return true }
        authPromptAction = action
        return false
    }

    func refreshCatalogIfNeeded(maxAge: TimeInterval = 30) {
        let now = Date()
        guard now.timeIntervalSince(lastCatalogLoad) >= maxAge else { return }
        lastCatalogLoad = now
        catalogEpoch += 1
    }

    // MARK: - Startup & Lifecycle

    func bootstrap() async {
        async let cfgTask: Void = loadAppConfig()
        try? await Task.sleep(for: .milliseconds(900))
        _ = await cfgTask

        if TokenStorage.getToken() != nil, let saved = TokenStorage.getUser() {
            if let exp = TokenStorage.expiresAt(), exp < Date() {
                TokenStorage.clear()
                endedMessage = "Your session has expired. Please sign in again."
                user = nil
            } else {
                user = AuthUser(name: saved.name, email: saved.email, role: saved.role)
                Task { await refreshSession() }
                await loadSignedInState()
            }
        }

        let seenOnboarding = UserDefaults.standard.bool(forKey: Self.onboardingSeenKey)
        if user != nil {
            route = .home
        } else if !seenOnboarding {
            route = .onboarding
        } else {
            route = .login
        }
        if let deferred = pendingDeepLinkAfterBootstrap {
            pendingDeepLinkAfterBootstrap = nil
            handleDeepLinkDestination(deferred)
        }
    }

    func onForegroundResume() async {
        await refreshSession()
        await loadAppConfig()
        refreshCatalogIfNeeded()
        await PushNotificationManager.shared.refreshAuthorizationStatus()
    }

    func loadAppConfig() async {
        let info = Bundle.main.infoDictionary
        let currentVersion = info?["CFBundleShortVersionString"] as? String ?? "1.0.7"
        do {
            let obj = try await ApiClient.shared.getJSON(ApiConstants.appConfig, query: ["app": ApiConstants.client])
            guard let j = obj as? [String: Any] else { return }
            let c = j["commerce"] as? [String: Any] ?? [:]
            serviceArea = ServiceArea.from(json: j["serviceArea"] as? [String: Any])
            appConfig = AppConfig(
                minVersion: "\(j["minVersion"] ?? "0.0.0")",
                latestVersion: "\(j["latestVersion"] ?? "0.0.0")",
                androidUrl: "\(j["androidUrl"] ?? "")",
                iosUrl: "\(j["iosUrl"] ?? "")",
                maintenance: j["maintenance"] as? Bool ?? false,
                maintenanceMessage: "\(j["maintenanceMessage"] ?? "")",
                codEnabled: (c["codEnabled"] as? Bool) ?? true,
                codMaxAmount: (c["codMaxAmount"] as? NSNumber)?.doubleValue ?? 5000,
                minOrderValue: (c["minOrderValue"] as? NSNumber)?.doubleValue ?? 0,
                onlinePaymentsEnabled: (c["onlinePaymentsEnabled"] as? Bool) ?? false,
                paymentGateway: "\(c["paymentGateway"] ?? "DEV")",
                paymentEnvironment: "\(c["paymentEnvironment"] ?? "DEV")",
                currentVersion: currentVersion
            )
            await recheckAreaAccess()
        } catch {
            // Offline or server unavailable: don't block the app
        }
    }

    // MARK: - Auth

    func refreshSession(force: Bool = false) async {
        guard TokenStorage.getToken() != nil else { return }
        if !force, let last = TokenStorage.lastRefreshed(), Date().timeIntervalSince(last) < 6 * 3600 {
            return
        }
        do {
            let data = try await ApiClient.shared.requestData("POST", path: ApiConstants.refresh)
            let auth = try JSONDecoder().decode(AuthResponse.self, from: data)
            TokenStorage.updateToken(auth.token, expiresAt: auth.expiresAt)
        } catch {
            // Keep existing session on transient network failure
        }
    }

    func refreshProfile() async {
        guard user != nil else { return }
        if let profile = try? await CommerceService.fetchProfile() {
            let updated = AuthUser(name: profile.name, email: profile.email, role: profile.role)
            user = updated
            if let token = TokenStorage.getToken() {
                TokenStorage.save(token: token, name: updated.name, email: updated.email, role: updated.role, expiresAt: nil)
            }
        }
    }

    func login(identifier: String, password: String) async throws {
        let data = try await ApiClient.shared.requestData(
            "POST",
            path: ApiConstants.login,
            body: ["identifier": identifier, "password": password]
        )
        try await completeAuthSession(data: data)
    }

    @MainActor
    func signInWithGoogle() async throws {
        let res = try await SocialAuthManager.shared.signInWithGoogle()
        let data = try await ApiClient.shared.requestData(
            "POST",
            path: ApiConstants.googleLogin,
            body: ["idToken": res.idToken]
        )
        try await completeAuthSession(data: data)
    }

    @MainActor
    func signInWithApple(identityToken: String, name: String?, email: String?) async throws {
        var body: [String: Any] = ["identityToken": identityToken]
        if let name, !name.isEmpty { body["name"] = name }
        if let email, !email.isEmpty { body["email"] = email }
        let data = try await ApiClient.shared.requestData(
            "POST",
            path: ApiConstants.appleLogin,
            body: body
        )
        try await completeAuthSession(data: data)
    }

    private func completeAuthSession(data: Data) async throws {
        let auth = try JSONDecoder().decode(AuthResponse.self, from: data)
        TokenStorage.save(token: auth.token, name: auth.name, email: auth.email, role: auth.role, expiresAt: auth.expiresAt)
        endedMessage = nil
        user = AuthUser(name: auth.name, email: auth.email, role: auth.role)
        await loadSignedInState()
    }

    func signupCheck(email: String, phone: String) async throws {
        _ = try await ApiClient.shared.postJSON(ApiConstants.signupCheck, body: ["email": email, "phone": phone])
    }

    func register(name: String, email: String, password: String, phone: String, acceptTerms: Bool) async throws {
        let data = try await ApiClient.shared.requestData(
            "POST",
            path: ApiConstants.register,
            body: [
                "name": name,
                "email": email,
                "password": password,
                "phone": phone,
                "acceptTerms": acceptTerms,
            ]
        )
        let auth = try JSONDecoder().decode(AuthResponse.self, from: data)
        TokenStorage.save(token: auth.token, name: auth.name, email: auth.email, role: auth.role, expiresAt: auth.expiresAt)
        endedMessage = nil
        user = AuthUser(name: auth.name, email: auth.email, role: auth.role)
        await loadSignedInState()
    }

    func forgotPassword(identifier: String) async throws -> String {
        let obj = try await ApiClient.shared.postJSON(ApiConstants.forgotPassword, body: ["identifier": identifier])
        return ((obj as? [String: Any])?["message"] as? String) ?? "If an account exists, a reset code has been sent."
    }

    func resetPassword(identifier: String, otp: String, newPassword: String) async throws {
        _ = try await ApiClient.shared.postJSON(
            ApiConstants.resetPassword,
            body: ["identifier": identifier, "otp": otp, "newPassword": newPassword]
        )
    }

    func logout() async {
        await PushNotificationManager.shared.unregisterCurrentToken()
        if let token = TokenStorage.getToken() {
            _ = try? await ApiClient.shared.postJSON(ApiConstants.logout, headers: ["Authorization": "Bearer \(token)"])
        }
        TokenStorage.clear()
        clearSignedInState()
        route = .login
    }

    func sessionEnded(_ message: String) async {
        endedMessage = message
        TokenStorage.clear()
        clearSignedInState()
        route = .login
        showToast(message, isError: true)
    }

    private func clearSignedInState() {
        user = nil
        cart = .empty
        cartLoaded = false
        cartLoadFailed = false
        addresses = []
        wishlist = []
        unreadCount = 0
        areaAccess = .open
        PushNotificationManager.shared.clearSyncedTokenFlag()
        Task { await APICoordinator.shared.invalidateAll() }
    }

    func loadSignedInState() async {
        guard user != nil else { return }
        PushNotificationManager.shared.requestAuthorizationAndRegister()
        await withTaskGroup(of: Void.self) { g in
            g.addTask { await self.refreshCart() }
            g.addTask { await self.refreshAddresses() }
            g.addTask { await self.refreshWishlist() }
            g.addTask { await self.refreshUnreadCount() }
            g.addTask { await PushNotificationManager.shared.syncTokenIfSignedIn() }
        }
        await recheckAreaAccess()
    }

    // MARK: - Area Access

    func recheckAreaAccess() async {
        guard let area = serviceArea, area.enabled, user != nil else {
            areaAccess = .open
            return
        }
        checkingArea = true
        defer { checkingArea = false }

        let def = addresses.first(where: \.isDefault) ?? addresses.first
        var addressPlace: String? = nil
        if let def, let lat = def.latitude, let lng = def.longitude {
            if area.problem(lat: lat, lng: lng, pincode: def.pincode) == nil {
                areaAccess = .open
                return
            }
            addressPlace = def.shortLine
        }

        guard let loc = await locationFetcher.currentLocation() else {
            areaAccess = AreaAccess(status: .noLocation, distanceKm: nil, place: addressPlace)
            return
        }
        let km = area.distanceKm(lat: loc.coordinate.latitude, lng: loc.coordinate.longitude)
        if km <= area.radiusKm {
            areaAccess = .open
            return
        }
        var placeName: String? = nil
        if let p = try? await MapsService.reverse(lat: loc.coordinate.latitude, lng: loc.coordinate.longitude) {
            let parts = [p.city ?? p.line2, p.state].compactMap { $0 }.filter { !$0.isEmpty }
            if !parts.isEmpty { placeName = parts.joined(separator: ", ") }
        }
        areaAccess = AreaAccess(
            status: .outside,
            distanceKm: (km * 10).rounded() / 10,
            place: placeName ?? "Your current location"
        )
    }

    // MARK: - Cart, Addresses, Wishlist, Unread

    func refreshCart() async {
        guard user != nil else {
            cart = .empty
            cartLoaded = true
            cartLoadFailed = false
            return
        }
        do {
            let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.cart)
            let decoded = try JSONDecoder().decode(CartData.self, from: data)
            cart = decoded
            cartLoaded = true
            cartLoadFailed = false
        } catch {
            // Keep any previously loaded cart visible, but let an initial failure
            // leave the loading skeleton and offer an explicit retry.
            cartLoaded = true
            cartLoadFailed = true
        }
    }

    func fetchCartQuote(addressId: Int) async throws -> CartData {
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.cart, query: ["addressId": "\(addressId)"])
        return try JSONDecoder().decode(CartData.self, from: data)
    }

    func addToCart(shopProductId: Int, quantity: Int = 1) async throws {
        let data = try await ApiClient.shared.requestData("POST", path: "\(ApiConstants.cart)/\(shopProductId)", query: ["quantity": "\(quantity)"])
        cart = try JSONDecoder().decode(CartData.self, from: data)
        cartLoaded = true
        cartLoadFailed = false
    }

    func updateCartQuantity(cartItemId: Int, quantity: Int) async throws {
        let previous = cart
        cart = previous.optimisticallyUpdating(cartItemId: cartItemId, quantity: quantity)
        do {
            let data = try await ApiClient.shared.requestData("PUT", path: "\(ApiConstants.cart)/\(cartItemId)", query: ["quantity": "\(quantity)"])
            cart = try JSONDecoder().decode(CartData.self, from: data)
            cartLoadFailed = false
        } catch {
            cart = previous
            throw error
        }
    }

    func removeCartItem(cartItemId: Int) async throws {
        let previous = cart
        cart = previous.optimisticallyRemoving(cartItemId: cartItemId)
        do {
            let data = try await ApiClient.shared.requestData("DELETE", path: "\(ApiConstants.cart)/\(cartItemId)")
            cart = try JSONDecoder().decode(CartData.self, from: data)
            cartLoadFailed = false
        } catch {
            cart = previous
            throw error
        }
    }

    func setListingQuantity(shopProductId: Int, quantity: Int) async -> String? {
        let existing = cart.items.first { $0.shopProductId == shopProductId }
        do {
            if let existing {
                if quantity <= 0 {
                    try await removeCartItem(cartItemId: existing.cartItemId)
                } else {
                    try await updateCartQuantity(cartItemId: existing.cartItemId, quantity: quantity)
                }
            } else if quantity > 0 {
                try await addToCart(shopProductId: shopProductId, quantity: quantity)
            }
            return nil
        } catch {
            return apiMessage(error)
        }
    }

    func clearCart() async throws {
        let previous = cart
        cart = .empty
        do {
            _ = try await ApiClient.shared.deleteJSON(ApiConstants.cart)
            cartLoaded = true
            cartLoadFailed = false
        } catch {
            cart = previous
            throw error
        }
    }

    func refreshAddresses() async {
        guard user != nil else { addresses = []; return }
        if let data = try? await ApiClient.shared.requestData("GET", path: ApiConstants.addresses),
           let decoded = try? JSONDecoder().decode([AddressModel].self, from: data) {
            addresses = decoded
        }
    }

    func createAddress(_ body: [String: Any]) async throws {
        _ = try await ApiClient.shared.postJSON(ApiConstants.addresses, body: body)
        await refreshAddresses()
        await recheckAreaAccess()
    }

    func updateAddress(id: Int, body: [String: Any]) async throws {
        _ = try await ApiClient.shared.putJSON("\(ApiConstants.addresses)/\(id)", body: body)
        await refreshAddresses()
        await recheckAreaAccess()
    }

    func deleteAddress(id: Int) async throws {
        _ = try await ApiClient.shared.deleteJSON("\(ApiConstants.addresses)/\(id)")
        await refreshAddresses()
        await recheckAreaAccess()
    }

    func setDefaultAddress(id: Int) async throws {
        _ = try await ApiClient.shared.putJSON("\(ApiConstants.addresses)/\(id)/default")
        await refreshAddresses()
        await recheckAreaAccess()
    }

    func refreshWishlist() async {
        guard user != nil else { wishlist = []; return }
        if let data = try? await ApiClient.shared.requestData("GET", path: ApiConstants.wishlist),
           let decoded = try? JSONDecoder().decode([WishlistItem].self, from: data) {
            wishlist = decoded
        }
    }

    @discardableResult
    func toggleWishlist(productId: Int) async throws -> Bool {
        let previous = wishlist
        let wasWishlisted = wishlistIds.contains(productId)
        if wasWishlisted {
            wishlist.removeAll { $0.productId == productId }
        } else {
            wishlist.insert(.placeholder(productId: productId), at: 0)
        }
        do {
            let obj = try await ApiClient.shared.postJSON("\(ApiConstants.wishlist)/\(productId)")
            let wishlisted = (obj as? [String: Any])?["wishlisted"] as? Bool ?? !wasWishlisted
            Task { await refreshWishlist() }
            return wishlisted
        } catch {
            wishlist = previous
            throw error
        }
    }

    func removeWishlist(productId: Int) async throws {
        let previous = wishlist
        wishlist.removeAll { $0.productId == productId }
        do {
            _ = try await ApiClient.shared.deleteJSON("\(ApiConstants.wishlist)/\(productId)")
        } catch {
            wishlist = previous
            throw error
        }
    }

    func refreshUnreadCount() async {
        guard user != nil else { unreadCount = 0; return }
        if let obj = try? await ApiClient.shared.getJSON("/api/notifications/unread-count"),
           let count = (obj as? [String: Any])?["unread"] as? NSNumber {
            unreadCount = count.intValue
        }
    }
}
