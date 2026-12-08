import SwiftUI

struct SearchResultsView: View {
    let initial: ProductQuery
    var autofocus: Bool = false

    @State private var query: ProductQuery
    @State private var searchText: String
    @State private var products: [ProductModel] = []
    @State private var facets: Facets? = nil
    @State private var total = 0
    @State private var page = 0
    @State private var hasMore = true
    @State private var loading = false
    @State private var error: String? = nil

    @State private var showSort = false
    @State private var showFilters = false
    @State private var navProductId: Int? = nil
    @State private var searchTask: Task<Void, Never>? = nil
    @State private var recentQueries: [String] = RecentSearchStore.load(key: "vr_recent_grocery_searches")
    @FocusState private var searchFocused: Bool
    private let quickGroceryChips = ["Saffron", "Dry Fruits", "Honey", "Tea", "Milk", "Snacks"]

    init(initial: ProductQuery, autofocus: Bool = false) {
        self.initial = initial
        self.autofocus = autofocus
        _query = State(initialValue: initial)
        _searchText = State(initialValue: initial.q ?? "")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Brand.muted)
                    TextField("", text: $searchText, prompt: Text("Search products, brands and more").foregroundStyle(Brand.muted))
                        .font(Brand.font(14))
                        .foregroundStyle(Brand.ink)
                        .tint(Brand.actionAccent)
                        .focused($searchFocused)
                        .submitLabel(.search)
                        .onChange(of: searchText) { _, val in
                            searchTask?.cancel()
                            let trimmed = val.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !trimmed.isEmpty && trimmed.count < 2 { return }
                            searchTask = Task {
                                try? await Task.sleep(for: .milliseconds(320))
                                guard !Task.isCancelled else { return }
                                query.q = trimmed.isEmpty ? nil : trimmed
                                await reload()
                            }
                        }
                        .onSubmit {
                            searchTask?.cancel()
                            let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !trimmed.isEmpty {
                                recentQueries = RecentSearchStore.add(trimmed, key: "vr_recent_grocery_searches")
                            }
                            query.q = trimmed.isEmpty ? nil : trimmed
                            searchTask = Task { await reload() }
                        }
                    if !searchText.isEmpty {
                        Button {
                            searchTask?.cancel()
                            searchText = ""
                            query.q = nil
                            searchTask = Task { await reload() }
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Brand.faint)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 42)
                .background(RoundedRectangle(cornerRadius: 12).fill(Brand.page))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Brand.surface)

            HStack(spacing: 8) {
                Button { showSort = true } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.arrow.down")
                        Text(query.sort.label)
                    }
                    .font(Brand.font(12.5, weight: .semibold))
                    .foregroundStyle(Brand.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.30, isInteractive: true)
                }

                Button { showFilters = true } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "slider.horizontal.3")
                        Text(query.activeFilterCount > 0 ? "Filters (\(query.activeFilterCount))" : "Filters")
                    }
                    .font(Brand.font(12.5, weight: .semibold))
                    .foregroundStyle(query.hasActiveFilters ? .white : Brand.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(query.hasActiveFilters ? AnyShapeStyle(Brand.buttonGradient) : AnyShapeStyle(Brand.card)))
                    .overlay(Capsule().strokeBorder(query.hasActiveFilters ? .clear : Brand.line))
                }

                Spacer()
                Text("\(total) items")
                    .font(Brand.font(12))
                    .foregroundStyle(Brand.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Brand.page)

            if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                let chips = recentQueries.isEmpty ? quickGroceryChips : recentQueries
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(chips, id: \.self) { term in
                            Button {
                                searchText = term
                                recentQueries = RecentSearchStore.add(term, key: "vr_recent_grocery_searches")
                                query.q = term
                                searchTask?.cancel()
                                searchTask = Task { await reload() }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: recentQueries.isEmpty ? "sparkles" : "clock")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(Brand.violet)
                                    Text(term)
                                        .font(Brand.font(12, weight: .semibold))
                                        .foregroundStyle(Brand.ink)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.30, isInteractive: true)
                            }
                            .buttonStyle(SpringPressStyle())
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)
                }
                .background(Brand.page)
            }

            if loading && products.isEmpty {
                ProductGridSkeleton(count: 6)
            } else if products.isEmpty, let error {
                EmptyStateView(icon: "exclamationmark.triangle", title: error, actionLabel: "Retry") {
                    Task { await reload() }
                }
            } else if products.isEmpty {
                EmptyStateView(
                    icon: "magnifyingglass",
                    title: "No products found",
                    message: query.hasActiveFilters ? "Try clearing your filters." : "Try a different keyword.",
                    actionLabel: query.hasActiveFilters ? "Clear filters" : nil
                ) {
                    query = query.clearedFilters()
                    Task { await reload() }
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(Array(products.enumerated()), id: \.element.id) { idx, p in
                            ProductCardView(product: p, width: nil) { navProductId = p.id }
                                .onAppear {
                                    if idx >= products.count - 4 && hasMore && !loading {
                                        Task { await loadMore() }
                                    }
                                }
                        }
                    }
                    .padding(12)
                    if loading { ProgressView().tint(Brand.violet).padding() }
                }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle(query.heading)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $navProductId) { id in
            ProductDetailView(productId: id)
        }
        .sheet(isPresented: $showSort) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(SortOption.allCases, id: \.self) { opt in
                            let active = query.sort == opt
                            Button {
                                query.sort = opt
                                showSort = false
                                UISelectionFeedbackGenerator().selectionChanged()
                                Task { await reload() }
                            } label: {
                                HStack {
                                    Text(opt.label)
                                        .font(Brand.font(14.5, weight: active ? .bold : .medium))
                                        .foregroundStyle(Brand.ink)
                                    Spacer()
                                    Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18))
                                        .foregroundStyle(active ? Brand.actionAccent : Brand.faint)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .liquidGlassCard(cornerRadius: 16)
                                .overlay {
                                    if active {
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(Brand.actionAccent.opacity(0.45), lineWidth: 1)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
                .background(Brand.page.ignoresSafeArea())
                .navigationTitle("Sort by")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { showSort = false }
                            .foregroundStyle(Brand.muted)
                    }
                }
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showFilters) {
            FilterSheetView(query: query, facets: facets) { updated in
                query = updated
                Task { await reload() }
            }
        }
        .task {
            if autofocus { searchFocused = true }
            if products.isEmpty {
                async let f: Facets? = try? CatalogService.fetchFacets(query: initial)
                await reload()
                facets = await f
            }
        }
    }

    private func reload() async {
        products = []
        page = 0
        hasMore = true
        error = nil
        loading = false
        await loadMore()
    }

    private func loadMore() async {
        guard !loading && hasMore && !Task.isCancelled else { return }
        loading = true
        do {
            let res = try await CatalogService.fetchProducts(query: query, page: page)
            guard !Task.isCancelled else { return }
            products.append(contentsOf: res.content)
            ImagePipeline.shared.prefetch(res.content.prefix(6).map(\.imageUrl))
            total = res.totalElements
            hasMore = !res.last
            page += 1
        } catch {
            if !Task.isCancelled {
                self.error = apiMessage(error)
            }
        }
        loading = false
    }
}

struct FilterSheetView: View {
    @State private var draft: ProductQuery
    @State private var sliderCap: Double
    let facets: Facets?
    let onApply: (ProductQuery) -> Void
    @Environment(\.dismiss) private var dismiss

    private var priceBounds: ClosedRange<Double> {
        let low = max(0, floor((facets?.minPrice ?? 0) / 50) * 50)
        let high = max(low + 500, ceil((facets?.maxPrice ?? 5000) / 100) * 100)
        return low...high
    }

    init(query: ProductQuery, facets: Facets?, onApply: @escaping (ProductQuery) -> Void) {
        _draft = State(initialValue: query)
        let cap = query.maxPrice ?? max(500, ceil((facets?.maxPrice ?? 5000) / 100) * 100)
        _sliderCap = State(initialValue: cap)
        self.facets = facets
        self.onApply = onApply
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    filterSection("Price Budget") {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Maximum price")
                                    .font(Brand.font(13.5, weight: .semibold))
                                    .foregroundStyle(Brand.ink)
                                Spacer()
                                Text(draft.maxPrice == nil ? "Any" : "Up to \(rupees(sliderCap))")
                                    .font(Brand.font(13.5, weight: .bold))
                                    .foregroundStyle(Brand.actionAccent)
                            }
                            LiquidGlassSlider(
                                value: $sliderCap,
                                range: priceBounds,
                                step: 50,
                                accent: Brand.actionAccent
                            ) { editing in
                                if !editing || sliderCap < priceBounds.upperBound {
                                    draft.maxPrice = sliderCap >= priceBounds.upperBound ? nil : sliderCap
                                }
                            }
                            .onChange(of: sliderCap) { _, val in
                                draft.maxPrice = val >= priceBounds.upperBound ? nil : val
                            }
                            HStack {
                                Text(rupees(priceBounds.lowerBound))
                                Spacer()
                                Text(rupees(priceBounds.upperBound))
                            }
                            .font(Brand.font(11))
                            .foregroundStyle(Brand.muted)
                        }
                        .padding(14)
                    }

                    if let brands = facets?.brands, !brands.isEmpty {
                        filterSection("Brand") {
                            VStack(spacing: 0) {
                                ForEach(Array(brands.enumerated()), id: \.element.id) { idx, b in
                                    Button {
                                        draft.brandId = (draft.brandId == b.id) ? nil : b.id
                                    } label: {
                                        HStack {
                                            Text("\(b.name) (\(b.count))")
                                                .font(Brand.font(13.5, weight: .medium))
                                                .foregroundStyle(Brand.ink)
                                            Spacer()
                                            Image(systemName: draft.brandId == b.id ? "checkmark.circle.fill" : "circle")
                                                .foregroundStyle(draft.brandId == b.id ? Brand.actionAccent : Brand.faint)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 12)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    if idx < brands.count - 1 {
                                        Rectangle().fill(Brand.line.opacity(0.65)).frame(height: 0.75).padding(.horizontal, 14)
                                    }
                                }
                            }
                        }
                    }

                    filterSection("Minimum Rating") {
                        HStack(spacing: 8) {
                            ForEach([4.0, 3.0], id: \.self) { r in
                                let on = draft.minRating == r
                                Button {
                                    draft.minRating = on ? nil : r
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 11))
                                            .foregroundStyle(on ? .white : Color(hex: 0xF59E0B))
                                        Text("\(Int(r))★ & above")
                                            .font(Brand.font(13, weight: .semibold))
                                    }
                                    .foregroundStyle(on ? .white : Brand.ink)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(on ? AnyShapeStyle(Brand.buttonGradient) : AnyShapeStyle(Brand.page))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                    }

                    filterSection("Minimum Discount") {
                        HStack(spacing: 8) {
                            ForEach([10, 25, 50], id: \.self) { d in
                                let on = draft.minDiscount == d
                                Button {
                                    draft.minDiscount = on ? nil : d
                                } label: {
                                    Text("\(d)%+ off")
                                        .font(Brand.font(13, weight: .semibold))
                                        .foregroundStyle(on ? .white : Brand.ink)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(on ? AnyShapeStyle(Brand.buttonGradient) : AnyShapeStyle(Brand.page))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                    }
                }
                .padding(16)
                .padding(.bottom, 12)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack(spacing: 10) {
                    Button {
                        draft = draft.clearedFilters()
                        sliderCap = priceBounds.upperBound
                    } label: {
                        Text("Clear")
                            .font(Brand.font(14, weight: .semibold))
                            .foregroundStyle(Brand.ink)
                            .frame(width: 92, height: 50)
                            .liquidGlassControlCapsule(tint: .white, tintOpacity: 0.30, isInteractive: true)
                    }
                    GradientButton(label: "Apply filters") {
                        onApply(draft)
                        dismiss()
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .liquidGlassControl(cornerRadius: 24, tint: .white, tintOpacity: 0.32, shadowOpacity: 0.08)
                .padding(.horizontal, 10)
            }
            .background(Brand.page.ignoresSafeArea())
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(Brand.muted)
                }
            }
        }
    }

    private func filterSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title.uppercased())
                .font(Brand.font(11, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Brand.muted)
                .padding(.horizontal, 4)
            content()
                .liquidGlassCard(cornerRadius: 18)
        }
    }
}

// MARK: - Collection & Shop

enum CollectionTarget: Hashable {
    case banner(BannerModel)
    case section(HomeSectionModel)

    var path: String {
        switch self {
        case .banner(let b): "/api/public/banners/\(b.id)/products"
        case .section(let s): "/api/public/home-sections/\(s.id)/products"
        }
    }

    var title: String {
        switch self {
        case .banner(let b): b.title
        case .section(let s): s.title ?? "Products"
        }
    }

    var initialLayout: String {
        switch self {
        case .banner(let b): b.layout
        case .section: "GRID"
        }
    }
}

extension HomeSectionModel: Hashable {
    static func == (lhs: HomeSectionModel, rhs: HomeSectionModel) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct CollectionView: View {
    let target: CollectionTarget

    @State private var products: [ProductModel] = []
    @State private var layout: String
    @State private var title: String
    @State private var subtitle: String? = nil
    @State private var headerImage: String? = nil
    @State private var page = 0
    @State private var last = false
    @State private var loading = false
    @State private var error: Error? = nil
    @State private var navProductId: Int? = nil

    init(target: CollectionTarget) {
        self.target = target
        _layout = State(initialValue: target.initialLayout)
        _title = State(initialValue: target.title)
    }

    var body: some View {
        Group {
            if products.isEmpty, let error {
                ErrorStateView(error: error, title: "Couldn't load these products") { Task { await load(reset: true) } }
            } else if products.isEmpty && loading {
                ProductGridSkeleton(count: 6)
            } else if products.isEmpty {
                EmptyStateView(icon: "shippingbox", title: "Nothing here right now", message: "These products are sold out or no longer listed.")
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if let headerImage, !headerImage.isEmpty {
                            AsyncImageBox(urlString: headerImage, contentMode: .fill)
                                .frame(height: 170)
                                .clipShape(RoundedRectangle(cornerRadius: Brand.radiusLg))
                                .padding(.horizontal, 14)
                        }
                        if let subtitle, !subtitle.isEmpty {
                            Text(subtitle).font(Brand.font(13)).foregroundStyle(Brand.muted).padding(.horizontal, 16)
                        }
                        gridView
                        if loading { ProgressView().tint(Brand.violet).frame(maxWidth: .infinity).padding() }
                    }
                    .padding(.vertical, 12)
                }
                .refreshable { await load(reset: true) }
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle(title)
        .navigationDestination(item: $navProductId) { id in
            ProductDetailView(productId: id)
        }
        .task {
            if products.isEmpty { await load(reset: true) }
        }
    }

    @ViewBuilder
    private var gridView: some View {
        switch layout {
        case "LIST", "SHOWCASE":
            LazyVStack(spacing: 10) {
                ForEach(Array(products.enumerated()), id: \.element.id) { idx, p in
                    WideProductCardView(product: p) { navProductId = p.id }
                        .onAppear { if idx >= products.count - 4 && !last && !loading { Task { await load() } } }
                }
            }
            .padding(.horizontal, 14)
        case "COMPACT":
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(Array(products.enumerated()), id: \.element.id) { idx, p in
                    MiniProductCardView(product: p) { navProductId = p.id }
                        .onAppear { if idx >= products.count - 4 && !last && !loading { Task { await load() } } }
                }
            }
            .padding(.horizontal, 14)
        default:
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(products.enumerated()), id: \.element.id) { idx, p in
                    ProductCardView(product: p, width: nil) { navProductId = p.id }
                        .onAppear { if idx >= products.count - 4 && !last && !loading { Task { await load() } } }
                }
            }
            .padding(.horizontal, 14)
        }
    }

    private func load(reset: Bool = false) async {
        if loading || (last && !reset) { return }
        if reset { page = 0; last = false }
        loading = true
        error = nil
        do {
            let res = try await CatalogService.fetchCollection(path: target.path, page: page, force: reset)
            if reset { products.removeAll() }
            products.append(contentsOf: res.items)
            ImagePipeline.shared.prefetch(res.items.prefix(6).map(\.imageUrl))
            last = res.last
            if let h = res.header {
                if let t = h["title"] as? String { title = t }
                subtitle = h["subtitle"] as? String
                headerImage = h["imageUrl"] as? String
                if let l = h["layout"] as? String { layout = l }
            }
            page += 1
        } catch {
            self.error = error
        }
        loading = false
    }
}

struct ShopView: View {
    let shop: Shop
    @State private var categories: [CategoryModel] = []
    @State private var selectedCategoryId: Int? = nil
    @State private var products: [ProductModel] = []
    @State private var loading = true
    @State private var navProductId: Int? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    AsyncImageBox(urlString: shop.logoUrl, contentMode: .fill, placeholderIcon: "storefront")
                        .frame(width: 56, height: 56)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(.white.opacity(0.25), lineWidth: 0.8)
                        )
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(shop.name).font(Brand.font(18, weight: .bold)).foregroundStyle(.white)
                            if shop.isOfficial {
                                Image(systemName: "checkmark.seal.fill").foregroundStyle(.white)
                            }
                        }
                        if let tag = shop.tagline, !tag.isEmpty {
                            Text(tag).font(Brand.font(12.5)).foregroundStyle(.white.opacity(0.85))
                        }
                        HStack(spacing: 10) {
                            Label(String(format: "%.1f", shop.rating), systemImage: "star.fill")
                            Text("\(shop.totalSales) sales")
                            if let city = shop.city { Text(city) }
                        }
                        .font(Brand.font(11.5))
                        .foregroundStyle(Color(hex: 0xF2BC5E))
                    }
                    Spacer()
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 20).fill(Brand.heroGradient))
                .padding(.horizontal, 14)

                if !categories.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            filterChip("All", on: selectedCategoryId == nil) {
                                selectedCategoryId = nil
                                Task { await loadProducts() }
                            }
                            ForEach(categories) { c in
                                filterChip(c.name, on: selectedCategoryId == c.id) {
                                    selectedCategoryId = c.id
                                    Task { await loadProducts() }
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }

                if loading {
                    ProductGridSkeleton(count: 4)
                } else if products.isEmpty {
                    EmptyStateView(icon: "bag", title: "No products listed")
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(products) { p in
                            ProductCardView(product: p, width: nil) { navProductId = p.id }
                        }
                    }
                    .padding(.horizontal, 14)
                }
            }
            .padding(.vertical, 12)
        }
        .background(Brand.page.ignoresSafeArea())
        .hideTabBarWhenPushed()
        .navigationTitle(shop.name)
        .navigationDestination(item: $navProductId) { id in
            ProductDetailView(productId: id)
        }
        .task {
            categories = (try? await CatalogService.fetchShopCategories(shopId: shop.id)) ?? []
            await loadProducts()
        }
    }

    private func filterChip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Brand.font(12.5, weight: .semibold))
                .foregroundStyle(on ? .white : Brand.inkSoft)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(on ? AnyShapeStyle(Brand.buttonGradient) : AnyShapeStyle(Brand.card)))
                .overlay(Capsule().strokeBorder(on ? .clear : Brand.line))
        }
        .buttonStyle(.plain)
    }

    private func loadProducts() async {
        loading = true
        let q = ProductQuery(categoryId: selectedCategoryId, shopId: shop.id)
        products = (try? await CatalogService.fetchProducts(query: q, page: 0, size: 40).content) ?? []
        loading = false
    }
}
