import SwiftUI
import WebKit

struct CartView: View {
    @EnvironmentObject private var appState: AppState
    @State private var confirmClear = false
    @State private var showCheckout = false
    @State private var navProductId: Int? = nil

    var body: some View {
        NavigationStack {
            Group {
                if appState.user != nil && !appState.cartLoaded && appState.cart.items.isEmpty {
                    CartSkeleton()
                } else if appState.user != nil && appState.cartLoadFailed && appState.cart.items.isEmpty {
                    EmptyStateView(
                        icon: "wifi.slash",
                        title: "Couldn't load your cart",
                        message: "Check your connection and try again.",
                        actionLabel: "Try again"
                    ) {
                        Task { await appState.refreshCart() }
                    }
                } else if appState.cart.items.isEmpty {
                    EmptyStateView(
                        icon: "cart",
                        title: "Your cart is empty",
                        message: "Add products to your cart to get started",
                        actionLabel: "Shop Now"
                    ) {
                        appState.goShopping()
                    }
                } else {
                    VStack(spacing: 0) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 10) {
                                if !appState.cart.closedShops.isEmpty {
                                    let closed = appState.cart.closedShops
                                    NoticeBox(
                                        icon: "storefront",
                                        fg: Brand.warning,
                                        bg: Brand.warningBg,
                                        text: "\(closed.joined(separator: ", ")) \(closed.count == 1 ? "is" : "are") closed right now. Remove \(closed.count == 1 ? "its" : "their") items to check out."
                                    )
                                    .padding(.horizontal, 16)
                                }

                                ForEach(groupedByShop(appState.cart), id: \.name) { group in
                                    shopHeader(group)
                                    ForEach(group.items) { item in
                                        SwipeToRemoveCartCard(onDelete: {
                                            Task {
                                                do {
                                                    try await appState.removeCartItem(cartItemId: item.cartItemId)
                                                } catch {
                                                    appState.showToast(apiMessage(error), isError: true)
                                                }
                                            }
                                        }) {
                                            cartItemCard(item)
                                        }
                                        .smoothScrollCard(axis: .vertical)
                                    }
                                }
                            }
                            .padding(.top, 10)
                            .padding(.bottom, 16)
                        }
                        .trackTabBarScroll()
                        .refreshable { await appState.refreshCart() }

                        CartSummaryWrapper(chrome: appState.tabBarChrome) {
                            priceSummary(appState.cart)
                        }
                    }
                }
            }
            .background(Brand.page.ignoresSafeArea())
            .navigationTitle(appState.cart.totalItems == 0 ? "Cart" : "Cart (\(appState.cart.totalItems))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if appState.cart.totalItems > 0 {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Clear") { confirmClear = true }
                            .foregroundStyle(Brand.muted)
                    }
                }
            }
            .alert("Clear Cart", isPresented: $confirmClear) {
                Button("Cancel", role: .cancel) {}
                Button("Clear", role: .destructive) {
                    Task {
                        do {
                            try await appState.clearCart()
                        } catch {
                            appState.showToast(apiMessage(error), isError: true)
                        }
                    }
                }
            } message: {
                Text("Remove all items from your cart?")
            }
            .navigationDestination(item: $navProductId) { id in ProductDetailView(productId: id) }
            .navigationDestination(isPresented: $showCheckout) { CheckoutView() }
        }
        .task(id: appState.catalogEpoch) {
            await appState.refreshCart()
        }
    }

    private struct ShopGroup {
        let name: String
        let open: Bool
        let delivery: ShopDelivery?
        var items: [CartItemModel]
    }

    private func groupedByShop(_ cart: CartData) -> [ShopGroup] {
        var order: [String] = []
        var meta: [String: (name: String, open: Bool, delivery: ShopDelivery?)] = [:]
        var bucket: [String: [CartItemModel]] = [:]
        for item in cart.items {
            let key = item.shopId.map { "\($0)" } ?? item.shopName
            if meta[key] == nil {
                let d = cart.deliveries.first { $0.shopId == item.shopId }
                order.append(key)
                meta[key] = (item.shopName, d?.open ?? item.shopOpen, d)
            }
            var items = bucket[key] ?? []
            items.append(item)
            bucket[key] = items
        }
        return order.compactMap { key in
            guard let m = meta[key], let items = bucket[key] else { return nil }
            return ShopGroup(name: m.name, open: m.open, delivery: m.delivery, items: items)
        }
    }

    private func shopHeader(_ g: ShopGroup) -> some View {
        HStack {
            Image(systemName: "storefront.fill")
                .foregroundStyle(g.open ? Brand.violet : Brand.muted)
            VStack(alignment: .leading, spacing: 1) {
                Text(g.name).font(Brand.font(14, weight: .bold)).foregroundStyle(Brand.ink)
                if let d = g.delivery {
                    let fee = d.deliveryCharge == 0 ? "Free delivery" : "Delivery \(rupees(d.deliveryCharge))"
                    let km = d.distanceKm.map { " · \(String(format: "%.1f km", $0))" } ?? ""
                    Text("\(fee)\(km) · packs in ~\(d.prepMinutes) min")
                        .font(Brand.font(11.5)).foregroundStyle(Brand.muted)
                }
            }
            Spacer()
            if !g.open { StatusPill(label: "Closed", fg: Brand.danger, bg: Brand.dangerBg) }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func cartItemCard(_ item: CartItemModel) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Button { navProductId = item.productId } label: {
                ProductImageWell(urlString: item.productImageUrl, height: 76, placeholderIcon: "bag", cornerRadius: 12)
                    .frame(width: 76, height: 76)
            }

            VStack(alignment: .leading, spacing: 3) {
                if let b = item.brandName, !b.isEmpty {
                    Text(b)
                        .font(Brand.font(10.5, weight: .medium))
                        .foregroundStyle(Brand.muted)
                        .lineLimit(1)
                }
                Text(item.productName)
                    .font(Brand.font(13.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                    .lineSpacing(1.5)
                    .lineLimit(2)
                Text("Sold by \(item.shopName)")
                    .font(Brand.font(11))
                    .foregroundStyle(Brand.muted)
                    .lineLimit(1)

                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(rupees(item.itemTotal))
                                .font(Brand.font(14.5, weight: .bold))
                                .foregroundStyle(Brand.ink)
                            if item.discountPercent > 0 {
                                Text("\(item.discountPercent)% off")
                                    .font(Brand.font(10.5, weight: .semibold))
                                    .foregroundStyle(Brand.success)
                            }
                        }
                        if item.quantity > 1 {
                            Text("\(rupees(item.sellingPrice)) each")
                                .font(Brand.font(10.5))
                                .foregroundStyle(Brand.faint)
                        }
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 10) {
                        Button {
                            UISelectionFeedbackGenerator().selectionChanged()
                            Task {
                                do {
                                    if item.quantity <= 1 {
                                        try await appState.removeCartItem(cartItemId: item.cartItemId)
                                    } else {
                                        try await appState.updateCartQuantity(cartItemId: item.cartItemId, quantity: item.quantity - 1)
                                    }
                                } catch {
                                    appState.showToast(apiMessage(error), isError: true)
                                }
                            }
                        } label: {
                            Image(systemName: item.quantity <= 1 ? "trash" : "minus")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(item.quantity <= 1 ? Brand.danger : Brand.ink)
                                .frame(width: 22, height: 22)
                        }
                        Text("\(item.quantity)")
                            .font(Brand.font(13, weight: .bold))
                            .foregroundStyle(Brand.ink)
                            .contentTransition(.numericText())
                        Button {
                            UISelectionFeedbackGenerator().selectionChanged()
                            Task {
                                do {
                                    try await appState.updateCartQuantity(cartItemId: item.cartItemId, quantity: item.quantity + 1)
                                } catch {
                                    appState.showToast(apiMessage(error), isError: true)
                                }
                            }
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(item.quantity >= item.maxQuantity ? Brand.faint : Brand.actionAccent)
                                .frame(width: 22, height: 22)
                        }
                        .disabled(item.quantity >= item.maxQuantity)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Brand.lavenderTile))
                    .overlay(Capsule().strokeBorder(Brand.line, lineWidth: 0.75))
                }
                .padding(.top, 2)
            }
        }
        .padding(12)
        .liquidGlassCard(cornerRadius: 16, tint: .white, tintOpacity: 0.96)
        .padding(.horizontal, 16)
    }

    private func priceSummary(_ cart: CartData) -> some View {
        let minOrder = max(appState.appConfig?.minOrderValue ?? 0, 0)
        let shortForMin = minOrder > 0 && cart.subtotal < minOrder ? (minOrder - cart.subtotal) : 0
        let progress = minOrder > 0 ? min(max(cart.subtotal / minOrder, 0), 1) : 1

        return VStack(spacing: 8) {
            if shortForMin > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "bag.badge.plus")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(Brand.warning)
                        Text("Add \(rupees(shortForMin)) more to reach \(rupees(minOrder)) minimum order")
                            .font(Brand.font(11.5, weight: .semibold))
                            .foregroundStyle(Brand.warning)
                            .contentTransition(.numericText())
                        Spacer(minLength: 0)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Brand.warning.opacity(0.18))
                            Capsule().fill(Brand.warning)
                                .frame(width: max(8, geo.size.width * progress))
                        }
                    }
                    .frame(height: 4)
                    .animation(.spring(response: 0.35, dampingFraction: 0.85), value: progress)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.warningBg))
            } else if cart.totalSavings > 0 || cart.deliveryCharge == 0 {
                HStack(spacing: 6) {
                    Image(systemName: cart.deliveryCharge == 0 ? "sparkles" : "tag.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(Brand.success)
                    Text(
                        cart.totalSavings > 0
                            ? "You're saving \(rupees(cart.totalSavings)) on this basket"
                            : "Free local delivery unlocked"
                    )
                    .font(Brand.font(11.5, weight: .semibold))
                    .foregroundStyle(Brand.success)
                    .contentTransition(.numericText())
                    Spacer()
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.successBg))
            }
            HStack {
                Text("Price (\(cart.totalItems) items)")
                    .font(Brand.font(12.5))
                    .foregroundStyle(Brand.muted)
                    .contentTransition(.numericText())
                Spacer()
                Text(rupees(cart.subtotal + cart.totalSavings))
                    .font(Brand.font(13, weight: .medium))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            if cart.totalSavings > 0 {
                HStack {
                    Text("Discount").font(Brand.font(12.5)).foregroundStyle(Brand.muted)
                    Spacer()
                    Text("− \(rupees(cart.totalSavings))")
                        .font(Brand.font(13, weight: .medium))
                        .foregroundStyle(Brand.success)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
            HStack {
                Text("Delivery fee").font(Brand.font(12.5)).foregroundStyle(Brand.muted)
                Spacer()
                Text(cart.deliveryCharge == 0 ? "FREE" : rupees(cart.deliveryCharge))
                    .font(Brand.font(13, weight: .semibold))
                    .foregroundStyle(cart.deliveryCharge == 0 ? Brand.success : Brand.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            Divider()
            HStack {
                Text("Total Amount").font(Brand.font(15, weight: .bold)).foregroundStyle(Brand.ink)
                Spacer()
                Text(rupees(cart.totalAmount))
                    .font(Brand.font(17, weight: .heavy))
                    .foregroundStyle(Brand.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            GradientButton(
                label: cart.closedShops.isEmpty
                    ? "Proceed to checkout · \(rupees(cart.totalAmount))"
                    : "Remove items from closed shops",
                trailingIcon: "arrow.right",
                disabled: !cart.closedShops.isEmpty
            ) {
                showCheckout = true
            }
            .padding(.top, 4)
        }
        .padding(16)
        .liquidGlassControl(cornerRadius: 24, tint: .white, tintOpacity: 0.34, shadowOpacity: 0.10)
        .padding(.horizontal, 12)
    }
}

private struct CartSummaryWrapper<Content: View>: View {
    @ObservedObject var chrome: TabBarChromeState
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(.bottom, chrome.isVisible ? 78 : 8)
            .animation(.interpolatingSpring(mass: 0.78, stiffness: 440, damping: 34), value: chrome.isVisible)
    }
}

private struct SwipeToRemoveCartCard<Content: View>: View {
    let onDelete: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var offsetX: CGFloat = 0
    @State private var swipingHorizontal: Bool? = nil
    @State private var triggeredThresholdHaptic = false

    private let revealWidth: CGFloat = 84

    var body: some View {
        ZStack(alignment: .trailing) {
            if offsetX < -4 {
                Button {
                    withAnimation(.spring(response: 0.25)) {
                        offsetX = 0
                    }
                    onDelete()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 16, weight: .bold))
                        Text("Remove")
                            .font(Brand.font(10.5, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(width: max(68, -offsetX - 18))
                    .frame(maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Brand.danger))
                }
                .buttonStyle(SpringPressStyle())
                .padding(.trailing, 12)
            }

            content()
                .offset(x: offsetX)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { value in
                            if swipingHorizontal == nil {
                                let dx = abs(value.translation.width)
                                let dy = abs(value.translation.height)
                                if dx > 10 || dy > 10 {
                                    swipingHorizontal = dx > dy * 1.45 && value.translation.width < 0
                                }
                            }
                            guard swipingHorizontal == true else { return }
                            let target = min(0, max(value.translation.width, -165))
                            offsetX = target
                            if target <= -revealWidth && !triggeredThresholdHaptic {
                                triggeredThresholdHaptic = true
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            } else if target > -revealWidth {
                                triggeredThresholdHaptic = false
                            }
                        }
                        .onEnded { value in
                            defer {
                                swipingHorizontal = nil
                                triggeredThresholdHaptic = false
                            }
                            guard swipingHorizontal == true else { return }
                            if offsetX <= -145 {
                                withAnimation(.spring(response: 0.24)) {
                                    offsetX = -320
                                }
                                onDelete()
                            } else if offsetX <= -revealWidth * 0.72 {
                                withAnimation(.interpolatingSpring(mass: 0.75, stiffness: 420, damping: 32)) {
                                    offsetX = -revealWidth
                                }
                            } else {
                                withAnimation(.interpolatingSpring(mass: 0.75, stiffness: 420, damping: 32)) {
                                    offsetX = 0
                                }
                            }
                        }
                )
        }
    }
}

// MARK: - Checkout

private enum OutOfStockRule: String, CaseIterable, Identifiable {
    case refund = "REFUND"
    case callFirst = "CALL_FIRST"
    case replaceClosest = "REPLACE"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .refund: "Refund automatically"
        case .callFirst: "Call me first"
        case .replaceClosest: "Pick closest swap"
        }
    }

    var subtitle: String {
        switch self {
        case .refund: "Skip & refund missing items"
        case .callFirst: "Shop calls before swapping"
        case .replaceClosest: "Allow similar brand or size"
        }
    }

    var icon: String {
        switch self {
        case .refund: "arrow.uturn.left.circle.fill"
        case .callFirst: "phone.badge.waveform.fill"
        case .replaceClosest: "arrow.triangle.2.circlepath"
        }
    }
}

struct CheckoutView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage("vr_oos_rule") private var oosRuleRaw: String = OutOfStockRule.refund.rawValue

    @State private var selectedAddress: AddressModel? = nil
    @State private var quotedCart: CartData? = nil
    @State private var method = "COD"
    @State private var couponCode = ""
    @State private var appliedCoupon: CouponResult? = nil
    @State private var applyingCoupon = false
    @State private var note = ""
    @State private var placing = false

    @State private var showAddressPicker = false
    @State private var showAddAddress = false
    @State private var showOffers = false
    @State private var offers: [AvailableCoupon] = []
    @State private var cashfreeSession: PlaceOrderResult? = nil
    @State private var confirmedOrder: (result: PlaceOrderResult, paid: Bool, pending: Bool)? = nil
    @State private var showLegal = false

    var body: some View {
        let cart = quotedCart ?? appState.cart
        let cfg = appState.appConfig
        let discount = (appliedCoupon?.valid == true) ? (appliedCoupon?.discount ?? 0) : 0
        let payable = max(0, cart.totalAmount - discount)
        let codAllowed = cfg == nil || (cfg!.codEnabled && payable <= cfg!.codMaxAmount)
        let onlineAllowed = cfg?.onlinePaymentsEnabled == true
        let blocked = !onlineAllowed && !codAllowed
        let closed = cart.closedShops

        let areaProblem: String? = {
            guard let a = selectedAddress, let lat = a.latitude, let lng = a.longitude else { return nil }
            return appState.serviceArea?.problem(lat: lat, lng: lng, pincode: a.pincode)
        }()
        let notDeliverable = areaProblem ?? (quotedCart != nil && !cart.deliverable ? cart.deliveryNotice : nil)

        Group {
            if cart.items.isEmpty {
                EmptyStateView(icon: "cart", title: "Your cart is empty")
            } else {
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            if let notDeliverable {
                                NoticeBox(icon: "location.slash", fg: Brand.danger, bg: Brand.dangerBg,
                                          text: "\(notDeliverable) Choose or add an address inside our delivery area.")
                            }
                            if !closed.isEmpty {
                                NoticeBox(icon: "storefront", fg: Brand.danger, bg: Brand.dangerBg,
                                          text: "\(closed.joined(separator: ", ")) isn't taking orders right now.")
                            }

                            sectionCard(title: "Delivery address", icon: "mappin.and.ellipse") {
                                if let a = selectedAddress {
                                    HStack(alignment: .top) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack {
                                                StatusPill(label: a.type)
                                                Text("\(a.name) · \(a.phone)").font(Brand.font(13, weight: .semibold))
                                            }
                                            Text(a.shortLine).font(Brand.font(12.5)).foregroundStyle(Brand.muted)
                                        }
                                        Spacer()
                                        Button("Change") { showAddressPicker = true }
                                            .font(Brand.font(13, weight: .semibold)).foregroundStyle(Brand.violet)
                                    }
                                } else {
                                    HStack {
                                        Text("No delivery address yet").font(Brand.font(13)).foregroundStyle(Brand.muted)
                                        Spacer()
                                        Button("Add address") { showAddAddress = true }
                                            .font(Brand.font(13, weight: .bold)).foregroundStyle(Brand.violet)
                                    }
                                }
                            }

                            if cart.deliveries.count > 1 {
                                NoticeBox(icon: "shippingbox", text: "Your items come from \(cart.deliveries.count) shops, so they arrive in \(cart.deliveries.count) separate deliveries.")
                            }

                            sectionCard(title: "Payment", icon: "creditcard") {
                                VStack(spacing: 10) {
                                    if onlineAllowed {
                                        paymentRow(id: "ONLINE", icon: "bolt.fill", title: "Pay online",
                                                   sub: "UPI, cards, net banking & wallets — secured by Cashfree", enabled: true)
                                        Divider()
                                    }
                                    paymentRow(
                                        id: "COD",
                                        icon: "banknote",
                                        title: "Cash on delivery",
                                        sub: codAllowed
                                            ? "Pay by cash or UPI QR to the delivery partner when it arrives"
                                            : (cfg?.codEnabled == false ? "Not available right now" : "Available up to \(rupees(cfg?.codMaxAmount ?? 5000))"),
                                        enabled: codAllowed
                                    )
                                }
                            }

                            sectionCard(title: "Offers", icon: "tag") {
                                if let c = appliedCoupon, c.valid {
                                    HStack {
                                        Image(systemName: "checkmark.seal.fill").foregroundStyle(Brand.success)
                                        VStack(alignment: .leading) {
                                            Text("'\(c.code)' applied").font(Brand.font(13.5, weight: .bold)).foregroundStyle(Brand.success)
                                            Text("You save \(rupees(c.discount))").font(Brand.font(12)).foregroundStyle(Brand.muted)
                                        }
                                        Spacer()
                                        Button("Remove") {
                                            appliedCoupon = nil
                                            couponCode = ""
                                        }
                                        .font(Brand.font(13, weight: .semibold)).foregroundStyle(Brand.violet)
                                    }
                                } else {
                                    VStack(alignment: .leading, spacing: 10) {
                                        let canApply = !couponCode.trimmingCharacters(in: .whitespaces).isEmpty
                                        HStack(spacing: 8) {
                                            TextField("", text: $couponCode, prompt: Text("Enter coupon code").foregroundStyle(Brand.muted))
                                                .font(Brand.font(13.5, weight: .medium))
                                                .textInputAutocapitalization(.characters)
                                                .padding(.horizontal, 12)
                                                .frame(height: 44)
                                                .styledInputField(cornerRadius: 12, fill: Brand.page)
                                            Button {
                                                Task { await applyCoupon(cart.subtotal) }
                                            } label: {
                                                Text(applyingCoupon ? "…" : "Apply")
                                                    .font(Brand.font(13, weight: .bold))
                                                    .foregroundStyle(canApply ? .white : Brand.muted)
                                                    .padding(.horizontal, 18)
                                                    .frame(height: 44)
                                                    .background(
                                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                            .fill(canApply ? AnyShapeStyle(Brand.buttonGradient) : AnyShapeStyle(Brand.lavenderTile))
                                                    )
                                            }
                                            .buttonStyle(SpringPressStyle(scale: 0.96))
                                            .disabled(applyingCoupon || !canApply)
                                        }
                                        Button {
                                            Task {
                                                offers = (try? await CommerceService.availableCoupons()) ?? []
                                                showOffers = true
                                            }
                                        } label: {
                                            HStack(spacing: 8) {
                                                Image(systemName: "tag.fill")
                                                    .font(.system(size: 12.5, weight: .semibold))
                                                    .foregroundStyle(Brand.actionAccent)
                                                Text("Browse available coupons & offers")
                                                    .font(Brand.font(12.5, weight: .semibold))
                                                    .foregroundStyle(Brand.ink)
                                                Spacer()
                                                Image(systemName: "chevron.right")
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundStyle(Brand.muted)
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 10)
                                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.lavender))
                                        }
                                        .buttonStyle(SpringPressStyle(scale: 0.98))
                                    }
                                }
                            }

                            sectionCard(title: "If an item is out of stock", icon: "arrow.triangle.2.circlepath") {
                                let currentRule = OutOfStockRule(rawValue: oosRuleRaw) ?? .refund
                                VStack(spacing: 8) {
                                    ForEach(OutOfStockRule.allCases) { rule in
                                        let active = currentRule == rule
                                        Button {
                                            UISelectionFeedbackGenerator().selectionChanged()
                                            withAnimation(.snappy(duration: 0.2)) {
                                                oosRuleRaw = rule.rawValue
                                            }
                                        } label: {
                                            HStack(spacing: 10) {
                                                Image(systemName: rule.icon)
                                                    .font(.system(size: 14, weight: .semibold))
                                                    .foregroundStyle(active ? Brand.actionAccent : Brand.muted)
                                                    .frame(width: 22)
                                                VStack(alignment: .leading, spacing: 1) {
                                                    Text(rule.title)
                                                        .font(Brand.font(13, weight: .semibold))
                                                        .foregroundStyle(Brand.ink)
                                                    Text(rule.subtitle)
                                                        .font(Brand.font(11))
                                                        .foregroundStyle(Brand.muted)
                                                }
                                                Spacer()
                                                Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                                    .foregroundStyle(active ? Brand.actionAccent : Brand.faint)
                                            }
                                            .padding(.horizontal, 11)
                                            .padding(.vertical, 9)
                                            .background(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .fill(active ? Brand.lavender : Brand.page)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .strokeBorder(active ? Brand.actionAccent.opacity(0.55) : Brand.line.opacity(0.65), lineWidth: 0.85)
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

                            sectionCard(title: "Note for the shop (optional)", icon: "square.and.pencil") {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 7) {
                                        ForEach(["Leave at door", "Call on arrival", "Don't ring bell"], id: \.self) { preset in
                                            let selected = note.localizedCaseInsensitiveContains(preset)
                                            Button {
                                                UISelectionFeedbackGenerator().selectionChanged()
                                                if selected {
                                                    note = note.replacingOccurrences(of: preset, with: "")
                                                        .trimmingCharacters(in: CharacterSet(charactersIn: " ·,\n"))
                                                } else if note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                                    note = preset
                                                } else {
                                                    note += " · \(preset)"
                                                }
                                            } label: {
                                                Text(preset)
                                                    .font(Brand.font(11.5, weight: .semibold))
                                                    .foregroundStyle(selected ? .white : Brand.inkSoft)
                                                    .padding(.horizontal, 10)
                                                    .padding(.vertical, 6)
                                                    .background(
                                                        Capsule()
                                                            .fill(selected ? Brand.actionAccent : Brand.page)
                                                            .overlay(Capsule().strokeBorder(selected ? .clear : Brand.line, lineWidth: 0.75))
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.bottom, 4)
                                }
                                TextField("", text: $note, prompt: Text("e.g. Ring the bell twice, gift wrap please").foregroundStyle(Brand.muted), axis: .vertical)
                                    .lineLimit(2...4)
                                    .padding(10)
                                    .styledInputField(cornerRadius: 12, fill: Brand.page)
                            }

                            sectionCard(title: "Bill details", icon: "doc.text") {
                                VStack(spacing: 6) {
                                    billRow("Price (\(cart.totalItems) items)", cart.subtotal + cart.totalSavings)
                                    if cart.totalSavings > 0 {
                                        billRow("Discount", -cart.totalSavings, color: Brand.success)
                                    }
                                    billRow("Delivery fee", cart.deliveryCharge,
                                            labelOverride: cart.deliveryCharge == 0 ? "FREE" : nil,
                                            color: cart.deliveryCharge == 0 ? Brand.success : nil)
                                    if discount > 0, let c = appliedCoupon {
                                        billRow("Promo code \(c.code)", -discount, color: Brand.success)
                                    }
                                    Divider()
                                    billRow("To pay", payable, bold: true)
                                }
                            }

                            Button { showLegal = true } label: {
                                Text("By placing this order you agree to the Terms, Privacy, Refund & Shipping policies.")
                                    .font(Brand.font(11.5))
                                    .foregroundStyle(Brand.muted)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .padding(14)
                    }

                    HStack(spacing: 14) {
                        VStack(alignment: .leading) {
                            Text("To pay").font(Brand.font(11)).foregroundStyle(Brand.muted)
                            Text(rupees(payable)).font(Brand.font(20, weight: .bold)).foregroundStyle(Brand.ink)
                        }
                        GradientButton(
                            label: method == "COD" ? "Place order" : "Pay \(rupees(payable))",
                            trailingIcon: "arrow.right",
                            loading: placing,
                            disabled: placing || !closed.isEmpty || selectedAddress == nil || blocked || notDeliverable != nil
                        ) {
                            Task { await placeOrder(onlineAllowed: onlineAllowed) }
                        }
                    }
                    .padding(14)
                    .liquidGlassControl(cornerRadius: 24, tint: .white, tintOpacity: 0.34, shadowOpacity: 0.10)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
                }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle("Checkout")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if selectedAddress == nil {
                selectedAddress = appState.addresses.first(where: \.isDefault) ?? appState.addresses.first
            }
            if !onlineAllowed { method = "COD" }
            else if !codAllowed { method = "ONLINE" }
        }
        .task(id: selectedAddress?.id) {
            if let id = selectedAddress?.id {
                quotedCart = try? await appState.fetchCartQuote(addressId: id)
            }
        }
        .sheet(isPresented: $showAddressPicker) {
            NavigationStack {
                AddressListView(selectable: true) { picked in
                    selectedAddress = picked
                    showAddressPicker = false
                }
            }
        }
        .sheet(isPresented: $showAddAddress) {
            NavigationStack {
                AddressFormView()
            }
        }
        .sheet(isPresented: $showOffers) {
            NavigationStack {
                Group {
                    if offers.isEmpty {
                        EmptyStateView(
                            icon: "tag",
                            title: "No coupons available right now",
                            message: "Check back soon for seasonal promos."
                        )
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 10) {
                                ForEach(offers) { o in
                                    HStack(spacing: 12) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(Brand.lavenderTile)
                                                .frame(width: 38, height: 38)
                                            Image(systemName: "tag.fill")
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(Brand.actionAccent)
                                        }
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(o.code)
                                                .font(Brand.font(14, weight: .heavy))
                                                .foregroundStyle(Brand.ink)
                                            if let d = o.description, !d.isEmpty {
                                                Text(d)
                                                    .font(Brand.font(12))
                                                    .foregroundStyle(Brand.muted)
                                            }
                                        }
                                        Spacer()
                                        Button {
                                            couponCode = o.code
                                            showOffers = false
                                            UISelectionFeedbackGenerator().selectionChanged()
                                            Task { await applyCoupon(cart.subtotal) }
                                        } label: {
                                            Text("Apply")
                                                .font(Brand.font(12.5, weight: .bold))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 7)
                                                .background(Capsule().fill(Brand.buttonGradient))
                                        }
                                        .buttonStyle(SpringPressStyle())
                                    }
                                    .padding(14)
                                    .liquidGlassCard(cornerRadius: 16)
                                }
                            }
                            .padding(14)
                        }
                    }
                }
                .background(Brand.page.ignoresSafeArea())
                .navigationTitle("Available offers")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { showOffers = false }
                            .foregroundStyle(Brand.muted)
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: Binding(
            get: { cashfreeSession.map { IdentifiablePlaceOrder(result: $0) } },
            set: { if $0 == nil { cashfreeSession = nil } }
        )) { item in
            CashfreeWebCheckoutSheet(
                paymentSessionId: item.result.paymentSessionId ?? "",
                environment: item.result.environment ?? "SANDBOX"
            ) {
                cashfreeSession = nil
                Task { await finishOnlinePayment(item.result) }
            }
        }
        .navigationDestination(isPresented: $showLegal) { LegalCenterView() }
        .navigationDestination(item: Binding(
            get: { confirmedOrder.map { IdentifiablePlaceOrder(result: $0.result, paid: $0.paid, pending: $0.pending) } },
            set: { if $0 == nil { confirmedOrder = nil } }
        )) { item in
            OrderConfirmationView(result: item.result, paid: item.paid, paymentPending: item.pending)
        }
    }

    private func sectionCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundStyle(Brand.violet)
                Text(title).font(Brand.font(14.5, weight: .bold)).foregroundStyle(Brand.ink)
            }
            content()
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 16, tint: .white, tintOpacity: 0.96)
    }

    private func paymentRow(id: String, icon: String, title: String, sub: String, enabled: Bool) -> some View {
        let on = method == id
        return Button {
            if enabled { method = id }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .frame(width: 38, height: 38)
                    .background(RoundedRectangle(cornerRadius: 10).fill(on ? Brand.lavenderTile : Brand.page))
                    .foregroundStyle(on ? Brand.violet : Brand.muted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Brand.font(14, weight: .semibold)).foregroundStyle(Brand.ink)
                    Text(sub).font(Brand.font(11.5)).foregroundStyle(Brand.muted)
                }
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(on ? Brand.violet : Brand.faint)
            }
            .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func billRow(_ label: String, _ value: Double, bold: Bool = false, labelOverride: String? = nil, color: Color? = nil) -> some View {
        let text = labelOverride ?? ((value < 0 ? "− " : "") + rupees(abs(value)))
        return HStack {
            Text(label).font(Brand.font(bold ? 15 : 13, weight: bold ? .bold : .regular)).foregroundStyle(bold ? Brand.ink : Brand.inkSoft)
            Spacer()
            Text(text).font(Brand.font(bold ? 16 : 13.5, weight: bold ? .bold : .medium)).foregroundStyle(color ?? Brand.ink)
        }
    }

    private func applyCoupon(_ total: Double) async {
        let code = couponCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else { return }
        applyingCoupon = true
        do {
            let res = try await CommerceService.previewCoupon(code: code, cartTotal: total)
            appliedCoupon = res
            if !res.valid { appState.showToast(res.message, isError: true) }
        } catch {
            appState.showToast("Couldn't apply the coupon. Try again.", isError: true)
        }
        applyingCoupon = false
    }

    private func placeOrder(onlineAllowed: Bool) async {
        guard let addr = selectedAddress else { return }
        placing = true
        let activeMethod = onlineAllowed ? method : "COD"
        let selectedRule = OutOfStockRule(rawValue: oosRuleRaw) ?? .refund
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let ruleTag = "[If unavailable: \(selectedRule.title)]"
        let combinedNote = cleanNote.isEmpty ? ruleTag : "\(cleanNote) · \(ruleTag)"

        do {
            let res = try await CommerceService.placeOrder(
                addressId: addr.id,
                paymentMethod: activeMethod,
                couponCode: (appliedCoupon?.valid == true) ? appliedCoupon?.code : nil,
                note: combinedNote
            )
            if !res.isOnline {
                await appState.refreshCart()
                confirmedOrder = (res, false, false)
            } else if res.gateway == "CASHFREE", let sid = res.paymentSessionId, !sid.isEmpty {
                cashfreeSession = res
            } else {
                await finishOnlinePayment(res)
            }
        } catch {
            appState.showToast(apiMessage(error), isError: true)
            await appState.refreshCart()
        }
        placing = false
    }

    private func finishOnlinePayment(_ res: PlaceOrderResult) async {
        let status = await CommerceService.verifySafely(checkoutRef: res.checkoutRef)
        switch status {
        case .paid:
            await appState.refreshCart()
            confirmedOrder = (res, true, false)
        case .pending:
            await appState.refreshCart()
            confirmedOrder = (res, false, true)
        case .failed, .cancelled:
            placing = false
            appState.showToast("Payment incomplete. You can retry from My Orders.", isError: true)
        }
    }
}

private struct IdentifiablePlaceOrder: Identifiable, Hashable {
    let result: PlaceOrderResult
    var paid: Bool = false
    var pending: Bool = false
    var id: String { "\(result.checkoutRef)-\(paid)-\(pending)" }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct CashfreeWebCheckoutSheet: View {
    let paymentSessionId: String
    let environment: String
    let onDone: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var appState: AppState
    @State private var openedExternalUPI = false
    @State private var verifyingReturn = false
    @State private var completed = false

    private func completeAndVerify() {
        guard !completed else { return }
        completed = true
        dismiss()
        onDone()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                CashfreeWebView(
                    paymentSessionId: paymentSessionId,
                    environment: environment,
                    onOpenedExternalUPI: {
                        openedExternalUPI = true
                    },
                    onFinished: {
                        completeAndVerify()
                    }
                )

                if verifyingReturn {
                    VStack(spacing: 12) {
                        ProgressView().tint(Brand.actionAccent)
                        Text("Returning from UPI app…")
                            .font(Brand.font(15, weight: .bold))
                            .foregroundStyle(Brand.ink)
                        Text("Checking your payment confirmation")
                            .font(Brand.font(12.5))
                            .foregroundStyle(Brand.muted)
                    }
                    .padding(22)
                    .liquidGlass(cornerRadius: 20)
                    .padding(28)
                }
            }
            .navigationTitle("Complete Payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        completeAndVerify()
                    }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active, openedExternalUPI, !verifyingReturn else { return }
                verifyingReturn = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    completeAndVerify()
                }
            }
            .onChange(of: appState.paymentReturnTick) { _, _ in
                verifyingReturn = true
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    completeAndVerify()
                }
            }
        }
    }
}

struct CashfreeWebView: UIViewRepresentable {
    let paymentSessionId: String
    let environment: String
    let onOpenedExternalUPI: () -> Void
    let onFinished: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onOpenedExternalUPI: onOpenedExternalUPI, onFinished: onFinished)
    }

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView()
        web.navigationDelegate = context.coordinator
        let mode = environment == "PRODUCTION" ? "production" : "sandbox"
        let html = """
        <!doctype html>
        <html><head><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>
        body { font-family: -apple-system, sans-serif; display: flex; justify-content: center; align-items: center; height: 100vh; margin: 0; background: #FAF9F6; color: #111317; }
        @media (prefers-color-scheme: dark) {
          body { background: #0C0D10; color: #F5F5F7; }
        }
        </style>
        <script src="https://sdk.cashfree.com/js/v3/cashfree.js"></script></head>
        <body>
        <p>Opening Cashfree secure checkout…</p>
        <script>
        const cf = Cashfree({ mode: "\(mode)" });
        cf.checkout({ paymentSessionId: "\(paymentSessionId)", redirectTarget: "_self" });
        </script></body></html>
        """
        web.loadHTMLString(html, baseURL: URL(string: "https://sdk.cashfree.com"))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onOpenedExternalUPI: () -> Void
        let onFinished: () -> Void
        private let upiSchemes: Set<String> = [
            "phonepe", "tez", "paytmmp", "bhim", "paytm", "gpay", "amazonpay", "credpay", "upi"
        ]

        init(onOpenedExternalUPI: @escaping () -> Void, onFinished: @escaping () -> Void) {
            self.onOpenedExternalUPI = onOpenedExternalUPI
            self.onFinished = onFinished
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            let scheme = url.scheme?.lowercased() ?? ""
            if scheme == "valleyrush" {
                onFinished()
                decisionHandler(.cancel)
                return
            }
            let lowerAbs = url.absoluteString.lowercased()
            if (scheme == "http" || scheme == "https") &&
                (lowerAbs.contains("/payment-return") || lowerAbs.contains("/checkout/return") || lowerAbs.contains("/payment-status")) {
                onFinished()
                decisionHandler(.cancel)
                return
            }
            if !["http", "https", "about"].contains(scheme) {
                if upiSchemes.contains(scheme) {
                    onOpenedExternalUPI()
                }
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}

struct OrderConfirmationView: View {
    @EnvironmentObject private var appState: AppState
    let result: PlaceOrderResult
    let paid: Bool
    let paymentPending: Bool
    @State private var showOrders = false
    @State private var glow = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [(paymentPending ? Brand.warning : Brand.actionAccent).opacity(0.28), .clear],
                            center: .center,
                            startRadius: 16,
                            endRadius: 68
                        )
                    )
                    .frame(width: 136, height: 136)
                    .scaleEffect(glow ? 1.1 : 0.92)

                Circle()
                    .fill(paymentPending ? Brand.warningBg : Brand.successBg)
                    .overlay(Circle().strokeBorder((paymentPending ? Brand.warning : Brand.success).opacity(0.35), lineWidth: 1.2))
                    .frame(width: 98, height: 98)

                if paymentPending {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(Brand.warning)
                } else {
                    PixelBuddyView(kind: .scooterBuddy, size: 62)
                }
            }
            Text(paymentPending ? "Payment processing" : "Order placed!")
                .font(Brand.font(24, weight: .heavy))
                .foregroundStyle(Brand.ink)
            Text("Order #\(result.orderNumber) · \(rupees(result.amountPayable))")
                .font(Brand.font(14.5, weight: .semibold))
                .foregroundStyle(Brand.muted)
            if result.orders.count > 1 {
                VStack(spacing: 6) {
                    ForEach(result.orders) { o in
                        HStack {
                            Text(o.shopName).font(Brand.font(13, weight: .semibold))
                            Spacer()
                            Text(rupees(o.total)).font(Brand.font(13))
                        }
                    }
                }
                .padding(14)
                .liquidGlassCard(cornerRadius: 14, tint: .white, tintOpacity: 0.96)
                .padding(.horizontal, 24)
            }
            Spacer()
            VStack(spacing: 10) {
                GradientButton(label: "Track my orders") { showOrders = true }
                Button("Continue shopping") { appState.goShopping() }
                    .font(Brand.font(14.5, weight: .semibold))
                    .foregroundStyle(Brand.actionAccent)
            }
            .padding(20)
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationBarBackButtonHidden(true)
        .navigationDestination(isPresented: $showOrders) { OrdersListView() }
        .onAppear {
            if !paymentPending {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                glow = true
            }
        }
    }
}
