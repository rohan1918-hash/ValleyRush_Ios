import Foundation

struct BannerModel: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let title: String
    let subtitle: String?
    let imageUrl: String?
    let bgColorHex: String?
    let targetType: String
    let layout: String

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, imageUrl, bgColorHex, targetType, layout
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle)
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
        bgColorHex = try c.decodeIfPresent(String.self, forKey: .bgColorHex)
        targetType = try c.decodeIfPresent(String.self, forKey: .targetType) ?? "DEALS"
        layout = try c.decodeIfPresent(String.self, forKey: .layout) ?? "GRID"
    }
}

struct CategoryModel: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let emoji: String?
    let colorHex: String?
    let imageUrl: String?

    init(id: Int, name: String, emoji: String? = nil, colorHex: String? = nil, imageUrl: String? = nil) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.colorHex = colorHex
        self.imageUrl = imageUrl
    }
}

struct CategoryGroup: Identifiable, Sendable {
    let group: CategoryModel
    let children: [CategoryModel]
    var id: Int { group.id }
}

struct ProductModel: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let slug: String?
    let imageUrl: String?
    let brandName: String?
    let categoryName: String?
    let mrp: Double
    let sellingPrice: Double
    let discountPercent: Int
    let deliveryDays: Int
    let shopName: String?
    let shopId: Int?
    let ratingAvg: Double
    let reviewCount: Int

    enum CodingKeys: String, CodingKey {
        case id, name, slug, imageUrl, brandName, categoryName
        case mrp, sellingPrice, discountPercent, deliveryDays
        case shopName, shopId, ratingAvg, reviewCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        slug = try c.decodeIfPresent(String.self, forKey: .slug)
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
        brandName = try c.decodeIfPresent(String.self, forKey: .brandName)
        categoryName = try c.decodeIfPresent(String.self, forKey: .categoryName)
        mrp = try c.decodeIfPresent(Double.self, forKey: .mrp) ?? 0
        sellingPrice = try c.decodeIfPresent(Double.self, forKey: .sellingPrice) ?? 0
        discountPercent = try c.decodeIfPresent(Int.self, forKey: .discountPercent) ?? 0
        deliveryDays = try c.decodeIfPresent(Int.self, forKey: .deliveryDays) ?? 1
        shopName = try c.decodeIfPresent(String.self, forKey: .shopName)
        shopId = try c.decodeIfPresent(Int.self, forKey: .shopId)
        ratingAvg = try c.decodeIfPresent(Double.self, forKey: .ratingAvg) ?? 0
        reviewCount = try c.decodeIfPresent(Int.self, forKey: .reviewCount) ?? 0
    }
}

struct HomeSectionModel: Decodable, Identifiable, Sendable {
    let id: Int
    let kind: String
    let source: String?
    let title: String?
    let subtitle: String?
    let layout: String
    let bgColorHex: String?
    let showSeeAll: Bool
    let banners: [BannerModel]
    let categories: [CategoryModel]
    let products: [ProductModel]

    enum CodingKeys: String, CodingKey {
        case id, kind, source, title, subtitle, layout, bgColorHex, showSeeAll, banners, categories, products
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "PRODUCTS"
        source = try c.decodeIfPresent(String.self, forKey: .source)
        title = try c.decodeIfPresent(String.self, forKey: .title)
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle)
        layout = try c.decodeIfPresent(String.self, forKey: .layout) ?? "CARDS"
        bgColorHex = try c.decodeIfPresent(String.self, forKey: .bgColorHex)
        showSeeAll = try c.decodeIfPresent(Bool.self, forKey: .showSeeAll) ?? false
        banners = try c.decodeIfPresent([BannerModel].self, forKey: .banners) ?? []
        categories = try c.decodeIfPresent([CategoryModel].self, forKey: .categories) ?? []
        products = try c.decodeIfPresent([ProductModel].self, forKey: .products) ?? []
    }
}

struct HomeData: Decodable, Sendable {
    let banners: [BannerModel]
    let categories: [CategoryModel]
    let dealsOfTheDay: [ProductModel]
    let featured: [ProductModel]
    let newArrivals: [ProductModel]
    let topSelling: [ProductModel]
    let recommended: [ProductModel]
    let mostOrdered: [ProductModel]
    let mostViewed: [ProductModel]
    let recentlyViewed: [ProductModel]
    let trending: [ProductModel]
    let greeting: String
    let sections: [HomeSectionModel]

    enum CodingKeys: String, CodingKey {
        case banners, categories, dealsOfTheDay, featured, newArrivals, topSelling
        case recommended, mostOrdered, mostViewed, recentlyViewed, trending, greeting, sections
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        banners = try c.decodeIfPresent([BannerModel].self, forKey: .banners) ?? []
        categories = try c.decodeIfPresent([CategoryModel].self, forKey: .categories) ?? []
        dealsOfTheDay = try c.decodeIfPresent([ProductModel].self, forKey: .dealsOfTheDay) ?? []
        featured = try c.decodeIfPresent([ProductModel].self, forKey: .featured) ?? []
        newArrivals = try c.decodeIfPresent([ProductModel].self, forKey: .newArrivals) ?? []
        topSelling = try c.decodeIfPresent([ProductModel].self, forKey: .topSelling) ?? []
        recommended = try c.decodeIfPresent([ProductModel].self, forKey: .recommended) ?? []
        mostOrdered = try c.decodeIfPresent([ProductModel].self, forKey: .mostOrdered) ?? []
        mostViewed = try c.decodeIfPresent([ProductModel].self, forKey: .mostViewed) ?? []
        recentlyViewed = try c.decodeIfPresent([ProductModel].self, forKey: .recentlyViewed) ?? []
        trending = try c.decodeIfPresent([ProductModel].self, forKey: .trending) ?? []
        greeting = try c.decodeIfPresent(String.self, forKey: .greeting) ?? ""
        sections = try c.decodeIfPresent([HomeSectionModel].self, forKey: .sections) ?? []
    }
}

struct SellerModel: Decodable, Identifiable, Hashable, Sendable {
    let shopProductId: Int
    let shopId: Int
    let shopName: String
    let shopLogoUrl: String?
    let shopRating: Double
    let shopTotalSales: Int
    let shopCity: String?
    let mrp: Double
    let sellingPrice: Double
    let discountPercent: Int
    let stock: Int
    let deliveryDays: Int
    let isOfficial: Bool

    var id: Int { shopProductId }

    enum CodingKeys: String, CodingKey {
        case shopProductId, shopId, shopName, shopLogoUrl, shopRating, shopTotalSales
        case shopCity, mrp, sellingPrice, discountPercent, stock, deliveryDays, isOfficial
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        shopProductId = try c.decode(Int.self, forKey: .shopProductId)
        shopId = try c.decode(Int.self, forKey: .shopId)
        shopName = try c.decodeIfPresent(String.self, forKey: .shopName) ?? ""
        shopLogoUrl = try c.decodeIfPresent(String.self, forKey: .shopLogoUrl)
        shopRating = try c.decodeIfPresent(Double.self, forKey: .shopRating) ?? 0
        shopTotalSales = try c.decodeIfPresent(Int.self, forKey: .shopTotalSales) ?? 0
        shopCity = try c.decodeIfPresent(String.self, forKey: .shopCity)
        mrp = try c.decodeIfPresent(Double.self, forKey: .mrp) ?? 0
        sellingPrice = try c.decodeIfPresent(Double.self, forKey: .sellingPrice) ?? 0
        discountPercent = try c.decodeIfPresent(Int.self, forKey: .discountPercent) ?? 0
        stock = try c.decodeIfPresent(Int.self, forKey: .stock) ?? 0
        deliveryDays = try c.decodeIfPresent(Int.self, forKey: .deliveryDays) ?? 1
        isOfficial = try c.decodeIfPresent(Bool.self, forKey: .isOfficial) ?? false
    }
}

struct ReviewModel: Decodable, Identifiable, Sendable {
    let id: Int
    let userName: String
    let userAvatarUrl: String?
    let rating: Int
    let title: String?
    let body: String?
    let verifiedPurchase: Bool
    let helpfulCount: Int
    let createdAt: String?
    let mine: Bool

    enum CodingKeys: String, CodingKey {
        case id, userName, userAvatarUrl, rating, title, body, verifiedPurchase, helpfulCount, createdAt, mine
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        userName = try c.decodeIfPresent(String.self, forKey: .userName) ?? "Customer"
        userAvatarUrl = try c.decodeIfPresent(String.self, forKey: .userAvatarUrl)
        rating = try c.decodeIfPresent(Int.self, forKey: .rating) ?? 5
        title = try c.decodeIfPresent(String.self, forKey: .title)
        body = try c.decodeIfPresent(String.self, forKey: .body)
        verifiedPurchase = try c.decodeIfPresent(Bool.self, forKey: .verifiedPurchase) ?? false
        helpfulCount = try c.decodeIfPresent(Int.self, forKey: .helpfulCount) ?? 0
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt)
        mine = try c.decodeIfPresent(Bool.self, forKey: .mine) ?? false
    }
}

struct ProductDetailModel: Sendable {
    let id: Int
    let name: String
    let slug: String?
    let description: String?
    let imageUrl: String?
    let galleryImages: [String]
    let brandName: String?
    let brandLogoUrl: String?
    let categoryName: String?
    let categoryId: Int?
    let specifications: [(String, String)]
    let featured: Bool
    let newArrival: Bool
    let topSelling: Bool
    let sellingPrice: Double
    let mrp: Double
    let discountPercent: Int
    let stock: Int
    let deliveryDays: Int
    let shopName: String
    let shopId: Int
    let shopRating: Double
    let shopProductId: Int
    let allSellers: [SellerModel]
    let ratingAvg: Double
    let reviewCount: Int
    let ratingBreakdown: [Int]
    let reviews: [ReviewModel]
    let related: [ProductModel]
    let canReview: Bool
    let myReview: ReviewModel?

    static func parse(from data: Data) throws -> ProductDetailModel {
        let jsonObj = try JSONSerialization.jsonObject(with: data)
        guard let j = jsonObj as? [String: Any] else {
            throw APIError(statusCode: nil, code: nil, message: "Invalid product data.", isNetworkError: false)
        }
        let decoder = JSONDecoder()

        func decodeArray<T: Decodable>(_ key: String) -> [T] {
            guard let arr = j[key], let d = try? JSONSerialization.data(withJSONObject: arr) else { return [] }
            return (try? decoder.decode([T].self, from: d)) ?? []
        }

        var specs: [(String, String)] = []
        if let rawStr = j["specifications"] as? String,
           let d = rawStr.data(using: .utf8),
           let dict = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] {
            specs = dict.keys.sorted().map { ($0, "\(dict[$0] ?? "")") }
        } else if let dict = j["specifications"] as? [String: Any] {
            specs = dict.keys.sorted().map { ($0, "\(dict[$0] ?? "")") }
        }

        var myReview: ReviewModel?
        if let rawMine = j["myReview"] as? [String: Any],
           let d = try? JSONSerialization.data(withJSONObject: rawMine) {
            myReview = try? decoder.decode(ReviewModel.self, from: d)
        }

        return ProductDetailModel(
            id: (j["id"] as? NSNumber)?.intValue ?? 0,
            name: "\(j["name"] ?? "")",
            slug: j["slug"] as? String,
            description: j["description"] as? String,
            imageUrl: j["imageUrl"] as? String,
            galleryImages: (j["galleryImages"] as? [Any] ?? []).compactMap { $0 as? String },
            brandName: j["brandName"] as? String,
            brandLogoUrl: j["brandLogoUrl"] as? String,
            categoryName: j["categoryName"] as? String,
            categoryId: (j["categoryId"] as? NSNumber)?.intValue,
            specifications: specs,
            featured: j["featured"] as? Bool ?? false,
            newArrival: j["newArrival"] as? Bool ?? false,
            topSelling: j["topSelling"] as? Bool ?? false,
            sellingPrice: (j["sellingPrice"] as? NSNumber)?.doubleValue ?? 0,
            mrp: (j["mrp"] as? NSNumber)?.doubleValue ?? 0,
            discountPercent: (j["discountPercent"] as? NSNumber)?.intValue ?? 0,
            stock: (j["stock"] as? NSNumber)?.intValue ?? 0,
            deliveryDays: (j["deliveryDays"] as? NSNumber)?.intValue ?? 1,
            shopName: "\(j["shopName"] ?? "")",
            shopId: (j["shopId"] as? NSNumber)?.intValue ?? 0,
            shopRating: (j["shopRating"] as? NSNumber)?.doubleValue ?? 0,
            shopProductId: (j["shopProductId"] as? NSNumber)?.intValue ?? 0,
            allSellers: decodeArray("allSellers"),
            ratingAvg: (j["ratingAvg"] as? NSNumber)?.doubleValue ?? 0,
            reviewCount: (j["reviewCount"] as? NSNumber)?.intValue ?? 0,
            ratingBreakdown: (j["ratingBreakdown"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.intValue },
            reviews: decodeArray("reviews"),
            related: decodeArray("related"),
            canReview: j["canReview"] as? Bool ?? false,
            myReview: myReview
        )
    }
}

enum SortOption: String, CaseIterable, Sendable {
    case relevance = "relevance"
    case priceAsc = "price_asc"
    case priceDesc = "price_desc"
    case newest = "newest"
    case popularity = "popularity"
    case rating = "rating"
    case discount = "discount"

    var label: String {
        switch self {
        case .relevance: "Relevance"
        case .priceAsc: "Price: Low to High"
        case .priceDesc: "Price: High to Low"
        case .newest: "Newest First"
        case .popularity: "Popularity"
        case .rating: "Customer Rating"
        case .discount: "Discount"
        }
    }
}

struct ProductQuery: Hashable, Sendable {
    var q: String? = nil
    var categoryId: Int? = nil
    var departmentId: Int? = nil
    var shopId: Int? = nil
    var brandId: Int? = nil
    var minPrice: Double? = nil
    var maxPrice: Double? = nil
    var minRating: Double? = nil
    var minDiscount: Int? = nil
    var sort: SortOption = .relevance
    var title: String? = nil

    var hasActiveFilters: Bool {
        brandId != nil || minPrice != nil || maxPrice != nil || minRating != nil || minDiscount != nil
    }

    var activeFilterCount: Int {
        [brandId != nil, minPrice != nil, maxPrice != nil, minRating != nil, minDiscount != nil].filter { $0 }.count
    }

    var heading: String {
        if let title, !title.isEmpty { return title }
        if let q, !q.isEmpty { return "Results for \"\(q)\"" }
        return "All Products"
    }

    func clearedFilters() -> ProductQuery {
        ProductQuery(q: q, categoryId: categoryId, departmentId: departmentId, shopId: shopId, sort: sort, title: title)
    }

    func toParams(page: Int, size: Int = 20) -> [String: String] {
        var p: [String: String] = ["page": "\(page)", "size": "\(size)"]
        if let q, !q.isEmpty { p["q"] = q }
        if let categoryId { p["categoryId"] = "\(categoryId)" }
        if let departmentId { p["departmentId"] = "\(departmentId)" }
        if let shopId { p["shopId"] = "\(shopId)" }
        if let brandId { p["brandId"] = "\(brandId)" }
        if let minPrice { p["minPrice"] = "\(minPrice)" }
        if let maxPrice { p["maxPrice"] = "\(maxPrice)" }
        if let minRating { p["minRating"] = "\(minRating)" }
        if let minDiscount { p["minDiscount"] = "\(minDiscount)" }
        if sort != .relevance { p["sort"] = sort.rawValue }
        return p
    }

    func toFacetParams() -> [String: String] {
        var p: [String: String] = [:]
        if let q, !q.isEmpty { p["q"] = q }
        if let categoryId { p["categoryId"] = "\(categoryId)" }
        if let departmentId { p["departmentId"] = "\(departmentId)" }
        if let shopId { p["shopId"] = "\(shopId)" }
        return p
    }
}

struct BrandFacet: Decodable, Identifiable, Sendable {
    let id: Int
    let name: String
    let count: Int
}

struct Facets: Decodable, Sendable {
    let brands: [BrandFacet]
    let minPrice: Double
    let maxPrice: Double

    enum CodingKeys: String, CodingKey {
        case brands, minPrice, maxPrice
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        brands = try c.decodeIfPresent([BrandFacet].self, forKey: .brands) ?? []
        minPrice = try c.decodeIfPresent(Double.self, forKey: .minPrice) ?? 0
        maxPrice = try c.decodeIfPresent(Double.self, forKey: .maxPrice) ?? 0
    }
}

struct Shop: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let logoUrl: String?
    let tagline: String?
    let city: String?
    let rating: Double
    let totalSales: Int
    let isOfficial: Bool

    init(id: Int, name: String, logoUrl: String? = nil, tagline: String? = nil, city: String? = nil, rating: Double = 0, totalSales: Int = 0, isOfficial: Bool = false) {
        self.id = id
        self.name = name
        self.logoUrl = logoUrl
        self.tagline = tagline
        self.city = city
        self.rating = rating
        self.totalSales = totalSales
        self.isOfficial = isOfficial
    }

    enum CodingKeys: String, CodingKey {
        case id, name, logoUrl, tagline, city, rating, totalSales, isOfficial
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        logoUrl = try c.decodeIfPresent(String.self, forKey: .logoUrl)
        tagline = try c.decodeIfPresent(String.self, forKey: .tagline)
        city = try c.decodeIfPresent(String.self, forKey: .city)
        rating = try c.decodeIfPresent(Double.self, forKey: .rating) ?? 0
        totalSales = try c.decodeIfPresent(Int.self, forKey: .totalSales) ?? 0
        isOfficial = try c.decodeIfPresent(Bool.self, forKey: .isOfficial) ?? false
    }
}

struct WishlistItem: Decodable, Identifiable, Sendable {
    let productId: Int
    let name: String
    let imageUrl: String?
    let brand: String?
    let mrp: Double
    let sellingPrice: Double
    let discountPercent: Int
    let ratingAvg: Double
    let reviewCount: Int
    let inStock: Bool

    var id: Int { productId }

    enum CodingKeys: String, CodingKey {
        case productId, name, imageUrl, brand, mrp, sellingPrice, discountPercent, ratingAvg, reviewCount, inStock
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        productId = try c.decode(Int.self, forKey: .productId)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
        brand = try c.decodeIfPresent(String.self, forKey: .brand)
        mrp = try c.decodeIfPresent(Double.self, forKey: .mrp) ?? 0
        sellingPrice = try c.decodeIfPresent(Double.self, forKey: .sellingPrice) ?? 0
        discountPercent = try c.decodeIfPresent(Int.self, forKey: .discountPercent) ?? 0
        ratingAvg = try c.decodeIfPresent(Double.self, forKey: .ratingAvg) ?? 0
        reviewCount = try c.decodeIfPresent(Int.self, forKey: .reviewCount) ?? 0
        inStock = try c.decodeIfPresent(Bool.self, forKey: .inStock) ?? true
    }

    static func placeholder(productId: Int) -> WishlistItem {
        WishlistItem(productId: productId)
    }

    private init(productId: Int) {
        self.productId = productId
        self.name = ""
        self.imageUrl = nil
        self.brand = nil
        self.mrp = 0
        self.sellingPrice = 0
        self.discountPercent = 0
        self.ratingAvg = 0
        self.reviewCount = 0
        self.inStock = true
    }
}
