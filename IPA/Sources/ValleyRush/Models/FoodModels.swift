import Foundation
import SwiftUI

enum FoodType: String, Decodable, Sendable {
    case veg = "VEG"
    case nonVeg = "NON_VEG"
    case egg = "EGG"

    var color: Color {
        switch self {
        case .veg: Color(hex: 0x16A34A)
        case .egg: Color(hex: 0xD97706)
        case .nonVeg: Color(hex: 0xDC2626)
        }
    }
}

enum KitchenHours {
    static let openHour = 9    // 9:00 AM
    static let closeHour = 21  // 9:00 PM
    static let timeZone = TimeZone(identifier: "Asia/Kolkata") ?? .current

    static func isOpenNow(at date: Date = Date()) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let hour = cal.component(.hour, from: date)
        return hour >= openHour && hour < closeHour
    }
}

struct FoodCategory: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let emoji: String?
    let imageUrl: String?
    let dishCount: Int

    enum CodingKeys: String, CodingKey {
        case id, name, emoji, imageUrl, dishCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji)
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
        dishCount = try c.decodeIfPresent(Int.self, forKey: .dishCount) ?? 0
    }
}

struct Dish: Decodable, Identifiable, Hashable, Sendable {
    let listingId: Int
    let productId: Int
    let name: String
    let description: String?
    let imageUrl: String?
    let foodType: FoodType?
    let categoryId: Int?
    let categoryName: String?
    let mrp: Double
    let price: Double
    let discountPercent: Int
    let available: Bool
    let restaurantId: Int
    let restaurantName: String
    let serverRestaurantOpen: Bool

    var id: Int { listingId }
    var restaurantOpen: Bool { serverRestaurantOpen && KitchenHours.isOpenNow() }
    var onOffer: Bool { discountPercent > 0 }
    var orderable: Bool { available && restaurantOpen }

    enum CodingKeys: String, CodingKey {
        case listingId, productId, name, description, imageUrl, foodType
        case categoryId, categoryName, mrp, price, discountPercent, available
        case restaurantId, restaurantName, restaurantOpen
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        listingId = try c.decode(Int.self, forKey: .listingId)
        productId = try c.decodeIfPresent(Int.self, forKey: .productId) ?? 0
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        description = try c.decodeIfPresent(String.self, forKey: .description)
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
        if let rawFt = try c.decodeIfPresent(String.self, forKey: .foodType) {
            foodType = FoodType(rawValue: rawFt)
        } else {
            foodType = nil
        }
        categoryId = try c.decodeIfPresent(Int.self, forKey: .categoryId)
        categoryName = try c.decodeIfPresent(String.self, forKey: .categoryName)
        mrp = try c.decodeIfPresent(Double.self, forKey: .mrp) ?? 0
        price = try c.decodeIfPresent(Double.self, forKey: .price) ?? 0
        discountPercent = try c.decodeIfPresent(Int.self, forKey: .discountPercent) ?? 0
        available = try c.decodeIfPresent(Bool.self, forKey: .available) ?? true
        restaurantId = try c.decodeIfPresent(Int.self, forKey: .restaurantId) ?? 0
        restaurantName = try c.decodeIfPresent(String.self, forKey: .restaurantName) ?? ""
        serverRestaurantOpen = try c.decodeIfPresent(Bool.self, forKey: .restaurantOpen) ?? true
    }
}

struct Restaurant: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let logoUrl: String?
    let coverUrl: String?
    let cuisines: String?
    let tagline: String?
    let description: String?
    let address: String?
    let rating: Double
    let etaMin: Int
    let etaMax: Int
    let serverOpen: Bool
    let bestDiscount: Int
    let offerCount: Int
    let dishCount: Int
    let pureVeg: Bool
    let categoryIds: [Int]

    var open: Bool { serverOpen && KitchenHours.isOpenNow() }
    var closedBySchedule: Bool { serverOpen && !KitchenHours.isOpenNow() }
    var eta: String { "\(etaMin)–\(etaMax) min" }

    enum CodingKeys: String, CodingKey {
        case id, name, logoUrl, coverUrl, cuisines, tagline, description, address
        case rating, etaMin, etaMax, open, bestDiscount, offerCount, dishCount, pureVeg, categoryIds
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        logoUrl = try c.decodeIfPresent(String.self, forKey: .logoUrl)
        coverUrl = try c.decodeIfPresent(String.self, forKey: .coverUrl)
        cuisines = try c.decodeIfPresent(String.self, forKey: .cuisines)
        tagline = try c.decodeIfPresent(String.self, forKey: .tagline)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        address = try c.decodeIfPresent(String.self, forKey: .address)
        rating = try c.decodeIfPresent(Double.self, forKey: .rating) ?? 0
        etaMin = try c.decodeIfPresent(Int.self, forKey: .etaMin) ?? 30
        etaMax = try c.decodeIfPresent(Int.self, forKey: .etaMax) ?? 40
        serverOpen = try c.decodeIfPresent(Bool.self, forKey: .open) ?? true
        bestDiscount = try c.decodeIfPresent(Int.self, forKey: .bestDiscount) ?? 0
        offerCount = try c.decodeIfPresent(Int.self, forKey: .offerCount) ?? 0
        dishCount = try c.decodeIfPresent(Int.self, forKey: .dishCount) ?? 0
        pureVeg = try c.decodeIfPresent(Bool.self, forKey: .pureVeg) ?? false
        categoryIds = try c.decodeIfPresent([Int].self, forKey: .categoryIds) ?? []
    }
}

struct MenuSection: Decodable, Identifiable, Sendable {
    let title: String
    let emoji: String?
    let offers: Bool
    let dishes: [Dish]

    var id: String { title }

    enum CodingKeys: String, CodingKey {
        case title, emoji, offers, dishes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji)
        offers = try c.decodeIfPresent(Bool.self, forKey: .offers) ?? false
        dishes = try c.decodeIfPresent([Dish].self, forKey: .dishes) ?? []
    }
}

struct RestaurantMenu: Decodable, Sendable {
    let restaurant: Restaurant
    let sections: [MenuSection]
}

struct FoodHome: Decodable, Sendable {
    let categories: [FoodCategory]
    let offers: [Dish]
    let restaurants: [Restaurant]

    init(categories: [FoodCategory] = [], offers: [Dish] = [], restaurants: [Restaurant] = []) {
        self.categories = categories
        self.offers = offers
        self.restaurants = restaurants
    }

    enum CodingKeys: String, CodingKey {
        case categories, offers, restaurants
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        categories = try c.decodeIfPresent([FoodCategory].self, forKey: .categories) ?? []
        offers = try c.decodeIfPresent([Dish].self, forKey: .offers) ?? []
        restaurants = try c.decodeIfPresent([Restaurant].self, forKey: .restaurants) ?? []
    }
}

struct FoodFilter: Equatable, Sendable {
    var categoryId: Int? = nil
    var veg: Bool = false
    var offers: Bool = false
    var any: Bool { categoryId != nil || veg || offers }
}

struct FoodSearchResult: Decodable, Sendable {
    let dishes: [Dish]
    let restaurants: [Restaurant]

    var isEmpty: Bool { dishes.isEmpty && restaurants.isEmpty }

    init(dishes: [Dish] = [], restaurants: [Restaurant] = []) {
        self.dishes = dishes
        self.restaurants = restaurants
    }

    enum CodingKeys: String, CodingKey { case dishes, restaurants }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dishes = try c.decodeIfPresent([Dish].self, forKey: .dishes) ?? []
        restaurants = try c.decodeIfPresent([Restaurant].self, forKey: .restaurants) ?? []
    }
}

// MARK: - Size Variant Grouping & Restaurant Pairings

struct DishVariant: Identifiable, Hashable, Sendable {
    let dish: Dish
    let sizeLabel: String
    let sortRank: Double

    var id: Int { dish.listingId }
}

struct DishGroup: Identifiable, Hashable, Sendable {
    let id: String
    let baseName: String
    let restaurantId: Int
    let restaurantName: String
    let restaurantOpen: Bool
    let variants: [DishVariant]

    var primaryDish: Dish { variants[0].dish }
    var hasMultipleSizes: Bool { variants.count > 1 }
    var orderable: Bool { variants.contains(where: \.dish.orderable) }
    var startingPrice: Double { variants.filter(\.dish.available).map(\.dish.price).min() ?? variants.map(\.dish.price).min() ?? primaryDish.price }
    var maxDiscountPercent: Int { variants.map(\.dish.discountPercent).max() ?? 0 }
    var imageUrl: String? { variants.compactMap(\.dish.imageUrl).first }
    var foodType: FoodType? { variants.compactMap(\.dish.foodType).first }
    var description: String? { variants.compactMap(\.dish.description).first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }

    func totalInCart(cart: CartData) -> Int {
        let ids = Set(variants.map(\.dish.listingId))
        return cart.items.reduce(0) { $0 + (ids.contains($1.shopProductId) ? $1.quantity : 0) }
    }
}

enum DishGrouping {
    private struct ParsedName {
        let baseName: String
        let baseKey: String
        let sizeLabel: String?
        let sortRank: Double
    }

    private struct BucketEntry {
        let originalIndex: Int
        let dish: Dish
        let parsed: ParsedName
    }

    private static let multiWordSizes: [(phrase: String, label: String, rank: Double)] = [
        ("extra small", "Extra Small", 10),
        ("extra large", "Extra Large", 60),
        ("quarter plate", "Quarter Plate", 16),
        ("half plate", "Half Plate", 32),
        ("full plate", "Full Plate", 52),
        ("personal size", "Personal", 18),
        ("regular size", "Regular", 30),
        ("family pack", "Family Pack", 72),
        ("party pack", "Party Pack", 74),
        ("king size", "King Size", 64),
    ]

    private static let singleWordSizes: [String: (label: String, rank: Double)] = [
        "xs": ("XS", 10),
        "mini": ("Mini", 12),
        "quarter": ("Quarter", 15),
        "qtr": ("Quarter", 15),
        "1/4": ("Quarter", 15),
        "single": ("Single", 16),
        "personal": ("Personal", 18),
        "small": ("Small", 20),
        "sml": ("Small", 20),
        "sm": ("Small", 20),
        "regular": ("Regular", 30),
        "reg": ("Regular", 30),
        "classic": ("Classic", 31),
        "half": ("Half", 32),
        "hlf": ("Half", 32),
        "1/2": ("Half", 32),
        "medium": ("Medium", 40),
        "med": ("Med", 40),
        "large": ("Large", 50),
        "lrg": ("Large", 50),
        "full": ("Full", 52),
        "double": ("Double", 54),
        "xl": ("XL", 60),
        "triple": ("Triple", 62),
        "king": ("King", 64),
        "xxl": ("XXL", 70),
        "jumbo": ("Jumbo", 72),
        "family": ("Family", 74),
        "party": ("Party", 76),
    ]

    private static let delimitedShortCodes: [String: (label: String, rank: Double)] = [
        "s": ("Small", 20),
        "r": ("Regular", 30),
        "m": ("Med", 40),
        "l": ("Large", 50),
    ]

    private static let leadPrefixSizes: [(prefix: String, label: String, rank: Double)] = [
        ("extra small", "Extra Small", 10),
        ("extra large", "Extra Large", 60),
        ("small", "Small", 20),
        ("medium", "Medium", 40),
        ("med", "Med", 40),
        ("large", "Large", 50),
        ("mini", "Mini", 12),
        ("regular", "Regular", 30),
        ("half", "Half", 32),
        ("full", "Full", 52),
        ("quarter", "Quarter", 15),
        ("single", "Single", 16),
        ("double", "Double", 54),
    ]

    private static let measureRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"^(.*?)[\s\-–—/·]*[\(\[]?(\d+(?:\.\d+)?)\s*("|''|inch(?:es)?|in|cm|ml|ltr|l|gms?|g|kg|pcs?|pieces?)[\)\]]?$"#,
        options: [.caseInsensitive]
    )

    private static let parenSuffixRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"^(.*?)[\s]*[\(\[]([^()\[\]]+)[\)\]]$"#
    )

    private static let addonPriorityKeywords = [
        "add-on", "addon", "extra", "side", "dip", "sauce", "chutney",
        "raita", "beverage", "drink", "cold", "shake", "juice", "soda",
        "dessert", "sweet", "ice cream", "starter", "fries", "bread",
        "roti", "naan", "garlic", "combo", "accompaniment"
    ]

    static func group(_ dishes: [Dish], idPrefix: String = "menu") -> [DishGroup] {
        var buckets: [String: [BucketEntry]] = [:]
        var bucketOrder: [String] = []

        for (index, dish) in dishes.enumerated() {
            let parsed = parseVariant(from: dish.name)
            let key = "\(dish.restaurantId)::\(parsed.baseKey)"
            if buckets[key] == nil {
                bucketOrder.append(key)
            }
            buckets[key, default: []].append(BucketEntry(originalIndex: index, dish: dish, parsed: parsed))
        }

        var result: [(order: Int, group: DishGroup)] = []

        for key in bucketOrder {
            guard let entries = buckets[key], !entries.isEmpty else { continue }
            let hasAnySizeToken = entries.contains { $0.parsed.sizeLabel != nil }

            if entries.count > 1 && hasAnySizeToken {
                let firstEntry = entries[0]
                let sorted = entries
                    .map { entry in
                        DishVariant(
                            dish: entry.dish,
                            sizeLabel: entry.parsed.sizeLabel ?? "Regular",
                            sortRank: entry.parsed.sizeLabel != nil ? entry.parsed.sortRank : 30
                        )
                    }
                    .sorted { lhs, rhs in
                        if lhs.sortRank != rhs.sortRank { return lhs.sortRank < rhs.sortRank }
                        if lhs.dish.price != rhs.dish.price { return lhs.dish.price < rhs.dish.price }
                        return lhs.dish.listingId < rhs.dish.listingId
                    }

                let group = DishGroup(
                    id: "\(idPrefix)::\(key)",
                    baseName: firstEntry.parsed.baseName.isEmpty ? firstEntry.dish.name : firstEntry.parsed.baseName,
                    restaurantId: firstEntry.dish.restaurantId,
                    restaurantName: firstEntry.dish.restaurantName,
                    restaurantOpen: entries.contains { $0.dish.restaurantOpen },
                    variants: sorted
                )
                result.append((firstEntry.originalIndex, group))
            } else {
                for entry in entries {
                    let single = DishGroup(
                        id: "\(idPrefix)::\(entry.dish.listingId)",
                        baseName: entry.dish.name,
                        restaurantId: entry.dish.restaurantId,
                        restaurantName: entry.dish.restaurantName,
                        restaurantOpen: entry.dish.restaurantOpen,
                        variants: [DishVariant(dish: entry.dish, sizeLabel: entry.parsed.sizeLabel ?? "Standard", sortRank: 30)]
                    )
                    result.append((entry.originalIndex, single))
                }
            }
        }

        return result.sorted { $0.order < $1.order }.map(\.group)
    }

    static func widenGroup(_ initial: DishGroup, menu: RestaurantMenu?) -> DishGroup {
        guard let menu else { return initial }
        let allDishes = uniqueMenuDishes(from: menu)
        let targetKey = parseVariant(from: initial.primaryDish.name).baseKey
        let matching = allDishes.filter { dish in
            dish.restaurantId == initial.restaurantId && parseVariant(from: dish.name).baseKey == targetKey
        }
        guard !matching.isEmpty else { return initial }
        let widened = group(matching, idPrefix: "detail")
        return widened.first ?? initial
    }

    static func groupContaining(listingId: Int, in menu: RestaurantMenu) -> DishGroup? {
        for sec in menu.sections {
            for g in group(sec.dishes, idPrefix: sec.title) {
                if g.variants.contains(where: { $0.dish.listingId == listingId }) {
                    return widenGroup(g, menu: menu)
                }
            }
        }
        return nil
    }

    static func complimentaryDishes(in menu: RestaurantMenu?, excluding variants: [DishVariant]) -> [Dish] {
        guard let menu else { return [] }
        let excludedIds = Set(variants.map(\.dish.listingId))
        var seen: Set<Int> = []
        var items: [Dish] = []

        for sec in menu.sections {
            let sectionLower = sec.title.lowercased()
            let sectionComplimentary = sectionLower.contains("compliment") || sectionLower.contains("free")
            for dish in sec.dishes where !excludedIds.contains(dish.listingId) && seen.insert(dish.listingId).inserted {
                let text = "\(dish.name) \(dish.description ?? "")".lowercased()
                let isFree = dish.price <= 0 || sectionComplimentary || text.contains("compliment") || text.contains("on the house") || text.contains("free with")
                if isFree {
                    items.append(dish)
                }
            }
        }
        return items
    }

    static func complimentaryNotes(in menu: RestaurantMenu?, for group: DishGroup) -> [String] {
        var candidates: [String] = []
        for variant in group.variants {
            if let desc = variant.dish.description {
                candidates.append(desc)
            }
        }
        if let tag = menu?.restaurant.tagline { candidates.append(tag) }
        if let rDesc = menu?.restaurant.description { candidates.append(rDesc) }

        let markers = ["complimentary", "compliment", "served with", "comes with", "includes free", "free dip", "free chutney", "free raita", "on the house"]
        var notes: [String] = []
        var seenKeys: Set<String> = []

        for block in candidates {
            let parts = block
                .components(separatedBy: CharacterSet(charactersIn: ".;\n"))
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            for part in parts {
                let lower = part.lowercased()
                if markers.contains(where: { lower.contains($0) }) {
                    let norm = lower
                    if seenKeys.insert(norm).inserted {
                        notes.append(part)
                    }
                }
            }
        }
        return Array(notes.prefix(3))
    }

    static func additionalDishes(in menu: RestaurantMenu?, excluding variants: [DishVariant]) -> [Dish] {
        guard let menu else { return [] }
        let variantIds = Set(variants.map(\.dish.listingId))
        let complimentaryIds = Set(complimentaryDishes(in: menu, excluding: variants).map(\.listingId))
        var seen: Set<Int> = []
        var scored: [(priority: Int, order: Int, dish: Dish)] = []
        var idx = 0

        for sec in menu.sections {
            let secLower = sec.title.lowercased()
            let secAddon = addonPriorityKeywords.contains(where: { secLower.contains($0) })
            for dish in sec.dishes {
                idx += 1
                guard !variantIds.contains(dish.listingId),
                      !complimentaryIds.contains(dish.listingId),
                      dish.orderable,
                      seen.insert(dish.listingId).inserted else { continue }
                let text = "\(dish.name) \(dish.categoryName ?? "")".lowercased()
                let dishAddon = addonPriorityKeywords.contains(where: { text.contains($0) })
                let priority: Int
                if secAddon || dishAddon {
                    priority = 0
                } else if dish.price <= 180 {
                    priority = 1
                } else {
                    priority = 2
                }
                scored.append((priority, idx, dish))
            }
        }

        return scored
            .sorted { lhs, rhs in
                if lhs.priority != rhs.priority { return lhs.priority < rhs.priority }
                if lhs.priority == 0 && lhs.dish.price != rhs.dish.price { return lhs.dish.price < rhs.dish.price }
                return lhs.order < rhs.order
            }
            .map(\.dish)
    }

    private static func uniqueMenuDishes(from menu: RestaurantMenu) -> [Dish] {
        var seen: Set<Int> = []
        var list: [Dish] = []
        for sec in menu.sections {
            for dish in sec.dishes where seen.insert(dish.listingId).inserted {
                list.append(dish)
            }
        }
        return list
    }

    private static func parseVariant(from rawName: String) -> ParsedName {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1) Parenthesized or bracketed suffix at end: "Chicken Pizza (Med)"
        if let match = matchRegex(parenSuffixRegex, in: trimmed),
           let baseRange = Range(match.range(at: 1), in: trimmed),
           let tokenRange = Range(match.range(at: 2), in: trimmed) {
            let candidateBase = cleanEdgeSeparators(String(trimmed[baseRange]))
            let inside = String(trimmed[tokenRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !candidateBase.isEmpty, let resolved = resolveSizeToken(inside, allowShortCodes: true) {
                return ParsedName(
                    baseName: candidateBase,
                    baseKey: normalizeKey(candidateBase),
                    sizeLabel: resolved.label,
                    sortRank: resolved.rank
                )
            }
        }

        // 2) Numeric measurement suffix: "Chicken Pizza 10 inch", "Margherita 7\"", "Coke 500ml", "Wings 6 pcs"
        if let match = matchRegex(measureRegex, in: trimmed),
           let baseRange = Range(match.range(at: 1), in: trimmed),
           let numRange = Range(match.range(at: 2), in: trimmed),
           let unitRange = Range(match.range(at: 3), in: trimmed) {
            let candidateBase = cleanEdgeSeparators(String(trimmed[baseRange]))
            if !candidateBase.isEmpty {
                let numStr = String(trimmed[numRange])
                let unitRaw = String(trimmed[unitRange])
                let numVal = Double(numStr) ?? 0
                let label = formatMeasurement(number: numStr, unit: unitRaw)
                return ParsedName(
                    baseName: candidateBase,
                    baseKey: normalizeKey(candidateBase),
                    sizeLabel: label,
                    sortRank: 100 + numVal * 10
                )
            }
        }

        // 3) Multi-word trailing phrase: "Chicken Biryani Half Plate"
        let lower = trimmed.lowercased()
        for entry in multiWordSizes {
            if let suffixCut = stripTrailingToken(trimmed, lower: lower, token: entry.phrase) {
                return ParsedName(
                    baseName: suffixCut,
                    baseKey: normalizeKey(suffixCut),
                    sizeLabel: entry.label,
                    sortRank: entry.rank
                )
            }
        }

        // 4) Single trailing word or hyphen-delimited short code: "Chicken Pizza Med", "Chicken Pizza - L"
        let parts = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        if parts.count >= 2, let last = parts.last {
            let hadDelimiterBeforeLast: Bool = {
                if parts.count >= 2 {
                    let prev = parts[parts.count - 2]
                    return prev == "-" || prev == "–" || prev == "—" || prev == "/" || prev == "·" || prev == "|"
                }
                return false
            }()
            let cleanLast = last.trimmingCharacters(in: CharacterSet(charactersIn: "()[]-–—/·|,.:"))
            if let resolved = resolveSizeToken(cleanLast, allowShortCodes: hadDelimiterBeforeLast) {
                let dropCount = hadDelimiterBeforeLast ? 2 : 1
                if parts.count > dropCount {
                    let base = cleanEdgeSeparators(parts.dropLast(dropCount).joined(separator: " "))
                    if !base.isEmpty {
                        return ParsedName(
                            baseName: base,
                            baseKey: normalizeKey(base),
                            sizeLabel: resolved.label,
                            sortRank: resolved.rank
                        )
                    }
                }
            }
        }

        // 5) Leading size prefix: "Small Chicken Pizza", "Half Chicken Biryani"
        for entry in leadPrefixSizes {
            if let prefixCut = stripLeadingToken(trimmed, lower: lower, token: entry.prefix) {
                return ParsedName(
                    baseName: prefixCut,
                    baseKey: normalizeKey(prefixCut),
                    sizeLabel: entry.label,
                    sortRank: entry.rank
                )
            }
        }

        return ParsedName(
            baseName: trimmed,
            baseKey: normalizeKey(trimmed),
            sizeLabel: nil,
            sortRank: 30
        )
    }

    private static func resolveSizeToken(_ token: String, allowShortCodes: Bool) -> (label: String, rank: Double)? {
        let lower = token.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        for entry in multiWordSizes where entry.phrase == lower {
            return (entry.label, entry.rank)
        }
        if let hit = singleWordSizes[lower] {
            return hit
        }
        if allowShortCodes, let hit = delimitedShortCodes[lower] {
            return hit
        }
        if let match = matchRegex(measureRegex, in: "x " + token),
           let numRange = Range(match.range(at: 2), in: "x " + token),
           let unitRange = Range(match.range(at: 3), in: "x " + token) {
            let s = "x " + token
            let numStr = String(s[numRange])
            let unitRaw = String(s[unitRange])
            let numVal = Double(numStr) ?? 0
            return (formatMeasurement(number: numStr, unit: unitRaw), 100 + numVal * 10)
        }
        return nil
    }

    private static func stripTrailingToken(_ original: String, lower: String, token: String) -> String? {
        let seps = [" ", " - ", " – ", " — ", " / ", " · ", "-"]
        for sep in seps {
            let needle = sep + token
            if lower.hasSuffix(needle) {
                let cutIdx = original.index(original.endIndex, offsetBy: -needle.count)
                let base = cleanEdgeSeparators(String(original[..<cutIdx]))
                if !base.isEmpty { return base }
            }
        }
        return nil
    }

    private static func stripLeadingToken(_ original: String, lower: String, token: String) -> String? {
        let seps = [" ", " - ", " – ", " / ", "-"]
        for sep in seps {
            let needle = token + sep
            if lower.hasPrefix(needle) {
                let startIdx = original.index(original.startIndex, offsetBy: needle.count)
                let base = cleanEdgeSeparators(String(original[startIdx...]))
                if base.count >= 2 { return base }
            }
        }
        return nil
    }

    private static func cleanEdgeSeparators(_ text: String) -> String {
        let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–—/·|:,"))
        return text.trimmingCharacters(in: trimSet)
    }

    private static func normalizeKey(_ text: String) -> String {
        text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private static func formatMeasurement(number: String, unit: String) -> String {
        let u = unit.lowercased()
        if u == "\"" || u == "''" {
            return "\(number)\""
        }
        if u == "inch" || u == "inches" || u == "in" {
            return "\(number)\""
        }
        if u == "pcs" || u == "pc" || u == "pieces" {
            return "\(number) Pcs"
        }
        return "\(number) \(unit)"
    }

    private static func matchRegex(_ regex: NSRegularExpression?, in text: String) -> NSTextCheckingResult? {
        guard let regex else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, range: range)
    }
}
