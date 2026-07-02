import Foundation

@MainActor
final class AppViewModel: ObservableObject {
    @Published var screen: AppScreen = .home
    @Published var history: [ScanRecord] = []
    @Published var filter: RatingBand = .all
    @Published var answer = ""
    @Published var question = ""
    @Published var showGoalPicker = false
    @Published var showAlternative = false
    @Published var scanning = false
    @Published var goal: String {
        didSet {
            UserDefaults.standard.set(goal, forKey: Self.goalKey)
        }
    }

    private static let goalKey = "freshlife_goal"
    private static let historyKey = "freshlife_history_ios"

    init() {
        goal = UserDefaults.standard.string(forKey: Self.goalKey) ?? "Здоровое питание"
        loadHistory()
    }

    var activeTab: AppScreen {
        if case .scanner = screen { return .scanner }
        return .home
    }

    var recentHistory: [ScanRecord] {
        Array(history.filter { productById($0.productId) != nil }.prefix(4))
    }

    var filteredHistory: [ScanRecord] {
        history.filter { record in
            guard let product = productById(record.productId) else { return false }
            guard filter != .all else { return true }
            guard product.hasReliableScore else { return false }
            return ratingBand(for: product.score) == filter
        }
    }

    func go(_ destination: AppScreen) {
        screen = destination
        scanning = false
        showGoalPicker = false
        showAlternative = false
    }

    func selectGoal(_ value: String) {
        goal = value
        showGoalPicker = false
    }

    func askAssistant() {
        answer = Self.aiAnswer(for: question)
        question = ""
    }

    func scanProduct() {
        guard !scanning else { return }
        scanning = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self else { return }
            let scannable = freshLifeProducts.filter { $0.assetName != nil }
            let product = scannable.randomElement() ?? freshLifeProducts[0]
            self.addScan(product.id)
            self.go(.product(product.id))
        }
    }

    func addScan(_ productId: String) {
        var records = history.filter { $0.productId != productId }
        records.insert(ScanRecord(productId: productId, timeLabel: "Только что"), at: 0)
        history = Array(records.prefix(24))
        saveHistory()
    }

    private func loadHistory() {
        guard let data = UserDefaults.standard.data(forKey: Self.historyKey),
              let saved = try? JSONDecoder().decode([ScanRecord].self, from: data)
        else {
            history = []
            saveHistory()
            return
        }

        history = saved.filter { record in
            DynamicProductCatalog.shared.product(id: record.productId) != nil ||
            freshLifeProducts.contains { $0.id == record.productId }
        }
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Self.historyKey)
        }
    }

    private static func aiAnswer(for question: String) -> String {
        let text = question.lowercased()
        if text.contains("сах") || text.contains("слад") {
            return "В составе слишком много сахара. Для ежедневного рациона лучше выбрать продукт без добавленного сахара."
        }
        if text.contains("диет") || text.contains("похуд") {
            return "Да, продукт может подойти для похудения, если в порции достаточно белка и нет избытка сахара или масла."
        }
        if text.contains("альтернатив") {
            return "Лучше выбрать альтернативу с коротким составом, высоким белком и клетчаткой."
        }
        return [
            "Да, этот продукт подходит для похудения, если держать порцию под контролем.",
            "В составе слишком много сахара. Лучше сравнить с вариантом без сиропов.",
            "Лучше выбрать альтернативу с большим количеством белка и меньшей калорийностью."
        ].randomElement() ?? "Смотри на белок, сахар, жиры и размер порции."
    }
}
