import SwiftUI
import MapKit

// MARK: - Orders List

struct OrdersListView: View {
    @EnvironmentObject private var app: AppState
    @State private var orders: [OrderSummary] = []
    @State private var loading = true
    @State private var error: Error?
    @State private var navOrderId: Int? = nil
    @State private var reorderingId: Int? = nil

    var body: some View {
        Group {
            if loading && orders.isEmpty {
                OrdersListSkeleton()
            } else if let error, orders.isEmpty {
                ErrorStateView(error: error, title: "Couldn't load orders") {
                    Task { await load() }
                }
            } else if orders.isEmpty {
                EmptyStateView(
                    icon: "shippingbox",
                    title: "No orders yet",
                    message: "Once you place an order, you can track its delivery and download receipts here.",
                    actionLabel: "Start shopping"
                ) {
                    app.selectedTab = 0
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(orders) { order in
                            OrderSummaryCard(
                                order: order,
                                reordering: reorderingId == order.id,
                                onOpen: { navOrderId = order.id },
                                onReorder: { Task { await reorder(order.id) } }
                            )
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 84)
                }
                .refreshable { await load() }
            }
        }
        .background(Brand.page)
        .hideTabBarWhenPushed()
        .navigationTitle("My Orders")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $navOrderId) { id in
            OrderDetailView(orderId: id)
        }
        .task { await load() }
    }

    private func load() async {
        loading = orders.isEmpty
        error = nil
        do {
            orders = try await CommerceService.fetchOrders()
        } catch {
            self.error = error
        }
        loading = false
    }

    private func reorder(_ orderId: Int) async {
        guard reorderingId == nil else { return }
        reorderingId = orderId
        defer { reorderingId = nil }
        do {
            let res = try await CommerceService.buyAgain(orderId: orderId)
            await app.refreshCart()
            if res.added > 0 {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                app.showToast("\(res.added) item\(res.added == 1 ? "" : "s") added to cart")
                app.selectedTab = 2
            } else {
                app.showToast("Items from this order are currently unavailable", isError: true)
            }
        } catch {
            app.showToast(apiMessage(error), isError: true)
        }
    }
}

private struct OrderSummaryCard: View {
    let order: OrderSummary
    var reordering: Bool = false
    let onOpen: () -> Void
    let onReorder: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: 12) {
                    ProductImageWell(urlString: order.firstItemImage, height: 58, placeholderIcon: "shippingbox", cornerRadius: 12)
                        .frame(width: 58, height: 58)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(order.orderNumber)
                                .font(Brand.font(14, weight: .bold))
                                .foregroundStyle(Brand.ink)
                            Spacer()
                            OrderStatusPill(status: order.status)
                        }
                        if let shopName = order.shopName, !shopName.isEmpty {
                            Text(shopName)
                                .font(Brand.font(12.5, weight: .semibold))
                                .foregroundStyle(Brand.violetDeep)
                        }
                        HStack(spacing: 6) {
                            Text("\(order.itemCount) \(order.itemCount == 1 ? "item" : "items")")
                            Text("·")
                            Text(rupees(order.totalAmount))
                                .font(Brand.font(13, weight: .bold))
                                .foregroundStyle(Brand.ink)
                            if let ds = order.deliveryState, !ds.isEmpty, order.status != "DELIVERED", order.status != "CANCELLED" {
                                Text("· \(ds.replacingOccurrences(of: "_", with: " ").capitalized)")
                                    .foregroundStyle(Brand.violet)
                            }
                        }
                        .font(Brand.font(12.5))
                        .foregroundStyle(Brand.muted)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                if let createdAt = OrderDateHelper.format(order.createdAt) {
                    Text(createdAt)
                        .font(Brand.font(11.5))
                        .foregroundStyle(Brand.muted)
                }
                Spacer()
                if order.status.uppercased() == "DELIVERED" {
                    Button(action: onReorder) {
                        HStack(spacing: 4) {
                            if reordering {
                                ProgressView().controlSize(.mini).tint(Brand.actionAccent)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 10.5, weight: .bold))
                            }
                            Text("Reorder")
                                .font(Brand.font(11.5, weight: .bold))
                        }
                        .foregroundStyle(Brand.actionAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Brand.lavenderTile))
                        .overlay(Capsule().strokeBorder(Brand.actionAccent.opacity(0.35), lineWidth: 0.75))
                    }
                    .buttonStyle(SpringPressStyle())
                    .disabled(reordering)
                } else {
                    Text(order.paymentMethod == "ONLINE" ? "Paid \(order.paymentStatus.lowercased())" : "Cash on delivery")
                        .font(Brand.font(11.5, weight: .medium))
                        .foregroundStyle(Brand.muted)
                    Button(action: onOpen) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Brand.lilac)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18)
    }
}

struct OrderStatusPill: View {
    let status: String

    private var style: (String, Color, Color) {
        switch status.uppercased() {
        case "DELIVERED":
            return ("Delivered", Brand.success, Brand.successBg)
        case "CANCELLED":
            return ("Cancelled", Brand.danger, Brand.dangerBg)
        case "OUT_FOR_DELIVERY", "SHIPPED":
            return ("On the way", Brand.info, Brand.infoBg)
        case "PACKED", "CONFIRMED":
            return (status.capitalized, Brand.violetDeep, Brand.lavenderTile)
        default:
            return (status.replacingOccurrences(of: "_", with: " ").capitalized, Brand.warning, Brand.warningBg)
        }
    }

    var body: some View {
        let s = style
        StatusPill(label: s.0, fg: s.1, bg: s.2)
    }
}

// MARK: - Order Detail

struct OrderDetailView: View {
    let orderId: Int
    @EnvironmentObject private var app: AppState
    @Environment(\.openURL) private var openURL

    @State private var detail: OrderDetail?
    @State private var loading = true
    @State private var error: Error?
    @State private var busyAction = false
    @State private var showCancelSheet = false
    @State private var showReturnSheet = false
    @State private var showDeliveryRating = false
    @State private var reviewTarget: OrderItem?
    @State private var retrySheetWrapper: RetrySheetWrapper?

    var body: some View {
        contentView
            .background(Brand.page)
            .hideTabBarWhenPushed()
            .navigationTitle(detail?.orderNumber ?? "Order #\(orderId)")
            .navigationBarTitleDisplayMode(.inline)
            .task { await load() }
            .sheet(isPresented: $showCancelSheet) { cancelSheet }
            .sheet(isPresented: $showReturnSheet) { returnSheet }
            .sheet(isPresented: $showDeliveryRating) { deliveryRatingSheet }
            .sheet(item: $reviewTarget) { item in
                ReviewEditorSheet(
                    productId: item.productId,
                    productName: item.name,
                    imageUrl: item.imageUrl,
                    existing: nil,
                    onSaved: { Task { await load() } }
                )
            }
            .sheet(item: $retrySheetWrapper) { wrapper in
                CashfreeWebCheckoutSheet(
                    paymentSessionId: wrapper.retry.paymentSessionId,
                    environment: wrapper.retry.environment
                ) {
                    retrySheetWrapper = nil
                    Task { await finishRetryVerification(ref: wrapper.ref) }
                }
            }
    }

    @ViewBuilder
    private var contentView: some View {
        if loading && detail == nil {
            SimpleListSkeleton(rows: 5)
        } else if let error, detail == nil {
            ErrorStateView(error: error, title: "Couldn't load order") {
                Task { await load() }
            }
        } else if let d = detail {
            detailScroll(d)
        }
    }

    private func detailScroll(_ d: OrderDetail) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerCard(d)
                if d.hasActiveDelivery {
                    LiveTrackingCardView(orderId: d.id)
                }
                if let otp = d.deliveryOtp, !otp.isEmpty, d.status != "DELIVERED", d.status != "CANCELLED" {
                    otpCard(otp)
                }
                pendingPaymentBanner(d)
                refundBanner(d)
                if d.canRateDelivery || d.deliveryRating != nil {
                    deliveryRatingCard(d)
                }
                itemsCard(d)
                if let addr = d.shippingAddress {
                    addressCard(addr, note: d.customerNote)
                }
                billCard(d)
                actionsCard(d)
            }
            .padding(16)
            .padding(.bottom, 32)
        }
        .refreshable { await load() }
    }

    @ViewBuilder
    private func pendingPaymentBanner(_ d: OrderDetail) -> some View {
        if d.canRetryPayment, let ref = d.checkoutRef {
            NoticeBox(
                icon: "exclamationmark.circle.fill",
                fg: Brand.warning,
                bg: Brand.warningBg,
                text: "Payment for this order is still pending. Complete payment so the shop can prepare your order."
            )
            GradientButton(label: "Complete payment \(rupees(d.totalAmount))", loading: busyAction) {
                Task { await startRetryPayment(ref: ref) }
            }
        }
    }

    @ViewBuilder
    private func refundBanner(_ d: OrderDetail) -> some View {
        if let refund = d.refundStatus, !refund.isEmpty {
            let amt = d.refundAmount.map { " (\(rupees($0)))" } ?? ""
            NoticeBox(
                icon: "indianrupeesign.circle.fill",
                fg: Brand.info,
                bg: Brand.infoBg,
                text: "Refund status: \(refund.replacingOccurrences(of: "_", with: " "))\(amt)"
            )
        }
    }

    @ViewBuilder
    private var cancelSheet: some View {
        if let d = detail {
            CancelOrderSheet(orderNumber: d.orderNumber) { reason in
                await cancelOrder(id: d.id, reason: reason)
            }
        }
    }

    @ViewBuilder
    private var returnSheet: some View {
        if let d = detail {
            NavigationStack {
                ReturnRequestView(orderId: d.id, orderNumber: d.orderNumber)
            }
        }
    }

    @ViewBuilder
    private var deliveryRatingSheet: some View {
        if let d = detail {
            DeliveryRatingSheet(
                orderId: d.id,
                partnerName: d.deliveryPartnerName,
                onSaved: { Task { await load() } }
            )
        }
    }

    private func headerCard(_ d: OrderDetail) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(d.orderNumber)
                        .font(Brand.font(17, weight: .bold))
                        .foregroundStyle(Brand.ink)
                    if let created = OrderDateHelper.format(d.createdAt) {
                        Text("Placed on \(created)")
                            .font(Brand.font(12))
                            .foregroundStyle(Brand.muted)
                    }
                }
                Spacer()
                OrderStatusPill(status: d.status)
            }

            if let shop = d.shop {
                HStack(spacing: 8) {
                    Image(systemName: "storefront.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Brand.violet)
                    Text(shop.name)
                        .font(Brand.font(13, weight: .semibold))
                        .foregroundStyle(Brand.ink)
                    if let city = shop.city, !city.isEmpty {
                        Text("· \(city)")
                            .font(Brand.font(12.5))
                            .foregroundStyle(Brand.muted)
                    }
                }
            }

            if d.status == "CANCELLED", let reason = d.cancelReason, !reason.isEmpty {
                NoticeBox(
                    icon: "xmark.octagon.fill",
                    fg: Brand.danger,
                    bg: Brand.dangerBg,
                    text: "Cancelled\(d.cancelledBy.map { " by \($0.lowercased())" } ?? ""): \(reason)"
                )
            } else if !d.statusTimeline.isEmpty {
                OrderTimelineStepper(steps: d.statusTimeline, currentStatus: d.status)
                    .padding(.top, 4)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func otpCard(_ otp: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("Delivery Verification PIN")
                    .font(Brand.font(12.5, weight: .semibold))
                    .foregroundStyle(Brand.violetDeep)
                Text("Share this code with your rider only when handing over the order.")
                    .font(Brand.font(11.5))
                    .foregroundStyle(Brand.muted)
            }
            Spacer()
            Text(otp)
                .font(Brand.font(20, weight: .heavy))
                .tracking(3)
                .foregroundStyle(Brand.violet)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12).fill(Brand.lavender))
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: Brand.lavender, tintOpacity: 0.92)
    }

    private func deliveryRatingCard(_ d: OrderDetail) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "bicycle")
                    .foregroundStyle(Brand.violet)
                Text(d.deliveryPartnerName ?? "Delivery Partner")
                    .font(Brand.font(14, weight: .bold))
                Spacer()
                if let rating = d.deliveryRating {
                    StarRow(value: rating, size: 14)
                } else if d.canRateDelivery {
                    Button("Rate delivery") {
                        showDeliveryRating = true
                    }
                    .font(Brand.font(13, weight: .semibold))
                    .foregroundStyle(Brand.violet)
                }
            }
            if let comment = d.deliveryRatingComment, !comment.isEmpty {
                Text("“\(comment)”")
                    .font(Brand.font(12.5))
                    .foregroundStyle(Brand.muted)
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18)
    }

    private func itemsCard(_ d: OrderDetail) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Items (\(d.items.count))")
                .font(Brand.font(15, weight: .bold))
                .foregroundStyle(Brand.ink)

            ForEach(d.items) { item in
                HStack(alignment: .top, spacing: 12) {
                    NavigationLink {
                        ProductDetailView(productId: item.productId)
                    } label: {
                        ProductImageWell(urlString: item.imageUrl, height: 54, placeholderIcon: "basket", cornerRadius: 11)
                            .frame(width: 54, height: 54)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        NavigationLink {
                            ProductDetailView(productId: item.productId)
                        } label: {
                            Text(item.name)
                                .font(Brand.font(13.5, weight: .semibold))
                                .foregroundStyle(Brand.ink)
                                .multilineTextAlignment(.leading)
                        }
                        Text("\(item.quantity) × \(rupees(item.price)) · \(item.shopName)")
                            .font(Brand.font(12))
                            .foregroundStyle(Brand.muted)

                        if d.status == "DELIVERED" {
                            if let my = item.myRating {
                                StarRow(value: my, size: 12)
                            } else {
                                Button("Rate item") {
                                    reviewTarget = item
                                }
                                .font(Brand.font(12, weight: .semibold))
                                .foregroundStyle(Brand.violet)
                            }
                        }
                    }

                    Spacer()

                    Text(rupees(item.lineTotal))
                        .font(Brand.font(13.5, weight: .bold))
                        .foregroundStyle(Brand.ink)
                }
                if item.id != d.items.last?.id {
                    Divider()
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func addressCard(_ addr: AddressModel, note: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Delivery Address", systemImage: "mappin.and.ellipse")
                .font(Brand.font(14, weight: .bold))
                .foregroundStyle(Brand.ink)
            Text("\(addr.name) · \(addr.phone)")
                .font(Brand.font(13, weight: .semibold))
            Text(addr.shortLine)
                .font(Brand.font(12.5))
                .foregroundStyle(Brand.muted)
            if let note, !note.isEmpty {
                Text("Note: \(note)")
                    .font(Brand.font(12))
                    .foregroundStyle(Brand.violetDeep)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func billCard(_ d: OrderDetail) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Bill Summary")
                .font(Brand.font(15, weight: .bold))
                .foregroundStyle(Brand.ink)
            billRow("Items subtotal", rupees(d.productFee))
            if d.gst > 0 {
                billRow("Taxes & GST", rupees(d.gst))
            }
            billRow("Delivery fee", d.deliveryCharge == 0 ? "Free" : rupees(d.deliveryCharge))
            if d.discountAmount > 0 {
                billRow(
                    d.couponCode.map { "Discount (\($0))" } ?? "Discount",
                    "-\(rupees(d.discountAmount))",
                    valueColor: Brand.success
                )
            }
            Divider()
            HStack {
                Text("Total")
                    .font(Brand.font(15, weight: .bold))
                Spacer()
                Text(rupees(d.totalAmount))
                    .font(Brand.font(16, weight: .heavy))
                    .foregroundStyle(Brand.violet)
            }
            Text("Payment: \(d.paymentMethod) · \(d.paymentStatus)")
                .font(Brand.font(12))
                .foregroundStyle(Brand.muted)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20)
    }

    private func billRow(_ label: String, _ value: String, valueColor: Color = Brand.ink) -> some View {
        HStack {
            Text(label)
                .font(Brand.font(13))
                .foregroundStyle(Brand.muted)
            Spacer()
            Text(value)
                .font(Brand.font(13, weight: .semibold))
                .foregroundStyle(valueColor)
        }
    }

    private func actionsCard(_ d: OrderDetail) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    Task { await buyAgain(id: d.id) }
                } label: {
                    Label("Buy again", systemImage: "arrow.clockwise")
                        .font(Brand.font(13.5, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .foregroundStyle(.white)
                        .background(Capsule().fill(Brand.buttonGradient))
                }
                .disabled(busyAction)

                Button {
                    Task { await openReceipt(id: d.id) }
                } label: {
                    Label("Receipt", systemImage: "doc.text")
                        .font(Brand.font(13.5, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .foregroundStyle(Brand.violetDeep)
                        .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.72, isInteractive: true)
                }
                .disabled(busyAction)
            }

            HStack(spacing: 10) {
                if d.status == "DELIVERED" {
                    Button {
                        showReturnSheet = true
                    } label: {
                        Label("Return items", systemImage: "arrow.uturn.left")
                            .font(Brand.font(13.5, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .foregroundStyle(Brand.ink)
                            .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.72, isInteractive: true)
                    }
                }

                NavigationLink {
                    SupportCenterView()
                } label: {
                    Label("Need help", systemImage: "questionmark.circle")
                        .font(Brand.font(13.5, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .foregroundStyle(Brand.ink)
                        .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.72, isInteractive: true)
                }
            }

            if d.canCancel {
                Button(role: .destructive) {
                    showCancelSheet = true
                } label: {
                    Text("Cancel order")
                        .font(Brand.font(13.5, weight: .semibold))
                        .foregroundStyle(Brand.danger)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                }
                .disabled(busyAction)
            }
        }
    }

    private func load() async {
        loading = detail == nil
        error = nil
        do {
            detail = try await CommerceService.fetchOrderDetail(id: orderId)
        } catch {
            self.error = error
        }
        loading = false
    }

    private func buyAgain(id: Int) async {
        busyAction = true
        defer { busyAction = false }
        do {
            let result = try await CommerceService.buyAgain(orderId: id)
            await app.refreshCart()
            if result.skipped.isEmpty {
                app.showToast("\(result.added) item(s) added to cart")
            } else {
                app.showToast("\(result.added) added · \(result.skipped.count) unavailable")
            }
            app.selectedTab = 2
        } catch {
            app.showToast(apiMessage(error), isError: true)
        }
    }

    private func openReceipt(id: Int) async {
        busyAction = true
        defer { busyAction = false }
        do {
            let link = try await CommerceService.receiptLink(orderId: id)
            if let url = URL(string: link) {
                openURL(url)
            }
        } catch {
            app.showToast(apiMessage(error), isError: true)
        }
    }

    private func cancelOrder(id: Int, reason: String) async {
        busyAction = true
        defer { busyAction = false }
        do {
            detail = try await CommerceService.cancelOrder(id: id, reason: reason)
            app.showToast("Order cancelled")
        } catch {
            app.showToast(apiMessage(error), isError: true)
        }
    }

    private func startRetryPayment(ref: String) async {
        busyAction = true
        defer { busyAction = false }
        do {
            let retry = try await CommerceService.retryPayment(ref: ref)
            retrySheetWrapper = RetrySheetWrapper(retry: retry, ref: ref)
        } catch {
            app.showToast(apiMessage(error), isError: true)
        }
    }

    private func finishRetryVerification(ref: String) async {
        let outcome = await CommerceService.verifySafely(checkoutRef: ref)
        switch outcome {
        case .paid:
            app.showToast("Payment confirmed!")
        case .pending:
            app.showToast("Payment still verifying — check again in a moment.")
        case .failed, .cancelled:
            app.showToast("Payment could not be confirmed. You can retry anytime.", isError: true)
        }
        await load()
    }
}

private struct RetrySheetWrapper: Identifiable {
    let id = UUID()
    let retry: PaymentRetry
    let ref: String
}

private struct CancelOrderSheet: View {
    let orderNumber: String
    let onConfirm: (String) async -> Void
    @Environment(\.dismiss) private var dismiss

    private let reasons = [
        "Ordered by mistake",
        "Delivery is taking too long",
        "Found a better price elsewhere",
        "Need to change delivery address",
        "Other",
    ]
    @State private var selected = "Ordered by mistake"
    @State private var note = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("Why are you cancelling \(orderNumber)?")
                    .font(Brand.font(15, weight: .bold))
                ForEach(reasons, id: \.self) { reason in
                    Button {
                        selected = reason
                    } label: {
                        HStack {
                            Image(systemName: selected == reason ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(selected == reason ? Brand.violet : Brand.muted)
                            Text(reason)
                                .font(Brand.font(14))
                                .foregroundStyle(Brand.ink)
                            Spacer()
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                }
                if selected == "Other" {
                    TextField("", text: $note, prompt: Text("Tell us more...").foregroundStyle(Brand.muted))
                        .padding(12)
                        .styledInputField(cornerRadius: 12, fill: Brand.card)
                }
                Spacer()
                GradientButton(label: "Confirm Cancellation", loading: busy, gradient: Brand.heroGradient) {
                    busy = true
                    let finalReason = selected == "Other" && !note.trimmingCharacters(in: .whitespaces).isEmpty
                        ? note.trimmingCharacters(in: .whitespaces)
                        : selected
                    Task {
                        await onConfirm(finalReason)
                        busy = false
                        dismiss()
                    }
                }
            }
            .padding(20)
            .navigationTitle("Cancel Order")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Live Tracking Card (Apple MapKit + 10s polling)

struct LiveTrackingCardView: View {
    let orderId: Int
    @Environment(\.openURL) private var openURL
    @State private var tracking: TrackingInfo?
    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(tracking?.live == true ? Brand.success : Brand.warning)
                        .frame(width: 8, height: 8)
                    Text(tracking?.live == true ? "Live Tracking" : "Delivery Status")
                        .font(Brand.font(14, weight: .bold))
                        .foregroundStyle(Brand.ink)
                }
                Spacer()
                if let eta = tracking?.etaMinutes {
                    StatusPill(label: "\(eta) min away", fg: Brand.success, bg: Brand.successBg)
                } else if let state = tracking?.deliveryState {
                    StatusPill(label: state.replacingOccurrences(of: "_", with: " ").capitalized)
                }
            }

            if let t = tracking {
                Map(position: $position) {
                    if let shop = t.shop {
                        Marker(shop.label ?? "Shop", coordinate: shop.coordinate)
                            .tint(Brand.violet)
                    }
                    if let drop = t.drop {
                        Marker(drop.label ?? "Delivery", coordinate: drop.coordinate)
                            .tint(Brand.success)
                    }
                    if let rider = t.rider {
                        Annotation("Rider", coordinate: rider.coordinate) {
                            ZStack {
                                Circle()
                                    .fill(Brand.actionAccent.opacity(0.28))
                                    .frame(width: 42, height: 42)
                                Circle()
                                    .fill(Color(hex: 0x13161D))
                                    .overlay(Circle().strokeBorder(Color(hex: 0xF2BC5E), lineWidth: 1.5))
                                    .frame(width: 34, height: 34)
                                PixelBuddyView(kind: .scooterBuddy, size: 22, interactive: false)
                            }
                            .shadow(color: .black.opacity(0.28), radius: 5, y: 2)
                        }
                    }
                    if let route = t.route, route.coordinates.count >= 2 {
                        MapPolyline(coordinates: route.coordinates)
                            .stroke(Brand.violet, lineWidth: 4)
                    }
                }
                .frame(height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(Brand.lavenderTile).frame(width: 40, height: 40)
                        Image(systemName: "figure.outdoor.cycle")
                            .foregroundStyle(Brand.violet)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.riderName ?? "Delivery Partner")
                            .font(Brand.font(13.5, weight: .semibold))
                        Text([t.vehicle, t.riderSeenAt.map { "Updated \($0.formatted(.relative(presentation: .named)))" }]
                            .compactMap { $0 }
                            .joined(separator: " · "))
                            .font(Brand.font(11.5))
                            .foregroundStyle(Brand.muted)
                    }
                    Spacer()
                    if let phone = t.riderPhone, !phone.isEmpty {
                        Button {
                            if let url = URL(string: "tel:\(phone)") { openURL(url) }
                        } label: {
                            Image(systemName: "phone.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(Brand.success))
                        }
                    }
                }
            } else {
                ProgressView("Fetching live location...")
                    .frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 20)
        .task {
            while !Task.isCancelled {
                await poll()
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }

    private func poll() async {
        guard let info = try? await CommerceService.fetchTracking(orderId: orderId) else { return }
        tracking = info
        let coords = [info.shop?.coordinate, info.drop?.coordinate, info.rider?.coordinate].compactMap { $0 }
        if !coords.isEmpty {
            let lats = coords.map(\.latitude)
            let lngs = coords.map(\.longitude)
            let center = CLLocationCoordinate2D(
                latitude: ((lats.min() ?? 0) + (lats.max() ?? 0)) / 2,
                longitude: ((lngs.min() ?? 0) + (lngs.max() ?? 0)) / 2
            )
            let span = MKCoordinateSpan(
                latitudeDelta: max(0.015, ((lats.max() ?? 0) - (lats.min() ?? 0)) * 1.6),
                longitudeDelta: max(0.015, ((lngs.max() ?? 0) - (lngs.min() ?? 0)) * 1.6)
            )
            position = .region(MKCoordinateRegion(center: center, span: span))
        }
    }
}

// MARK: - Return Request

struct ReturnRequestView: View {
    let orderId: Int
    let orderNumber: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var app: AppState

    private let reasons = [
        "Damaged or broken",
        "Defective or not working",
        "Expired or spoiled",
        "Wrong item sent",
        "Item missing from the order",
        "Other",
    ]

    @State private var state: OrderReturnState?
    @State private var loading = true
    @State private var error: Error?
    @State private var qty: [Int: Int] = [:]
    @State private var selectedReason: String = "Damaged or broken"
    @State private var details = ""
    @State private var upi = ""
    @State private var quotedRefund: Double?
    @State private var quoting = false
    @State private var busy = false
    @State private var quoteTask: Task<Void, Never>?

    var body: some View {
        Group {
            if loading && state == nil {
                ProgressView("Checking return eligibility...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error, state == nil {
                ErrorStateView(error: error, title: "Couldn't load return details") {
                    Task { await load() }
                }
            } else if let s = state {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if let current = s.current {
                            existingReturnView(current)
                        } else if !s.open {
                            NoticeBox(
                                icon: "clock.badge.exclamationmark",
                                fg: Brand.warning,
                                bg: Brand.warningBg,
                                text: s.message ?? "The \(s.windowDays)-day return window for this order has closed."
                            )
                        } else {
                            returnForm(s)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .background(Brand.page)
        .navigationTitle("Return · \(orderNumber)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
        }
        .task { await load() }
    }

    private func existingReturnView(_ cur: OrderReturnInfo) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Return #\(cur.id)")
                        .font(Brand.font(16, weight: .bold))
                    Spacer()
                    StatusPill(label: cur.status.replacingOccurrences(of: "_", with: " ").capitalized)
                }
                Text("Reason: \(cur.reason)")
                    .font(Brand.font(13))
                    .foregroundStyle(Brand.muted)
                Text("Estimated refund: \(rupees(cur.refundAmount))")
                    .font(Brand.font(14, weight: .bold))
                    .foregroundStyle(Brand.violet)
                if let code = cur.pickupCode, !code.isEmpty {
                    Text("Pickup code: \(code)")
                        .font(Brand.font(14, weight: .heavy))
                        .foregroundStyle(Brand.violetDeep)
                }
                if let reject = cur.rejectReason, !reject.isEmpty {
                    NoticeBox(icon: "xmark.circle.fill", fg: Brand.danger, bg: Brand.dangerBg, text: reject)
                }
                if let fail = cur.failReason, !fail.isEmpty {
                    NoticeBox(icon: "exclamationmark.triangle.fill", fg: Brand.warning, bg: Brand.warningBg, text: fail)
                }
                if let rider = cur.riderName {
                    HStack {
                        Text("Pickup partner: \(rider)")
                            .font(Brand.font(13, weight: .medium))
                        Spacer()
                        if let phone = cur.riderPhone, let url = URL(string: "tel:\(phone)") {
                            Button("Call") { openURL(url) }
                                .font(Brand.font(13, weight: .semibold))
                        }
                    }
                }
            }
            .padding(16)
            .liquidGlassCard(cornerRadius: 20)

            if cur.canCancel {
                Button(role: .destructive) {
                    Task { await cancelReturn() }
                } label: {
                    Text(busy ? "Cancelling..." : "Cancel Return Request")
                        .font(Brand.font(14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .foregroundStyle(Brand.danger)
                        .liquidGlassCapsule()
                }
                .disabled(busy)
            }
        }
    }

    private func returnForm(_ s: OrderReturnState) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Select items to return")
                .font(Brand.font(15, weight: .bold))

            ForEach(s.items) { item in
                let selectedCount = qty[item.orderItemId] ?? 0
                HStack(spacing: 12) {
                    ProductImageWell(urlString: item.imageUrl, height: 48, placeholderIcon: "shippingbox", cornerRadius: 10)
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(Brand.font(13.5, weight: .semibold))
                            .lineLimit(2)
                        Text("\(rupees(item.price)) · Max \(item.quantity)")
                            .font(Brand.font(12))
                            .foregroundStyle(Brand.muted)
                    }
                    Spacer()
                    Stepper("\(selectedCount)", value: Binding(
                        get: { qty[item.orderItemId] ?? 0 },
                        set: { newVal in
                            qty[item.orderItemId] = max(0, min(item.quantity, newVal))
                            scheduleQuote()
                        }
                    ), in: 0...item.quantity)
                    .labelsHidden()
                    Text("\(selectedCount)")
                        .font(Brand.font(14, weight: .bold))
                        .frame(width: 24)
                }
                .padding(12)
                .liquidGlassCard(cornerRadius: 16)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Reason")
                    .font(Brand.font(14, weight: .bold))
                ForEach(reasons, id: \.self) { reason in
                    Button {
                        selectedReason = reason
                    } label: {
                        HStack {
                            Image(systemName: selectedReason == reason ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selectedReason == reason ? Brand.violet : Brand.muted)
                            Text(reason)
                                .font(Brand.font(13.5))
                                .foregroundStyle(Brand.ink)
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
            .liquidGlassCard(cornerRadius: 18)

            VStack(alignment: .leading, spacing: 10) {
                Text("Additional details (optional)")
                    .font(Brand.font(13, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                TextField("", text: $details, prompt: Text("Describe the issue...").foregroundStyle(Brand.muted), axis: .vertical)
                    .lineLimit(3...5)
                    .padding(12)
                    .styledInputField(cornerRadius: 12, fill: Brand.lavender)

                if s.paymentMethod == "COD" {
                    Text("Refund UPI ID (for Cash on Delivery orders)")
                        .font(Brand.font(13, weight: .semibold))
                        .foregroundStyle(Brand.ink)
                    TextField("", text: $upi, prompt: Text("example@upi").foregroundStyle(Brand.muted))
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .padding(12)
                        .styledInputField(cornerRadius: 12, fill: Brand.lavender)
                }
            }
            .padding(14)
            .liquidGlassCard(cornerRadius: 18)

            if quoting {
                HStack {
                    ProgressView()
                    Text("Calculating refund...")
                        .font(Brand.font(13))
                        .foregroundStyle(Brand.muted)
                }
            } else if let quotedRefund {
                NoticeBox(
                    icon: "indianrupeesign.circle.fill",
                    fg: Brand.success,
                    bg: Brand.successBg,
                    text: "Estimated refund amount: \(rupees(quotedRefund))"
                )
            }

            GradientButton(
                label: "Submit Return Request",
                loading: busy,
                disabled: !qty.values.contains(where: { $0 > 0 }) || (s.paymentMethod == "COD" && upi.trimmingCharacters(in: .whitespaces).isEmpty)
            ) {
                Task { await submit() }
            }
        }
    }

    private func load() async {
        loading = state == nil
        error = nil
        do {
            state = try await CommerceService.fetchReturnState(orderId: orderId)
        } catch {
            self.error = error
        }
        loading = false
    }

    private func scheduleQuote() {
        quoteTask?.cancel()
        quotedRefund = nil
        let selected = qty.filter { $0.value > 0 }
        guard !selected.isEmpty else { return }
        quoteTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            quoting = true
            defer { quoting = false }
            quotedRefund = try? await CommerceService.quoteReturn(orderId: orderId, qty: selected)
        }
    }

    private func submit() async {
        busy = true
        defer { busy = false }
        do {
            let trimmedUpi = upi.trimmingCharacters(in: .whitespacesAndNewlines)
            try await CommerceService.createReturn(
                orderId: orderId,
                qty: qty.filter { $0.value > 0 },
                reason: selectedReason,
                details: details.trimmingCharacters(in: .whitespacesAndNewlines),
                refundUpi: trimmedUpi.isEmpty ? nil : trimmedUpi
            )
            app.showToast("Return request submitted")
            await load()
        } catch {
            app.showToast(apiMessage(error), isError: true)
        }
    }

    private func cancelReturn() async {
        busy = true
        defer { busy = false }
        do {
            try await CommerceService.cancelReturn(orderId: orderId)
            app.showToast("Return request cancelled")
            await load()
        } catch {
            app.showToast(apiMessage(error), isError: true)
        }
    }
}

// MARK: - Product & Delivery Rating Sheets

struct ReviewEditorSheet: View {
    let productId: Int
    let productName: String
    let imageUrl: String?
    let existing: ReviewModel?
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var app: AppState
    @State private var rating: Int = 5
    @State private var title: String = ""
    @State private var reviewBody: String = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    ProductImageWell(urlString: imageUrl, height: 52, placeholderIcon: "star", cornerRadius: 11)
                        .frame(width: 52, height: 52)
                    Text(productName)
                        .font(Brand.font(14, weight: .semibold))
                        .lineLimit(2)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Your rating")
                        .font(Brand.font(13, weight: .semibold))
                    StarPicker(value: $rating)
                }

                TextField("", text: $title, prompt: Text("Headline (optional)").foregroundStyle(Brand.muted))
                    .padding(12)
                    .styledInputField(cornerRadius: 12, fill: Brand.card)

                TextField("", text: $reviewBody, prompt: Text("Share what you liked or didn't like...").foregroundStyle(Brand.muted), axis: .vertical)
                    .lineLimit(4...6)
                    .padding(12)
                    .styledInputField(cornerRadius: 12, fill: Brand.card)

                Spacer()

                GradientButton(label: existing == nil ? "Submit Review" : "Update Review", loading: busy) {
                    Task { await save() }
                }
            }
            .padding(20)
            .background(Brand.page.ignoresSafeArea())
            .navigationTitle(existing == nil ? "Write a Review" : "Edit Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                if let existing {
                    rating = existing.rating
                    title = existing.title ?? ""
                    reviewBody = existing.body ?? ""
                }
            }
        }
    }

    private func save() async {
        busy = true
        defer { busy = false }
        do {
            try await CatalogService.submitReview(
                productId: productId,
                rating: rating,
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                body: reviewBody.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            app.showToast("Review saved!")
            onSaved()
            dismiss()
        } catch {
            app.showToast(apiMessage(error), isError: true)
        }
    }
}

struct DeliveryRatingSheet: View {
    let orderId: Int
    let partnerName: String?
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var app: AppState
    @State private var rating = 5
    @State private var comment = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("How was your delivery\(partnerName.map { " with \($0)" } ?? "")?")
                    .font(Brand.font(16, weight: .bold))
                StarPicker(value: $rating)
                TextField("", text: $comment, prompt: Text("Leave a quick note (optional)").foregroundStyle(Brand.muted), axis: .vertical)
                    .lineLimit(3...5)
                    .padding(12)
                    .styledInputField(cornerRadius: 12, fill: Brand.card)
                Spacer()
                GradientButton(label: "Submit Rating", loading: busy) {
                    Task { await save() }
                }
            }
            .padding(20)
            .background(Brand.page.ignoresSafeArea())
            .navigationTitle("Rate Delivery")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func save() async {
        busy = true
        defer { busy = false }
        do {
            try await CommerceService.rateDelivery(
                orderId: orderId,
                rating: rating,
                comment: comment.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            app.showToast("Thanks for rating your delivery!")
            onSaved()
            dismiss()
        } catch {
            app.showToast(apiMessage(error), isError: true)
        }
    }
}

enum OrderDateHelper {
    private static let isoWithFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoBasic: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func format(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        guard let date = isoWithFrac.date(from: raw) ?? isoBasic.date(from: raw) else { return nil }
        return date.formatted(.dateTime.day().month(.abbreviated).hour().minute())
    }
}

private struct OrderTimelineStepper: View {
    let steps: [String]
    let currentStatus: String

    private var activeIndex: Int {
        steps.firstIndex(of: currentStatus) ?? 0
    }

    var body: some View {
        let count = max(steps.count, 1)
        let progress = count > 1 ? CGFloat(activeIndex) / CGFloat(count - 1) : 1.0

        VStack(spacing: 8) {
            GeometryReader { geo in
                let trackW = max(geo.size.width - 28, 1)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Brand.lavenderLine.opacity(0.65))
                        .frame(width: trackW, height: 4)
                        .padding(.horizontal, 14)

                    Capsule()
                        .fill(Brand.buttonGradient)
                        .frame(width: max(8, trackW * progress), height: 4)
                        .padding(.horizontal, 14)

                    HStack(spacing: 0) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { idx, _ in
                            let done = idx < activeIndex
                            let current = idx == activeIndex
                            ZStack {
                                Circle()
                                    .fill(done || current ? Brand.action : Brand.card)
                                    .frame(width: current ? 22 : 16, height: current ? 22 : 16)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(done || current ? Brand.actionAccent.opacity(0.45) : Brand.line, lineWidth: current ? 3 : 1.5)
                                    )
                                if done {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 8.5, weight: .heavy))
                                        .foregroundStyle(.white)
                                } else if current {
                                    PixelBuddyView(kind: .scooterBuddy, size: 18)
                                        .offset(y: -17)
                                }
                            }
                            if idx < steps.count - 1 {
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(.horizontal, 6)
                }
                .frame(height: 28)
            }
            .frame(height: 28)
            .padding(.top, 10)

            HStack(spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                    let isCurrent = idx == activeIndex
                    let isReached = idx <= activeIndex
                    Text(shortLabel(for: step))
                        .font(Brand.font(10, weight: isCurrent ? .bold : .medium))
                        .foregroundStyle(isCurrent ? Brand.actionAccent : (isReached ? Brand.inkSoft : Brand.faint))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .animation(.interpolatingSpring(mass: 0.78, stiffness: 380, damping: 28), value: activeIndex)
    }

    private func shortLabel(for raw: String) -> String {
        let up = raw.uppercased()
        if up.contains("OUT") { return "On way" }
        if up.contains("CONFIRM") { return "Confirmed" }
        if up.contains("PACK") { return "Packed" }
        if up.contains("DELIVER") { return "Delivered" }
        if up.contains("PLAC") { return "Placed" }
        return raw.replacingOccurrences(of: "_", with: " ").capitalized
    }
}
