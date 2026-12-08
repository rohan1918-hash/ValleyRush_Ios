import Foundation

struct AuthResponse: Decodable, Sendable {
    let token: String
    let name: String
    let email: String
    let role: String
    let expiresAt: String?

    enum CodingKeys: String, CodingKey {
        case token, name, email, role, expiresAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        token = try c.decode(String.self, forKey: .token)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        role = try c.decodeIfPresent(String.self, forKey: .role) ?? "CUSTOMER"
        expiresAt = try c.decodeIfPresent(String.self, forKey: .expiresAt)
    }
}

struct AuthUser: Sendable, Equatable {
    let name: String
    let email: String
    let role: String
}

struct ProfileModel: Decodable, Sendable {
    let id: Int
    let name: String
    let email: String
    let phone: String?
    let avatarUrl: String?
    let role: String
    let notifyOrders: Bool
    let notifyOffers: Bool
    let authProvider: String?
    let hasPassword: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, email, phone, avatarUrl, role, notifyOrders, notifyOffers, authProvider, hasPassword
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        phone = try c.decodeIfPresent(String.self, forKey: .phone)
        avatarUrl = try c.decodeIfPresent(String.self, forKey: .avatarUrl)
        role = try c.decodeIfPresent(String.self, forKey: .role) ?? "CUSTOMER"
        notifyOrders = (try c.decodeIfPresent(Bool.self, forKey: .notifyOrders)) ?? true
        notifyOffers = (try c.decodeIfPresent(Bool.self, forKey: .notifyOffers)) ?? true
        authProvider = try c.decodeIfPresent(String.self, forKey: .authProvider)
        hasPassword = (try c.decodeIfPresent(Bool.self, forKey: .hasPassword)) ?? true
    }
}

struct AnalyticsData: Decodable, Sendable {
    let role: String
    let totalProducts: Int
    let totalCategories: Int
    let totalShops: Int
    let totalUsers: Int
    let totalOrders: Int
    let totalRevenue: Double
}
