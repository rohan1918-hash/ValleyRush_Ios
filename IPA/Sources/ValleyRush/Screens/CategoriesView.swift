import SwiftUI
import UIKit

private enum CategoriesTabMode: String, CaseIterable {
    case aisles = "Aisles"
    case shops = "Shops"
}

struct CategoriesView: View {
    @State private var groups: [CategoryGroup] = []
    @State private var shops: [Shop] = []
    @State private var railProducts: [Int: [ProductModel]] = [:]
    @State private var railsLoading = false

    @State private var loading = true
    @State private var loadingShops = false
    @State private var error: Error? = nil

    @State private var mode: CategoriesTabMode = .aisles
    @State private var selectedGroupId: Int? = nil
    @State private var selectedCategoryId: Int? = nil
    @State private var selectedSort: SortOption = .relevance
    @State private var searchText = ""

    // Full product grid state (for focused aisle / subcategory or live search)
    @State private var gridProducts: [ProductModel] = []
    @State private var gridLoading = false
    @State private var hasMore = true
    @State private var page = 0
    @State private var gridError: String? = nil
    @State private var gridTask: Task<Void, Never>? = nil
    @State private var searchDebounceTask: Task<Void, Never>? = nil

    @State private var navQuery: ProductQuery? = nil
    @State private var navProductId: Int? = nil
    @State private var navShop: Shop? = nil
    @State private var showFullSearch = false

    @Namespace private var glassNS
    @FocusState private var searchFocused: Bool

    private let tileColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    private let productColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    private let quickSorts: [SortOption] = [.relevance, .popularity, .priceAsc, .priceDesc, .rating, .discount]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar
                if loading && groups.isEmpty {
                    CategoriesSkeleton()
                } else if let error, groups.isEmpty {
                    ErrorStateView(error: error, title: "Couldn't load categories") {
                        Task { await loadTree(force: true) }
                    }
                } else if groups.isEmpty {
                    EmptyStateView(icon: "square.grid.2x2", title: "No categories available")
                } else {
                    contentView
                }
            }
            .background(Brand.page.ignoresSafeArea())
            .navigationBarHidden(true)
            .navigationDestination(item: $navQuery) { q in
                SearchResultsView(initial: q, autofocus: false)
            }
            .navigationDestination(item: $navProductId) { id in
                ProductDetailView(productId: id)
            }
            .navigationDestination(item: $navShop) { shop in
                ShopView(shop: shop)
            }
            .navigationDestination(isPresented: $showFullSearch) {
                SearchResultsView(
                    initial: ProductQuery(q: trimmedSearch.isEmpty ? nil : trimmedSearch),
                    autofocus: trimmedSearch.isEmpty
                )
            }
        }
        .task {
            if groups.isEmpty { await loadTree(force: false) }
        }
        .onChange(of: mode) { _, newMode in
            if newMode == .shops {
                Task { await loadShopsIfNeeded() }
            }
        }
        .onChange(of: searchText) { _, newVal in
            let q = newVal.trimmingCharacters(in: .whitespacesAndNewlines)
            searchDebounceTask?.cancel()
            guard mode == .aisles else { return }
            if q.isEmpty {
                if selectedGroupId != nil {
                    scheduleGridReset()
                } else {
                    gridTask?.cancel()
                    gridProducts = []
                    gridError = nil
                }
                return
            }
            searchDebounceTask = Task {
                try? await Task.sleep(for: .milliseconds(260))
                guard !Task.isCancelled else { return }
                await resetGrid()
            }
        }
    }

    private var trimmedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var activeGroup: CategoryGroup? {
        guard let selectedGroupId else { return nil }
        return groups.first(where: { $0.id == selectedGroupId })
    }

    private var filteredCategories: [(group: CategoryGroup, cat: CategoryModel)] {
        let q = trimmedSearch.lowercased()
        guard !q.isEmpty else { return [] }
        var out: [(CategoryGroup, CategoryModel)] = []
        for g in groups {
            let groupMatches = g.group.name.lowercased().contains(q)
            for c in g.children {
                if groupMatches || c.name.lowercased().contains(q) {
                    out.append((g, c))
                }
            }
        }
        return out
    }

    private var filteredShops: [Shop] {
        let q = trimmedSearch.lowercased()
        guard !q.isEmpty else { return shops }
        return shops.filter { s in
            s.name.lowercased().contains(q)
            || (s.tagline?.lowercased().contains(q) ?? false)
            || (s.city?.lowercased().contains(q) ?? false)
        }
    }

    // MARK: - Top Header

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Text("Categories")
                    .font(Brand.font(24, weight: .heavy))
                    .foregroundStyle(Brand.ink)
                Spacer()
                modeSwitcher
            }

            searchField

            if mode == .aisles && trimmedSearch.isEmpty && !groups.isEmpty {
                aislePillBar
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .background(Brand.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Brand.line.opacity(0.65)).frame(height: 0.75)
        }
    }

    private var modeSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(CategoriesTabMode.allCases, id: \.self) { item in
                let selected = mode == item
                Button {
                    haptic(.light)
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        mode = item
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item == .aisles ? "square.grid.2x2.fill" : "storefront.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(item.rawValue)
                            .font(Brand.font(12.5, weight: selected ? .bold : .semibold))
                    }
                    .foregroundStyle(selected ? .white : Brand.inkSoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background {
                        if selected {
                            Capsule()
                                .fill(Brand.buttonGradient)
                                .matchedGeometryEffect(id: "modePill", in: glassNS)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Capsule().fill(Brand.card))
        .overlay(Capsule().strokeBorder(Brand.line, lineWidth: 1))
    }

    private var searchField: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(searchFocused ? Brand.actionAccent : Brand.muted)

            TextField(
                "",
                text: $searchText,
                prompt: Text(mode == .shops ? "Filter local shops..." : "Search products, brands & categories...")
                    .foregroundStyle(Brand.faint)
            )
            .font(Brand.font(14))
            .foregroundStyle(Brand.ink)
            .tint(Brand.actionAccent)
            .submitLabel(.search)
            .autocorrectionDisabled()
            .focused($searchFocused)
            .onSubmit {
                if !trimmedSearch.isEmpty {
                    showFullSearch = true
                }
            }

            if !trimmedSearch.isEmpty {
                Button {
                    haptic(.light)
                    withAnimation(.easeOut(duration: 0.18)) {
                        searchText = ""
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Brand.muted)
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            } else {
                Button {
                    showFullSearch = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(Brand.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Filters and full search")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Brand.card))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(searchFocused ? Brand.actionAccent : Brand.line, lineWidth: searchFocused ? 1.4 : 1)
        )
        .animation(.easeOut(duration: 0.16), value: searchFocused)
    }

    private var aislePillBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    aislePill(id: nil, label: "All", icon: "sparkles")
                    ForEach(groups) { g in
                        aislePill(id: g.id, label: g.group.name, icon: categorySymbol(for: g.group.name))
                            .id(g.id)
                    }
                }
                .padding(.vertical, 2)
            }
            .onChange(of: selectedGroupId) { _, newId in
                if let newId {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
                        proxy.scrollTo(newId, anchor: .center)
                    }
                }
            }
        }
    }

    private func aislePill(id: Int?, label: String, icon: String) -> some View {
        let on = selectedGroupId == id
        return Button {
            selectAisle(groupId: id, categoryId: nil)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                Text(label)
                    .font(Brand.font(12.5, weight: on ? .bold : .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(on ? .white : Brand.inkSoft)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background {
                if on {
                    Capsule()
                        .fill(Brand.buttonGradient)
                        .matchedGeometryEffect(id: "aislePill", in: glassNS)
                } else {
                    Capsule()
                        .fill(Brand.card)
                }
            }
            .overlay(Capsule().strokeBorder(on ? .clear : Brand.line, lineWidth: 1))
        }
        .buttonStyle(SpringPressStyle(scale: 0.96))
    }

    // MARK: - Main Content

    @ViewBuilder
    private var contentView: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                if mode == .shops {
                    shopsSection
                        .padding(.horizontal, 16)
                        .transition(.opacity.combined(with: .move(edge: .trailing)))
                } else if !trimmedSearch.isEmpty {
                    liveSearchSection
                        .transition(.opacity)
                } else if let group = activeGroup {
                    focusedAisleSection(group)
                        .id(group.id)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else {
                    allAislesShowcaseSection
                        .transition(.opacity)
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 100)
            .animation(.spring(response: 0.36, dampingFraction: 0.86), value: mode)
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: selectedGroupId)
        }
        .trackTabBarScroll()
        .softScrollEdge()
        .refreshable {
            if mode == .shops {
                await loadShops()
            } else if selectedGroupId != nil {
                await resetGrid()
            } else {
                await loadTree(force: true)
            }
        }
    }

    // MARK: - All Aisles: Sub-Aisle Chips + Live Product Rails

    private var allAislesShowcaseSection: some View {
        LazyVStack(spacing: 22) {
            ForEach(Array(groups.enumerated()), id: \.element.id) { gIdx, g in
                VStack(alignment: .leading, spacing: 10) {
                    // Section header
                    HStack(alignment: .center, spacing: 9) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Brand.lavenderTile)
                                .frame(width: 30, height: 30)
                            Image(systemName: categorySymbol(for: g.group.name))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Brand.actionAccent)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(g.group.name)
                                .font(Brand.font(16.5, weight: .bold))
                                .foregroundStyle(Brand.ink)
                            if !g.children.isEmpty {
                                Text("\(g.children.count) sub-categories")
                                    .font(Brand.font(11))
                                    .foregroundStyle(Brand.muted)
                            }
                        }
                        Spacer()
                        Button {
                            selectAisle(groupId: g.id, categoryId: nil)
                        } label: {
                            HStack(spacing: 3) {
                                Text("Explore")
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10.5, weight: .bold))
                            }
                            .font(Brand.font(12, weight: .semibold))
                            .foregroundStyle(Brand.actionAccent)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Brand.lavender))
                        }
                        .buttonStyle(SpringPressStyle(scale: 0.96))
                    }
                    .padding(.horizontal, 16)

                    // Subcategory quick-jump chips inside this department
                    if !g.children.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(g.children) { cat in
                                    Button {
                                        selectAisle(groupId: g.id, categoryId: cat.id)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: categorySymbol(for: cat.name))
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundStyle(Brand.actionAccent)
                                            Text(cat.name)
                                                .font(Brand.font(12, weight: .semibold))
                                                .foregroundStyle(Brand.ink)
                                                .lineLimit(1)
                                        }
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 7)
                                        .background(Capsule().fill(Brand.card))
                                        .overlay(Capsule().strokeBorder(Brand.line, lineWidth: 1))
                                    }
                                    .buttonStyle(SpringPressStyle(scale: 0.95))
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }

                    // Live Shoppable Product Rail for this Department
                    let items = railProducts[g.id] ?? []
                    if railsLoading && railProducts[g.id] == nil {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(0..<3, id: \.self) { _ in
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(Brand.card)
                                        .frame(width: 156, height: 226)
                                        .shimmer()
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    } else if !items.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 10) {
                                ForEach(Array(items.enumerated()), id: \.element.id) { idx, product in
                                    ProductCardView(product: product, width: 158) {
                                        navProductId = product.id
                                    }
                                    .staggeredFadeSlide(index: min(gIdx * 2 + idx, 8))
                                }

                                // "See All" end card on rail
                                Button {
                                    selectAisle(groupId: g.id, categoryId: nil)
                                } label: {
                                    VStack(spacing: 10) {
                                        ZStack {
                                            Circle()
                                                .fill(Brand.lavenderTile)
                                                .frame(width: 46, height: 46)
                                            Image(systemName: "arrow.right")
                                                .font(.system(size: 18, weight: .bold))
                                                .foregroundStyle(Brand.actionAccent)
                                        }
                                        Text("View all\n\(g.group.name)")
                                            .font(Brand.font(12.5, weight: .semibold))
                                            .foregroundStyle(Brand.ink)
                                            .multilineTextAlignment(.center)
                                            .lineLimit(2)
                                    }
                                    .padding(12)
                                    .frame(width: 130, height: 246)
                                    .liquidGlassCard(cornerRadius: 16)
                                }
                                .buttonStyle(SpringPressStyle(scale: 0.96))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 2)
                        }
                    } else if !g.children.isEmpty {
                        // Fallback if department currently has 0 products: tidy 3-col category tiles
                        LazyVGrid(columns: tileColumns, spacing: 10) {
                            ForEach(Array(g.children.enumerated()), id: \.element.id) { idx, cat in
                                CategoryTileCard(category: cat, staggerIndex: min(idx, 8)) {
                                    selectAisle(groupId: g.id, categoryId: cat.id)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }

    // MARK: - Focused Aisle: Subcategory Selector + Sort + Full 2-Col Product Grid

    @ViewBuilder
    private func focusedAisleSection(_ group: CategoryGroup) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Interactive horizontal sub-category switcher cards
            if !group.children.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            subAisleChip(
                                id: nil,
                                title: "All",
                                icon: categorySymbol(for: group.group.name),
                                selected: selectedCategoryId == nil
                            ) {
                                selectSubcategory(nil)
                            }
                            ForEach(group.children) { cat in
                                subAisleChip(
                                    id: cat.id,
                                    title: cat.name,
                                    icon: categorySymbol(for: cat.name),
                                    selected: selectedCategoryId == cat.id
                                ) {
                                    selectSubcategory(cat.id)
                                }
                                .id(cat.id)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 2)
                    }
                    .onChange(of: selectedCategoryId) { _, cid in
                        if let cid {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
                                proxy.scrollTo(cid, anchor: .center)
                            }
                        }
                    }
                }
            }

            // Sort pills + count
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(quickSorts, id: \.self) { opt in
                            let on = selectedSort == opt
                            Button {
                                haptic(.light)
                                selectedSort = opt
                                scheduleGridReset()
                            } label: {
                                Text(shortSortLabel(opt))
                                    .font(Brand.font(11.5, weight: on ? .bold : .medium))
                                    .foregroundStyle(on ? Brand.actionAccent : Brand.inkSoft)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(on ? Brand.lavender : Brand.card))
                                    .overlay(
                                        Capsule().strokeBorder(on ? Brand.actionAccent.opacity(0.6) : Brand.line, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(SpringPressStyle(scale: 0.96))
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

            // Full-width 2-Column Infinite-Scroll Product Grid
            productGridView
                .padding(.horizontal, 12)
        }
    }

    private func subAisleChip(
        id: Int?,
        title: String,
        icon: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(selected ? Brand.actionAccent.opacity(0.14) : Brand.lavenderTile)
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Brand.actionAccent)
                }
                Text(title)
                    .font(Brand.font(11, weight: selected ? .bold : .medium))
                    .foregroundStyle(selected ? Brand.ink : Brand.inkSoft)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(height: 28, alignment: .top)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 9)
            .frame(width: 82)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Brand.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(selected ? Brand.actionAccent : Brand.line, lineWidth: selected ? 1.6 : 0.9)
            )
        }
        .buttonStyle(SpringPressStyle(scale: 0.95))
    }

    // MARK: - Live Dual Search Section (Matching Categories + Matching Products)

    private var liveSearchSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !filteredCategories.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(filteredCategories, id: \.cat.id) { pair in
                            Button {
                                searchText = ""
                                selectAisle(groupId: pair.group.id, categoryId: pair.cat.id)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: categorySymbol(for: pair.cat.name))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Brand.actionAccent)
                                    Text(pair.cat.name)
                                        .font(Brand.font(12, weight: .semibold))
                                        .foregroundStyle(Brand.ink)
                                    Image(systemName: "arrow.up.forward")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(Brand.muted)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(Brand.card))
                                .overlay(Capsule().strokeBorder(Brand.line, lineWidth: 1))
                            }
                            .buttonStyle(SpringPressStyle(scale: 0.96))
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

            HStack {
                Text("Products for \"\(trimmedSearch)\"")
                    .font(Brand.font(15, weight: .bold))
                    .foregroundStyle(Brand.ink)
                Spacer()
                Button("All filters") {
                    showFullSearch = true
                }
                .font(Brand.font(12.5, weight: .semibold))
                .foregroundStyle(Brand.actionAccent)
            }
            .padding(.horizontal, 16)

            productGridView
                .padding(.horizontal, 12)
        }
    }

    // MARK: - Shared Full-Width 2-Col Product Grid

    @ViewBuilder
    private var productGridView: some View {
        if gridProducts.isEmpty && gridLoading {
            LazyVGrid(columns: productColumns, spacing: 10) {
                ForEach(0..<6, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Brand.card)
                        .frame(height: 246)
                        .shimmer()
                }
            }
        } else if gridProducts.isEmpty, let gridError {
            EmptyStateView(icon: "exclamationmark.triangle", title: gridError, actionLabel: "Retry") {
                scheduleGridReset()
            }
            .padding(.top, 20)
        } else if gridProducts.isEmpty {
            EmptyStateView(
                icon: "shippingbox",
                title: "No products found",
                message: trimmedSearch.isEmpty
                    ? "New items are added daily. Check back soon."
                    : "Try a different keyword or browse another aisle."
            )
            .padding(.top, 20)
        } else {
            LazyVGrid(columns: productColumns, spacing: 10) {
                ForEach(Array(gridProducts.enumerated()), id: \.element.id) { idx, p in
                    ProductCardView(product: p, width: nil) {
                        navProductId = p.id
                    }
                    .onAppear {
                        if idx >= gridProducts.count - 4 && hasMore && !gridLoading {
                            Task { await loadMoreGridProducts() }
                        }
                    }
                }
            }

            if gridLoading {
                ProgressView()
                    .tint(Brand.violet)
                    .padding(.vertical, 16)
            }
        }
    }

    // MARK: - Local Shops List

    private var shopsSection: some View {
        LazyVStack(spacing: 10) {
            if loadingShops && shops.isEmpty {
                ForEach(0..<4, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Brand.card)
                        .frame(height: 78)
                        .shimmer()
                }
            } else if shops.isEmpty {
                EmptyStateView(icon: "storefront", title: "No local shops right now")
                    .padding(.top, 20)
            } else if filteredShops.isEmpty {
                EmptyStateView(icon: "storefront", title: "No shops match \"\(trimmedSearch)\"")
                    .padding(.top, 20)
            } else {
                ForEach(filteredShops) { shop in
                    Button {
                        haptic(.light)
                        navShop = shop
                    } label: {
                        HStack(spacing: 13) {
                            AsyncImageBox(urlString: shop.logoUrl, contentMode: .fill, placeholderIcon: "storefront")
                                .frame(width: 52, height: 52)
                                .background(Brand.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                        .strokeBorder(Brand.line.opacity(0.8), lineWidth: 0.8)
                                )

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 5) {
                                    Text(shop.name)
                                        .font(Brand.font(14.5, weight: .bold))
                                        .foregroundStyle(Brand.ink)
                                        .lineLimit(1)
                                    if shop.isOfficial {
                                        Image(systemName: "checkmark.seal.fill")
                                            .font(.system(size: 12))
                                            .foregroundStyle(Brand.violet)
                                    }
                                }
                                if let tag = shop.tagline, !tag.isEmpty {
                                    Text(tag)
                                        .font(Brand.font(12))
                                        .foregroundStyle(Brand.muted)
                                        .lineLimit(1)
                                }
                                HStack(spacing: 8) {
                                    HStack(spacing: 3) {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 10))
                                            .foregroundStyle(Brand.actionAccent)
                                        Text(String(format: "%.1f", shop.rating))
                                            .font(Brand.font(11.5, weight: .semibold))
                                            .foregroundStyle(Brand.inkSoft)
                                    }
                                    if let city = shop.city, !city.isEmpty {
                                        Text("· \(city)")
                                            .font(Brand.font(11.5))
                                            .foregroundStyle(Brand.muted)
                                            .lineLimit(1)
                                    }
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Brand.faint)
                        }
                        .padding(13)
                        .liquidGlassCard(cornerRadius: 18)
                    }
                    .buttonStyle(SpringPressStyle(scale: 0.98))
                }
            }
        }
    }

    // MARK: - Selection & Data Loading

    private func selectAisle(groupId: Int?, categoryId: Int?) {
        haptic(.light)
        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
            selectedGroupId = groupId
            selectedCategoryId = categoryId
        }
        if groupId != nil || !trimmedSearch.isEmpty {
            scheduleGridReset()
        } else {
            gridTask?.cancel()
            gridProducts = []
            gridError = nil
        }
    }

    private func selectSubcategory(_ categoryId: Int?) {
        haptic(.light)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
            selectedCategoryId = categoryId
        }
        scheduleGridReset()
    }

    private func shortSortLabel(_ opt: SortOption) -> String {
        switch opt {
        case .relevance: "Featured"
        case .popularity: "Popular"
        case .priceAsc: "Price ↑"
        case .priceDesc: "Price ↓"
        case .rating: "Top Rated"
        case .discount: "Deals"
        case .newest: "Newest"
        }
    }

    private func loadTree(force: Bool) async {
        loading = true
        error = nil
        do {
            groups = try await CatalogService.fetchCategoryTree(force: force)
            loading = false
            await loadDepartmentRails()
        } catch {
            self.error = error
            loading = false
        }
    }

    private func loadDepartmentRails() async {
        guard !groups.isEmpty else { return }
        railsLoading = true
        defer { railsLoading = false }

        await withTaskGroup(of: (Int, [ProductModel]).self) { taskGroup in
            for g in groups {
                taskGroup.addTask {
                    let q = ProductQuery(departmentId: g.id, sort: .popularity)
                    let res = try? await CatalogService.fetchProducts(query: q, page: 0, size: 10)
                    return (g.id, res?.content ?? [])
                }
            }
            for await (gid, items) in taskGroup {
                railProducts[gid] = items
                ImagePipeline.shared.prefetch(items.prefix(4).map(\.imageUrl))
            }
        }
    }

    private func loadShopsIfNeeded() async {
        if shops.isEmpty && !loadingShops {
            await loadShops()
        }
    }

    private func loadShops() async {
        loadingShops = true
        shops = (try? await CatalogService.fetchShops()) ?? []
        loadingShops = false
    }

    private func scheduleGridReset() {
        gridTask?.cancel()
        gridTask = Task { await resetGrid() }
    }

    private func resetGrid() async {
        gridProducts = []
        page = 0
        hasMore = true
        gridError = nil
        gridLoading = false
        await loadMoreGridProducts()
    }

    private func loadMoreGridProducts() async {
        guard !gridLoading && hasMore && !groups.isEmpty && !Task.isCancelled else { return }
        let qText = trimmedSearch.isEmpty ? nil : trimmedSearch
        guard selectedGroupId != nil || qText != nil else { return }

        gridLoading = true
        let q = ProductQuery(
            q: qText,
            categoryId: qText == nil ? selectedCategoryId : nil,
            departmentId: qText == nil && selectedCategoryId == nil ? selectedGroupId : nil,
            sort: selectedSort
        )
        do {
            let res = try await CatalogService.fetchProducts(query: q, page: page)
            guard !Task.isCancelled else { return }
            gridProducts.append(contentsOf: res.content)
            ImagePipeline.shared.prefetch(res.content.prefix(6).map(\.imageUrl))
            hasMore = !res.last
            page += 1
        } catch {
            if !Task.isCancelled {
                gridError = apiMessage(error)
            }
        }
        gridLoading = false
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

// MARK: - Subtle Stagger Modifiers & Fallback Category Tile

private struct StaggeredFadeSlideModifier: ViewModifier {
    let index: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 8)
            .onAppear {
                guard !shown else { return }
                withAnimation(.spring(response: 0.38, dampingFraction: 0.85).delay(Double(index) * 0.02)) {
                    shown = true
                }
            }
    }
}

private extension View {
    func staggeredFadeSlide(index: Int) -> some View {
        modifier(StaggeredFadeSlideModifier(index: index))
    }
}

private struct CategoryTileCard: View {
    let category: CategoryModel
    let staggerIndex: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Brand.lavenderTile)
                        .frame(width: 46, height: 46)
                    CategoryGlyph(category: category, size: 21)
                }

                Text(category.name)
                    .font(Brand.font(11.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(height: 32, alignment: .center)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
            .padding(.vertical, 11)
            .liquidGlassCard(cornerRadius: 18)
        }
        .buttonStyle(SpringPressStyle(scale: 0.95))
        .staggeredFadeSlide(index: staggerIndex)
    }
}
