import SwiftUI

struct VegMarkView: View {
    let type: FoodType?
    var size: CGFloat = 15

    var body: some View {
        if let type {
            let c = type.color
            ZStack {
                RoundedRectangle(cornerRadius: 3)
                    .fill(.white)
                    .frame(width: size, height: size)
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(c, lineWidth: 1.5))
                if type == .nonVeg {
                    Image(systemName: "arrowtriangle.up.fill")
                        .font(.system(size: size * 0.52))
                        .foregroundStyle(c)
                } else {
                    Circle()
                        .fill(c)
                        .frame(width: size * 0.48, height: size * 0.48)
                }
            }
        }
    }
}

struct OfferTagView: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Brand.font(10, weight: .heavy))
            .tracking(0.3)
            .foregroundStyle(Color(hex: 0xF2BC5E))
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(
                Capsule(style: .continuous)
                    .fill(Color(hex: 0x13161D).opacity(0.92))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color(hex: 0xF2BC5E).opacity(0.42), lineWidth: 0.75)
                    )
            )
    }
}

struct RatingPillView: View {
    let rating: Double
    var body: some View {
        HStack(spacing: 3.5) {
            Image(systemName: "star.fill")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(Color(hex: 0xF2BC5E))
            Text(rating <= 0 ? "New" : String(format: "%.1f", rating))
                .font(Brand.font(11.5, weight: .bold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(
            Capsule(style: .continuous)
                .fill(Color(hex: 0x13161D))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 0.7)
                )
        )
    }
}

private struct RestaurantLaunchTarget: Identifiable, Hashable {
    let restaurantId: Int
    let initialListingId: Int?
    var id: String { "\(restaurantId)::\(initialListingId ?? 0)" }
}

private struct DishCustomizationTarget: Identifiable {
    let group: DishGroup
    let menu: RestaurantMenu?
    let preferredListingId: Int?
    var id: String { "\(group.id)::\(preferredListingId ?? group.primaryDish.listingId)" }
}

// MARK: - Food Home

struct FoodHomeView: View {
    @EnvironmentObject private var appState: AppState

    @State private var home: FoodHome? = nil
    @State private var filteredRestaurants: [Restaurant] = []
    @State private var filter = FoodFilter()
    @State private var loading = true
    @State private var loadingFiltered = false
    @State private var error: Error? = nil

    @State private var navRestaurantTarget: RestaurantLaunchTarget? = nil
    @State private var showNotifications = false
    @State private var showAddressSwitcher = false
    @State private var showAddresses = false
    @State private var showLogin = false
    @State private var filterTask: Task<Void, Never>? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    foodHeader

                    if loading && home == nil {
                        FoodHomeSkeleton()
                    } else if let error, home == nil {
                        ErrorStateView(error: error, title: "Couldn't load restaurants") {
                            Task { await load() }
                        }
                    } else if let h = home {
                        if h.restaurants.isEmpty {
                            comingSoonView
                        } else {
                            let catsWithDishes = h.categories.filter { $0.dishCount > 0 }
                            if !catsWithDishes.isEmpty {
                                cravingsStrip(catsWithDishes)
                            }
                            if !h.offers.isEmpty && !filter.any {
                                dealsStrip(h.offers)
                            }
                            Section {
                                restaurantListSection(h)
                            } header: {
                                filterBar(h.categories)
                            }
                        }
                    }
                }
            }
            .trackTabBarScroll()
            .refreshable { await load(force: true) }
            .softScrollEdge()
            .background(Food.cream.ignoresSafeArea())
            .navigationBarHidden(true)
            .navigationDestination(item: $navRestaurantTarget) { target in
                RestaurantView(restaurantId: target.restaurantId, initialListingId: target.initialListingId)
            }
            .navigationDestination(isPresented: $showNotifications) { NotificationsView() }
            .navigationDestination(isPresented: $showAddresses) { AddressListView(selectable: false) }
            .sheet(isPresented: $showAddressSwitcher) {
                QuickAddressSwitcherSheet {
                    showAddresses = true
                }
            }
            .navigationDestination(isPresented: $showLogin) { LoginView() }
        }
        .task(id: appState.catalogEpoch) {
            await load()
        }
        .onChange(of: filter) { _, newFilter in
            filterTask?.cancel()
            if newFilter.any {
                filterTask = Task { await loadFiltered(newFilter) }
            }
        }
    }

    private func load(force: Bool = false) async {
        if home == nil { loading = true }
        error = nil
        do {
            let fetched = try await CatalogService.fetchFoodHome(force: force)
            home = fetched
            ImagePipeline.shared.prefetch(fetched.restaurants.prefix(6).map { $0.coverUrl ?? $0.logoUrl })
            if filter.any { await loadFiltered(filter) }
        } catch {
            self.error = error
        }
        loading = false
    }

    private func loadFiltered(_ f: FoodFilter) async {
        loadingFiltered = true
        let list = (try? await CatalogService.fetchFilteredRestaurants(f)) ?? []
        if !Task.isCancelled {
            filteredRestaurants = list
        }
        loadingFiltered = false
    }

    private var foodHeader: some View {
        let signedIn = appState.user != nil
        let def = appState.addresses.first(where: \.isDefault) ?? appState.addresses.first
        let place: String = {
            if !signedIn { return "Bandipora" }
            guard let def else { return "Add a delivery address" }
            return [def.addressLine2, def.city].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        }()

        return ZStack(alignment: .topTrailing) {
            ZStack(alignment: .topTrailing) {
                AmbientMeshBackdrop(style: .foodNight)
                Circle()
                    .fill(RadialGradient(colors: [Food.flame.opacity(0.45), .clear], center: .center, startRadius: 10, endRadius: 120))
                    .frame(width: 220, height: 220)
                    .offset(x: 60, y: -40)
            }
            .drawingGroup(opaque: false)
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    VrLogo(height: 24, onDark: true)
                    Spacer()
                    Button {
                        if signedIn { showNotifications = true } else { showLogin = true }
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "bell").font(.system(size: 18)).foregroundStyle(.white)
                            if signedIn && appState.unreadCount > 0 {
                                Text(appState.unreadCount > 9 ? "9+" : "\(appState.unreadCount)")
                                    .font(Brand.font(9, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 4)
                                    .background(Capsule().fill(Food.flame))
                                    .offset(x: 6, y: -4)
                            }
                        }
                        .padding(7)
                    }
                    .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.12, strokeColor: .white.opacity(0.32), clear: true, isInteractive: true)
                }

                ModeSwitchView(onDark: true)

                Button {
                    if signedIn { showAddressSwitcher = true }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Color(hex: 0xF2BC5E))
                        Text("Deliver to \(place)")
                            .font(Brand.font(12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.94))
                            .lineLimit(1)
                        if signedIn {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.white.opacity(0.11)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75))
                }
                .buttonStyle(SpringPressStyle(scale: 0.98))

                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Hungry? Let's fix that.")
                            .font(Brand.font(22, weight: .heavy))
                            .foregroundStyle(.white)
                        Text("Fresh from the best kitchens near you")
                            .font(Brand.font(12.5))
                            .foregroundStyle(.white.opacity(0.76))
                    }
                    Spacer()
                    PixelBuddyView(kind: .pizzaBuddy, size: 32)
                }

                Button {
                    appState.selectedTab = 1
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color(hex: 0xF2BC5E))
                        Text("Search biryani, wazwan, restaurants…")
                            .font(Brand.font(13.5))
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .liquidGlassControl(cornerRadius: 14, tint: .white, tintOpacity: 0.16, clear: true, isInteractive: true)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 28,
                bottomTrailingRadius: 28,
                topTrailingRadius: 0,
                style: .continuous
            )
        )
    }

    private func cravingsStrip(_ cats: [FoodCategory]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What's on your mind?")
                .font(Brand.font(19, weight: .heavy))
                .foregroundStyle(Brand.ink)
                .padding(.horizontal, 16)
                .padding(.top, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(cats) { c in
                        let on = filter.categoryId == c.id
                        Button {
                            filter.categoryId = on ? nil : c.id
                        } label: {
                            VStack(spacing: 7) {
                                ZStack {
                                    Circle()
                                        .fill(Food.peach)
                                        .frame(width: 68, height: 68)
                                        .overlay(Circle().strokeBorder(on ? Food.flame : Brand.card, lineWidth: on ? 2.5 : 1.5))
                                    Text(c.emoji ?? "🍽️").font(.system(size: 30))
                                }
                                Text(c.name)
                                    .font(Brand.font(11.5, weight: on ? .heavy : .semibold))
                                    .foregroundStyle(on ? Food.ember : Brand.inkSoft)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                                    .frame(width: 78)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func dealsStrip(_ offers: [Dish]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Deals of the day 🔥")
                .font(Brand.font(19, weight: .heavy))
                .foregroundStyle(Food.ember)
                .padding(.horizontal, 16)
                .padding(.top, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(offers) { d in
                        Button {
                            navRestaurantTarget = RestaurantLaunchTarget(restaurantId: d.restaurantId, initialListingId: d.listingId)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .topLeading) {
                                    AsyncImageBox(urlString: d.imageUrl, contentMode: .fill, placeholderIcon: "fork.knife", tint: Food.flame)
                                        .frame(width: 170, height: 110)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .strokeBorder(Brand.line.opacity(0.65), lineWidth: 0.75)
                                        )
                                    if d.onOffer {
                                        OfferTagView(text: "\(d.discountPercent)% OFF").padding(8)
                                    }
                                }
                                HStack(spacing: 5) {
                                    VegMarkView(type: d.foodType, size: 13)
                                    Text(d.name).font(Brand.font(13, weight: .bold)).foregroundStyle(Brand.ink).lineLimit(1)
                                }
                                Text(d.restaurantName).font(Brand.font(11)).foregroundStyle(Brand.muted).lineLimit(1)
                                HStack(spacing: 6) {
                                    Text(rupees(d.price)).font(Brand.font(14, weight: .bold)).foregroundStyle(Brand.ink)
                                    if d.mrp > d.price {
                                        Text(rupees(d.mrp)).font(Brand.font(11)).foregroundStyle(Brand.faint).strikethrough()
                                    }
                                }
                            }
                            .padding(10)
                            .frame(width: 190)
                            .liquidGlassCard(cornerRadius: 18, tint: .white, tintOpacity: 0.96)
                        }
                        .buttonStyle(SpringPressStyle())
                        .carouselDepthCard()
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func filterBar(_ categories: [FoodCategory]) -> some View {
        let cat = categories.first { $0.id == filter.categoryId }
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(label: "Veg only", icon: "leaf.fill", on: filter.veg) {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        filter.veg.toggle()
                    }
                }
                filterChip(label: "Offers", icon: "flame.fill", on: filter.offers) {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        filter.offers.toggle()
                    }
                }
                if let cat {
                    filterChip(label: cat.name, icon: "xmark", on: true) {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            filter.categoryId = nil
                        }
                    }
                }
                if filter.any {
                    Button("Clear all") {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            filter = FoodFilter()
                        }
                    }
                    .font(Brand.font(12.5, weight: .bold))
                    .foregroundStyle(Food.ember)
                    .padding(.leading, 4)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Food.cream.opacity(0.96))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Brand.line.opacity(0.55)).frame(height: 0.75)
        }
    }

    private func filterChip(label: String, icon: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(label)
                    .font(Brand.font(12.5, weight: .bold))
            }
            .foregroundStyle(on ? .white : Brand.inkSoft)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(Capsule().fill(on ? AnyShapeStyle(Food.sunset) : AnyShapeStyle(Brand.card)))
            .overlay(Capsule().strokeBorder(on ? .clear : Food.chipBorder, lineWidth: 1))
        }
        .buttonStyle(SpringPressStyle(scale: 0.96))
    }

    @ViewBuilder
    private func restaurantListSection(_ h: FoodHome) -> some View {
        let list = filter.any ? filteredRestaurants : h.restaurants
        if filter.any && loadingFiltered {
            ProgressView().tint(Food.flame).frame(maxWidth: .infinity).padding(40)
        } else if list.isEmpty {
            EmptyStateView(icon: "magnifyingglass", title: "No restaurants match", message: "Try another dish or clear filters.", actionLabel: "Clear filters") {
                filter = FoodFilter()
            }
        } else {
            if !KitchenHours.isOpenNow() {
                HStack(spacing: 10) {
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xF2BC5E))
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("Kitchens are closed for the night")
                            .font(Brand.font(13, weight: .bold))
                            .foregroundStyle(.white)
                        Text("Open daily 9:00 AM – 9:00 PM · Reopens automatically at 9:00 AM")
                            .font(Brand.font(11.5))
                            .foregroundStyle(.white.opacity(0.78))
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(hex: 0x13161D))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color(hex: 0xF2BC5E).opacity(0.38), lineWidth: 0.85)
                        )
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }

            Text(list.count == 1 ? "1 restaurant" : "\(list.count) restaurants")
                .font(Brand.font(13, weight: .bold))
                .foregroundStyle(Brand.muted)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

            LazyVStack(spacing: 16) {
                ForEach(list) { r in
                    RestaurantCardView(restaurant: r) {
                        navRestaurantTarget = RestaurantLaunchTarget(restaurantId: r.id, initialListingId: nil)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
    }

    private var comingSoonView: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle().fill(Food.sunset).frame(width: 100, height: 100)
                PixelBuddyView(kind: .pizzaBuddy, size: 58)
            }
            Text("Restaurants are on their way")
                .font(Brand.font(20, weight: .heavy))
                .foregroundStyle(Brand.ink)
            Text("We're bringing the best kitchens in your area to Valley Rush. Meanwhile, your groceries are a tap away.")
                .font(Brand.font(13.5))
                .foregroundStyle(Brand.muted)
                .multilineTextAlignment(.center)
            Button("Shop groceries") { appState.setAppMode(.grocery) }
                .font(Brand.font(14, weight: .semibold))
                .foregroundStyle(Brand.violet)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(Capsule().strokeBorder(Brand.lilac))
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

struct RestaurantCardView: View {
    let restaurant: Restaurant
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .bottomLeading) {
                    AsyncImageBox(urlString: restaurant.coverUrl ?? restaurant.logoUrl, contentMode: .fill, placeholderIcon: "fork.knife", tint: Food.flame)
                        .frame(height: 168)
                        .clipped()

                    LinearGradient(
                        colors: [.clear, .clear, .black.opacity(0.62)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 168)

                    HStack(alignment: .center) {
                        if restaurant.bestDiscount > 0 {
                            OfferTagView(text: "UP TO \(restaurant.bestDiscount)% OFF")
                        }
                        Spacer()
                        Label(restaurant.eta, systemImage: "clock.fill")
                            .font(Brand.font(11, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Capsule().fill(.black.opacity(0.62)))
                    }
                    .padding(11)

                    if !restaurant.open {
                        Color.black.opacity(0.54)
                        HStack(spacing: 6) {
                            Image(systemName: restaurant.closedBySchedule ? "moon.stars.fill" : "clock.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color(hex: 0xF2BC5E))
                            Text(restaurant.closedBySchedule ? "CLOSED · REOPENS 9 AM" : "CLOSED")
                                .font(Brand.font(11.5, weight: .heavy))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(Color(hex: 0x13161D).opacity(0.88))
                                .overlay(Capsule().strokeBorder(Color(hex: 0xF2BC5E).opacity(0.35), lineWidth: 0.75))
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center) {
                        Text(restaurant.name)
                            .font(Brand.font(16.5, weight: .bold))
                            .foregroundStyle(Brand.ink)
                            .lineLimit(1)
                        Spacer()
                        RatingPillView(rating: restaurant.rating)
                    }
                    HStack(spacing: 8) {
                        if let cuisines = restaurant.cuisines, !cuisines.isEmpty {
                            Text(cuisines)
                                .font(Brand.font(12.5))
                                .foregroundStyle(Brand.muted)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        if restaurant.pureVeg {
                            StatusPill(label: "PURE VEG", fg: Food.leaf, bg: Brand.successBg)
                        }
                    }
                }
                .padding(13)
            }
            .liquidGlassCard(cornerRadius: 20, tint: .white, tintOpacity: 0.96)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(SpringPressStyle())
    }
}

// MARK: - Food Search & Restaurant Menu

struct FoodSearchView: View {
    @EnvironmentObject private var appState: AppState
    @State private var query = ""
    @State private var result = FoodSearchResult()
    @State private var loading = false
    @State private var navRestaurantId: Int? = nil
    @State private var customizingTarget: DishCustomizationTarget? = nil
    @State private var searchTask: Task<Void, Never>? = nil
    @State private var recentQueries: [String] = RecentSearchStore.load(key: "vr_recent_food_searches")
    private let trendingFoodChips = ["Chicken Pizza", "Biryani", "Wazwan", "Momos", "Cold Coffee", "Rolls"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Food.flame)
                    TextField("", text: $query, prompt: Text("Search dishes or restaurants…").foregroundStyle(Brand.muted))
                        .font(Brand.font(14.5))
                        .foregroundStyle(Brand.ink)
                        .tint(Food.ember)
                        .submitLabel(.search)
                        .onChange(of: query) { _, val in
                            searchTask?.cancel()
                            let trimmed = val.trimmingCharacters(in: .whitespacesAndNewlines)
                            if trimmed.count < 2 {
                                loading = false
                                result = FoodSearchResult()
                                return
                            }
                            loading = true
                            searchTask = Task {
                                try? await Task.sleep(for: .milliseconds(320))
                                guard !Task.isCancelled else { return }
                                let found = (try? await CatalogService.searchFood(trimmed)) ?? FoodSearchResult()
                                guard !Task.isCancelled else { return }
                                result = found
                                loading = false
                            }
                        }
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .liquidGlassControl(cornerRadius: 14, tint: .white, tintOpacity: 0.28, isInteractive: true)
                .padding(14)

                if loading {
                    SimpleListSkeleton(rows: 5, tint: Food.peach)
                } else if query.trimmingCharacters(in: .whitespaces).count < 2 {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            HStack(spacing: 14) {
                                PixelBuddyView(kind: .pizzaBuddy, size: 52)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("What are you craving?")
                                        .font(Brand.font(16.5, weight: .heavy))
                                        .foregroundStyle(Brand.ink)
                                    Text("Tap a favorite or type any dish or kitchen")
                                        .font(Brand.font(12.5))
                                        .foregroundStyle(Brand.muted)
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .liquidGlassCard(cornerRadius: 18, tint: .white, tintOpacity: 0.96)

                            if !recentQueries.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("Recent")
                                            .font(Brand.font(13.5, weight: .bold))
                                            .foregroundStyle(Brand.ink)
                                        Spacer()
                                        Button("Clear") {
                                            RecentSearchStore.clear(key: "vr_recent_food_searches")
                                            recentQueries = []
                                        }
                                        .font(Brand.font(12, weight: .semibold))
                                        .foregroundStyle(Food.ember)
                                    }
                                    searchChipWrap(recentQueries, icon: "clock")
                                }
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Popular nearby")
                                    .font(Brand.font(13.5, weight: .bold))
                                    .foregroundStyle(Brand.ink)
                                searchChipWrap(trendingFoodChips, icon: "flame.fill")
                            }
                        }
                        .padding(16)
                        .padding(.bottom, 96)
                    }
                    .trackTabBarScroll()
                } else if result.isEmpty {
                    EmptyStateView(icon: "magnifyingglass", title: "No matches found")
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            if !result.restaurants.isEmpty {
                                Text("Restaurants").font(Brand.font(15, weight: .bold)).padding(.horizontal, 16)
                                ForEach(result.restaurants) { r in
                                    RestaurantCardView(restaurant: r) { navRestaurantId = r.id }
                                        .padding(.horizontal, 16)
                                }
                            }
                            if !result.dishes.isEmpty {
                                let dishGroups = DishGrouping.group(result.dishes, idPrefix: "search")
                                Text("Dishes").font(Brand.font(15, weight: .bold)).padding(.horizontal, 16).padding(.top, 8)
                                ForEach(dishGroups) { g in
                                    DishGroupRowView(group: g, cart: appState.cart) {
                                        customizingTarget = DishCustomizationTarget(
                                            group: g,
                                            menu: nil,
                                            preferredListingId: g.primaryDish.listingId
                                        )
                                    }
                                    .padding(.horizontal, 16)
                                }
                            }
                        }
                        .padding(.bottom, 96)
                    }
                    .trackTabBarScroll()
                }
            }
            .background(Food.cream.ignoresSafeArea())
            .navigationTitle("Search Food")
            .navigationDestination(item: $navRestaurantId) { id in
                RestaurantView(restaurantId: id)
            }
            .sheet(item: $customizingTarget) { target in
                DishCustomizationSheet(target: target)
            }
        }
    }

    private func searchChipWrap(_ terms: [String], icon: String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(terms, id: \.self) { term in
                    Button {
                        query = term
                        recentQueries = RecentSearchStore.add(term, key: "vr_recent_food_searches")
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: icon)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Food.ember)
                            Text(term)
                                .font(Brand.font(12.5, weight: .semibold))
                                .foregroundStyle(Brand.ink)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.78, isInteractive: true)
                    }
                    .buttonStyle(SpringPressStyle())
                }
            }
        }
    }
}

struct RestaurantView: View {
    let restaurantId: Int
    var initialListingId: Int? = nil
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var menu: RestaurantMenu? = nil
    @State private var loading = true
    @State private var error: Error? = nil
    @State private var customizingTarget: DishCustomizationTarget? = nil
    @State private var didAutoOpenInitial = false
    @State private var menuQuery: String = ""
    @State private var vegOnly: Bool = false

    var body: some View {
        Group {
            if loading && menu == nil {
                RestaurantSkeleton()
            } else if let error, menu == nil {
                ErrorStateView(error: error, title: "Couldn't load menu") { Task { await load() } }
            } else if let m = menu {
                let needle = menuQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let visibleSections: [(section: MenuSection, groups: [DishGroup])] = m.sections.compactMap { sec in
                    let filteredDishes = sec.dishes.filter { d in
                        let passesVeg = !vegOnly || d.foodType == .veg
                        let passesQuery = needle.isEmpty
                            || d.name.lowercased().contains(needle)
                            || (d.description?.lowercased().contains(needle) == true)
                        return passesVeg && passesQuery
                    }
                    let groups = DishGrouping.group(filteredDishes, idPrefix: sec.title)
                    return groups.isEmpty ? nil : (sec, groups)
                }

                ScrollViewReader { scrollProxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            restaurantHeroCard(m.restaurant)
                                .padding(.horizontal, 14)

                            menuControlsBar(sections: visibleSections.map(\.section), onJump: { sectionTitle in
                                withAnimation(.snappy(duration: 0.28)) {
                                    scrollProxy.scrollTo(sectionTitle, anchor: .top)
                                }
                            })

                            if visibleSections.isEmpty {
                                EmptyStateView(
                                    icon: "magnifyingglass",
                                    title: "No dishes match",
                                    message: "Try another keyword or clear Veg filter.",
                                    actionLabel: "Clear filters"
                                ) {
                                    menuQuery = ""
                                    vegOnly = false
                                }
                                .frame(minHeight: 240)
                            } else {
                                ForEach(visibleSections, id: \.section.id) { entry in
                                    let sec = entry.section
                                    VStack(alignment: .leading, spacing: 10) {
                                        Text("\(sec.emoji ?? "") \(sec.title)".trimmingCharacters(in: .whitespaces))
                                            .font(Brand.font(17, weight: .bold))
                                            .foregroundStyle(Brand.ink)
                                            .padding(.horizontal, 16)
                                            .id(sec.title)

                                        ForEach(entry.groups) { group in
                                            DishGroupRowView(group: group, cart: appState.cart) {
                                                let widened = DishGrouping.widenGroup(group, menu: m)
                                                customizingTarget = DishCustomizationTarget(
                                                    group: widened,
                                                    menu: m,
                                                    preferredListingId: group.primaryDish.listingId
                                                )
                                            }
                                            .padding(.horizontal, 14)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.top, 10)
                        .padding(.bottom, appState.cartCount > 0 ? 78 : 24)
                    }
                }
                .background(Food.cream.ignoresSafeArea())
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if appState.cartCount > 0 {
                        Button {
                            appState.selectedTab = 2
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "bag.fill")
                                    .font(.system(size: 16, weight: .bold))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("\(appState.cartCount) \(appState.cartCount == 1 ? "item" : "items") in cart")
                                        .font(Brand.font(11.5, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.9))
                                    Text(rupees(appState.cart.totalAmount))
                                        .font(Brand.font(15, weight: .heavy))
                                        .foregroundStyle(.white)
                                }
                                Spacer()
                                HStack(spacing: 6) {
                                    Text("View Cart")
                                        .font(Brand.font(14, weight: .bold))
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 13, weight: .bold))
                                }
                                .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Food.sunset)
                                    .overlay(Capsule(style: .continuous).strokeBorder(.white.opacity(0.24), lineWidth: 0.8))
                            )
                            .shadow(color: Food.flame.opacity(0.28), radius: 12, y: 4)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                    }
                }
                .navigationTitle(m.restaurant.name)
                .navigationBarTitleDisplayMode(.inline)
                .sheet(item: $customizingTarget) { target in
                    DishCustomizationSheet(target: target)
                }
            }
        }
        .hideTabBarWhenPushed()
        .task { await load() }
    }

    private func restaurantHeroCard(_ r: Restaurant) -> some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImageBox(urlString: r.coverUrl ?? r.logoUrl, contentMode: .fill, placeholderIcon: "fork.knife", tint: Food.flame)
                .frame(height: 176)
                .clipped()

            LinearGradient(
                colors: [Color(hex: 0x0E0F14).opacity(0.15), Color(hex: 0x0E0F14).opacity(0.55), Color(hex: 0x0E0F14).opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    if r.bestDiscount > 0 {
                        OfferTagView(text: "UP TO \(r.bestDiscount)% OFF")
                    }
                    if r.pureVeg {
                        StatusPill(label: "PURE VEG", fg: Food.leaf, bg: Brand.successBg)
                    }
                    Spacer()
                    RatingPillView(rating: r.rating)
                }

                Spacer(minLength: 0)

                Text(r.name)
                    .font(Brand.font(21, weight: .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(2)

                if let c = r.cuisines, !c.isEmpty {
                    Text(c)
                        .font(Brand.font(12.5))
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1)
                }

                HStack(spacing: 8) {
                    Label(r.eta, systemImage: "clock.fill")
                        .font(Brand.font(12, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xF2BC5E))
                    Text("·")
                        .foregroundStyle(.white.opacity(0.5))
                    Text(r.open ? "Open now" : (r.closedBySchedule ? "Closed · Reopens 9:00 AM" : "Currently closed"))
                        .font(Brand.font(12, weight: .semibold))
                        .foregroundStyle(r.open ? Color(hex: 0x4ADE80) : Color(hex: 0xF87171))
                    if let addr = r.address, !addr.isEmpty {
                        Text("· \(addr)")
                            .font(Brand.font(11.5))
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                }
            }
            .padding(15)
        }
        .frame(height: 176)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.8)
        )
    }

    private func menuControlsBar(sections: [MenuSection], onJump: @escaping (String) -> Void) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Brand.actionAccent)
                    TextField("", text: $menuQuery, prompt: Text("Search dishes in menu…").foregroundStyle(Brand.muted))
                        .font(Brand.font(13.5))
                        .foregroundStyle(Brand.ink)
                        .tint(Brand.actionAccent)
                    if !menuQuery.isEmpty {
                        Button { menuQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(Brand.faint)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .liquidGlassCard(cornerRadius: 12, tint: .white, tintOpacity: 0.96)

                Button {
                    withAnimation(.snappy(duration: 0.2)) { vegOnly.toggle() }
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Food.leaf)
                            .frame(width: 7, height: 7)
                        Text("Veg")
                            .font(Brand.font(12.5, weight: .bold))
                    }
                    .foregroundStyle(vegOnly ? .white : Brand.inkSoft)
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(vegOnly ? Food.leaf : Brand.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(vegOnly ? .clear : Brand.line, lineWidth: 0.85)
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)

            if sections.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(sections) { sec in
                            Button {
                                onJump(sec.title)
                            } label: {
                                Text("\(sec.emoji ?? "") \(sec.title)".trimmingCharacters(in: .whitespaces))
                                    .font(Brand.font(12, weight: .semibold))
                                    .foregroundStyle(Brand.ink)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6.5)
                                    .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.30, isInteractive: true)
                            }
                            .buttonStyle(SpringPressStyle())
                        }
                    }
                    .padding(.horizontal, 14)
                }
            }
        }
    }

    private func load() async {
        loading = true
        error = nil
        do {
            let loaded = try await CatalogService.fetchRestaurantMenu(id: restaurantId)
            menu = loaded
            if let initialListingId, !didAutoOpenInitial,
               let matchedGroup = DishGrouping.groupContaining(listingId: initialListingId, in: loaded) {
                didAutoOpenInitial = true
                customizingTarget = DishCustomizationTarget(
                    group: matchedGroup,
                    menu: loaded,
                    preferredListingId: initialListingId
                )
            }
        } catch {
            self.error = error
        }
        loading = false
    }
}

struct DishGroupRowView: View {
    @EnvironmentObject private var appState: AppState
    let group: DishGroup
    let cart: CartData
    let onCustomize: () -> Void
    @State private var busy = false

    private var totalInCart: Int {
        group.totalInCart(cart: cart)
    }

    private var sizeListSummary: String {
        let labels = group.variants.map(\.sizeLabel)
        if labels.count <= 3 {
            return labels.joined(separator: " · ")
        }
        return "\(labels.prefix(3).joined(separator: " · ")) +\(labels.count - 3)"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    VegMarkView(type: group.foodType, size: 14)
                    if group.maxDiscountPercent > 0 {
                        OfferTagView(text: "\(group.maxDiscountPercent)% OFF")
                    }
                }
                Text(group.baseName)
                    .font(Brand.font(15, weight: .bold))
                    .foregroundStyle(Brand.ink)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(group.hasMultipleSizes ? "From \(rupees(group.startingPrice))" : rupees(group.startingPrice))
                        .font(Brand.font(14.5, weight: .bold))
                        .foregroundStyle(Brand.ink)
                    if !group.hasMultipleSizes && group.primaryDish.mrp > group.primaryDish.price {
                        Text(rupees(group.primaryDish.mrp))
                            .font(Brand.font(11.5))
                            .foregroundStyle(Brand.faint)
                            .strikethrough()
                    }
                    if group.hasMultipleSizes {
                        Text("· \(sizeListSummary)")
                            .font(Brand.font(11.5, weight: .semibold))
                            .foregroundStyle(Food.ember)
                            .lineLimit(1)
                    }
                }
                if let desc = group.description, !desc.isEmpty {
                    Text(desc)
                        .font(Brand.font(12))
                        .foregroundStyle(Brand.muted)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { onCustomize() }

            ZStack(alignment: .bottom) {
                AsyncImageBox(urlString: group.imageUrl, contentMode: .fill, placeholderIcon: "fork.knife", tint: Food.flame)
                    .frame(width: 102, height: 92)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Brand.line.opacity(0.65), lineWidth: 0.75)
                    )
                    .onTapGesture { onCustomize() }
                    .padding(.bottom, 12)

                if group.orderable {
                    if group.hasMultipleSizes {
                        Button(action: onCustomize) {
                            HStack(spacing: 3) {
                                Text(totalInCart > 0 ? "\(totalInCart) · Sizes" : "Options")
                                    .font(Brand.font(11.5, weight: .heavy))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9.5, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5.5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Food.sunset)
                                    .overlay(Capsule(style: .continuous).strokeBorder(Brand.card, lineWidth: 1.5))
                            )
                        }
                        .buttonStyle(SpringPressStyle())
                    } else {
                        let single = group.primaryDish
                        let singleQty = cart.items.first { $0.shopProductId == single.listingId }?.quantity ?? 0
                        if singleQty == 0 {
                            Button {
                                Task { await updateSingleQty(listingId: single.listingId, next: 1, current: singleQty) }
                            } label: {
                                Text(busy ? "…" : "ADD")
                                    .font(Brand.font(12, weight: .heavy))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 5.5)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(Food.sunset)
                                            .overlay(Capsule(style: .continuous).strokeBorder(Brand.card, lineWidth: 1.5))
                                    )
                            }
                            .disabled(busy)
                            .buttonStyle(SpringPressStyle())
                        } else {
                            HStack(spacing: 9) {
                                Button { Task { await updateSingleQty(listingId: single.listingId, next: singleQty - 1, current: singleQty) } } label: {
                                    Image(systemName: "minus")
                                }
                                Text("\(singleQty)").font(Brand.font(12.5, weight: .bold))
                                Button { Task { await updateSingleQty(listingId: single.listingId, next: singleQty + 1, current: singleQty) } } label: {
                                    Image(systemName: "plus")
                                }
                            }
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5.5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Food.sunset)
                                    .overlay(Capsule(style: .continuous).strokeBorder(Brand.card, lineWidth: 1.5))
                            )
                            .disabled(busy)
                        }
                    }
                } else {
                    Text(group.restaurantOpen ? "Unavailable" : "Closed")
                        .font(Brand.font(10.5, weight: .bold))
                        .foregroundStyle(Brand.muted)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Brand.lavenderTile)
                                .overlay(Capsule(style: .continuous).strokeBorder(Brand.card, lineWidth: 1.5))
                        )
                }
            }
        }
        .padding(12)
        .liquidGlassCard(cornerRadius: 16, tint: .white, tintOpacity: 0.96)
    }

    private func updateSingleQty(listingId: Int, next: Int, current: Int) async {
        guard appState.requireAuth("add items to your cart") else { return }
        if current == 0 { busy = true }
        if let err = await appState.setListingQuantity(shopProductId: listingId, quantity: next) {
            appState.showToast(err, isError: true)
        }
        busy = false
    }
}

private struct DishCustomizationSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Namespace private var sizePillNamespace

    let target: DishCustomizationTarget

    @State private var activeGroup: DishGroup
    @State private var menu: RestaurantMenu?
    @State private var selectedListingId: Int
    @State private var mainQty: Int = 1
    @State private var selectedComplimentaryIds: Set<Int> = []
    @State private var additionalQuantities: [Int: Int] = [:]
    @State private var loadingMenu: Bool = false
    @State private var submitting: Bool = false

    init(target: DishCustomizationTarget) {
        self.target = target
        _activeGroup = State(initialValue: target.group)
        _menu = State(initialValue: target.menu)
        let preferred = target.preferredListingId ?? target.group.primaryDish.listingId
        _selectedListingId = State(initialValue: preferred)
    }

    private var selectedVariant: DishVariant {
        activeGroup.variants.first(where: { $0.dish.listingId == selectedListingId }) ?? activeGroup.variants[0]
    }

    private var complimentarySkus: [Dish] {
        DishGrouping.complimentaryDishes(in: menu, excluding: activeGroup.variants)
    }

    private var complimentaryNotes: [String] {
        DishGrouping.complimentaryNotes(in: menu, for: activeGroup)
    }

    private var additionalDishes: [Dish] {
        DishGrouping.additionalDishes(in: menu, excluding: activeGroup.variants)
    }

    private var liveTotal: Double {
        let base = selectedVariant.dish.price * Double(mainQty)
        let extras = additionalDishes.reduce(0.0) { total, dish in
            total + dish.price * Double(additionalQuantities[dish.listingId] ?? 0)
        }
        return base + extras
    }

    private var extraItemCount: Int {
        additionalQuantities.values.reduce(0, +) + selectedComplimentaryIds.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroHeader

                    sizeSelectionSection

                    complimentarySection

                    additionalSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 106)
            }
            .background(Food.cream.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(menu?.restaurant.name ?? activeGroup.restaurantName)
                        .font(Brand.font(14, weight: .bold))
                        .foregroundStyle(Brand.ink)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(Brand.muted)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomActionBar
            }
            .task {
                await hydrateMenuIfNeeded()
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var heroHeader: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImageBox(urlString: selectedVariant.dish.imageUrl ?? activeGroup.imageUrl, contentMode: .fill, placeholderIcon: "fork.knife", tint: Food.flame)
                .frame(height: 158)
                .frame(maxWidth: .infinity)
                .clipped()

            LinearGradient(
                colors: [.black.opacity(0.05), .black.opacity(0.35), .black.opacity(0.84)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    VegMarkView(type: selectedVariant.dish.foodType ?? activeGroup.foodType, size: 13)
                    if selectedVariant.dish.onOffer {
                        OfferTagView(text: "\(selectedVariant.dish.discountPercent)% OFF")
                    }
                    Spacer()
                    PixelBuddyView(kind: .pizzaBuddy, size: 28)
                }
                Spacer()
                HStack(alignment: .lastTextBaseline) {
                    Text(activeGroup.baseName)
                        .font(Brand.font(19, weight: .heavy))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Spacer()
                    Text(rupees(selectedVariant.dish.price))
                        .font(Brand.font(18, weight: .heavy))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                }
                if let desc = selectedVariant.dish.description ?? activeGroup.description, !desc.isEmpty {
                    Text(desc)
                        .font(Brand.font(11.5))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
            }
            .padding(14)
        }
        .frame(height: 158)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Brand.ink.opacity(0.12), radius: 10, y: 4)
    }

    private var sizeSelectionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(activeGroup.hasMultipleSizes ? "Size" : "Portion")
                .font(Brand.font(15, weight: .bold))
                .foregroundStyle(Brand.ink)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 98, maximum: 150), spacing: 10)],
                spacing: 10
            ) {
                ForEach(activeGroup.variants) { variant in
                    let isSelected = variant.dish.listingId == selectedVariant.dish.listingId
                    let inCart = appState.cart.items.first { $0.shopProductId == variant.dish.listingId }?.quantity ?? 0
                    Button {
                        if variant.dish.orderable {
                            withAnimation(.interpolatingSpring(mass: 0.72, stiffness: 460, damping: 30)) {
                                selectedListingId = variant.dish.listingId
                            }
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                    } label: {
                        VStack(spacing: 4) {
                            HStack(spacing: 4) {
                                Text(variant.sizeLabel)
                                    .font(Brand.font(13.5, weight: isSelected ? .heavy : .semibold))
                                    .foregroundStyle(isSelected ? Food.ember : (variant.dish.orderable ? Brand.ink : Brand.muted))
                                    .lineLimit(1)
                                if inCart > 0 {
                                    Text("·\(inCart)")
                                        .font(Brand.font(11, weight: .bold))
                                        .foregroundStyle(Brand.success)
                                }
                            }
                            Text(rupees(variant.dish.price))
                                .font(Brand.font(13, weight: .bold))
                                .foregroundStyle(isSelected ? Food.ember : Brand.inkSoft)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .padding(.horizontal, 8)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(Food.peach)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                                            .strokeBorder(Food.ember, lineWidth: 1.4)
                                    )
                                    .matchedGeometryEffect(id: "activeSizeTile", in: sizePillNamespace)
                            } else {
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(Brand.card)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                                            .strokeBorder(Brand.line, lineWidth: 1)
                                    )
                            }
                        }
                    }
                    .buttonStyle(SpringPressStyle())
                    .disabled(!variant.dish.orderable)
                }
            }
        }
    }

    @ViewBuilder
    private var complimentarySection: some View {
        let skus = complimentarySkus
        let notes = complimentaryNotes
        if !skus.isEmpty || !notes.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "gift.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Brand.success)
                    Text("Complimentary")
                        .font(Brand.font(15, weight: .bold))
                        .foregroundStyle(Brand.ink)
                    Text("FREE")
                        .font(Brand.font(9.5, weight: .heavy))
                        .foregroundStyle(Brand.success)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Brand.successBg))
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(notes, id: \.self) { note in
                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Brand.success)
                                Text(note)
                                    .font(Brand.font(12, weight: .semibold))
                                    .foregroundStyle(Brand.ink)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .liquidGlassCard(cornerRadius: 14, tint: .white, tintOpacity: 0.96)
                        }

                        ForEach(skus) { dish in
                            let checked = selectedComplimentaryIds.contains(dish.listingId)
                            Button {
                                if checked {
                                    selectedComplimentaryIds.remove(dish.listingId)
                                } else {
                                    selectedComplimentaryIds.insert(dish.listingId)
                                }
                                UISelectionFeedbackGenerator().selectionChanged()
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(checked ? Brand.success : Brand.faint)
                                    Text(dish.name)
                                        .font(Brand.font(12.5, weight: .semibold))
                                        .foregroundStyle(Brand.ink)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(checked ? Brand.successBg : Brand.card)
                                        .overlay(Capsule().strokeBorder(checked ? Brand.success.opacity(0.6) : Brand.line))
                                )
                            }
                            .buttonStyle(SpringPressStyle())
                            .disabled(!dish.orderable)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var additionalSection: some View {
        let items = additionalDishes
        if loadingMenu && menu == nil {
            VStack(alignment: .leading, spacing: 8) {
                Text("Pairs well with")
                    .font(Brand.font(15, weight: .bold))
                    .foregroundStyle(Brand.ink)
                HStack(spacing: 10) {
                    ProgressView().tint(Food.ember)
                    Text("Loading kitchen pairings…")
                        .font(Brand.font(13, weight: .medium))
                        .foregroundStyle(Brand.muted)
                    Spacer(minLength: 0)
                }
                .padding(14)
                .liquidGlassCard(cornerRadius: 16, tint: .white, tintOpacity: 0.96)
            }
        } else if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Pairs well with")
                    .font(Brand.font(15, weight: .bold))
                    .foregroundStyle(Brand.ink)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 10) {
                        ForEach(items.prefix(14)) { dish in
                            let qty = additionalQuantities[dish.listingId] ?? 0
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .topTrailing) {
                                    AsyncImageBox(urlString: dish.imageUrl, contentMode: .fill, placeholderIcon: "fork.knife", tint: Food.flame)
                                        .frame(width: 112, height: 76)
                                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    VegMarkView(type: dish.foodType, size: 12)
                                        .padding(5)
                                }

                                Text(dish.name)
                                    .font(Brand.font(12, weight: .semibold))
                                    .foregroundStyle(Brand.ink)
                                    .lineLimit(1)

                                HStack {
                                    Text(rupees(dish.price))
                                        .font(Brand.font(12.5, weight: .bold))
                                        .foregroundStyle(Brand.inkSoft)
                                    Spacer(minLength: 4)
                                    if qty == 0 {
                                        Button {
                                            withAnimation(.spring(response: 0.25)) {
                                                additionalQuantities[dish.listingId] = 1
                                            }
                                            UISelectionFeedbackGenerator().selectionChanged()
                                        } label: {
                                            Image(systemName: "plus")
                                                .font(.system(size: 11, weight: .heavy))
                                                .foregroundStyle(Food.ember)
                                                .frame(width: 26, height: 24)
                                                .background(Capsule().fill(Food.peach))
                                        }
                                        .buttonStyle(SpringPressStyle())
                                    } else {
                                        HStack(spacing: 6) {
                                            Button {
                                                let next = qty - 1
                                                withAnimation(.spring(response: 0.25)) {
                                                    if next <= 0 {
                                                        additionalQuantities.removeValue(forKey: dish.listingId)
                                                    } else {
                                                        additionalQuantities[dish.listingId] = next
                                                    }
                                                }
                                            } label: {
                                                Image(systemName: "minus")
                                            }
                                            Text("\(qty)")
                                                .font(Brand.font(11.5, weight: .bold))
                                            Button {
                                                additionalQuantities[dish.listingId] = min(qty + 1, 20)
                                            } label: {
                                                Image(systemName: "plus")
                                            }
                                        }
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(Food.sunset))
                                    }
                                }
                            }
                            .padding(8)
                            .frame(width: 128)
                            .liquidGlassCard(cornerRadius: 15, tint: .white, tintOpacity: 0.96)
                            .smoothScrollCard(axis: .horizontal)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private var bottomActionBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 14) {
                Button {
                    mainQty = max(1, mainQty - 1)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(mainQty > 1 ? Brand.ink : Brand.faint)
                }
                .disabled(mainQty <= 1 || submitting)

                Text("\(mainQty)")
                    .font(Brand.font(15, weight: .heavy))
                    .foregroundStyle(Brand.ink)
                    .frame(minWidth: 18)
                    .contentTransition(.numericText())

                Button {
                    mainQty = min(99, mainQty + 1)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Food.ember)
                }
                .disabled(submitting)
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .liquidGlassCard(cornerRadius: 25, tint: .white, tintOpacity: 0.96)

            Button {
                Task { await addSelectionsToCart() }
            } label: {
                HStack(spacing: 8) {
                    if submitting {
                        ProgressView().tint(.white)
                    } else {
                        Text(selectedVariant.dish.orderable ? "Add · \(selectedVariant.sizeLabel)" : (selectedVariant.dish.restaurantOpen ? "Unavailable" : "Closed"))
                            .font(Brand.font(14.5, weight: .heavy))
                            .lineLimit(1)
                        if extraItemCount > 0 {
                            Text("+\(extraItemCount)")
                                .font(Brand.font(11.5, weight: .heavy))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(.white.opacity(0.22)))
                        }
                        Spacer()
                        Text(rupees(liveTotal))
                            .font(Brand.font(15.5, weight: .heavy))
                            .contentTransition(.numericText())
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    Capsule(style: .continuous)
                        .fill(selectedVariant.dish.orderable ? AnyShapeStyle(Food.sunset) : AnyShapeStyle(Brand.faint))
                )
            }
            .disabled(!selectedVariant.dish.orderable || submitting)
            .buttonStyle(SpringPressStyle(scale: 0.97))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassControl(cornerRadius: 24, tint: .white, tintOpacity: 0.34, shadowOpacity: 0.10)
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private func hydrateMenuIfNeeded() async {
        if let menu {
            preselectComplimentary(from: menu)
            return
        }
        loadingMenu = true
        defer { loadingMenu = false }
        guard let fetched = try? await CatalogService.fetchRestaurantMenu(id: activeGroup.restaurantId) else { return }
        menu = fetched
        let widened = DishGrouping.widenGroup(activeGroup, menu: fetched)
        activeGroup = widened
        if !widened.variants.contains(where: { $0.dish.listingId == selectedListingId }) {
            selectedListingId = widened.variants[0].dish.listingId
        }
        preselectComplimentary(from: fetched)
    }

    private func preselectComplimentary(from loaded: RestaurantMenu) {
        let skus = DishGrouping.complimentaryDishes(in: loaded, excluding: activeGroup.variants)
        for sku in skus where sku.orderable && sku.price <= 0 {
            selectedComplimentaryIds.insert(sku.listingId)
        }
    }

    private func addSelectionsToCart() async {
        guard appState.requireAuth("add items to your cart") else { return }
        guard selectedVariant.dish.orderable else { return }

        submitting = true
        defer { submitting = false }

        var toAdd: [(listingId: Int, delta: Int)] = [(selectedVariant.dish.listingId, mainQty)]
        for compId in selectedComplimentaryIds.sorted() {
            toAdd.append((compId, 1))
        }
        for (extraId, delta) in additionalQuantities.sorted(by: { $0.key < $1.key }) where delta > 0 {
            toAdd.append((extraId, delta))
        }

        for entry in toAdd {
            let current = appState.cart.items.first { $0.shopProductId == entry.listingId }?.quantity ?? 0
            if let err = await appState.setListingQuantity(shopProductId: entry.listingId, quantity: current + entry.delta) {
                appState.showToast(err, isError: true)
                return
            }
        }

        UINotificationFeedbackGenerator().notificationOccurred(.success)
        appState.showToast("Added to cart")
        dismiss()
    }
}
