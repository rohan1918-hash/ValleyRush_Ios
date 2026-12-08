import CoreLocation
import Foundation

// MARK: - Address & Maps

struct AddressModel: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let phone: String
    let addressLine1: String
    let addressLine2: String?
    let city: String
    let state: String
    let pincode: String
    let isDefault: Bool
    let type: String
    let latitude: Double?
    let longitude: Double?

    var shortLine: String {
        let l2 = (addressLine2 != nil && !(addressLine2!.isEmpty)) ? ", \(addressLine2!)" : ""
        return "\(addressLine1)\(l2), \(city), \(state) - \(pincode)"
    }

    enum CodingKeys: String, CodingKey {
        case id, name, phone, addressLine1, addressLine2, city, state, pincode, isDefault, type, latitude, longitude
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        phone = try c.decodeIfPresent(String.self, forKey: .phone) ?? ""
        addressLine1 = try c.decodeIfPresent(String.self, forKey: .addressLine1) ?? ""
        addressLine2 = try c.decodeIfPresent(String.self, forKey: .addressLine2)
        city = try c.decodeIfPresent(String.self, forKey: .city) ?? ""
        state = try c.decodeIfPresent(String.self, forKey: .state) ?? ""
        pincode = try c.decodeIfPresent(String.self, forKey: .pincode) ?? ""
        isDefault = try c.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "HOME"
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude)
    }
}

struct PlaceResult: Decodable, Identifiable, Sendable {
    let lat: Double
    let lng: Double
    let fullAddress: String?
    let name: String?
    let line1: String?
    let line2: String?
    let city: String?
    let state: String?
    let pincode: String?

    var id: String { "\(lat),\(lng),\(name ?? "")" }

    var subtitle: String {
        var seen = Set<String>()
        let parts = [line2, city, state].compactMap { $0 }.filter { !$0.isEmpty && $0 != name && seen.insert($0).inserted }
        return parts.joined(separator: ", ")
    }
}

struct MapsConfig: Sendable {
    let defaultLat: Double
    let defaultLng: Double
}

struct RouteResult: Sendable {
    let distanceMeters: Double
    let durationSeconds: Double
    let coordinates: [CLLocationCoordinate2D]
}

// MARK: - Cart

struct CartItemModel: Decodable, Identifiable, Sendable {
    let cartItemId: Int
    let shopProductId: Int
    let productId: Int
    let productName: String
    let productImageUrl: String?
    let brandName: String?
    let shopId: Int?
    let shopName: String
    let shopOpen: Bool
    let mrp: Double
    let sellingPrice: Double
    let discountPercent: Int
    let quantity: Int
    let maxQuantity: Int
    let deliveryDays: Int
    let itemTotal: Double

    var id: Int { cartItemId }

    enum CodingKeys: String, CodingKey {
        case cartItemId, shopProductId, productId, productName, productImageUrl, brandName
        case shopId, shopName, shopOpen, mrp, sellingPrice, discountPercent, quantity
        case maxQuantity, deliveryDays, itemTotal
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cartItemId = try c.decode(Int.self, forKey: .cartItemId)
        shopProductId = try c.decode(Int.self, forKey: .shopProductId)
        productId = try c.decode(Int.self, forKey: .productId)
        productName = try c.decodeIfPresent(String.self, forKey: .productName) ?? ""
        productImageUrl = try c.decodeIfPresent(String.self, forKey: .productImageUrl)
        brandName = try c.decodeIfPresent(String.self, forKey: .brandName)
        shopId = try c.decodeIfPresent(Int.self, forKey: .shopId)
        shopName = try c.decodeIfPresent(String.self, forKey: .shopName) ?? ""
        shopOpen = try c.decodeIfPresent(Bool.self, forKey: .shopOpen) ?? true
        mrp = try c.decodeIfPresent(Double.self, forKey: .mrp) ?? 0
        sellingPrice = try c.decodeIfPresent(Double.self, forKey: .sellingPrice) ?? 0
        discountPercent = try c.decodeIfPresent(Int.self, forKey: .discountPercent) ?? 0
        quantity = try c.decodeIfPresent(Int.self, forKey: .quantity) ?? 1
        maxQuantity = try c.decodeIfPresent(Int.self, forKey: .maxQuantity) ?? 99
        deliveryDays = try c.decodeIfPresent(Int.self, forKey: .deliveryDays) ?? 1
        itemTotal = try c.decodeIfPresent(Double.self, forKey: .itemTotal) ?? 0
    }

    init(
        cartItemId: Int,
        shopProductId: Int,
        productId: Int,
        productName: String,
        productImageUrl: String?,
        brandName: String?,
        shopId: Int?,
        shopName: String,
        shopOpen: Bool,
        mrp: Double,
        sellingPrice: Double,
        discountPercent: Int,
        quantity: Int,
        maxQuantity: Int,
        deliveryDays: Int,
        itemTotal: Double
    ) {
        self.cartItemId = cartItemId
        self.shopProductId = shopProductId
        self.productId = productId
        self.productName = productName
        self.productImageUrl = productImageUrl
        self.brandName = brandName
        self.shopId = shopId
        self.shopName = shopName
        self.shopOpen = shopOpen
        self.mrp = mrp
        self.sellingPrice = sellingPrice
        self.discountPercent = discountPercent
        self.quantity = quantity
        self.maxQuantity = maxQuantity
        self.deliveryDays = deliveryDays
        self.itemTotal = itemTotal
    }

    func withQuantity(_ q: Int) -> CartItemModel {
        let clamped = max(1, min(maxQuantity, q))
        return CartItemModel(
            cartItemId: cartItemId,
            shopProductId: shopProductId,
            productId: productId,
            productName: productName,
            productImageUrl: productImageUrl,
            brandName: brandName,
            shopId: shopId,
            shopName: shopName,
            shopOpen: shopOpen,
            mrp: mrp,
            sellingPrice: sellingPrice,
            discountPercent: discountPercent,
            quantity: clamped,
            maxQuantity: maxQuantity,
            deliveryDays: deliveryDays,
            itemTotal: sellingPrice * Double(clamped)
        )
    }
}

struct ShopDelivery: Decodable, Identifiable, Sendable {
    let shopId: Int
    let shopName: String
    let open: Bool
    let itemsTotal: Double
    let deliveryCharge: Double
    let distanceKm: Double?
    let prepMinutes: Int

    var id: Int { shopId }

    enum CodingKeys: String, CodingKey {
        case shopId, shopName, open, itemsTotal, deliveryCharge, distanceKm, prepMinutes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        shopId = try c.decode(Int.self, forKey: .shopId)
        shopName = try c.decodeIfPresent(String.self, forKey: .shopName) ?? ""
        open = try c.decodeIfPresent(Bool.self, forKey: .open) ?? true
        itemsTotal = try c.decodeIfPresent(Double.self, forKey: .itemsTotal) ?? 0
        deliveryCharge = try c.decodeIfPresent(Double.self, forKey: .deliveryCharge) ?? 0
        distanceKm = try c.decodeIfPresent(Double.self, forKey: .distanceKm)
        prepMinutes = try c.decodeIfPresent(Int.self, forKey: .prepMinutes) ?? 20
    }
}

struct CartData: Decodable, Sendable {
    let items: [CartItemModel]
    let deliveries: [ShopDelivery]
    let totalItems: Int
    let subtotal: Double
    let productFee: Double
    let gst: Double
    let totalSavings: Double
    let deliveryCharge: Double
    let totalAmount: Double
    let deliverable: Bool
    let deliveryNotice: String?

    var closedShops: [String] {
        deliveries.filter { !$0.open }.map(\.shopName)
    }

    static let empty = CartData()

    func optimisticallyUpdating(cartItemId: Int, quantity: Int) -> CartData {
        let nextItems = items.map { $0.cartItemId == cartItemId ? $0.withQuantity(quantity) : $0 }
        return rebuilt(items: nextItems)
    }

    func optimisticallyRemoving(cartItemId: Int) -> CartData {
        let nextItems = items.filter { $0.cartItemId != cartItemId }
        return rebuilt(items: nextItems)
    }

    private func rebuilt(items nextItems: [CartItemModel]) -> CartData {
        let nextCount = nextItems.reduce(0) { $0 + $1.quantity }
        let nextSubtotal = nextItems.reduce(0.0) { $0 + $1.itemTotal }
        let nextSavings = nextItems.reduce(0.0) { $0 + max(0, $1.mrp - $1.sellingPrice) * Double($1.quantity) }
        let nextDeliveries = deliveries.filter { d in nextItems.contains { $0.shopId == d.shopId } }
        let fee = nextItems.isEmpty ? 0 : nextDeliveries.reduce(0.0) { $0 + $1.deliveryCharge }
        return CartData(
            items: nextItems,
            deliveries: nextDeliveries,
            totalItems: nextCount,
            subtotal: nextSubtotal,
            productFee: nextSubtotal,
            gst: gst,
            totalSavings: nextSavings,
            deliveryCharge: nextDeliveries.isEmpty ? (nextItems.isEmpty ? 0 : deliveryCharge) : fee,
            totalAmount: nextSubtotal + (nextDeliveries.isEmpty ? (nextItems.isEmpty ? 0 : deliveryCharge) : fee),
            deliverable: deliverable,
            deliveryNotice: deliveryNotice
        )
    }

    init(
        items: [CartItemModel] = [],
        deliveries: [ShopDelivery] = [],
        totalItems: Int = 0,
        subtotal: Double = 0,
        productFee: Double = 0,
        gst: Double = 0,
        totalSavings: Double = 0,
        deliveryCharge: Double = 0,
        totalAmount: Double = 0,
        deliverable: Bool = true,
        deliveryNotice: String? = nil
    ) {
        self.items = items
        self.deliveries = deliveries
        self.totalItems = totalItems
        self.subtotal = subtotal
        self.productFee = productFee
        self.gst = gst
        self.totalSavings = totalSavings
        self.deliveryCharge = deliveryCharge
        self.totalAmount = totalAmount
        self.deliverable = deliverable
        self.deliveryNotice = deliveryNotice
    }

    enum CodingKeys: String, CodingKey {
        case items, deliveries, totalItems, subtotal, productFee, gst, totalSavings, deliveryCharge, totalAmount, deliverable, deliveryNotice
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decodeIfPresent([CartItemModel].self, forKey: .items) ?? []
        deliveries = try c.decodeIfPresent([ShopDelivery].self, forKey: .deliveries) ?? []
        totalItems = try c.decodeIfPresent(Int.self, forKey: .totalItems) ?? 0
        subtotal = try c.decodeIfPresent(Double.self, forKey: .subtotal) ?? 0
        productFee = try c.decodeIfPresent(Double.self, forKey: .productFee) ?? subtotal
        gst = try c.decodeIfPresent(Double.self, forKey: .gst) ?? 0
        totalSavings = try c.decodeIfPresent(Double.self, forKey: .totalSavings) ?? 0
        deliveryCharge = try c.decodeIfPresent(Double.self, forKey: .deliveryCharge) ?? 0
        totalAmount = try c.decodeIfPresent(Double.self, forKey: .totalAmount) ?? 0
        deliverable = try c.decodeIfPresent(Bool.self, forKey: .deliverable) ?? true
        deliveryNotice = try c.decodeIfPresent(String.self, forKey: .deliveryNotice)
    }
}

// MARK: - Coupons & Checkout

struct CouponResult: Decodable, Sendable {
    let valid: Bool
    let code: String
    let discount: Double
    let message: String

    enum CodingKeys: String, CodingKey { case valid, code, discount, message }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        valid = try c.decodeIfPresent(Bool.self, forKey: .valid) ?? false
        code = try c.decodeIfPresent(String.self, forKey: .code) ?? ""
        discount = try c.decodeIfPresent(Double.self, forKey: .discount) ?? 0
        message = try c.decodeIfPresent(String.self, forKey: .message) ?? ""
    }
}

struct AvailableCoupon: Decodable, Identifiable, Sendable {
    let code: String
    let description: String?
    let type: String
    let value: Double
    let minCartValue: Double

    var id: String { code }

    enum CodingKeys: String, CodingKey { case code, description, type, value, minCartValue }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decode(String.self, forKey: .code)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "FLAT"
        value = try c.decodeIfPresent(Double.self, forKey: .value) ?? 0
        minCartValue = try c.decodeIfPresent(Double.self, forKey: .minCartValue) ?? 0
    }
}

struct ShopOrderSummary: Decodable, Identifiable, Sendable {
    let orderId: Int
    let orderNumber: String
    let shopName: String
    let total: Double
    var id: Int { orderId }

    enum CodingKeys: String, CodingKey { case orderId, orderNumber, shopName, total }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        orderId = try c.decode(Int.self, forKey: .orderId)
        orderNumber = try c.decodeIfPresent(String.self, forKey: .orderNumber) ?? ""
        shopName = try c.decodeIfPresent(String.self, forKey: .shopName) ?? ""
        total = try c.decodeIfPresent(Double.self, forKey: .total) ?? 0
    }
}

struct PlaceOrderResult: Decodable, Sendable {
    let checkoutRef: String
    let orderId: Int
    let orderNumber: String
    let paymentMethod: String
    let paymentStatus: String
    let amountPayable: Double
    let orders: [ShopOrderSummary]
    let gateway: String?
    let environment: String?
    let gatewayOrderId: String?
    let paymentSessionId: String?

    var isOnline: Bool { paymentMethod == "ONLINE" }

    enum CodingKeys: String, CodingKey {
        case checkoutRef, orderId, orderNumber, paymentMethod, paymentStatus, amountPayable
        case orders, gateway, environment, gatewayOrderId, paymentSessionId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        orderId = try c.decode(Int.self, forKey: .orderId)
        orderNumber = try c.decode(String.self, forKey: .orderNumber)
        checkoutRef = try c.decodeIfPresent(String.self, forKey: .checkoutRef) ?? orderNumber
        paymentMethod = try c.decode(String.self, forKey: .paymentMethod)
        paymentStatus = try c.decode(String.self, forKey: .paymentStatus)
        amountPayable = try c.decodeIfPresent(Double.self, forKey: .amountPayable) ?? 0
        orders = try c.decodeIfPresent([ShopOrderSummary].self, forKey: .orders) ?? []
        gateway = try c.decodeIfPresent(String.self, forKey: .gateway)
        environment = try c.decodeIfPresent(String.self, forKey: .environment)
        gatewayOrderId = try c.decodeIfPresent(String.self, forKey: .gatewayOrderId)
        paymentSessionId = try c.decodeIfPresent(String.self, forKey: .paymentSessionId)
    }
}

struct PaymentRetry: Sendable {
    let gateway: String
    let environment: String
    let gatewayOrderId: String
    let paymentSessionId: String
    let amountPayable: Double
}

// MARK: - Orders, Tracking & Returns

struct OrderSummary: Decodable, Identifiable, Sendable {
    let id: Int
    let orderNumber: String
    let status: String
    let paymentMethod: String
    let paymentStatus: String
    let totalAmount: Double
    let itemCount: Int
    let firstItemImage: String?
    let createdAt: String?
    let checkoutRef: String?
    let shopName: String?
    let deliveryState: String?
    let refundStatus: String?
}

struct OrderItem: Decodable, Identifiable, Sendable {
    let productId: Int
    let name: String
    let imageUrl: String?
    let shopId: Int
    let shopName: String
    let quantity: Int
    let price: Double
    let lineTotal: Double
    let status: String
    let myRating: Int?

    var id: Int { productId }

    enum CodingKeys: String, CodingKey {
        case productId, name, imageUrl, shopId, shopName, quantity, price, lineTotal, status, myRating
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        productId = try c.decode(Int.self, forKey: .productId)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
        shopId = try c.decodeIfPresent(Int.self, forKey: .shopId) ?? 0
        shopName = try c.decodeIfPresent(String.self, forKey: .shopName) ?? ""
        quantity = try c.decodeIfPresent(Int.self, forKey: .quantity) ?? 1
        price = try c.decodeIfPresent(Double.self, forKey: .price) ?? 0
        lineTotal = try c.decodeIfPresent(Double.self, forKey: .lineTotal) ?? 0
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "PLACED"
        myRating = try c.decodeIfPresent(Int.self, forKey: .myRating)
    }
}

struct ShopSettlement: Decodable, Sendable {
    let shopId: Int
    let shopName: String
    let isOfficial: Bool
    let amount: Double

    enum CodingKeys: String, CodingKey { case shopId, shopName, isOfficial, amount }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        shopId = try c.decode(Int.self, forKey: .shopId)
        shopName = try c.decodeIfPresent(String.self, forKey: .shopName) ?? ""
        isOfficial = try c.decodeIfPresent(Bool.self, forKey: .isOfficial) ?? false
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? 0
    }
}

struct OrderShop: Decodable, Sendable {
    let id: Int
    let name: String
    let phone: String?
    let address: String?
    let city: String?
    let gstin: String?
}

struct OrderDetail: Decodable, Identifiable, Sendable {
    let id: Int
    let orderNumber: String
    let status: String
    let paymentMethod: String
    let paymentStatus: String
    let subtotal: Double
    let productFee: Double
    let gst: Double
    let deliveryCharge: Double
    let discountAmount: Double
    let totalAmount: Double
    let shippingAddress: AddressModel?
    let items: [OrderItem]
    let shopSettlements: [ShopSettlement]
    let platformDeliveryEarning: Double
    let statusTimeline: [String]
    let estimatedDeliveryAt: String?
    let createdAt: String?
    let deliveryAgentId: Int?
    let deliveryState: String?
    let checkoutRef: String?
    let shop: OrderShop?
    let customerNote: String?
    let cancelReason: String?
    let cancelledBy: String?
    let refundStatus: String?
    let refundAmount: Double?
    let canCancel: Bool
    let canRetryPayment: Bool
    let deliveryOtp: String?
    let couponCode: String?
    let codMode: String?
    let deliveryPartnerName: String?
    let deliveryRating: Int?
    let deliveryRatingComment: String?
    let canRateDelivery: Bool

    var hasActiveDelivery: Bool {
        deliveryAgentId != nil &&
            ["ASSIGNED", "ACCEPTED", "PICKED_UP", "ARRIVED"].contains(deliveryState ?? "") &&
            status != "DELIVERED" &&
            status != "CANCELLED"
    }

    enum CodingKeys: String, CodingKey {
        case id, orderNumber, status, paymentMethod, paymentStatus, subtotal, productFee, gst
        case deliveryCharge, discountAmount, totalAmount, shippingAddress, items, shopSettlements
        case platformDeliveryEarning, statusTimeline, estimatedDeliveryAt, createdAt
        case deliveryAgentId, deliveryState, checkoutRef, shop, customerNote, cancelReason, cancelledBy
        case refundStatus, refundAmount, canCancel, canRetryPayment, deliveryOtp, couponCode, codMode
        case deliveryPartnerName, deliveryRating, deliveryRatingComment, canRateDelivery
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        orderNumber = try c.decodeIfPresent(String.self, forKey: .orderNumber) ?? ""
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? ""
        paymentMethod = try c.decodeIfPresent(String.self, forKey: .paymentMethod) ?? "COD"
        paymentStatus = try c.decodeIfPresent(String.self, forKey: .paymentStatus) ?? ""
        subtotal = try c.decodeIfPresent(Double.self, forKey: .subtotal) ?? 0
        productFee = try c.decodeIfPresent(Double.self, forKey: .productFee) ?? subtotal
        gst = try c.decodeIfPresent(Double.self, forKey: .gst) ?? 0
        deliveryCharge = try c.decodeIfPresent(Double.self, forKey: .deliveryCharge) ?? 0
        discountAmount = try c.decodeIfPresent(Double.self, forKey: .discountAmount) ?? 0
        totalAmount = try c.decodeIfPresent(Double.self, forKey: .totalAmount) ?? 0
        shippingAddress = try c.decodeIfPresent(AddressModel.self, forKey: .shippingAddress)
        items = try c.decodeIfPresent([OrderItem].self, forKey: .items) ?? []
        shopSettlements = try c.decodeIfPresent([ShopSettlement].self, forKey: .shopSettlements) ?? []
        platformDeliveryEarning = try c.decodeIfPresent(Double.self, forKey: .platformDeliveryEarning) ?? 0
        statusTimeline = try c.decodeIfPresent([String].self, forKey: .statusTimeline) ?? []
        estimatedDeliveryAt = try c.decodeIfPresent(String.self, forKey: .estimatedDeliveryAt)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt)
        deliveryAgentId = try c.decodeIfPresent(Int.self, forKey: .deliveryAgentId)
        deliveryState = try c.decodeIfPresent(String.self, forKey: .deliveryState)
        checkoutRef = try c.decodeIfPresent(String.self, forKey: .checkoutRef)
        shop = try c.decodeIfPresent(OrderShop.self, forKey: .shop)
        customerNote = try c.decodeIfPresent(String.self, forKey: .customerNote)
        cancelReason = try c.decodeIfPresent(String.self, forKey: .cancelReason)
        cancelledBy = try c.decodeIfPresent(String.self, forKey: .cancelledBy)
        refundStatus = try c.decodeIfPresent(String.self, forKey: .refundStatus)
        refundAmount = try c.decodeIfPresent(Double.self, forKey: .refundAmount)
        canCancel = try c.decodeIfPresent(Bool.self, forKey: .canCancel) ?? false
        canRetryPayment = try c.decodeIfPresent(Bool.self, forKey: .canRetryPayment) ?? false
        deliveryOtp = try c.decodeIfPresent(String.self, forKey: .deliveryOtp)
        couponCode = try c.decodeIfPresent(String.self, forKey: .couponCode)
        codMode = try c.decodeIfPresent(String.self, forKey: .codMode)
        deliveryPartnerName = try c.decodeIfPresent(String.self, forKey: .deliveryPartnerName)
        deliveryRating = try c.decodeIfPresent(Int.self, forKey: .deliveryRating)
        deliveryRatingComment = try c.decodeIfPresent(String.self, forKey: .deliveryRatingComment)
        canRateDelivery = try c.decodeIfPresent(Bool.self, forKey: .canRateDelivery) ?? false
    }
}

struct TrackingPin: Sendable {
    let label: String?
    let lat: Double
    let lng: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    static func parse(_ raw: Any?) -> TrackingPin? {
        guard let m = raw as? [String: Any],
              let lat = (m["lat"] as? NSNumber)?.doubleValue,
              let lng = (m["lng"] as? NSNumber)?.doubleValue else { return nil }
        return TrackingPin(label: m["label"] as? String, lat: lat, lng: lng)
    }
}

struct TrackingInfo: Sendable {
    let deliveryState: String?
    let live: Bool
    let shop: TrackingPin?
    let drop: TrackingPin?
    let rider: TrackingPin?
    let riderName: String?
    let riderPhone: String?
    let vehicle: String?
    let riderSeenAt: Date?
    let route: RouteResult?
    let etaMinutes: Int?
}

struct ReturnLine: Decodable, Identifiable, Sendable {
    let orderItemId: Int
    let name: String
    let imageUrl: String?
    let quantity: Int
    let price: Double
    var id: Int { orderItemId }

    enum CodingKeys: String, CodingKey { case orderItemId, name, imageUrl, quantity, price }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        orderItemId = try c.decode(Int.self, forKey: .orderItemId)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
        quantity = try c.decodeIfPresent(Int.self, forKey: .quantity) ?? 1
        price = try c.decodeIfPresent(Double.self, forKey: .price) ?? 0
    }
}

struct OrderReturnInfo: Sendable {
    let id: Int
    let status: String
    let reason: String
    let items: [ReturnLine]
    let refundAmount: Double
    let refundApproved: Bool
    let refundStatus: String?
    let pickupCode: String?
    let refundUpi: String?
    let rejectReason: String?
    let failReason: String?
    let riderName: String?
    let riderPhone: String?

    var canCancel: Bool {
        ["REQUESTED", "PICKUP_ASSIGNED", "PICKUP_FAILED"].contains(status)
    }
}

struct OrderReturnState: Sendable {
    let open: Bool
    let until: String?
    let message: String?
    let windowDays: Int
    let paymentMethod: String
    let items: [ReturnLine]
    let current: OrderReturnInfo?
}

// MARK: - Support, Notifications, Legal

struct SupportMessage: Decodable, Identifiable, Sendable {
    let id: Int
    let sender: String
    let message: String
    let createdAt: String?
}

struct SupportThread: Decodable, Sendable {
    let ticketId: Int
    let orderId: Int?
    let type: String
    let subject: String
    let status: String
    let messages: [SupportMessage]
}

struct SupportTicketSummary: Identifiable, Sendable {
    let id: Int
    let subject: String
    let type: String
    let status: String
    let orderId: Int?
    let createdAt: String?
}

struct AppNotification: Decodable, Identifiable, Sendable {
    let id: Int
    let title: String
    let body: String
    let type: String
    let refId: Int?
    let read: Bool
    let createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, title, body, type, refId, read, createdAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "GENERAL"
        refId = try c.decodeIfPresent(Int.self, forKey: .refId)
        read = try c.decodeIfPresent(Bool.self, forKey: .read) ?? false
        if let rawDate = try c.decodeIfPresent(String.self, forKey: .createdAt) {
            createdAt = ISO8601DateFormatter().date(from: rawDate)
        } else {
            createdAt = nil
        }
    }

    init(id: Int, title: String, body: String, type: String, refId: Int?, read: Bool, createdAt: Date?) {
        self.id = id
        self.title = title
        self.body = body
        self.type = type
        self.refId = refId
        self.read = read
        self.createdAt = createdAt
    }

    var markedRead: AppNotification {
        AppNotification(id: id, title: title, body: body, type: type, refId: refId, read: true, createdAt: createdAt)
    }
}

struct LegalSummary: Decodable, Identifiable, Sendable {
    let slug: String
    let title: String
    let summary: String
    var id: String { slug }
}

struct LegalBlock: Decodable, Identifiable, Sendable {
    let id = UUID()
    let type: String
    let text: String?
    let items: [String]
    let rows: [[String]]

    enum CodingKeys: String, CodingKey { case type, text, items, rows }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? "p"
        text = try c.decodeIfPresent(String.self, forKey: .text)
        items = try c.decodeIfPresent([String].self, forKey: .items) ?? []
        rows = try c.decodeIfPresent([[String]].self, forKey: .rows) ?? []
    }
}

struct LegalDocument: Decodable, Sendable {
    let slug: String
    let title: String
    let effectiveDate: String
    let version: String
    let blocks: [LegalBlock]

    enum CodingKeys: String, CodingKey { case slug, title, effectiveDate, version, blocks }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        slug = try c.decodeIfPresent(String.self, forKey: .slug) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        effectiveDate = try c.decodeIfPresent(String.self, forKey: .effectiveDate) ?? ""
        version = try c.decodeIfPresent(String.self, forKey: .version) ?? ""
        blocks = try c.decodeIfPresent([LegalBlock].self, forKey: .blocks) ?? []
    }
}

struct CompanyInfo: @unchecked Sendable {
    let raw: [String: Any]
    var brandName: String { str("brandName", fallback: "Valley Rush") }
    var legalName: String { str("legalName") }
    var cin: String { str("cin") }
    var gstin: String { str("gstin") }
    var address: String { str("registeredAddress") }
    var supportEmail: String { str("supportEmail") }
    var supportPhone: String { str("supportPhone") }
    var supportWhatsapp: String { str("supportWhatsapp") }
    var supportHours: String { str("supportHours") }
    var grievance: [String: Any] { (raw["grievanceOfficer"] as? [String: Any]) ?? [:] }

    private func str(_ key: String, fallback: String = "") -> String {
        guard let v = raw[key] else { return fallback }
        let s = "\(v)"
        return s.isEmpty ? fallback : s
    }
}
