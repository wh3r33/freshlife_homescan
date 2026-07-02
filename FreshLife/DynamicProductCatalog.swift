import Foundation

final class DynamicProductCatalog {
    static let shared = DynamicProductCatalog()

    private struct StoredProduct: Codable {
        let id: String
        let code: String
        let index: Int
        let item: BarcodeSearchItem
    }

    private static let storageKey = "freshlife_dynamic_products"

    private var products: [String: Product] = [:]
    private var storedProducts: [String: StoredProduct] = [:]
    private let lock = NSLock()

    private init() {
        loadStoredProducts()
    }

    func product(id: String) -> Product? {
        lock.lock()
        defer { lock.unlock() }
        return products[id]
    }

    @discardableResult
    func register(item: BarcodeSearchItem, code: String, index: Int) -> Product {
        let id = Self.productId(code: code, index: index)
        let product = makeProduct(id: id, item: item)

        lock.lock()
        products[id] = product
        storedProducts[id] = StoredProduct(id: id, code: code, index: index, item: item)
        let snapshot = Array(storedProducts.values)
        lock.unlock()

        saveStoredProducts(snapshot)
        return product
    }

    private func makeProduct(id: String, item: BarcodeSearchItem) -> Product {
        let ingredients = Self.ingredients(from: item.composition)
        let composition = Self.normalizedComposition(item.composition)
        let hasReliableScore = Self.hasReliableScore(item)
        return Product(
            id: id,
            name: item.name,
            assetName: nil,
            category: Self.category(from: item),
            score: Self.estimatedScore(from: item),
            calories: item.nutrition?.calories ?? 0,
            protein: item.nutrition?.proteins ?? 0,
            fat: item.nutrition?.fats ?? 0,
            carbs: item.nutrition?.carbohydrates ?? 0,
            ingredients: ingredients,
            pros: [],
            cons: [],
            explanation: composition == nil
                ? Self.explanationWithoutComposition(from: item)
                : Self.explanation(from: item),
            recommendation: Self.recommendation(from: item),
            betterAlternative: Self.betterAlternative(from: item),
            remoteImageURL: Self.remoteImageURL(from: item.imageUrl),
            hasReliableScore: hasReliableScore,
            hasNutrition: Self.hasNutrition(item),
            hasCalories: item.nutrition?.calories != nil,
            hasProtein: item.nutrition?.proteins != nil,
            hasFat: item.nutrition?.fats != nil,
            hasCarbs: item.nutrition?.carbohydrates != nil
        )
    }

    private func loadStoredProducts() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let stored = try? JSONDecoder().decode([StoredProduct].self, from: data)
        else { return }

        for storedProduct in stored {
            products[storedProduct.id] = makeProduct(id: storedProduct.id, item: storedProduct.item)
            storedProducts[storedProduct.id] = storedProduct
        }
    }

    private func saveStoredProducts(_ products: [StoredProduct]) {
        guard let data = try? JSONEncoder().encode(products) else { return }
        UserDefaults.standard.set(data, forKey: Self.storageKey)
    }

    private static func remoteImageURL(from imageUrl: String?) -> URL? {
        guard let rawValue = imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawValue.isEmpty
        else { return nil }

        if let absoluteURL = URL(string: rawValue), absoluteURL.scheme != nil {
            return absoluteURL
        }

        return URL(string: rawValue, relativeTo: AppConfig.apiBaseURL)?.absoluteURL
    }

    static func productId(code: String, index: Int) -> String {
        let safeCode = code.filter(\.isNumber)
        return "api-\(safeCode.isEmpty ? code : safeCode)-\(index)"
    }

    private static func ingredients(from composition: String) -> [String] {
        guard let composition = normalizedComposition(composition) else {
            return []
        }

        let separators = CharacterSet(charactersIn: ",;.")
        let items = composition
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return items
    }

    private static func category(from item: BarcodeSearchItem) -> String {
        var parts: [String] = []
        if let manufacturer = item.manufacturer { parts.append(manufacturer) }
        if let packageSize = item.packageSize { parts.append(packageSize) }
        if let country = item.country { parts.append(country) }
        if parts.isEmpty, let gtin = item.gtin { parts.append("GTIN \(gtin)") }
        if parts.isEmpty, let ntin = item.ntin { parts.append("NTIN \(ntin)") }
        return parts.joined(separator: " · ")
    }

    private static func explanation(from item: BarcodeSearchItem) -> String {
        var values = ["Товар найден по штрихкоду."]
        if let gtin = item.gtin { values.append("GTIN: \(gtin).") }
        if let ntin = item.ntin { values.append("NTIN: \(ntin).") }
        if let source = item.nutrition?.source { values.append("КБЖУ: \(source).") }
        if let composition = normalizedComposition(item.composition) {
            values.append("Состав: \(composition)")
        }
        return values.joined(separator: " ")
    }

    private static func explanationWithoutComposition(from item: BarcodeSearchItem) -> String {
        var values = ["Товар найден по штрихкоду."]
        if let gtin = item.gtin { values.append("GTIN: \(gtin).") }
        if let ntin = item.ntin { values.append("NTIN: \(ntin).") }
        if let source = item.nutrition?.source { values.append("КБЖУ получены из \(source).") }
        return values.joined(separator: " ")
    }

    private static func recommendation(from item: BarcodeSearchItem) -> String {
        guard normalizedComposition(item.composition) != nil || hasFullNutrition(item) else { return "" }
        if let sugars = item.nutrition?.sugars, sugars > 7 {
            return "Пей небольшую порцию: сахара \(format(sugars)) г на 100 г."
        }
        if let salt = item.nutrition?.salt, salt >= 1 {
            return "Проверь размер порции: соли \(format(salt)) г на 100 г."
        }
        if normalizedComposition(item.composition) == nil { return "" }
        return "Можно сравнить с вариантом с меньшим сахаром и более коротким составом."
    }

    private static func betterAlternative(from item: BarcodeSearchItem) -> String {
        guard normalizedComposition(item.composition) != nil else { return "" }
        let name = item.name.lowercased()
        if name.contains("tea") || name.contains("напит") || name.contains("сок") {
            return "Вода или чай без сахара"
        }
        if let sugars = item.nutrition?.sugars, sugars > 7 {
            return "Версия без сахара"
        }
        if let proteins = item.nutrition?.proteins, proteins < 3 {
            return "Продукт с большим белком"
        }
        return normalizedComposition(item.composition) == nil ? "" : "Вариант с коротким составом"
    }

    private static func hasReliableScore(_ item: BarcodeSearchItem) -> Bool {
        normalizedComposition(item.composition) != nil || nutritionFieldCount(item) >= 4
    }

    private static func hasFullNutrition(_ item: BarcodeSearchItem) -> Bool {
        nutritionFieldCount(item) >= 4
    }

    private static func nutritionFieldCount(_ item: BarcodeSearchItem) -> Int {
        guard let nutrition = item.nutrition else { return 0 }
        return [
            nutrition.calories,
            nutrition.proteins,
            nutrition.fats,
            nutrition.carbohydrates,
            nutrition.sugars,
            nutrition.salt
        ].compactMap { $0 }.count
    }

    private static func hasNutrition(_ item: BarcodeSearchItem) -> Bool {
        guard let nutrition = item.nutrition else { return false }
        return nutrition.calories != nil ||
            nutrition.proteins != nil ||
            nutrition.fats != nil ||
            nutrition.carbohydrates != nil
    }

    private static func estimatedScore(from item: BarcodeSearchItem) -> Int {
        let text = normalizedComposition(item.composition)?.lowercased() ?? ""
        var score = 76
        if text.contains("сахар") { score -= 12 }
        if text.contains("пальмов") { score -= 10 }
        if text.contains("усилитель") { score -= 8 }
        if text.contains("консервант") { score -= 6 }
        if text.contains("молоко") || text.contains("закваска") || text.contains("овёс") || text.contains("греч") { score += 6 }
        if let sugars = item.nutrition?.sugars, sugars >= 10 { score -= 10 }
        if let sugars = item.nutrition?.sugars, sugars <= 5 { score += 4 }
        if let salt = item.nutrition?.salt, salt >= 1 { score -= 8 }
        if let calories = item.nutrition?.calories, calories <= 50 { score += 4 }
        return min(95, max(35, score))
    }

    private static func normalizedComposition(_ composition: String) -> String? {
        let value = composition.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        let lowered = value.lowercased()
        guard lowered != "состав не найден", lowered != "состав не указан" else { return nil }
        return value
    }

    private static func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}
