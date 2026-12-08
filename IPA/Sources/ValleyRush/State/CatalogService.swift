import Foundation

struct ProductPageResponse: Decodable, Sendable {
    let content: [ProductModel]
    let last: Bool
    let totalElements: Int

    enum CodingKeys: String, CodingKey { case content, last, totalElements }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        content = try c.decodeIfPresent([ProductModel].self, forKey: .content) ?? []
        last = try c.decodeIfPresent(Bool.self, forKey: .last) ?? true
        totalElements = try c.decodeIfPresent(Int.self, forKey: .totalElements) ?? content.count
    }
}

enum CatalogService {
    static func fetchHome(force: Bool = false) async throws -> HomeData {
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.home, cacheTTL: 45, bypassCache: force)
        return try JSONDecoder().decode(HomeData.self, from: data)
    }

    static func fetchCategoryTree(force: Bool = false) async throws -> [CategoryGroup] {
        let obj = try await ApiClient.shared.getJSON(ApiConstants.categoriesTree, cacheTTL: 120, bypassCache: force)
        guard let arr = obj as? [[String: Any]] else { return [] }
        let decoder = JSONDecoder()
        return arr.compactMap { g in
            guard let gd = try? JSONSerialization.data(withJSONObject: g),
                  let group = try? decoder.decode(CategoryModel.self, from: gd) else { return nil }
            let rawChildren = g["children"] as? [[String: Any]] ?? []
            let children: [CategoryModel] = rawChildren.compactMap { ch in
                guard let cd = try? JSONSerialization.data(withJSONObject: ch) else { return nil }
                return try? decoder.decode(CategoryModel.self, from: cd)
            }
            return CategoryGroup(group: group, children: children)
        }
    }

    static func fetchProducts(query: ProductQuery, page: Int, size: Int = 20) async throws -> ProductPageResponse {
        let data = try await ApiClient.shared.requestData(
            "GET",
            path: ApiConstants.products,
            query: query.toParams(page: page, size: size),
            timeout: 10,
            cacheTTL: 20
        )
        return try JSONDecoder().decode(ProductPageResponse.self, from: data)
    }

    static func fetchFacets(query: ProductQuery) async throws -> Facets {
        let data = try await ApiClient.shared.requestData(
            "GET",
            path: ApiConstants.productFacets,
            query: query.toFacetParams(),
            timeout: 8,
            cacheTTL: 60
        )
        return try JSONDecoder().decode(Facets.self, from: data)
    }

    static func fetchCollection(path: String, page: Int, force: Bool = false) async throws -> (items: [ProductModel], last: Bool, header: [String: Any]?) {
        let obj = try await ApiClient.shared.getJSON(path, query: ["page": "\(page)"], cacheTTL: 30, bypassCache: force)
        let map = obj as? [String: Any] ?? [:]
        let rawList = map["content"] as? [Any] ?? []
        let listData = try JSONSerialization.data(withJSONObject: rawList)
        let items = try JSONDecoder().decode([ProductModel].self, from: listData)
        let header = (map["banner"] as? [String: Any]) ?? (map["section"] as? [String: Any])
        let last = (map["last"] as? Bool) ?? items.isEmpty
        return (items, last, header)
    }

    static func fetchProductDetail(id: Int, force: Bool = false) async throws -> ProductDetailModel {
        let data = try await ApiClient.shared.requestData("GET", path: "\(ApiConstants.products)/\(id)", cacheTTL: 25, bypassCache: force)
        return try ProductDetailModel.parse(from: data)
    }

    static func pingProductView(id: Int) {
        Task.detached(priority: .utility) {
            _ = try? await ApiClient.shared.postJSON("\(ApiConstants.products)/\(id)/view", timeout: 5)
        }
    }

    static func submitReview(productId: Int, rating: Int, title: String, body: String) async throws {
        _ = try await ApiClient.shared.postJSON(
            "/api/products/\(productId)/reviews",
            body: ["rating": rating, "title": title, "body": body]
        )
    }

    static func reportReview(reviewId: Int, reason: String) async throws {
        _ = try await ApiClient.shared.postJSON("/api/reviews/\(reviewId)/report", body: ["reason": reason])
    }

    static func fetchShops() async throws -> [Shop] {
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.shops, cacheTTL: 60)
        return try JSONDecoder().decode([Shop].self, from: data)
    }

    static func fetchShopCategories(shopId: Int) async throws -> [CategoryModel] {
        let data = try await ApiClient.shared.requestData("GET", path: "\(ApiConstants.shops)/\(shopId)/categories", cacheTTL: 120)
        return try JSONDecoder().decode([CategoryModel].self, from: data)
    }

    // MARK: - Food

    static func fetchFoodHome(force: Bool = false) async throws -> FoodHome {
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.foodHome, cacheTTL: 45, bypassCache: force)
        return try JSONDecoder().decode(FoodHome.self, from: data)
    }

    static func fetchFilteredRestaurants(_ filter: FoodFilter) async throws -> [Restaurant] {
        var q: [String: String] = [:]
        if let cid = filter.categoryId { q["categoryId"] = "\(cid)" }
        if filter.veg { q["veg"] = "true" }
        if filter.offers { q["offers"] = "true" }
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.foodRestaurants, query: q, timeout: 10, cacheTTL: 20)
        return try JSONDecoder().decode([Restaurant].self, from: data)
    }

    static func fetchRestaurantMenu(id: Int, force: Bool = false) async throws -> RestaurantMenu {
        let data = try await ApiClient.shared.requestData("GET", path: "\(ApiConstants.foodRestaurants)/\(id)", cacheTTL: 30, bypassCache: force)
        return try JSONDecoder().decode(RestaurantMenu.self, from: data)
    }

    static func searchFood(_ query: String) async throws -> FoodSearchResult {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return FoodSearchResult() }
        let data = try await ApiClient.shared.requestData("GET", path: ApiConstants.foodSearch, query: ["q": trimmed], timeout: 8, cacheTTL: 15)
        return try JSONDecoder().decode(FoodSearchResult.self, from: data)
    }
}
