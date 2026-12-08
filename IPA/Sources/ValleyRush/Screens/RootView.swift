import SwiftUI
import UIKit

struct RootView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                if let cfg = appState.appConfig, cfg.maintenance {
                    GateOverlayView(
                        icon: "wrench.and.screwdriver.fill",
                        title: "We'll be right back",
                        message: cfg.maintenanceMessage.isEmpty
                            ? "Valley Rush is undergoing scheduled maintenance."
                            : cfg.maintenanceMessage,
                        actionLabel: "Try again"
                    ) {
                        Task { await appState.loadAppConfig() }
                    }
                } else if let cfg = appState.appConfig, cfg.mustUpdate {
                    GateOverlayView(
                        icon: "arrow.down.app.fill",
                        title: "Update required",
                        message: "This version of Valley Rush is no longer supported. Update to keep shopping — it only takes a minute.",
                        actionLabel: "Update now",
                        action: cfg.storeUrl.isEmpty ? nil : {
                            if let url = URL(string: cfg.storeUrl) {
                                UIApplication.shared.open(url)
                            }
                        }
                    )
                } else {
                    switch appState.route {
                    case .splash:
                        SplashView()
                    case .onboarding:
                        OnboardingView()
                    case .login:
                        NavigationStack {
                            LoginView()
                        }
                    case .home:
                        AreaGateContainer {
                            MainTabShell()
                        }
                    }
                }
            }

            if let toast = appState.toastMessage {
                ToastOverlayView(
                    chrome: appState.tabBarChrome,
                    message: toast,
                    isError: appState.toastIsError
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.35), value: appState.toastMessage)
        .sheet(item: Binding(
            get: { appState.authPromptAction.map { IdentifiableString(value: $0) } },
            set: { if $0 == nil { appState.authPromptAction = nil } }
        )) { item in
            AuthRequiredSheet(actionText: item.value) {
                appState.route = .login
            }
        }
        .task {
            if appState.route == .splash {
                await appState.bootstrap()
            }
        }
    }
}

struct IdentifiableString: Identifiable {
    let value: String
    var id: String { value }
}

private struct ToastOverlayView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var chrome: TabBarChromeState
    let message: String
    let isError: Bool

    private var bottomPadding: CGFloat {
        guard appState.route == .home else { return 24 }
        if appState.selectedTab == 2 && !appState.cart.items.isEmpty && chrome.allowed {
            return chrome.isVisible ? 302 : 228
        }
        return chrome.isVisible ? 88 : 24
    }

    var body: some View {
        ToastBanner(message: message, isError: isError)
            .padding(.bottom, bottomPadding)
            .animation(reduceMotion ? nil : .interpolatingSpring(mass: 0.78, stiffness: 440, damping: 34), value: bottomPadding)
    }
}

struct ToastBanner: View {
    let message: String
    let isError: Bool

    var body: some View {
        HStack(spacing: 10) {
            if isError {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0xFCA5A5))
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: 0xF2BC5E))
            }
            Text(message)
                .font(Brand.font(13, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(3)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            Capsule()
                .fill(Color(hex: 0x12141B).opacity(0.92))
                .overlay(
                    Capsule().strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.28), Color(hex: 0xF2BC5E).opacity(0.32), .white.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.85
                    )
                )
        )
        .shadow(color: .black.opacity(0.28), radius: 14, x: 0, y: 6)
        .padding(.horizontal, 20)
    }
}

// MARK: - Splash

struct SplashView: View {
    @State private var logoVisible = false
    @State private var wordmarkVisible = false
    @State private var taglineVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Brand.heroGradient.ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer(minLength: 0)
                if let img = BundleImage.load("vr_mark_white") {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 100)
                        .scaleEffect(logoVisible ? 1 : 0.88)
                        .opacity(logoVisible ? 1 : 0)
                        .blur(radius: logoVisible ? 0 : 5)
                        .shadow(color: Brand.actionAccent.opacity(logoVisible ? 0.24 : 0), radius: 18, y: 3)
                        .animation(reduceMotion ? nil : .spring(response: 0.60, dampingFraction: 0.80), value: logoVisible)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 76, weight: .medium))
                        .foregroundStyle(.white)
                        .scaleEffect(logoVisible ? 1 : 0.88)
                        .opacity(logoVisible ? 1 : 0)
                        .animation(reduceMotion ? nil : .spring(response: 0.60, dampingFraction: 0.80), value: logoVisible)
                        .accessibilityHidden(true)
                }

                SplashWordmarkReveal(isVisible: wordmarkVisible, reduceMotion: reduceMotion)
                    .padding(.top, 2)

                Text("Across the valley in minutes")
                    .font(Brand.font(13.5, weight: .medium))
                    .tracking(0.15)
                    .foregroundStyle(.white.opacity(0.78))
                    .opacity(taglineVisible ? 1 : 0)
                    .offset(y: taglineVisible ? 0 : 7)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.28), value: taglineVisible)
                    .accessibilityAddTraits(.isStaticText)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .onAppear {
                if reduceMotion {
                    logoVisible = true
                    wordmarkVisible = true
                    taglineVisible = true
                } else {
                    logoVisible = true
                    wordmarkVisible = true
                    withAnimation(.easeOut(duration: 0.28).delay(0.54)) {
                        taglineVisible = true
                    }
                }
            }
        }
    }
}

private struct SplashWordmarkReveal: View {
    let isVisible: Bool
    let reduceMotion: Bool

    var body: some View {
        HStack(spacing: 8) {
            word("Valley", color: .white, delay: 0)
            word("Rush", color: Color(hex: 0xF2BC5E), delay: 0.26)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Valley Rush")
    }

    private func word(_ value: String, color: Color, delay: Double) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(value.enumerated()), id: \.offset) { index, character in
                Text(String(character))
                    .font(Brand.font(34, weight: .heavy))
                    .foregroundStyle(color)
                    .opacity(isVisible ? 1 : 0)
                    .offset(y: isVisible ? 0 : 9)
                    .blur(radius: isVisible ? 0 : 3)
                    .animation(
                        reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.86)
                            .delay(delay + Double(index) * 0.04),
                        value: isVisible
                    )
            }
        }
    }
}

// MARK: - Area Gate

struct AreaGateContainer<Content: View>: View {
    @EnvironmentObject private var appState: AppState
    @ViewBuilder let content: () -> Content

    var body: some View {
        if appState.checkingArea && appState.areaAccess.isOpen {
            content()
        } else if appState.areaAccess.isOpen {
            content()
        } else {
            NotServiceableView(access: appState.areaAccess)
        }
    }
}

struct NotServiceableView: View {
    @EnvironmentObject private var appState: AppState
    let access: AreaAccess
    @State private var showAddresses = false
    @State private var showProfile = false

    var body: some View {
        let noLocation = access.status == .noLocation
        let desc = appState.serviceArea?.description ?? "our delivery zone"
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Button { showAddresses = true } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(Brand.violet)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Delivering to")
                                    .font(Brand.font(11.5))
                                    .foregroundStyle(Brand.muted)
                                HStack(spacing: 4) {
                                    Text(access.place ?? (noLocation ? "Location not set" : "Your current location"))
                                        .font(Brand.font(15, weight: .bold))
                                        .foregroundStyle(Brand.ink)
                                        .lineLimit(1)
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(Brand.ink)
                                }
                            }
                        }
                    }
                    Spacer()
                    Button { showProfile = true } label: {
                        Image(systemName: "person.circle")
                            .font(.system(size: 26))
                            .foregroundStyle(Brand.ink)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                Spacer()

                ZStack {
                    Circle().fill(Brand.lavenderTile).frame(width: 150, height: 150)
                    Image(systemName: noLocation ? "location.magnifyingglass" : "storefront")
                        .font(.system(size: 64))
                        .foregroundStyle(Brand.violet)
                }
                .liquidGlassCard(cornerRadius: 75, tint: Brand.lavender, tintOpacity: 0.45)
                .padding(.bottom, 26)

                Text(noLocation ? "Where should we deliver?" : "Sorry, we're not here yet!")
                    .font(Brand.font(22, weight: .heavy))
                    .foregroundStyle(Brand.ink)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)

                Text(
                    noLocation
                        ? "Allow location access, or choose a delivery address, so we can show shops near you."
                        : "We deliver only \(desc). Your location is about \(ServiceArea.formatKm(access.distanceKm ?? 0)) km away. We're working to reach more areas soon."
                )
                .font(Brand.font(14.5))
                .foregroundStyle(Brand.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
                .padding(.top, 10)

                Spacer()

                VStack(spacing: 10) {
                    if noLocation {
                        GradientButton(label: "Allow location access") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                            Task { await appState.recheckAreaAccess() }
                        }
                        Button("Enter a delivery address") { showAddresses = true }
                            .font(Brand.font(14, weight: .semibold))
                            .foregroundStyle(Brand.violet)
                    } else {
                        GradientButton(label: "Change location") { showAddresses = true }
                        Button("Try again") { Task { await appState.recheckAreaAccess() } }
                            .font(Brand.font(14, weight: .semibold))
                            .foregroundStyle(Brand.violet)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .background(Brand.surface.ignoresSafeArea())
            .navigationDestination(isPresented: $showAddresses) {
                AddressListView(selectable: false)
            }
            .navigationDestination(isPresented: $showProfile) {
                ProfileView(embedded: true)
            }
        }
    }
}

// MARK: - Main Tab Shell with Interactive Liquid Glass Sliding Navbar

struct MainTabShell: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tabScreenLoading: TabScreenLoadingKind?

    var body: some View {
        let isFood = appState.appMode == .food

        ZStack(alignment: .bottom) {
            Group {
                switch appState.selectedTab {
                case 0:
                    if isFood { FoodHomeView() } else { GroceryHomeView() }
                case 1:
                    if isFood { FoodSearchView() } else { CategoriesView() }
                case 2:
                    CartView()
                default:
                    ProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(tabScreenLoading == nil)
            .accessibilityHidden(tabScreenLoading != nil)

            if let tabScreenLoading {
                FullScreenTabLoadingView(kind: tabScreenLoading)
                    .transition(.opacity)
                    .zIndex(1)
            }

            FloatingTabBarOverlay(chrome: appState.tabBarChrome, isFood: isFood)
                .zIndex(2)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .onPreferenceChange(TabScreenLoadingPreferenceKey.self) { kind in
            guard kind != tabScreenLoading else { return }
            if reduceMotion {
                tabScreenLoading = kind
            } else {
                withAnimation(.easeInOut(duration: 0.18)) {
                    tabScreenLoading = kind
                }
            }
        }
        .onPreferenceChange(MainTabBarVisibilityKey.self) { visible in
            if appState.tabBarChrome.allowed != visible {
                appState.tabBarChrome.allowed = visible
                if visible {
                    appState.tabBarChrome.show()
                }
            }
        }
        .onChange(of: appState.selectedTab) { _, _ in
            appState.tabBarChrome.show()
        }
        .onChange(of: appState.appMode) { _, _ in
            appState.tabBarChrome.show()
        }
        .sheet(item: $appState.presentedDeepLink) { link in
            DeepLinkSheetView(destination: link)
                .environmentObject(appState)
                .environmentObject(appState.wishlistStore)
        }
    }
}

private struct DeepLinkSheetView: View {
    let destination: DeepLinkDestination
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch destination {
                case .product(let id):
                    ProductDetailView(productId: id)
                case .restaurant(let id, let listingId):
                    RestaurantView(restaurantId: id, initialListingId: listingId)
                case .order(let id):
                    OrderDetailView(orderId: id)
                case .ordersList:
                    OrdersListView()
                case .notifications:
                    NotificationsView()
                case .cart, .tab, .paymentReturn:
                    EmptyView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Brand.actionAccent)
                }
            }
        }
    }
}

private struct FloatingTabBarOverlay: View {
    @ObservedObject var chrome: TabBarChromeState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isFood: Bool

    var body: some View {
        LiquidGlassTabBar(isFood: isFood)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .offset(y: chrome.isVisible ? 0 : 112)
            .opacity(chrome.isVisible ? 1.0 : 0.0)
            .allowsHitTesting(chrome.isVisible)
            .animation(
                reduceMotion ? nil : .interpolatingSpring(mass: 0.78, stiffness: 440, damping: 34),
                value: chrome.isVisible
            )
    }
}

/// Floating Liquid Glass tab bar with a drag-to-select sliding capsule.
struct LiquidGlassTabBar: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var dragOffsetX: CGFloat? = nil
    @State private var hoveredIndex: Int? = nil
    @State private var isPressing: Bool = false
    @State private var isDragging: Bool = false
    @State private var selectionFeedback: UISelectionFeedbackGenerator? = nil
    let isFood: Bool

    private let barHeight: CGFloat = 64
    private let horizontalInset: CGFloat = 8

    var body: some View {
        let accent = isFood ? Food.ember : Brand.action

        GeometryReader { geo in
            let innerWidth = max(geo.size.width - horizontalInset * 2, 1)
            let tabWidth = innerWidth / 4
            let maxOffset = max(innerWidth - tabWidth, 0)
            let clampedSelected = min(max(appState.selectedTab, 0), 3)
            let restingOffset = CGFloat(clampedSelected) * tabWidth
            let currentOffset = dragOffsetX ?? restingOffset
            let activeIndex = hoveredIndex ?? clampedSelected
            let elevated = isPressing || isDragging

            barContainer(
                accent: accent,
                tabWidth: tabWidth,
                currentOffset: currentOffset,
                activeIndex: activeIndex,
                elevated: elevated
            )
            .frame(height: barHeight)
            .contentShape(Capsule(style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        if !isPressing {
                            let generator = UISelectionFeedbackGenerator()
                            generator.prepare()
                            selectionFeedback = generator
                            if reduceMotion {
                                isPressing = true
                            } else {
                                withAnimation(.spring(response: 0.16, dampingFraction: 0.78)) {
                                    isPressing = true
                                }
                            }
                        }

                        if !isDragging && abs(value.translation.width) >= 4 {
                            isDragging = true
                        }

                        let targetIndex = indexForLocationX(value.location.x, tabWidth: tabWidth)
                        if hoveredIndex != targetIndex {
                            if isDragging {
                                selectionFeedback?.selectionChanged()
                            }
                            hoveredIndex = targetIndex
                        }

                        if isDragging {
                            let rawX = (value.location.x - horizontalInset) - tabWidth / 2
                            let bounded = rubberBand(rawX, maxVal: maxOffset)
                            // Track the finger directly; spring only after release to avoid drag lag.
                            dragOffsetX = bounded
                        }
                    }
                    .onEnded { value in
                        let target = indexForLocationX(value.location.x, tabWidth: tabWidth)
                        let didChange = target != appState.selectedTab
                        let wasDragging = isDragging

                        if reduceMotion {
                            isPressing = false
                            isDragging = false
                            dragOffsetX = nil
                            hoveredIndex = nil
                            appState.selectedTab = target
                        } else {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                                isPressing = false
                                isDragging = false
                                dragOffsetX = nil
                                hoveredIndex = nil
                                appState.selectedTab = target
                            }
                        }

                        if didChange && !wasDragging {
                            selectionFeedback?.selectionChanged()
                        }
                        selectionFeedback = nil
                        appState.showTabBar()
                        appState.resetTabBarScrollAnchor()
                        appState.refreshCatalogIfNeeded()
                    }
            )
        }
        .frame(height: barHeight)
    }

    @ViewBuilder
    private func barContainer(
        accent: Color,
        tabWidth: CGFloat,
        currentOffset: CGFloat,
        activeIndex: Int,
        elevated: Bool
    ) -> some View {
        let isDark = colorScheme == .dark
        let pillTopRim = isDark ? Color.white.opacity(elevated ? 0.56 : 0.34) : Color.white.opacity(0.98)
        let barEdgeRim = isDark
            ? Color.white.opacity(0.16)
            : Color.white.opacity(0.85)
        let lensTint: Color = isFood
            ? (isDark ? Food.flame : Food.flame.opacity(0.75))
            : (isDark ? Brand.actionAccent : Color(hex: 0x14171F))

        ZStack(alignment: .leading) {
            slidingGlassLens(
                width: tabWidth,
                isDark: isDark,
                elevated: elevated,
                accent: accent,
                lensTint: lensTint,
                topRim: pillTopRim
            )
            .offset(x: horizontalInset + currentOffset)

            tabLabelsRow(activeIndex: activeIndex, accent: accent)
                .padding(.horizontal, horizontalInset)
        }
        .frame(height: barHeight)
        .liquidGlassControlCapsule(
            tint: .white,
            tintOpacity: isDark ? 0.34 : 0.22,
            strokeColor: barEdgeRim,
            shadowColor: (isFood ? Food.flame : Color(hex: 0x111317)).opacity(0.12),
            isInteractive: true
        )
    }

    @ViewBuilder
    private func slidingGlassLens(
        width: CGFloat,
        isDark: Bool,
        elevated: Bool,
        accent: Color,
        lensTint: Color,
        topRim: Color
    ) -> some View {
        let rim = LinearGradient(
            colors: [topRim, accent.opacity(elevated ? 0.48 : 0.24)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        let baseShape = Capsule(style: .continuous)

        Group {
            if #available(iOS 26.0, *) {
                let glass: Glass = isDragging
                    ? .clear.tint(lensTint.opacity(isDark ? 0.20 : 0.14)).interactive()
                    : .regular.tint(lensTint.opacity(isDark ? 0.24 : 0.12)).interactive()
                GlassEffectContainer(spacing: 4) {
                    baseShape
                        .fill(Color.clear)
                        .frame(width: width, height: 48)
                        .glassEffect(glass, in: Capsule())
                        .overlay {
                            baseShape.strokeBorder(rim, lineWidth: elevated ? 1.15 : 0.85)
                        }
                }
            } else {
                baseShape
                    .fill(.ultraThinMaterial)
                    .overlay {
                        baseShape.fill(lensTint.opacity(isDark ? (elevated ? 0.28 : 0.22) : (elevated ? 0.14 : 0.10)))
                    }
                    .overlay {
                        baseShape.strokeBorder(rim, lineWidth: 0.95)
                    }
                    .frame(width: width, height: 48)
            }
        }
        .scaleEffect(
            x: isDragging ? 1.07 : (isPressing ? 1.03 : 1.0),
            y: isDragging ? 1.06 : (isPressing ? 1.03 : 1.0)
        )
        .shadow(
            color: (isDark ? Color.black : accent).opacity(elevated ? 0.26 : 0.10),
            radius: elevated ? 10 : 5,
            y: 3
        )
    }

    private func tabLabelsRow(activeIndex: Int, accent: Color) -> some View {
        HStack(spacing: 0) {
            tabLabel(
                index: 0,
                title: isFood ? "Food" : "Home",
                icon: isFood ? "fork.knife" : "house",
                activeIcon: isFood ? "fork.knife" : "house.fill",
                accent: accent,
                activeIndex: activeIndex
            )
            tabLabel(
                index: 1,
                title: isFood ? "Search" : "Categories",
                icon: isFood ? "magnifyingglass" : "square.grid.2x2",
                activeIcon: isFood ? "magnifyingglass" : "square.grid.2x2.fill",
                accent: accent,
                activeIndex: activeIndex
            )
            tabLabel(
                index: 2,
                title: "Cart",
                icon: "cart",
                activeIcon: "cart.fill",
                accent: accent,
                activeIndex: activeIndex,
                badge: appState.cartCount
            )
            tabLabel(
                index: 3,
                title: "Profile",
                icon: "person",
                activeIcon: "person.fill",
                accent: accent,
                activeIndex: activeIndex
            )
        }
    }

    private func tabLabel(
        index: Int,
        title: String,
        icon: String,
        activeIcon: String,
        accent: Color,
        activeIndex: Int,
        badge: Int = 0
    ) -> some View {
        let selected = activeIndex == index
        let selectedColor: Color = isFood ? Food.ember : (colorScheme == .dark ? Brand.actionAccent : Color(hex: 0x14171F))
        let unselectedColor: Color = Brand.inkSoft
        return VStack(spacing: 3) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: selected ? activeIcon : icon)
                    .font(.system(size: 18, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? selectedColor : unselectedColor)
                    .scaleEffect(selected && isDragging ? 1.08 : 1.0)
                    .symbolEffect(.bounce, value: appState.selectedTab == index && !reduceMotion)
                if badge > 0 {
                    Text(badge > 9 ? "9+" : "\(badge)")
                        .font(Brand.font(9.5, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(accent))
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.62), value: badge)
                        .offset(x: 11, y: -6)
                }
            }
            Text(title)
                .font(Brand.font(10.5, weight: selected ? .bold : .semibold))
                .foregroundStyle(selected ? selectedColor : unselectedColor)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(badge > 0 ? "\(title), \(badge) in cart" : title)
        .accessibilityAddTraits(appState.selectedTab == index ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction {
            if reduceMotion {
                appState.selectedTab = index
            } else {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                    appState.selectedTab = index
                }
            }
            appState.showTabBar()
            appState.resetTabBarScrollAnchor()
            appState.refreshCatalogIfNeeded()
        }
    }

    private func rubberBand(_ value: CGFloat, maxVal: CGFloat) -> CGFloat {
        if value < 0 { return value * 0.22 }
        if value > maxVal { return maxVal + (value - maxVal) * 0.22 }
        return value
    }

    private func indexForLocationX(_ x: CGFloat, tabWidth: CGFloat) -> Int {
        let local = x - horizontalInset
        let raw = Int(floor(local / max(tabWidth, 1)))
        return min(max(raw, 0), 3)
    }
}
