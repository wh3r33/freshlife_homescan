import Foundation

struct BarcodeSearchItem: Codable, Identifiable, Equatable {
    var id: String { "\(name)-\(composition)-\(imageUrl ?? "")" }
    let name: String
    let manufacturer: String?
    let country: String?
    let gtin: String?
    let ntin: String?
    let tnved: String?
    let composition: String
    let imageUrl: String?
    let volume: BarcodeProductVolume?
    let servingSize: String?
    let packageSize: String?
    let nutrition: BarcodeProductNutrition?

    enum CodingKeys: String, CodingKey {
        case name
        case productName
        case product_name
        case manufacturer
        case brand
        case brands
        case country
        case gtin
        case ntin
        case tnved
        case composition
        case ingredients
        case ingredientsText
        case ingredients_text
        case imageUrl
        case imageURL
        case image_url
        case image
        case volume
        case servingSize
        case serving_size
        case packageSize
        case package_size
        case nutrition
        case nutriments
        case calories
        case energyKcal = "energy-kcal_100g"
        case energyKcal100g = "energy_kcal_100g"
        case proteins
        case protein
        case proteins100g = "proteins_100g"
        case fats
        case fat
        case fat100g = "fat_100g"
        case carbohydrates
        case carbs
        case carbohydrates100g = "carbohydrates_100g"
        case sugars
        case sugars100g = "sugars_100g"
        case salt
        case salt100g = "salt_100g"
    }

    init(name: String, composition: String, imageUrl: String?) {
        self.name = name
        self.manufacturer = nil
        self.country = nil
        self.gtin = nil
        self.ntin = nil
        self.tnved = nil
        self.composition = composition
        self.imageUrl = imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.volume = nil
        self.servingSize = nil
        self.packageSize = nil
        self.nutrition = nil
    }

    init(
        name: String,
        manufacturer: String?,
        country: String?,
        gtin: String?,
        ntin: String?,
        tnved: String?,
        composition: String,
        imageUrl: String?,
        volume: BarcodeProductVolume?,
        servingSize: String?,
        packageSize: String?,
        nutrition: BarcodeProductNutrition?
    ) {
        self.name = name
        self.manufacturer = manufacturer
        self.country = country
        self.gtin = gtin
        self.ntin = ntin
        self.tnved = tnved
        self.composition = composition
        self.imageUrl = imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.volume = volume
        self.servingSize = servingSize
        self.packageSize = packageSize
        self.nutrition = nutrition
    }

    func replacingComposition(_ composition: String) -> BarcodeSearchItem {
        BarcodeSearchItem(
            name: name,
            manufacturer: manufacturer,
            country: country,
            gtin: gtin,
            ntin: ntin,
            tnved: tnved,
            composition: composition,
            imageUrl: imageUrl,
            volume: volume,
            servingSize: servingSize,
            packageSize: packageSize,
            nutrition: nutrition
        )
    }

    func replacingComposition(_ composition: String, nutrition: BarcodeProductNutrition?) -> BarcodeSearchItem {
        BarcodeSearchItem(
            name: name,
            manufacturer: manufacturer,
            country: country,
            gtin: gtin,
            ntin: ntin,
            tnved: tnved,
            composition: composition,
            imageUrl: imageUrl,
            volume: volume,
            servingSize: servingSize,
            packageSize: packageSize,
            nutrition: nutrition ?? self.nutrition
        )
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = Self.firstString(in: container, keys: [.name, .productName, .product_name]) ?? "Товар без названия"
        manufacturer = Self.firstString(in: container, keys: [.manufacturer, .brand, .brands])
        country = (try? container.decode(String.self, forKey: .country))?.nilIfEmpty
        gtin = (try? container.decode(String.self, forKey: .gtin))?.nilIfEmpty
        ntin = (try? container.decode(String.self, forKey: .ntin))?.nilIfEmpty
        tnved = (try? container.decode(String.self, forKey: .tnved))?.nilIfEmpty
        composition = Self.firstString(in: container, keys: [.composition, .ingredients, .ingredientsText, .ingredients_text]) ?? ""
        imageUrl = Self.firstString(in: container, keys: [.imageUrl, .imageURL, .image_url, .image])
        volume = try? container.decode(BarcodeProductVolume.self, forKey: .volume)
        servingSize = Self.firstString(in: container, keys: [.servingSize, .serving_size])
        packageSize = Self.firstString(in: container, keys: [.packageSize, .package_size])
        nutrition = (try? container.decode(BarcodeProductNutrition.self, forKey: .nutrition))
            ?? (try? container.decode(BarcodeProductNutrition.self, forKey: .nutriments))
            ?? BarcodeProductNutrition.fromProductContainer(container)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(manufacturer, forKey: .manufacturer)
        try container.encodeIfPresent(country, forKey: .country)
        try container.encodeIfPresent(gtin, forKey: .gtin)
        try container.encodeIfPresent(ntin, forKey: .ntin)
        try container.encodeIfPresent(tnved, forKey: .tnved)
        try container.encode(composition, forKey: .composition)
        try container.encodeIfPresent(imageUrl, forKey: .imageUrl)
        try container.encodeIfPresent(volume, forKey: .volume)
        try container.encodeIfPresent(servingSize, forKey: .servingSize)
        try container.encodeIfPresent(packageSize, forKey: .packageSize)
        try container.encodeIfPresent(nutrition, forKey: .nutrition)
    }

    private static func firstString(
        in container: KeyedDecodingContainer<CodingKeys>,
        keys: [CodingKeys]
    ) -> String? {
        for key in keys {
            if let value = try? container.decode(String.self, forKey: key),
               let normalized = value.nilIfEmpty {
                return normalized
            }
            if let value = try? container.decode(Double.self, forKey: key) {
                return value.rounded() == value ? String(Int(value)) : String(value)
            }
            if let value = try? container.decode(Int.self, forKey: key) {
                return String(value)
            }
        }
        return nil
    }
}

struct BarcodeProductVolume: Codable, Equatable {
    let value: Double?
    let unit: String?

    enum CodingKeys: String, CodingKey {
        case value
        case unit
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        value = Self.double(in: container, key: .value)
        unit = (try? container.decode(String.self, forKey: .unit))?.nilIfEmpty
    }

    private static func double(in container: KeyedDecodingContainer<CodingKeys>, key: CodingKeys) -> Double? {
        if let value = try? container.decode(Double.self, forKey: key) { return value }
        if let value = try? container.decode(Int.self, forKey: key) { return Double(value) }
        if let value = try? container.decode(String.self, forKey: key) {
            return Double(value.replacingOccurrences(of: ",", with: "."))
        }
        return nil
    }
}

struct BarcodeProductNutrition: Codable, Equatable {
    let calories: Double?
    let proteins: Double?
    let fats: Double?
    let carbohydrates: Double?
    let sugars: Double?
    let salt: Double?
    let unit: String?
    let source: String?

    enum CodingKeys: String, CodingKey {
        case calories
        case energyKcal = "energy-kcal"
        case energyKcal100g = "energy-kcal_100g"
        case energyKcalSnake = "energy_kcal_100g"
        case proteins
        case protein
        case proteins100g = "proteins_100g"
        case fats
        case fat
        case fat100g = "fat_100g"
        case carbohydrates
        case carbs
        case carbohydrates100g = "carbohydrates_100g"
        case sugars
        case sugars100g = "sugars_100g"
        case salt
        case salt100g = "salt_100g"
        case unit
        case source
    }

    init(
        calories: Double?,
        proteins: Double?,
        fats: Double?,
        carbohydrates: Double?,
        sugars: Double?,
        salt: Double?,
        unit: String?,
        source: String?
    ) {
        self.calories = calories
        self.proteins = proteins
        self.fats = fats
        self.carbohydrates = carbohydrates
        self.sugars = sugars
        self.salt = salt
        self.unit = unit
        self.source = source
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        calories = Self.firstDouble(in: container, keys: [.calories, .energyKcal, .energyKcal100g, .energyKcalSnake])
        proteins = Self.firstDouble(in: container, keys: [.proteins, .protein, .proteins100g])
        fats = Self.firstDouble(in: container, keys: [.fats, .fat, .fat100g])
        carbohydrates = Self.firstDouble(in: container, keys: [.carbohydrates, .carbs, .carbohydrates100g])
        sugars = Self.firstDouble(in: container, keys: [.sugars, .sugars100g])
        salt = Self.firstDouble(in: container, keys: [.salt, .salt100g])
        unit = (try? container.decode(String.self, forKey: .unit))?.nilIfEmpty
        source = (try? container.decode(String.self, forKey: .source))?.nilIfEmpty
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(calories, forKey: .calories)
        try container.encodeIfPresent(proteins, forKey: .proteins)
        try container.encodeIfPresent(fats, forKey: .fats)
        try container.encodeIfPresent(carbohydrates, forKey: .carbohydrates)
        try container.encodeIfPresent(sugars, forKey: .sugars)
        try container.encodeIfPresent(salt, forKey: .salt)
        try container.encodeIfPresent(unit, forKey: .unit)
        try container.encodeIfPresent(source, forKey: .source)
    }

    static func fromProductContainer(_ container: KeyedDecodingContainer<BarcodeSearchItem.CodingKeys>) -> BarcodeProductNutrition? {
        let value = BarcodeProductNutrition(
            calories: firstDouble(in: container, keys: [.calories, .energyKcal, .energyKcal100g]),
            proteins: firstDouble(in: container, keys: [.proteins, .protein, .proteins100g]),
            fats: firstDouble(in: container, keys: [.fats, .fat, .fat100g]),
            carbohydrates: firstDouble(in: container, keys: [.carbohydrates, .carbs, .carbohydrates100g]),
            sugars: firstDouble(in: container, keys: [.sugars, .sugars100g]),
            salt: firstDouble(in: container, keys: [.salt, .salt100g]),
            unit: nil,
            source: nil
        )

        return value.hasValues ? value : nil
    }

    private var hasValues: Bool {
        calories != nil || proteins != nil || fats != nil || carbohydrates != nil || sugars != nil || salt != nil
    }

    private static func firstDouble<Key: CodingKey>(
        in container: KeyedDecodingContainer<Key>,
        keys: [Key]
    ) -> Double? {
        for key in keys {
            if let value = try? container.decode(Double.self, forKey: key) { return value }
            if let value = try? container.decode(Int.self, forKey: key) { return Double(value) }
            if let value = try? container.decode(String.self, forKey: key),
               let number = Double(value.replacingOccurrences(of: ",", with: ".")) {
                return number
            }
        }
        return nil
    }
}

struct BarcodeSearchResponse: Codable, Equatable {
    let code: String
    let count: Int
    let items: [BarcodeSearchItem]
}

struct BarcodeProductLookupResponse: Decodable {
    let barcode: String
    let cached: Bool?
    let source: String?
    let product: BarcodeSearchItem

    func searchResponse(fallbackCode: String) -> BarcodeSearchResponse {
        BarcodeSearchResponse(code: barcode.nilIfEmpty ?? fallbackCode, count: 1, items: [product])
    }
}

enum BarcodeSearchError: LocalizedError {
    case invalidURL
    case invalidResponse
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Некорректный адрес API."
        case .invalidResponse:
            return "API вернул неверный ответ."
        case .server(let message):
            return message
        }
    }
}

struct BarcodeSearchService {
    var baseURL = AppConfig.apiBaseURL
    var session: URLSession = .barcodeSearch

    func search(code: String) async throws -> BarcodeSearchResponse {
        let endpoint = baseURL.appendingPathComponent("barcode/search")
        return try await search(code: code, endpoint: endpoint)
    }

    func submitScannedProductData(code: String, item: BarcodeSearchItem) async -> Bool {
        let endpoint = baseURL.appendingPathComponent("barcode/search")
        return await submitProductData(code: code, item: item, endpoint: endpoint, part: .full)
    }

    func submitScannedProductDataParts(code: String, item: BarcodeSearchItem) async -> Bool {
        await submitScannedProductData(code: code, item: item)
    }

    private func submitProductData(
        code: String,
        item: BarcodeSearchItem,
        endpoint: URL,
        part: BarcodeProductDataPart
    ) async -> Bool {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("true", forHTTPHeaderField: "ngrok-skip-browser-warning")
        setNationalCatalogHeaders(on: &request)
        request.timeoutInterval = 12

        let payload = BarcodeProductDataPayload(
            code: code,
            name: item.name,
            manufacturer: item.manufacturer,
            country: item.country,
            gtin: item.gtin,
            ntin: item.ntin,
            tnved: item.tnved,
            composition: item.composition,
            imageUrl: item.imageUrl,
            volume: item.volume,
            servingSize: item.servingSize,
            packageSize: item.packageSize,
            nutrition: item.nutrition,
            source: "ios_ocr",
            part: part.rawValue
        )

        guard let body = try? JSONEncoder().encode(payload) else { return false }
        request.httpBody = body
        guard let (_, response) = try? await session.data(for: request),
              let httpResponse = response as? HTTPURLResponse else {
            return false
        }
        return (200..<300).contains(httpResponse.statusCode)
    }

    private func search(code: String, endpoint: URL) async throws -> BarcodeSearchResponse {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("true", forHTTPHeaderField: "ngrok-skip-browser-warning")
        setNationalCatalogHeaders(on: &request)
        request.timeoutInterval = 30
        request.httpBody = try JSONEncoder().encode(["code": code])

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw BarcodeSearchError.invalidResponse
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            if let apiError = try? JSONDecoder().decode(APIErrorResponse.self, from: data),
               let message = apiError.error ?? apiError.message {
                throw BarcodeSearchError.server(message)
            }
            throw BarcodeSearchError.invalidResponse
        }

        if let wrapped = try? JSONDecoder().decode(BarcodeSearchResponse.self, from: data) {
            return wrapped
        }

        if let lookup = try? JSONDecoder().decode(BarcodeProductLookupResponse.self, from: data) {
            return lookup.searchResponse(fallbackCode: code)
        }

        if let items = try? JSONDecoder().decode([BarcodeSearchItem].self, from: data) {
            return BarcodeSearchResponse(code: code, count: items.count, items: items)
        }

        if let item = try? JSONDecoder().decode(BarcodeSearchItem.self, from: data) {
            return BarcodeSearchResponse(code: code, count: 1, items: [item])
        }

        throw BarcodeSearchError.invalidResponse
    }

    private func setNationalCatalogHeaders(on request: inout URLRequest) {
        guard let apiKey = AppConfig.nationalCatalogAPIKey else { return }
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    }
}

private enum BarcodeProductDataPart: String {
    case full
}

private struct BarcodeProductDataPayload: Encodable {
    let code: String
    let name: String
    let manufacturer: String?
    let country: String?
    let gtin: String?
    let ntin: String?
    let tnved: String?
    let composition: String
    let imageUrl: String?
    let volume: BarcodeProductVolume?
    let servingSize: String?
    let packageSize: String?
    let nutrition: BarcodeProductNutrition?
    let source: String
    let part: String
}

private extension URLSession {
    static let barcodeSearch: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 30
        return URLSession(configuration: configuration)
    }()
}

struct APIErrorResponse: Decodable {
    let error: String?
    let message: String?
}

enum AppConfig {
    static var apiBaseURL: URL {
        if let rawValue = Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String,
           let url = URL(string: rawValue.trimmingCharacters(in: .whitespacesAndNewlines)),
           !rawValue.isEmpty {
            return url
        }

        return URL(string: "https://fastapi-production-a43f.up.railway.app")!
    }

    static var nationalCatalogAPIKey: String? {
        guard let rawValue = Bundle.main.object(forInfoDictionaryKey: "NATIONAL_CATALOG_API_KEY") as? String else {
            return nil
        }

        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
