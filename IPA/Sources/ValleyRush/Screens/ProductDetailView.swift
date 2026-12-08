import SwiftUI
import UIKit

struct ProductDetailView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    let productId: Int

    @State private var detail: ProductDetailModel? = nil
    @State private var selectedSeller: SellerModel? = nil
    @State private var loading = true
    @State private var error: Error? = nil
    @State private var adding = false
    @State private var showReviewSheet = false
    @State private var reportingReview: ReviewModel? = nil
    @State private var navProductId: Int? = nil
    @State private var galleryIndex: Int = 0
    @State private var showGalleryLightbox = false

    var body: some View {
        Group {
            if loading && detail == nil {
                ProductDetailSkeleton()
            } else if let error, detail == nil {
                ErrorStateView(error: error, title: "Couldn't load product") { Task { await load() } }
            } else if let d = detail {
                content(d)
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $navProductId) { id in
            ProductDetailView(productId: id)
        }
        .task(id: "\(productId)|\(appState.catalogEpoch)") {
            CatalogService.pingProductView(id: productId)
            await load()
        }
    }

    @ViewBuilder
    private func content(_ d: ProductDetailModel) -> some View {
        let images = d.galleryImages.isEmpty ? (d.imageUrl.map { [$0] } ?? []) : d.galleryImages
        let price = selectedSeller?.sellingPrice ?? d.sellingPrice
        let mrp = selectedSeller?.mrp ?? d.mrp
        let discount = selectedSeller?.discountPercent ?? d.discountPercent
        let stock = selectedSeller?.stock ?? d.stock
        let shopName = selectedSeller?.shopName ?? d.shopName
        let shopProductId = selectedSeller?.shopProductId ?? d.shopProductId
        let deliveryDays = selectedSeller?.deliveryDays ?? d.deliveryDays
        let isWished = appState.wishlistIds.contains(d.id)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                    // Image gallery + counter + thumbnail strip
                    VStack(spacing: 10) {
                        ZStack(alignment: .topTrailing) {
                            TabView(selection: $galleryIndex) {
                                if images.isEmpty {
                                    AsyncImageBox(urlString: nil, contentMode: .fit)
                                        .tag(0)
                                } else {
                                    ForEach(Array(images.enumerated()), id: \.offset) { idx, url in
                                        AsyncImageBox(urlString: url, contentMode: .fit)
                                            .padding(12)
                                            .contentShape(Rectangle())
                                            .onTapGesture {
                                                galleryIndex = idx
                                                showGalleryLightbox = true
                                            }
                                            .tag(idx)
                                    }
                                }
                            }
                            .tabViewStyle(.page(indexDisplayMode: images.count > 1 ? .never : .automatic))
                            .frame(height: 292)
                            .background(colorScheme == .dark ? Color(hex: 0xF3F2EE) : .white)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(colorScheme == .dark ? .white.opacity(0.14) : Brand.line.opacity(0.7), lineWidth: 0.8)
                            }
                            .overlay(alignment: .bottomLeading) {
                                if images.count > 1 {
                                    Text("\(galleryIndex + 1) / \(images.count)")
                                        .font(Brand.font(11, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(Color(hex: 0x13161D).opacity(0.84)))
                                        .padding(12)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.top, 6)

                            Button {
                                Task { await toggleWishlist(d.id) }
                            } label: {
                                Image(systemName: isWished ? "heart.fill" : "heart")
                                    .font(.system(size: 19, weight: .semibold))
                                    .foregroundStyle(isWished ? Brand.deal : Brand.ink)
                                    .padding(11)
                                    .liquidGlassControlCapsule(
                                        tint: colorScheme == .dark ? Color(hex: 0x111319) : .white,
                                        tintOpacity: colorScheme == .dark ? 0.65 : 0.36,
                                        isInteractive: true
                                    )
                                    .symbolEffect(.bounce, value: isWished)
                            }
                            .accessibilityLabel(isWished ? "Remove from wishlist" : "Add to wishlist")
                            .padding(.top, 16)
                            .padding(.trailing, 24)

                            if !images.isEmpty {
                                Button {
                                    showGalleryLightbox = true
                                } label: {
                                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Brand.inkSoft)
                                        .padding(8)
                                        .liquidGlassControlCapsule(
                                            tint: colorScheme == .dark ? Color(hex: 0x111319) : .white,
                                            tintOpacity: colorScheme == .dark ? 0.65 : 0.38,
                                            isInteractive: true
                                        )
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                                .padding(.bottom, 12)
                                .padding(.trailing, 24)
                                .accessibilityLabel("View full screen image")
                            }
                        }

                        if images.count > 1 {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(Array(images.enumerated()), id: \.offset) { idx, url in
                                        let active = idx == galleryIndex
                                        Button {
                                            withAnimation(.snappy(duration: 0.22)) {
                                                galleryIndex = idx
                                            }
                                        } label: {
                                            ProductImageWell(urlString: url, height: 52, cornerRadius: 10)
                                                .frame(width: 52, height: 52)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .strokeBorder(active ? Brand.actionAccent : .clear, lineWidth: 2)
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                    }
                    .fullScreenCover(isPresented: $showGalleryLightbox) {
                        ProductLightboxView(images: images, initialIndex: galleryIndex)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        if let brand = d.brandName, !brand.isEmpty {
                            Text(brand.uppercased())
                                .font(Brand.font(11.5, weight: .bold))
                                .foregroundStyle(Brand.violet)
                        }
                        Text(d.name)
                            .font(Brand.font(19, weight: .bold))
                            .foregroundStyle(Brand.ink)
                            .lineSpacing(2)

                        if d.reviewCount > 0 {
                            HStack(spacing: 6) {
                                StarRow(value: Int(d.ratingAvg.rounded()))
                                Text(String(format: "%.1f", d.ratingAvg))
                                    .font(Brand.font(13, weight: .bold))
                                    .foregroundStyle(Brand.ink)
                                Text("(\(d.reviewCount) reviews)")
                                    .font(Brand.font(12.5))
                                    .foregroundStyle(Brand.muted)
                            }
                        }

                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(rupees(price))
                                .font(Brand.font(26, weight: .heavy))
                                .foregroundStyle(Brand.ink)
                            if discount > 0 {
                                Text(rupees(mrp))
                                    .font(Brand.font(15))
                                    .foregroundStyle(Brand.faint)
                                    .strikethrough()
                                StatusPill(label: "\(discount)% OFF", fg: .white, bg: Brand.deal)
                            }
                        }
                        .padding(.top, 2)

                        HStack(spacing: 8) {
                            Image(systemName: "storefront")
                                .foregroundStyle(Brand.violet)
                            Text("Sold by **\(shopName)**")
                                .font(Brand.font(13))
                                .foregroundStyle(Brand.inkSoft)
                            Spacer()
                            Text(stock > 0 ? "In stock" : "Out of stock")
                                .font(Brand.font(12, weight: .bold))
                                .foregroundStyle(stock > 0 ? Brand.success : Brand.danger)
                        }
                        Text("Delivered in ~\(deliveryDays) day\(deliveryDays == 1 ? "" : "s")")
                            .font(Brand.font(12))
                            .foregroundStyle(Brand.muted)
                    }
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 18, tint: .white, tintOpacity: 0.96)
                    .padding(.horizontal, 14)

                    // Multi-seller picker
                    if d.allSellers.count > 1 {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Other sellers (\(d.allSellers.count))")
                                .font(Brand.font(15, weight: .bold))
                                .foregroundStyle(Brand.ink)
                            ForEach(d.allSellers) { seller in
                                let active = seller.shopProductId == shopProductId
                                Button {
                                    withAnimation(.snappy(duration: 0.22)) {
                                        selectedSeller = seller
                                    }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 4) {
                                                Text(seller.shopName)
                                                    .font(Brand.font(13.5, weight: .bold))
                                                    .foregroundStyle(Brand.ink)
                                                if seller.isOfficial {
                                                    Image(systemName: "checkmark.seal.fill")
                                                        .font(.system(size: 12))
                                                        .foregroundStyle(Brand.violet)
                                                }
                                            }
                                            Text("★ \(String(format: "%.1f", seller.shopRating)) · \(seller.stock > 0 ? "In stock" : "Out of stock")")
                                                .font(Brand.font(11.5))
                                                .foregroundStyle(Brand.muted)
                                        }
                                        Spacer()
                                        Text(rupees(seller.sellingPrice))
                                            .font(Brand.font(15, weight: .bold))
                                            .foregroundStyle(Brand.ink)
                                        Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(active ? Brand.violet : Brand.faint)
                                    }
                                    .padding(12)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(active ? Brand.lavender : Brand.page))
                                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(active ? Brand.violet : Brand.line))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                        .liquidGlassCard(cornerRadius: 18, tint: .white, tintOpacity: 0.96)
                        .padding(.horizontal, 14)
                    }

                    // Grouped Description & Specs
                    let hasDesc = (d.description?.isEmpty == false)
                    if hasDesc || !d.specifications.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            if let desc = d.description, !desc.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("About this product")
                                        .font(Brand.font(15, weight: .bold))
                                        .foregroundStyle(Brand.ink)
                                    Text(desc)
                                        .font(Brand.font(13.5))
                                        .foregroundStyle(Brand.inkSoft)
                                        .lineSpacing(3)
                                }
                            }

                            if hasDesc && !d.specifications.isEmpty {
                                Rectangle()
                                    .fill(Brand.line.opacity(0.75))
                                    .frame(height: 0.75)
                            }

                            if !d.specifications.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Specifications")
                                        .font(Brand.font(15, weight: .bold))
                                        .foregroundStyle(Brand.ink)
                                    ForEach(Array(d.specifications.enumerated()), id: \.offset) { idx, spec in
                                        HStack(alignment: .top, spacing: 12) {
                                            Text(spec.0)
                                                .font(Brand.font(12.5))
                                                .foregroundStyle(Brand.muted)
                                            Spacer()
                                            Text(spec.1)
                                                .font(Brand.font(12.5, weight: .semibold))
                                                .foregroundStyle(Brand.ink)
                                                .multilineTextAlignment(.trailing)
                                        }
                                        if idx < d.specifications.count - 1 {
                                            Rectangle()
                                                .fill(Brand.line.opacity(0.55))
                                                .frame(height: 0.75)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .liquidGlassCard(cornerRadius: 18, tint: .white, tintOpacity: 0.96)
                        .padding(.horizontal, 14)
                    }

                    // Reviews
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Customer reviews").font(Brand.font(15, weight: .bold)).foregroundStyle(Brand.ink)
                            Spacer()
                            if d.canReview {
                                Button(d.myReview == nil ? "Write a review" : "Edit review") {
                                    showReviewSheet = true
                                }
                                .font(Brand.font(13, weight: .semibold))
                                .foregroundStyle(Brand.violet)
                            }
                        }
                        if d.reviews.isEmpty {
                            Text("No reviews yet.").font(Brand.font(13)).foregroundStyle(Brand.muted)
                        } else {
                            ForEach(d.reviews) { rev in
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(rev.userName).font(Brand.font(13, weight: .bold)).foregroundStyle(Brand.ink)
                                        if rev.verifiedPurchase {
                                            StatusPill(label: "Verified", fg: Brand.success, bg: Brand.successBg)
                                        }
                                        Spacer()
                                        if !rev.mine {
                                            Button("Report") { reportingReview = rev }
                                                .font(Brand.font(11.5))
                                                .foregroundStyle(Brand.muted)
                                        }
                                    }
                                    StarRow(value: rev.rating, size: 12)
                                    if let t = rev.title, !t.isEmpty {
                                        Text(t).font(Brand.font(13, weight: .semibold)).foregroundStyle(Brand.ink)
                                    }
                                    if let b = rev.body, !b.isEmpty {
                                        Text(b).font(Brand.font(12.5)).foregroundStyle(Brand.inkSoft)
                                    }
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Brand.page))
                            }
                        }
                    }
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 18, tint: .white, tintOpacity: 0.96)
                    .padding(.horizontal, 14)

                    if !d.related.isEmpty {
                        SectionHeaderView(title: "You might also like")
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 10) {
                                ForEach(d.related) { p in
                                    ProductCardView(product: p) { navProductId = p.id }
                                }
                            }
                            .padding(.horizontal, 14)
                        }
                    }
            }
            .padding(.bottom, 20)
        }
        .softScrollEdge()
        .safeAreaInset(edge: .bottom, spacing: 0) {
            purchaseBar(price: price, mrp: mrp, discount: discount, stock: stock, shopProductId: shopProductId)
        }
        .sheet(isPresented: $showReviewSheet) {
            ReviewEditorSheet(productId: d.id, productName: d.name, imageUrl: d.imageUrl, existing: d.myReview) {
                Task { await load() }
            }
        }
        .confirmationDialog("Report review", isPresented: Binding(
            get: { reportingReview != nil },
            set: { if !$0 { reportingReview = nil } }
        )) {
            ForEach(["Spam or fake", "Abusive language", "Wrong product info", "Other"], id: \.self) { reason in
                Button(reason) {
                    if let rev = reportingReview {
                        Task {
                            try? await CatalogService.reportReview(reviewId: rev.id, reason: reason)
                            appState.showToast("Thanks — our team will review it.")
                        }
                    }
                }
            }
        }
    }

    private func purchaseBar(price: Double, mrp: Double, discount: Int, stock: Int, shopProductId: Int) -> some View {
        let cartItem = appState.cart.items.first { $0.shopProductId == shopProductId }

        return VStack(spacing: 11) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Price")
                        .font(Brand.font(11, weight: .medium))
                        .foregroundStyle(Brand.muted)
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(rupees(price))
                            .font(Brand.font(20, weight: .bold))
                            .foregroundStyle(Brand.ink)
                        if discount > 0 {
                            Text(rupees(mrp))
                                .font(Brand.font(12))
                                .foregroundStyle(Brand.faint)
                                .strikethrough()
                            Text("\(discount)% off")
                                .font(Brand.font(11, weight: .semibold))
                                .foregroundStyle(Brand.success)
                        }
                    }
                }
                Spacer()
                if let cartItem {
                    HStack(spacing: 10) {
                        Button {
                            Task {
                                if let err = await appState.setListingQuantity(shopProductId: shopProductId, quantity: cartItem.quantity - 1) {
                                    appState.showToast(err, isError: true)
                                }
                            }
                        } label: {
                            Image(systemName: cartItem.quantity <= 1 ? "trash" : "minus")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(cartItem.quantity <= 1 ? Brand.danger : Brand.ink)
                        }
                        Text("\(cartItem.quantity) in cart")
                            .font(Brand.font(12, weight: .bold))
                            .foregroundStyle(Brand.actionAccent)
                            .contentTransition(.numericText())
                        Button {
                            Task {
                                if let err = await appState.setListingQuantity(shopProductId: shopProductId, quantity: cartItem.quantity + 1) {
                                    appState.showToast(err, isError: true)
                                }
                            }
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(cartItem.quantity >= cartItem.maxQuantity ? Brand.faint : Brand.action)
                        }
                        .disabled(cartItem.quantity >= cartItem.maxQuantity)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Brand.lavenderTile))
                } else {
                    Label(stock > 0 ? "In stock" : "Out of stock", systemImage: stock > 0 ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(Brand.font(11.5, weight: .semibold))
                        .foregroundStyle(stock > 0 ? Brand.success : Brand.danger)
                }
            }

            SlideToAddCartControl(
                isAvailable: stock > 0,
                isProcessing: adding,
                alreadyInCart: cartItem != nil
            ) {
                await addToCart(shopProductId)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .liquidGlassControl(cornerRadius: 24, tint: .white, tintOpacity: 0.35, shadowOpacity: 0.10)
        .padding(.horizontal, 12)
    }

    private func load() async {
        if detail == nil { loading = true }
        error = nil
        do {
            let d = try await CatalogService.fetchProductDetail(id: productId)
            detail = d
            let imgs = d.galleryImages.isEmpty ? (d.imageUrl.map { [$0] } ?? []) : d.galleryImages
            ImagePipeline.shared.prefetch(imgs)
            if selectedSeller == nil {
                selectedSeller = d.allSellers.first { $0.shopProductId == d.shopProductId } ?? d.allSellers.first
            }
        } catch {
            self.error = error
        }
        loading = false
    }

    private func toggleWishlist(_ id: Int) async {
        guard appState.requireAuth("save items to your wishlist") else { return }
        do {
            let added = try await appState.toggleWishlist(productId: id)
            appState.showToast(added ? "Added to wishlist" : "Removed from wishlist")
        } catch {
            appState.showToast("Could not update wishlist. Try again.", isError: true)
        }
    }

    private func addToCart(_ shopProductId: Int) async -> Bool {
        guard appState.requireAuth("add items to your cart") else { return false }
        adding = true
        defer { adding = false }
        do {
            try await appState.addToCart(shopProductId: shopProductId)
            appState.showToast("Added to cart")
            return true
        } catch {
            appState.showToast(apiMessage(error), isError: true)
            return false
        }
    }
}

private struct SlideToAddCartControl: View {
    let isAvailable: Bool
    let isProcessing: Bool
    var alreadyInCart: Bool = false
    let action: () async -> Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var progress: CGFloat = 0
    @State private var isPressing = false
    @State private var isDragging = false
    @State private var isSubmitting = false
    @State private var didSucceed = false
    @State private var pastThresholdHaptic = false

    private let height: CGFloat = 56
    private let threshold: CGFloat = 0.72

    var body: some View {
        let isDark = colorScheme == .dark
        let trackColors: [Color] = isDark
            ? [Brand.lavenderTile, Brand.page]
            : [Brand.lavenderTile, Brand.lavender]
        let trackStroke = LinearGradient(
            colors: isDark
                ? [Color.black.opacity(0.45), Color.white.opacity(0.18)]
                : [Brand.lavenderLine.opacity(0.95), Color.white.opacity(0.95)],
            startPoint: .top,
            endPoint: .bottom
        )

        GeometryReader { geometry in
            let knobW: CGFloat = (isDragging || isPressing) ? 66 : 56
            let travel = max(geometry.size.width - knobW - 8, 1)
            let fillWidth = min(max(knobW + progress * travel + 4, knobW + 4), geometry.size.width)
            let promptOpacity = didSucceed || isProcessing || isSubmitting
                ? 1.0
                : Double(max(0, 1 - progress * 2.2))

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: trackColors,
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(trackStroke, lineWidth: 1)
                    )

                if progress > 0.01 || didSucceed || isSubmitting {
                    Capsule(style: .continuous)
                        .fill(Brand.buttonGradient)
                        .frame(width: fillWidth)
                }

                HStack(spacing: 8) {
                    if didSucceed {
                        PixelBuddyView(kind: .cartBuddy, size: 24)
                    }
                    Text(progress >= threshold && isDragging ? "Release to add!" : title)
                        .font(Brand.font(14, weight: .semibold))
                        .foregroundStyle((progress >= threshold && isDragging) || didSucceed || isSubmitting || progress > 0.55 ? .white : Brand.inkSoft)
                }
                .frame(maxWidth: .infinity)
                .padding(.leading, didSucceed ? 8 : 26)
                .opacity(progress >= threshold && isDragging ? 1.0 : promptOpacity)
                .shimmer(highlightColor: isDark ? .white.opacity(isAvailable && progress == 0 ? 0.16 : 0) : .white.opacity(isAvailable && progress == 0 ? 0.65 : 0))

                knobView(width: knobW, isDark: isDark)
                    .offset(x: 4 + progress * travel)
            }
            .frame(height: height)
            .contentShape(Capsule(style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        guard isAvailable, !isProcessing, !isSubmitting else { return }
                        if !isPressing {
                            isPressing = true
                        }
                        if !isDragging && abs(value.translation.width) >= 6 {
                            isDragging = true
                        }
                        if isDragging {
                            let next = min(max(value.translation.width / travel, 0), 1)
                            progress = next
                            if next >= threshold && !pastThresholdHaptic {
                                pastThresholdHaptic = true
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            } else if next < threshold {
                                pastThresholdHaptic = false
                            }
                        }
                    }
                    .onEnded { value in
                        let wasTap = !isDragging && abs(value.translation.width) < 6 && abs(value.translation.height) < 16
                        isPressing = false
                        isDragging = false
                        pastThresholdHaptic = false

                        if wasTap || progress >= threshold {
                            completeSlide()
                        } else {
                            setProgress(0)
                        }
                    }
            )
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.78), value: isPressing)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.78), value: isDragging)
        }
        .frame(height: height)
        .opacity(isAvailable ? 1 : 0.62)
        .accessibilityElement()
        .accessibilityLabel(isAvailable ? title : "Out of stock")
        .accessibilityValue(!isAvailable ? "Unavailable" : isProcessing || isSubmitting ? "Adding to cart" : didSucceed ? "Added to cart" : "Ready")
        .accessibilityHint(isAvailable ? "Swipe right or tap to add this item to your cart." : "This product is currently out of stock.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default) { completeSlide() }
    }

    @ViewBuilder
    private func knobView(width: CGFloat, isDark: Bool) -> some View {
        let rimGradient = LinearGradient(
            colors: isDark
                ? [.white.opacity(isDragging || isPressing ? 0.62 : 0.42), Brand.actionAccent.opacity(0.36), .white.opacity(0.10)]
                : [.white, .white.opacity(0.75), Brand.actionAccent.opacity(0.28)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        let glyphColor: Color = (progress > 0.4 || didSucceed || isDark)
            ? Color(hex: 0xF2BC5E)
            : Color(hex: 0x151821)

        ZStack {
            Group {
                if #available(iOS 26.0, *) {
                    let glass: Glass = isDragging
                        ? .clear.tint((isDark ? Color.white : Color.white).opacity(isDark ? 0.08 : 0.14)).interactive()
                        : .regular.tint((isDark ? Color(hex: 0x181B24) : Color.white).opacity(isDark ? 0.38 : 0.36)).interactive()
                    GlassEffectContainer(spacing: 4) {
                        Capsule(style: .continuous)
                            .fill(Color.clear)
                            .frame(width: width, height: height - 8)
                            .glassEffect(glass, in: Capsule())
                    }
                } else {
                    Capsule(style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            Capsule(style: .continuous)
                                .fill(isDark ? Color(hex: 0x1B1F29).opacity(isDragging ? 0.25 : 0.55) : Color.white.opacity(isDragging ? 0.28 : 0.68))
                        }
                        .frame(width: width, height: height - 8)
                }
            }
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(rimGradient, lineWidth: isDragging || isPressing ? 1.2 : 0.9)
            )

            if isProcessing || isSubmitting {
                ProgressView().tint(Brand.actionAccent)
            } else {
                Image(systemName: didSucceed ? "checkmark" : "arrow.right")
                    .font(.system(size: 16.5, weight: .bold))
                    .foregroundStyle(glyphColor)
                    .symbolEffect(.bounce, value: didSucceed)
            }
        }
        .frame(width: width, height: height - 8)
        .shadow(
            color: (isDark ? Color.black : Color(hex: 0x111317)).opacity(isDragging || isPressing ? 0.26 : 0.14),
            radius: isDragging ? 9 : 5,
            x: 0,
            y: 2
        )
    }

    private var title: String {
        if didSucceed { return "Added to cart" }
        if isProcessing || isSubmitting { return "Adding to cart…" }
        if !isAvailable { return "Out of stock" }
        return alreadyInCart ? "Slide or tap to add another" : "Slide or tap to add to cart"
    }

    @MainActor
    private func completeSlide() {
        guard isAvailable, !isProcessing, !isSubmitting else { return }
        isSubmitting = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        setProgress(1)

        Task { @MainActor in
            let success = await action()
            isSubmitting = false
            if success {
                didSucceed = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                try? await Task.sleep(nanoseconds: 650_000_000)
            }
            didSucceed = false
            setProgress(0)
        }
    }

    private func setProgress(_ value: CGFloat) {
        if reduceMotion {
            progress = value
        } else {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                progress = value
            }
        }
    }
}

private struct ProductLightboxView: View {
    let images: [String]
    let initialIndex: Int

    @Environment(\.dismiss) private var dismiss
    @State private var currentIndex: Int
    @State private var scale: CGFloat = 1.0
    @State private var baseScale: CGFloat = 1.0
    @State private var dragDismissY: CGFloat = 0

    init(images: [String], initialIndex: Int) {
        self.images = images
        self.initialIndex = initialIndex
        _currentIndex = State(initialValue: min(max(initialIndex, 0), max(images.count - 1, 0)))
    }

    var body: some View {
        ZStack {
            Color(hex: 0x070908)
                .ignoresSafeArea()
                .opacity(Double(max(0.35, 1.0 - abs(dragDismissY) / 360)))

            TabView(selection: $currentIndex) {
                ForEach(Array(images.enumerated()), id: \.offset) { idx, url in
                    AsyncImageBox(urlString: url, contentMode: .fit)
                        .padding(16)
                        .scaleEffect(idx == currentIndex ? scale : 1.0)
                        .gesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    scale = min(max(baseScale * value, 1.0), 3.5)
                                }
                                .onEnded { _ in
                                    if scale < 1.06 {
                                        withAnimation(.spring(response: 0.28)) {
                                            scale = 1.0
                                        }
                                    }
                                    baseScale = scale
                                }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                if scale > 1.1 {
                                    scale = 1.0
                                    baseScale = 1.0
                                } else {
                                    scale = 2.2
                                    baseScale = 2.2
                                }
                            }
                        }
                        .tag(idx)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .offset(y: dragDismissY)
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { val in
                        guard scale <= 1.05, abs(val.translation.height) > abs(val.translation.width) else { return }
                        dragDismissY = val.translation.height
                    }
                    .onEnded { val in
                        if scale <= 1.05 && abs(val.translation.height) > 95 {
                            dismiss()
                        } else {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                dragDismissY = 0
                            }
                        }
                    }
            )
            .onChange(of: currentIndex) { _, _ in
                scale = 1.0
                baseScale = 1.0
            }

            VStack {
                HStack {
                    if images.count > 1 {
                        Text("\(currentIndex + 1) / \(images.count)")
                            .font(Brand.font(12.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(.white.opacity(0.16)))
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(.white.opacity(0.16)))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                Spacer()

                if images.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(images.enumerated()), id: \.offset) { idx, url in
                                Button {
                                    withAnimation(.spring(response: 0.25)) {
                                        currentIndex = idx
                                    }
                                } label: {
                                    AsyncImageBox(urlString: url, contentMode: .fill)
                                        .frame(width: 52, height: 52)
                                        .background(Color.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(idx == currentIndex ? Brand.actionAccent : .white.opacity(0.25), lineWidth: idx == currentIndex ? 2 : 1)
                                        )
                                }
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                    .padding(.bottom, 20)
                }
            }
        }
    }
}
