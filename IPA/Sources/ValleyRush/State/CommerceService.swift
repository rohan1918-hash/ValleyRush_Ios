import Foundation

enum PayResult: Sendable {
    case paid, pending, failed, cancelled
}

enum CommerceService {
    // MARK: - Checkout & Payments

    static func previewCoupon(code: String, cartTotal: Double) async throws -> CouponResult {
        let data = try await ApiClient.shared.requestData(
            "POST",
            path: "\(ApiConstants.coupons)/apply",
            body: ["code": code, "cartTotal": cartTotal]
        )
        return try JSONDecoder().decode(CouponResult.self, from: data)
    }

    static func availableCoupons() async throws -> [AvailableCoupon] {
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.coupons, cacheTTL: 60)
        return try JSONDecoder().decode([AvailableCoupon].self, from: data)
    }

    static func placeOrder(addressId: Int, paymentMethod: String, couponCode: String?, note: String?) async throws -> PlaceOrderResult {
        var body: [String: Any] = ["addressId": addressId, "paymentMethod": paymentMethod]
        if let couponCode, !couponCode.isEmpty { body["couponCode"] = couponCode }
        if let note {
            let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { body["note"] = trimmed }
        }
        let data = try await ApiClient.shared.requestData("POST", path: ApiConstants.orders, body: body)
        return try JSONDecoder().decode(PlaceOrderResult.self, from: data)
    }

    static func verifyCheckout(ref: String) async throws -> String {
        let obj = try await ApiClient.shared.postJSON("\(ApiConstants.orders)/checkout/\(ref)/verify")
        let j = obj as? [String: Any]
        return "\(j?["paymentStatus"] ?? "PENDING")"
    }

    static func retryPayment(ref: String) async throws -> PaymentRetry {
        let obj = try await ApiClient.shared.postJSON("\(ApiConstants.orders)/checkout/\(ref)/retry-payment")
        let j = obj as? [String: Any] ?? [:]
        return PaymentRetry(
            gateway: "\(j["gateway"] ?? "DEV")",
            environment: "\(j["environment"] ?? "DEV")",
            gatewayOrderId: "\(j["gatewayOrderId"] ?? "")",
            paymentSessionId: "\(j["paymentSessionId"] ?? "")",
            amountPayable: (j["amountPayable"] as? NSNumber)?.doubleValue ?? 0
        )
    }

    static func verifySafely(checkoutRef: String) async -> PayResult {
        for attempt in 0..<3 {
            if let status = try? await verifyCheckout(ref: checkoutRef) {
                if status == "PAID" { return .paid }
                if status == "FAILED" { return .failed }
            }
            try? await Task.sleep(for: .seconds(2 + attempt * 2))
        }
        return .pending
    }

    // MARK: - Orders, Tracking & Returns

    static func fetchOrders() async throws -> [OrderSummary] {
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.orders)
        return try JSONDecoder().decode([OrderSummary].self, from: data)
    }

    static func fetchOrderDetail(id: Int) async throws -> OrderDetail {
        let data = try await ApiClient.shared.requestData("GET", path: "\(ApiConstants.orders)/\(id)")
        return try JSONDecoder().decode(OrderDetail.self, from: data)
    }

    static func cancelOrder(id: Int, reason: String) async throws -> OrderDetail {
        let data = try await ApiClient.shared.requestData("POST", path: "\(ApiConstants.orders)/\(id)/cancel", body: ["reason": reason])
        return try JSONDecoder().decode(OrderDetail.self, from: data)
    }

    static func receiptLink(orderId: Int) async throws -> String {
        let obj = try await ApiClient.shared.getJSON("/api/orders/\(orderId)/receipt-link")
        return "\((obj as? [String: Any])?["url"] ?? "")"
    }

    static func buyAgain(orderId: Int) async throws -> (added: Int, skipped: [String]) {
        let obj = try await ApiClient.shared.postJSON("/api/orders/\(orderId)/buy-again")
        let j = obj as? [String: Any] ?? [:]
        let added = (j["added"] as? NSNumber)?.intValue ?? 0
        let skipped = (j["skipped"] as? [Any] ?? []).map { "\($0)" }
        return (added, skipped)
    }

    static func rateDelivery(orderId: Int, rating: Int, comment: String) async throws {
        _ = try await ApiClient.shared.postJSON("/api/orders/\(orderId)/rate-delivery", body: ["rating": rating, "comment": comment])
    }

    static func fetchTracking(orderId: Int) async throws -> TrackingInfo {
        let obj = try await ApiClient.shared.getJSON("/api/orders/\(orderId)/tracking")
        let j = obj as? [String: Any] ?? [:]
        let agent = j["agent"] as? [String: Any]
        let seenStr = agent?["updatedAt"] as? String ?? ""
        return TrackingInfo(
            deliveryState: j["deliveryState"] as? String,
            live: j["live"] as? Bool ?? false,
            shop: TrackingPin.parse(j["shop"]),
            drop: TrackingPin.parse(j["drop"]),
            rider: TrackingPin.parse(agent),
            riderName: agent?["label"] as? String,
            riderPhone: agent?["phone"] as? String,
            vehicle: agent?["vehicle"] as? String,
            riderSeenAt: ISO8601DateFormatter().date(from: seenStr),
            route: MapsService.parseRoute(j["route"] as? [String: Any]),
            etaMinutes: (j["etaMinutes"] as? NSNumber)?.intValue
        )
    }

    static func fetchReturnState(orderId: Int) async throws -> OrderReturnState {
        let obj = try await ApiClient.shared.getJSON("/api/orders/\(orderId)/return")
        let j = obj as? [String: Any] ?? [:]
        let w = j["window"] as? [String: Any] ?? [:]
        let decoder = JSONDecoder()

        func parseLines(_ raw: Any?) -> [ReturnLine] {
            guard let arr = raw as? [Any], let d = try? JSONSerialization.data(withJSONObject: arr) else { return [] }
            return (try? decoder.decode([ReturnLine].self, from: d)) ?? []
        }

        var currentInfo: OrderReturnInfo? = nil
        if let c = j["current"] as? [String: Any] {
            let rider = c["rider"] as? [String: Any]
            currentInfo = OrderReturnInfo(
                id: (c["id"] as? NSNumber)?.intValue ?? 0,
                status: "\(c["status"] ?? "")",
                reason: "\(c["reason"] ?? "")",
                items: parseLines(c["items"]),
                refundAmount: (c["refundAmount"] as? NSNumber)?.doubleValue ?? 0,
                refundApproved: c["refundApproved"] as? Bool ?? false,
                refundStatus: c["refundStatus"] as? String,
                pickupCode: c["pickupCode"] as? String,
                refundUpi: c["refundUpi"] as? String,
                rejectReason: c["rejectReason"] as? String,
                failReason: c["failReason"] as? String,
                riderName: rider?["name"] as? String,
                riderPhone: rider?["phone"] as? String
            )
        }

        return OrderReturnState(
            open: w["open"] as? Bool ?? false,
            until: w["until"] as? String,
            message: w["message"] as? String,
            windowDays: (j["returnWindowDays"] as? NSNumber)?.intValue ?? 2,
            paymentMethod: "\(j["paymentMethod"] ?? "ONLINE")",
            items: parseLines(j["items"]),
            current: currentInfo
        )
    }

    static func quoteReturn(orderId: Int, qty: [Int: Int]) async throws -> Double {
        let items = qty.compactMap { k, v in v > 0 ? ["orderItemId": k, "quantity": v] : nil }
        let obj = try await ApiClient.shared.postJSON("/api/orders/\(orderId)/return/quote", body: ["items": items])
        return ((obj as? [String: Any])?["refundAmount"] as? NSNumber)?.doubleValue ?? 0
    }

    static func createReturn(orderId: Int, qty: [Int: Int], reason: String, details: String?, refundUpi: String?) async throws {
        let items = qty.compactMap { k, v in v > 0 ? ["orderItemId": k, "quantity": v] : nil }
        var body: [String: Any] = ["items": items, "reason": reason]
        if let details, !details.isEmpty { body["details"] = details }
        if let refundUpi, !refundUpi.isEmpty { body["refundUpi"] = refundUpi }
        _ = try await ApiClient.shared.postJSON("/api/orders/\(orderId)/return", body: body)
    }

    static func cancelReturn(orderId: Int) async throws {
        _ = try await ApiClient.shared.postJSON("/api/orders/\(orderId)/return/cancel")
    }

    // MARK: - Support, Notifications, Legal, Profile

    static func myTickets() async throws -> [SupportTicketSummary] {
        let obj = try await ApiClient.shared.getJSON(ApiConstants.support)
        let arr = obj as? [[String: Any]] ?? []
        return arr.map {
            SupportTicketSummary(
                id: ($0["id"] as? NSNumber)?.intValue ?? 0,
                subject: "\($0["subject"] ?? "")",
                type: "\($0["type"] ?? "ISSUE")",
                status: "\($0["status"] ?? "OPEN")",
                orderId: ($0["orderId"] as? NSNumber)?.intValue,
                createdAt: $0["createdAt"] as? String
            )
        }
    }

    static func createTicket(orderId: Int?, type: String, subject: String, message: String?) async throws -> Int {
        var body: [String: Any] = ["type": type, "subject": subject]
        if let orderId { body["orderId"] = orderId }
        if let message, !message.isEmpty { body["message"] = message }
        let obj = try await ApiClient.shared.postJSON(ApiConstants.support, body: body)
        return ((obj as? [String: Any])?["id"] as? NSNumber)?.intValue ?? 0
    }

    static func supportThread(ticketId: Int) async throws -> SupportThread {
        let data = try await ApiClient.shared.requestData("GET", path: "\(ApiConstants.support)/\(ticketId)/thread")
        return try JSONDecoder().decode(SupportThread.self, from: data)
    }

    static func supportReply(ticketId: Int, message: String) async throws -> SupportThread {
        let data = try await ApiClient.shared.requestData("POST", path: "\(ApiConstants.support)/\(ticketId)/reply", body: ["message": message])
        return try JSONDecoder().decode(SupportThread.self, from: data)
    }

    static func fetchNotifications() async throws -> [AppNotification] {
        let obj = try await ApiClient.shared.getJSON("/api/notifications")
        let rows = (obj as? [String: Any])?["rows"] as? [Any] ?? []
        let data = try JSONSerialization.data(withJSONObject: rows)
        return try JSONDecoder().decode([AppNotification].self, from: data)
    }

    static func markNotificationRead(id: Int) async throws {
        _ = try await ApiClient.shared.postJSON("/api/notifications/\(id)/read")
    }

    static func markAllNotificationsRead() async throws {
        _ = try await ApiClient.shared.postJSON("/api/notifications/read-all")
    }

    static func legalList() async throws -> [LegalSummary] {
        let data = try await ApiClient.shared.requestData("GET", path: "/api/public/legal", query: ["app": ApiConstants.client], cacheTTL: 300)
        return try JSONDecoder().decode([LegalSummary].self, from: data)
    }

    static func legalDocument(slug: String) async throws -> LegalDocument {
        let data = try await ApiClient.shared.requestData("GET", path: "/api/public/legal/\(slug)", cacheTTL: 300)
        return try JSONDecoder().decode(LegalDocument.self, from: data)
    }

    static func companyInfo() async throws -> CompanyInfo {
        let obj = try await ApiClient.shared.getJSON("/api/public/company", cacheTTL: 300)
        return CompanyInfo(raw: (obj as? [String: Any]) ?? [:])
    }

    static func fetchProfile() async throws -> ProfileModel {
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.profile)
        return try JSONDecoder().decode(ProfileModel.self, from: data)
    }

    static func updateProfile(name: String, phone: String?, avatarUrl: String?) async throws -> ProfileModel {
        var body: [String: Any] = ["name": name, "phone": phone ?? ""]
        if let avatarUrl { body["avatarUrl"] = avatarUrl }
        let data = try await ApiClient.shared.requestData("PUT", path: ApiConstants.profile, body: body)
        return try JSONDecoder().decode(ProfileModel.self, from: data)
    }

    static func updatePreferences(_ body: [String: Bool]) async throws {
        _ = try await ApiClient.shared.patchJSON("/api/profile/preferences", body: body)
    }

    static func changePassword(current: String, next: String) async throws {
        _ = try await ApiClient.shared.postJSON("/api/profile/password", body: ["currentPassword": current, "newPassword": next])
    }

    static func deleteAccount(password: String) async throws {
        _ = try await ApiClient.shared.postJSON("/api/profile/delete", body: ["password": password])
    }

    static func fetchAnalytics() async throws -> AnalyticsData {
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.analytics)
        return try JSONDecoder().decode(AnalyticsData.self, from: data)
    }
}
