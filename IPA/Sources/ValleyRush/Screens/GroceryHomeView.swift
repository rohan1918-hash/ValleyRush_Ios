import SwiftUI

struct ModeSwitchView: View {
    @EnvironmentObject private var appState: AppState
    var onDark: Bool = false

    var body: some View {
        let isFood = appState.appMode == .food
        GeometryReader { geo in
            let half = (geo.size.width - 6) / 2
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(isFood ? AnyShapeStyle(Food.sunset) : AnyShapeStyle(Brand.buttonGradient))
                    .frame(width: half, height: 34)
                    .shadow(color: (isFood ? Food.flame : Brand.violet).opacity(0.28), radius: 8, x: 0, y: 3)
                    .offset(x: isFood ? half : 0)

                HStack(spacing: 0) {
                    segment(title: "Grocery", icon: "basket.fill", selected: !isFood) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                            appState.setAppMode(.grocery)
                        }
                    }
                    segment(title: "Food", icon: "fork.knife", selected: isFood) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                            appState.setAppMode(.food)
                        }
                    }
                }
            }
            .padding(3)
        }
        .frame(height: 40)
        .liquidGlassControlCapsule(
            tint: .white,
            tintOpacity: onDark ? 0.16 : 0.28,
            strokeColor: onDark ? .white.opacity(0.32) : .white.opacity(0.85),
            clear: onDark,
            isInteractive: true
        )
    }

    private func segment(title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        let fg: Color = selected ? .white : (onDark ? .white.opacity(0.85) : Brand.inkSoft)
        return Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: .semibold))
                Text(title)
                    .font(Brand.font(13.5, weight: selected ? .heavy : .semibold))
            }
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct GroceryHomeView: View {
    @EnvironmentObject private var appState: AppState

    @State private var home: HomeData? = nil
    @State private var loading = true
    @State private var loadError: Error? = nil

    @State private var navProductId: Int? = nil
    @State private var showSearch = false
    @State private var searchQuery: ProductQuery? = nil
    @State private var collectionTarget: CollectionTarget? = nil
    @State private var showWishlist = false
    @State private var showNotifications = false
    @State private var showAddressSwitcher = false
    @State private var showAddresses = false
    @State private var showLogin = false

    var body: some View {
        NavigationStack {
            Group {
                if loading && home == nil {
                    ScrollView {
                        VStack(spacing: 0) {
                            topBar
                            ModeSwitchView().padding(.horizontal, 16)
                            GroceryHomeSkeleton()
                        }
                    }
                    .background(Brand.surface)
                } else if let loadError, home == nil {
                    VStack(spacing: 0) {
                        topBar
                        ModeSwitchView().padding(.horizontal, 16).padding(.bottom, 8)
                        ErrorStateView(error: loadError, title: "Couldn't load the store") {
                            Task { await load() }
                        }
                    }
                    .background(Brand.surface)
                } else if let home {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                            ZStack(alignment: .top) {
                                AmbientMeshBackdrop(style: .groceryGlow)
                                    .frame(height: 152)
                                    .mask(
                                        LinearGradient(
                                            colors: [.black, .black, .black.opacity(0.65), .clear],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .drawingGroup(opaque: false)
                                    .allowsHitTesting(false)

                                VStack(spacing: 0) {
                                    topBar
                                    ModeSwitchView()
                                        .padding(.horizontal, 16)
                                        .padding(.top, 2)
                                        .padding(.bottom, 6)
                                }
                            }

                            Section {
                                if appState.user != nil {
                                    deliverToRow
                                }
                                areaNotice

                                if !home.sections.isEmpty {
                                    ForEach(home.sections) { section in
                                        HomeSectionView(
                                            section: section,
                                            onProduct: { navProductId = $0.id },
                                            onBanner: { collectionTarget = .banner($0) },
                                            onCategory: { openQuery(ProductQuery(categoryId: $0.id, title: $0.name)) },
                                            onSeeAll: {
                                                if section.kind == "CATEGORIES" {
                                                    appState.selectedTab = 1
                                                } else {
                                                    collectionTarget = .section(section)
                                                }
                                            }
                                        )
                                    }
                                } else {
                                    legacySections(home)
                                }

                                promisesStrip
                                Color.clear.frame(height: 84)
                            } header: {
                                stickySearchBar
                            }
                        }
                    }
                    .trackTabBarScroll()
                    .refreshable { await load(force: true) }
                    .softScrollEdge()
                    .background(Brand.surface)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(item: $navProductId) { id in
                ProductDetailView(productId: id)
            }
            .navigationDestination(isPresented: $showSearch) {
                SearchResultsView(initial: searchQuery ?? ProductQuery(), autofocus: searchQuery == nil)
            }
            .navigationDestination(item: $collectionTarget) { target in
                CollectionView(target: target)
            }
            .navigationDestination(isPresented: $showWishlist) {
                WishlistView()
            }
            .navigationDestination(isPresented: $showNotifications) {
                NotificationsView()
            }
            .navigationDestination(isPresented: $showAddresses) {
                AddressListView(selectable: false)
            }
            .sheet(isPresented: $showAddressSwitcher) {
                QuickAddressSwitcherSheet {
                    showAddresses = true
                }
            }
            .navigationDestination(isPresented: $showLogin) {
                LoginView()
            }
        }
        .task(id: "\(appState.catalogEpoch)|\(appState.user?.email ?? "")") {
            await load()
        }
    }

    private func openQuery(_ q: ProductQuery) {
        searchQuery = q
        showSearch = true
    }

    private func load(force: Bool = false) async {
        if home == nil { loading = true }
        loadError = nil
        do {
            let fetched = try await CatalogService.fetchHome(force: force)
            home = fetched
            let previewUrls = fetched.banners.prefix(4).map(\.imageUrl)
                + fetched.trending.prefix(6).map(\.imageUrl)
            ImagePipeline.shared.prefetch(previewUrls)
        } catch {
            loadError = error
        }
        loading = false
    }

    private var topBar: some View {
        HStack {
            VrLogo(height: 26)
            Spacer()
            topBarActions
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private var topBarActions: some View {
        let actions = HStack(spacing: 0) {
            Button {
                if appState.user != nil { showWishlist = true } else { showLogin = true }
            } label: {
                Image(systemName: "heart")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Brand.ink)
                    .padding(8)
            }
            Button {
                if appState.user != nil { showNotifications = true } else { showLogin = true }
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bell")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(Brand.ink)
                    if appState.user != nil && appState.unreadCount > 0 {
                        Text(appState.unreadCount > 9 ? "9+" : "\(appState.unreadCount)")
                            .font(Brand.font(9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Brand.violet))
                            .offset(x: 6, y: -4)
                    }
                }
                .padding(8)
            }
        }

        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 4) {
                actions
                    .padding(.horizontal, 4)
                    .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.28, isInteractive: true)
            }
        } else {
            actions
        }
    }

    private var stickySearchBar: some View {
        Button {
            searchQuery = nil
            showSearch = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17.5, weight: .medium))
                    .foregroundStyle(Brand.actionAccent)
                Text("Search products, brands and more")
                    .font(Brand.font(14))
                    .foregroundStyle(Brand.muted)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .liquidGlassControl(cornerRadius: 15, tint: .white, tintOpacity: 0.28, shadowOpacity: 0.06, isInteractive: true)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background {
            LinearGradient(
                colors: [Brand.surface.opacity(0.92), Brand.surface.opacity(0.55), Brand.surface.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var deliverToRow: some View {
        let def = appState.addresses.first(where: \.isDefault) ?? appState.addresses.first
        let label: String = {
            guard let def else { return "Add a delivery address" }
            let typePrefix = def.type.prefix(1).uppercased() + def.type.dropFirst().lowercased()
            let parts = [def.addressLine2, def.city].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
            return parts.isEmpty ? typePrefix : "\(typePrefix) · \(parts)"
        }()
        return Button { showAddressSwitcher = true } label: {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(Brand.lavenderTile)
                        .frame(width: 26, height: 26)
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Brand.actionAccent)
                }
                Text("Deliver to")
                    .font(Brand.font(12))
                    .foregroundStyle(Brand.muted)
                Text(label)
                    .font(Brand.font(12.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Brand.muted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Brand.card))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Brand.line.opacity(0.8), lineWidth: 0.85))
            .padding(.horizontal, 16)
            .padding(.top, 2)
            .padding(.bottom, 6)
        }
        .buttonStyle(SpringPressStyle(scale: 0.985))
    }

    @ViewBuilder
    private var areaNotice: some View {
        if let area = appState.serviceArea, area.enabled, appState.user != nil,
           let def = appState.addresses.first(where: \.isDefault) ?? appState.addresses.first,
           let lat = def.latitude, let lng = def.longitude,
           area.problem(lat: lat, lng: lng, pincode: def.pincode) != nil {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "location.slash")
                        .foregroundStyle(Brand.danger)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("We don't deliver to your address yet")
                            .font(Brand.font(13.5, weight: .bold))
                            .foregroundStyle(Brand.ink)
                        Text("Valley Rush currently delivers \(area.description). You can browse, but orders to this address can't be placed.")
                            .font(Brand.font(12.5))
                            .foregroundStyle(Brand.inkSoft)
                        Button("Choose another address") { showAddressSwitcher = true }
                            .font(Brand.font(12.5, weight: .bold))
                            .foregroundStyle(Brand.danger)
                    }
                }
            }
            .padding(13)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Brand.dangerBg))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Brand.danger.opacity(0.32), lineWidth: 0.9))
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
    }

    @ViewBuilder
    private func legacySections(_ home: HomeData) -> some View {
        if !home.banners.isEmpty {
            BannerSliderView(banners: home.banners) { collectionTarget = .banner($0) }
                .padding(.top, 6)
        }
        if !home.categories.isEmpty {
            SectionHeaderView(title: "Shop by category", onSeeAll: { appState.selectedTab = 1 })
            CategoryChipRowView(categories: home.categories) {
                openQuery(ProductQuery(categoryId: $0.id, title: $0.name))
            }
        }
        productRail(title: "Recently viewed", products: home.recentlyViewed, seeAll: nil)
        let trending = home.trending.isEmpty ? home.dealsOfTheDay : home.trending
        productRail(title: "Trending now", products: trending, seeAll: ProductQuery(sort: .discount, title: "Trending now"))
        productRail(title: "Featured", products: home.featured, seeAll: nil)
        productRail(title: "New arrivals", products: home.newArrivals, seeAll: ProductQuery(sort: .newest, title: "New arrivals"))
        if !home.topSelling.isEmpty {
            SectionHeaderView(title: "Top selling") {
                openQuery(ProductQuery(sort: .popularity, title: "Top selling"))
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(home.topSelling) { p in
                    ProductCardView(product: p, width: nil) { navProductId = p.id }
                }
            }
            .padding(.horizontal, 16)
        }
        productRail(title: "Most ordered", products: home.mostOrdered, seeAll: nil)
        productRail(title: "Recommended for you", products: home.recommended, seeAll: nil)
    }

    @ViewBuilder
    private func productRail(title: String, products: [ProductModel], seeAll: ProductQuery?) -> some View {
        if !products.isEmpty {
            SectionHeaderView(title: title, onSeeAll: seeAll.map { q in { openQuery(q) } })
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(products) { p in
                        ProductCardView(product: p) { navProductId = p.id }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var promisesStrip: some View {
        let items = [
            ("shippingbox.fill", "Fast Delivery", "At your door"),
            ("checkmark.shield.fill", "Secure Pay", "UPI & COD"),
            ("tag.fill", "Great Deals", "Daily savings"),
            ("headphones", "Support", "Here for you"),
        ]
        return VStack(spacing: 12) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(Brand.actionAccent.opacity(0.14))
                        .frame(width: 24, height: 24)
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Brand.actionAccent)
                }
                Text("Fast local delivery, always")
                    .font(Brand.font(12.5, weight: .bold))
                    .foregroundStyle(Brand.ink)
                Spacer()
            }

            HStack(spacing: 8) {
                ForEach(items, id: \.1) { icon, title, sub in
                    VStack(spacing: 5) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Brand.card)
                                .frame(width: 40, height: 40)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Brand.line.opacity(0.65), lineWidth: 0.75)
                                )
                            Image(systemName: icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Brand.actionAccent)
                        }
                        Text(title).font(Brand.font(10.5, weight: .semibold)).foregroundStyle(Brand.ink).lineLimit(1)
                        Text(sub).font(Brand.font(9.5)).foregroundStyle(Brand.muted).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: Brand.radiusLg, tint: Brand.lavender, tintOpacity: 0.85)
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .smoothScrollCard(axis: .vertical)
    }
}

struct SectionHeaderView: View {
    let title: String
    var subtitle: String? = nil
    var onSeeAll: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Brand.font(17.5, weight: .bold))
                    .foregroundStyle(Brand.ink)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(Brand.font(12))
                        .foregroundStyle(Brand.muted)
                }
            }
            Spacer()
            if let onSeeAll {
                Button(action: onSeeAll) {
                    HStack(spacing: 3) {
                        Text("See all")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .font(Brand.font(12, weight: .semibold))
                    .foregroundStyle(Brand.actionAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Brand.lavender))
                }
                .buttonStyle(SpringPressStyle(scale: 0.96))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }
}

struct BannerSliderView: View {
    let banners: [BannerModel]
    let onTap: (BannerModel) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var activeIndex: Int? = 0

    var body: some View {
        let current = activeIndex ?? 0
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(Array(banners.enumerated()), id: \.offset) { idx, b in
                        BannerCardView(banner: b) { onTap(b) }
                            .containerRelativeFrame(.horizontal) { length, _ in
                                banners.count > 1 ? max(length - 42, 240) : max(length - 28, 240)
                            }
                            .frame(height: 164)
                            .id(idx)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $activeIndex)

            if banners.count > 1 {
                HStack(spacing: 5) {
                    ForEach(0..<banners.count, id: \.self) { i in
                        Capsule()
                            .fill(i == current ? Brand.actionAccent : Brand.lavenderLine)
                            .frame(width: i == current ? 18 : 6, height: 6)
                            .animation(.spring(response: 0.25), value: current)
                    }
                }
            }
        }
        .task(id: "\(banners.count)-\(activeIndex ?? 0)") {
            guard !reduceMotion, banners.count > 1 else { return }
            try? await Task.sleep(for: .milliseconds(4500))
            guard !Task.isCancelled else { return }
            let next = ((activeIndex ?? 0) + 1) % banners.count
            withAnimation(.easeInOut(duration: 0.38)) {
                activeIndex = next
            }
        }
    }
}

struct BannerCardView: View {
    let banner: BannerModel
    let onTap: () -> Void

    var body: some View {
        let tint = Color(hexString: banner.bgColorHex) ?? Brand.actionDeep
        Button(action: onTap) {
            ZStack(alignment: .bottomLeading) {
                tint
                if let url = banner.imageUrl, !url.isEmpty {
                    AsyncImageBox(urlString: url, contentMode: .fill)
                }
                LinearGradient(colors: [.clear, .black.opacity(0.72)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 3) {
                    Text(banner.title)
                        .font(Brand.font(16, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    if let sub = banner.subtitle, !sub.isEmpty {
                        Text(sub)
                            .font(Brand.font(12))
                            .foregroundStyle(.white.opacity(0.86))
                            .lineLimit(1)
                    }
                }
                .padding(16)
            }
            .clipShape(RoundedRectangle(cornerRadius: Brand.radiusLg, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Brand.radiusLg, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 0.8)
            }
        }
        .buttonStyle(SpringPressStyle(scale: 0.975))
    }
}

struct CategoryChipRowView: View {
    let categories: [CategoryModel]
    let onTap: (CategoryModel) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 12) {
                ForEach(categories) { cat in
                    Button { onTap(cat) } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(Brand.lavenderTile)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .strokeBorder(Brand.line.opacity(0.85), lineWidth: 0.85)
                                    )
                                    .frame(width: 60, height: 60)
                                CategoryGlyph(category: cat, size: 24)
                            }
                            Text(cat.name)
                                .font(Brand.font(11.5, weight: .semibold))
                                .foregroundStyle(Brand.inkSoft)
                                .lineSpacing(1)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                                .frame(width: 68)
                        }
                    }
                    .buttonStyle(SpringPressStyle())
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

struct HomeSectionView: View {
    let section: HomeSectionModel
    let onProduct: (ProductModel) -> Void
    let onBanner: (BannerModel) -> Void
    let onCategory: (CategoryModel) -> Void
    let onSeeAll: () -> Void

    var body: some View {
        let bg = Color(hexString: section.bgColorHex)
        VStack(alignment: .leading, spacing: 0) {
            if let title = section.title, !title.isEmpty {
                SectionHeaderView(
                    title: title,
                    subtitle: section.subtitle,
                    onSeeAll: section.showSeeAll ? onSeeAll : nil
                )
            } else {
                Spacer().frame(height: 4)
            }

            switch section.kind {
            case "BANNERS":
                bannersBody
            case "CATEGORIES":
                categoriesBody
            default:
                productsBody
            }

            if bg != nil {
                Spacer().frame(height: 10)
            }
        }
        .background(bg ?? .clear)
        .padding(.top, bg == nil ? 0 : 8)
    }

    @ViewBuilder
    private var bannersBody: some View {
        let list = section.banners
        switch section.layout {
        case "STACKED":
            LazyVStack(spacing: 10) {
                ForEach(list) { b in
                    BannerCardView(banner: b) { onBanner(b) }
                        .frame(height: 172)
                        .padding(.horizontal, 16)
                }
            }
        case "SPLIT":
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(list) { b in
                    BannerCardView(banner: b) { onBanner(b) }.frame(height: 150)
                }
            }
            .padding(.horizontal, 16)
        default:
            BannerSliderView(banners: list, onTap: onBanner)
        }
    }

    @ViewBuilder
    private var categoriesBody: some View {
        let list = section.categories
        if section.layout == "GRID" {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 12) {
                ForEach(list) { cat in
                    Button { onCategory(cat) } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(Brand.lavenderTile)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .strokeBorder(Brand.line.opacity(0.85), lineWidth: 0.85)
                                    )
                                    .frame(width: 60, height: 60)
                                CategoryGlyph(category: cat, size: 24)
                            }
                            Text(cat.name)
                                .font(Brand.font(11.5, weight: .medium))
                                .foregroundStyle(Brand.inkSoft)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .buttonStyle(SpringPressStyle())
                }
            }
            .padding(.horizontal, 16)
        } else {
            CategoryChipRowView(categories: list, onTap: onCategory)
        }
    }

    @ViewBuilder
    private var productsBody: some View {
        let list = section.products
        switch section.layout {
        case "HERO_CAROUSEL":
            TabView {
                ForEach(list) { p in
                    WideProductCardView(product: p) { onProduct(p) }
                        .padding(.horizontal, 16)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            .frame(height: 150)
        case "LARGE_CARDS":
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(list) { p in
                        WideProductCardView(product: p) { onProduct(p) }
                            .frame(width: 292)
                    }
                }
                .padding(.horizontal, 16)
            }
        case "TALL_CARDS":
            let ribbon = switch section.source {
            case "NEW_ARRIVALS": "NEW"
            case "TRENDING": "HOT"
            default: String?.none
            }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(list) { p in
                        ProductCardView(product: p, ribbon: ribbon, width: 162) { onProduct(p) }
                    }
                }
                .padding(.horizontal, 16)
            }
        case "GRID_2":
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(list) { p in
                    ProductCardView(product: p, width: nil) { onProduct(p) }
                }
            }
            .padding(.horizontal, 16)
        case "GRID_3":
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(list) { p in
                    MiniProductCardView(product: p) { onProduct(p) }
                }
            }
            .padding(.horizontal, 16)
        case "RANKED_LIST":
            LazyVStack(spacing: 8) {
                ForEach(Array(list.enumerated()), id: \.element.id) { idx, p in
                    WideProductCardView(product: p, rank: idx + 1) { onProduct(p) }
                }
            }
            .padding(.horizontal, 16)
        case "TWO_ROW_SCROLL":
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHGrid(rows: [GridItem(.fixed(178)), GridItem(.fixed(178))], spacing: 10) {
                    ForEach(list) { p in
                        MiniProductCardView(product: p) { onProduct(p) }.frame(width: 138)
                    }
                }
                .padding(.horizontal, 16)
            }
        default:
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(list) { p in
                        ProductCardView(product: p) { onProduct(p) }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }
}
