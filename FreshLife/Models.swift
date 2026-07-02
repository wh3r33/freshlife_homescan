import Foundation

struct Product: Identifiable, Equatable {
    let id: String
    let name: String
    let assetName: String?
    let category: String
    let score: Int
    let calories: Double
    let protein: Double
    let fat: Double
    let carbs: Double
    let ingredients: [String]
    let pros: [String]
    let cons: [String]
    let explanation: String
    let recommendation: String
    let betterAlternative: String
    let remoteImageURL: URL?
    let hasReliableScore: Bool
    let hasNutrition: Bool
    let hasCalories: Bool
    let hasProtein: Bool
    let hasFat: Bool
    let hasCarbs: Bool
    let backgroundIngredientName: String? = nil
    let backgroundIngredientImage: String? = nil
    let backgroundIngredientOpacity: Double? = nil
    let backgroundIngredientBlur: Double? = nil

    init(
        id: String,
        name: String,
        assetName: String?,
        category: String,
        score: Int,
        calories: Double,
        protein: Double,
        fat: Double,
        carbs: Double,
        ingredients: [String],
        pros: [String],
        cons: [String],
        explanation: String,
        recommendation: String,
        betterAlternative: String,
        remoteImageURL: URL? = nil,
        hasReliableScore: Bool = true,
        hasNutrition: Bool = true,
        hasCalories: Bool = true,
        hasProtein: Bool = true,
        hasFat: Bool = true,
        hasCarbs: Bool = true
    ) {
        self.id = id
        self.name = name
        self.assetName = assetName
        self.category = category
        self.score = score
        self.calories = calories
        self.protein = protein
        self.fat = fat
        self.carbs = carbs
        self.ingredients = ingredients
        self.pros = pros
        self.cons = cons
        self.explanation = explanation
        self.recommendation = recommendation
        self.betterAlternative = betterAlternative
        self.remoteImageURL = remoteImageURL
        self.hasReliableScore = hasReliableScore
        self.hasNutrition = hasNutrition
        self.hasCalories = hasCalories
        self.hasProtein = hasProtein
        self.hasFat = hasFat
        self.hasCarbs = hasCarbs
    }
}

struct ScanRecord: Identifiable, Codable, Equatable {
    let id: UUID
    let productId: String
    var timeLabel: String
    let scannedAt: Date

    init(id: UUID = UUID(), productId: String, timeLabel: String, scannedAt: Date = Date()) {
        self.id = id
        self.productId = productId
        self.timeLabel = timeLabel
        self.scannedAt = scannedAt
    }
}

enum AppScreen: Equatable {
    case home
    case scanner
    case product(String)
    case history
}

enum RatingBand: String, CaseIterable {
    case all
    case good
    case mid
    case bad

    var title: String {
        switch self {
        case .all: "Все"
        case .good: "Хорошие"
        case .mid: "Средние"
        case .bad: "Плохие"
        }
    }
}

let nutritionGoals = ["Похудение", "Набор массы", "Здоровое питание", "Диабетическое питание"]

let freshLifeProducts: [Product] = [
    Product(
        id: "activia",
        name: "Activia натуральный йогурт",
        assetName: "activia",
        category: "Йогурт",
        score: 82,
        calories: 73,
        protein: 4.5,
        fat: 2.9,
        carbs: 8.2,
        ingredients: ["молоко", "сливки", "закваска", "бифидобактерии", "сахар", "клубничное пюре"],
        pros: ["Есть белок и кальций", "Поддерживает микрофлору", "Умеренная калорийность"],
        cons: ["Есть добавленный сахар", "Не подходит при непереносимости лактозы"],
        explanation: "Этот йогурт выглядит хорошим повседневным вариантом: белок и живые культуры помогают сытости, но из-за сахара лучше брать его как десерт.",
        recommendation: "Выбирай натуральную версию без сахара и добавляй ягоды самостоятельно.",
        betterAlternative: "Греческий йогурт без сахара"
    ),
    Product(
        id: "lays",
        name: "Lay's Сметана и зелень",
        assetName: "lays",
        category: "Снеки",
        score: 45,
        calories: 510,
        protein: 6.3,
        fat: 31,
        carbs: 53,
        ingredients: ["картофель", "растительное масло", "соль", "ароматизатор", "усилитель вкуса"],
        pros: ["Быстрый перекус", "Понятный основной ингредиент"],
        cons: ["Много жира", "Высокая калорийность", "Много соли"],
        explanation: "Это продукт для редкого удовольствия. Он быстро добавляет калории, соль и жиры, но почти не дает длительной сытости.",
        recommendation: "Для похудения лучше заменить на запеченный нут, овощные палочки или попкорн без масла.",
        betterAlternative: "Запеченный нут с паприкой"
    ),
    Product(
        id: "bombbar",
        name: "Bombbar",
        assetName: nil,
        category: "Протеиновый батончик",
        score: 78,
        calories: 154,
        protein: 20,
        fat: 6.5,
        carbs: 5.8,
        ingredients: ["молочный белок", "какао", "арахис", "подсластитель"],
        pros: ["Много белка", "Низкий сахар", "Удобно после тренировки"],
        cons: ["Есть подсластители", "Может вызывать дискомфорт ЖКТ"],
        explanation: "Хороший вариант, когда нужен белок в дороге. Для ежедневного питания лучше чередовать с обычной едой.",
        recommendation: "Используй как запасной перекус, а не замену полноценного приема пищи.",
        betterAlternative: "Творог 5% с ягодами"
    ),
    Product(
        id: "uvelka",
        name: "Увелка",
        assetName: nil,
        category: "Крупа",
        score: 91,
        calories: 335,
        protein: 12.6,
        fat: 2.6,
        carbs: 68,
        ingredients: ["гречневая крупа ядрица"],
        pros: ["Цельный продукт", "Много сложных углеводов", "Хорошая сытость"],
        cons: ["Нужно контролировать порцию"],
        explanation: "Гречка - сильный базовый продукт для здорового рациона. Она дает энергию, клетчатку и хорошо сочетается с белком и овощами.",
        recommendation: "Собери тарелку: гречка, курица или рыба, овощи и немного масла.",
        betterAlternative: "Киноа с овощами"
    ),
    Product(
        id: "coca-zero",
        name: "Coca-Cola Zero",
        assetName: nil,
        category: "Напиток",
        score: 58,
        calories: 1,
        protein: 0,
        fat: 0,
        carbs: 0,
        ingredients: ["вода", "краситель", "кислоты", "подсластители", "кофеин", "ароматизаторы"],
        pros: ["Почти нет калорий", "Нет сахара"],
        cons: ["Кислотность", "Кофеин", "Не заменяет воду"],
        explanation: "По калориям напиток не мешает похудению, но он не делает рацион полезнее. Лучше пить иногда и не заменять им воду.",
        recommendation: "Основной напиток - вода, чай или минералка без сахара.",
        betterAlternative: "Газированная вода с лаймом"
    ),
    Product(
        id: "tuna",
        name: "Fortuna Tuna",
        assetName: nil,
        category: "Рыба",
        score: 88,
        calories: 116,
        protein: 25,
        fat: 1.2,
        carbs: 0,
        ingredients: ["тунец", "вода", "соль"],
        pros: ["Очень много белка", "Мало жира", "Без сахара"],
        cons: ["Есть соль", "Не стоит есть слишком часто"],
        explanation: "Отличный белковый продукт для салата или боула. Хорошо подходит для похудения и набора белка без лишних калорий.",
        recommendation: "Сочетай с овощами, крупой и оливковым маслом.",
        betterAlternative: "Лосось на пару"
    ),
    Product(
        id: "snickers",
        name: "Snickers",
        assetName: nil,
        category: "Шоколадный батончик",
        score: 39,
        calories: 488,
        protein: 8.6,
        fat: 24,
        carbs: 60,
        ingredients: ["сахар", "арахис", "глюкозный сироп", "какао", "пальмовое масло", "соль"],
        pros: ["Есть арахис", "Быстро дает энергию"],
        cons: ["Много сахара", "Высокая калорийность", "Мало пользы на порцию"],
        explanation: "Это сладость, а не перекус для здоровья. Он быстро поднимает калории и сахар, поэтому лучше оставлять его для редких случаев.",
        recommendation: "Если хочется сладкого, возьми фрукт и йогурт или темный шоколад 20-30 г.",
        betterAlternative: "Яблоко с арахисовой пастой"
    ),
    Product(
        id: "eggs",
        name: "Яйца С1",
        assetName: nil,
        category: "Белковый продукт",
        score: 89,
        calories: 157,
        protein: 12.7,
        fat: 10.9,
        carbs: 0.7,
        ingredients: ["куриные яйца"],
        pros: ["Полноценный белок", "Хорошая сытость", "Много микронутриентов"],
        cons: ["Есть жиры", "Нужна термообработка"],
        explanation: "Яйца - простой и полезный продукт. Они хорошо насыщают и помогают добрать белок, особенно на завтраке.",
        recommendation: "Сочетай с овощами и цельнозерновым хлебом.",
        betterAlternative: "Омлет с овощами"
    ),
    Product(
        id: "cottage",
        name: "Творог 5%",
        assetName: "tvorog5",
        category: "Молочный продукт",
        score: 86,
        calories: 121,
        protein: 17,
        fat: 5,
        carbs: 2,
        ingredients: ["молоко", "закваска"],
        pros: ["Много белка", "Мало углеводов", "Хорошо насыщает"],
        cons: ["Не подходит при непереносимости лактозы"],
        explanation: "Творог хорошо подходит для похудения и здорового питания: много белка, умеренно калорий и минимум сахара.",
        recommendation: "Добавь ягоды, корицу или орехи вместо сладкого топпинга.",
        betterAlternative: "Скир без сахара"
    )
]

func productById(_ id: String) -> Product? {
    if let dynamicProduct = DynamicProductCatalog.shared.product(id: id) {
        return dynamicProduct
    }
    return freshLifeProducts.first { $0.id == id }
}

func ratingBand(for score: Int) -> RatingBand {
    if score >= 75 { return .good }
    if score >= 55 { return .mid }
    return .bad
}

func betterAlternative(for product: Product) -> Product {
    if product.score < 60 {
        return freshLifeProducts.first { $0.score > 84 } ?? freshLifeProducts[0]
    }
    return freshLifeProducts.first { $0.id != product.id && $0.score >= product.score }
        ?? freshLifeProducts.first { $0.id != product.id }
        ?? product
}
