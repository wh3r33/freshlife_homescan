import SwiftUI
import UIKit

private enum AppTheme {
    static let screenPadding: CGFloat = 20
    static let ink = Color(hex: 0x12323A)
    static let muted = Color(hex: 0x52666D)
    static let placeholder = Color(hex: 0x7A7A7A)
    static let violet = Color(hex: 0x0891B2)
    static let violetDeep = Color(hex: 0x06748F)
    static let violetSoft = Color(hex: 0xD7F7FB)
    static let lilac = Color(hex: 0xECFEFF)
    static let mint = Color(hex: 0xDDFBE9)
    static let lime = Color(hex: 0x34D399)
    static let scanStart = Color(hex: 0xECFEFF)
    static let scanEnd = Color(hex: 0xDDFBE9)
    static let surface = Color.white.opacity(0.92)
    static let stroke = Color(hex: 0xBFEAF0).opacity(0.86)
}

struct ContentView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var viewModel = AppViewModel()
    @FocusState private var isQuestionFocused: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            AppBackground()

            ScrollView(showsIndicators: false) {
                Group {
                    switch viewModel.screen {
                    case .home:
                        ContentWrapper {
                            HomeView(
                                goal: viewModel.goal,
                                answer: viewModel.answer,
                                question: $viewModel.question,
                                showGoalPicker: $viewModel.showGoalPicker,
                                isQuestionFocused: $isQuestionFocused,
                                recent: viewModel.recentHistory,
                                onGoalSelected: viewModel.selectGoal,
                                onAsk: viewModel.askAssistant,
                                onOpenScanner: { go(.scanner) },
                                onOpenHistory: { go(.history) },
                                onProduct: { go(.product($0)) }
                            )
                        }
                    case .scanner:
                        ContentWrapper {
                            ScannerView(
                                scanning: viewModel.scanning,
                                onHistory: { go(.history) },
                                onScan: viewModel.scanProduct,
                                onProductFound: { productId in
                                    viewModel.addScan(productId)
                                    go(.product(productId))
                                }
                            )
                        }
                    case .product(let id):
                        ContentWrapper {
                            if let product = productById(id) {
                                ProductDetailView(
                                    product: product,
                                    showAlternative: viewModel.showAlternative,
                                    onBack: { go(.home) },
                                    onScanner: { go(.scanner) },
                                    onAlternative: { viewModel.showAlternative = true }
                                )
                            } else {
                                MissingProductView(
                                    onBack: { go(.history) },
                                    onScanner: { go(.scanner) }
                                )
                            }
                        }
                    case .history:
                        ContentWrapper {
                            HistoryView(
                                records: viewModel.filteredHistory,
                                filter: $viewModel.filter,
                                onBack: { go(.home) },
                                onProduct: { go(.product($0)) }
                            )
                        }
                    }
                }
                .padding(.top, 22)
                .padding(.bottom, 140)
                .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .center)))
                .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.86), value: viewModel.screen)
            }
            .scrollDismissesKeyboard(.interactively)

            if !isQuestionFocused {
                BottomTabs(
                    active: viewModel.activeTab,
                    onHome: { go(.home) },
                    onScanner: { go(.scanner) }
                )
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86), value: isQuestionFocused)
        .sheet(isPresented: $viewModel.showGoalPicker) {
            GoalPickerSheet(selectedGoal: viewModel.goal, onSelect: viewModel.selectGoal)
                .presentationDetents([.height(390)])
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(36)
        }
        .dynamicTypeSize(.medium)
    }

    private func go(_ destination: AppScreen) {
        isQuestionFocused = false
        viewModel.go(destination)
    }
}

private struct ContentWrapper<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .top)
            .padding(.horizontal, AppTheme.screenPadding)
            .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct HomeView: View {
    let goal: String
    let answer: String
    @Binding var question: String
    @Binding var showGoalPicker: Bool
    var isQuestionFocused: FocusState<Bool>.Binding
    let recent: [ScanRecord]
    let onGoalSelected: (String) -> Void
    let onAsk: () -> Void
    let onOpenScanner: () -> Void
    let onOpenHistory: () -> Void
    let onProduct: (String) -> Void

    var body: some View {
        VStack(spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Привет")
                        .font(.system(size: 36, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.74)
                    Text("Давай разберем, что в твоем продукте")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AppTheme.muted)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }

            Button(action: onOpenScanner) {
                HStack(spacing: 14) {
                    IconTile(systemName: "barcode.viewfinder")
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Сканировать продукт")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(AppTheme.ink)
                        Text("Наведи камеру на штрихкод")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(AppTheme.muted)
                    }
                    Spacer()
                    CircleIcon(systemName: "chevron.right", filled: true)
                }
                .padding(22)
                .frame(maxWidth: .infinity, minHeight: 148)
                .background(
                    LinearGradient(colors: [AppTheme.scanStart, AppTheme.scanEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
                        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                )
                .overlay(HomeCardFrame(cornerRadius: 34, tint: AppTheme.violet.opacity(0.28)))
                .shadow(color: AppTheme.violet.opacity(0.22), radius: 32, y: 18)
                .shadow(color: Color.black.opacity(0.06), radius: 14, y: 8)
            }
            .buttonStyle(ScaleButtonStyle())
            .hoverEffect(.lift)

            HStack {
                Text("Недавние сканирования")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(AppTheme.ink)
                Spacer()
                Button("История", action: onOpenHistory)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AppTheme.violet)
            }
            .padding(.top, 10)
            .padding(.bottom, 2)

            if recent.isEmpty {
                EmptyState(
                    text: "Сканирований нет",
                    systemName: "barcode.viewfinder",
                    actionTitle: "Сканировать",
                    action: onOpenScanner
                )
            } else {
                VStack(spacing: 12) {
                    ForEach(recent) { record in
                        if let product = productById(record.productId) {
                            ProductRow(record: record, product: product) {
                                onProduct(record.productId)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct GoalPickerSheet: View {
    let selectedGoal: String
    let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.99, green: 0.99, blue: 1.00),
                    AppTheme.lilac.opacity(0.72),
                    Color.white
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 18) {
                Capsule()
                    .fill(Color.black.opacity(0.14))
                    .frame(width: 42, height: 5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Цель питания")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text("Выбери режим, под который FreshLife будет оценивать продукты.")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.muted)
                        .lineLimit(2)
                }

                VStack(spacing: 10) {
                    ForEach(nutritionGoals, id: \.self) { goal in
                        GoalOptionRow(
                            title: goal,
                            subtitle: subtitle(for: goal),
                            icon: icon(for: goal),
                            color: color(for: goal),
                            selected: goal == selectedGoal
                        ) {
                            onSelect(goal)
                            dismiss()
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
    }

    private func icon(for goal: String) -> String {
        switch goal {
        case "Похудение":
            return "figure.walk"
        case "Набор массы":
            return "dumbbell.fill"
        case "Здоровое питание":
            return "leaf.fill"
        case "Диабетическое питание":
            return "drop.fill"
        default:
            return "sparkles"
        }
    }

    private func subtitle(for goal: String) -> String {
        switch goal {
        case "Похудение":
            return "Меньше сахара, больше белка и контроль калорий"
        case "Набор массы":
            return "Фокус на энергии, белке и питательности"
        case "Здоровое питание":
            return "Сбалансированный выбор на каждый день"
        case "Диабетическое питание":
            return "Осторожнее с сахаром и быстрыми углеводами"
        default:
            return "Персональная оценка продуктов"
        }
    }

    private func color(for goal: String) -> Color {
        switch goal {
        case "Похудение":
            return AppTheme.violet
        case "Набор массы":
            return Color(hex: 0xFF8A3D)
        case "Здоровое питание":
            return Color(hex: 0x43B66F)
        case "Диабетическое питание":
            return Color(hex: 0x3E8BFF)
        default:
            return AppTheme.violet
        }
    }
}

private struct GoalOptionRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(color.opacity(selected ? 0.18 : 0.11))
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(color)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.muted)
                        .lineLimit(2)
                }

                Spacer(minLength: 10)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(selected ? AppTheme.violet : Color.black.opacity(0.16))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 70)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white.opacity(selected ? 0.92 : 0.76))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(selected ? AppTheme.violet.opacity(0.30) : Color.white.opacity(0.78), lineWidth: 1)
            )
            .shadow(color: selected ? AppTheme.violet.opacity(0.16) : Color.black.opacity(0.05), radius: selected ? 18 : 10, y: selected ? 9 : 5)
        }
        .buttonStyle(ScaleButtonStyle(scale: 0.985))
    }
}

private struct AssistantCard: View {
    @Binding var question: String
    let answer: String
    var isQuestionFocused: FocusState<Bool>.Binding
    let onAsk: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 7) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(AppTheme.ink)
                        TypewriterErasingText(
                            "Спроси о продуктах",
                            isActive: !isQuestionFocused.wrappedValue
                        )
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Спроси о продуктах")
                    Text("AI-ассистент подскажет, что выбрать")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.muted)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer()
                Image("Robot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 126, height: 126)
                    .layoutPriority(1)
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppTheme.muted)
                TextField(
                    "",
                    text: $question,
                    prompt: Text("Напиши вопрос, например: «Можно ли это на диете?»")
                        .foregroundStyle(AppTheme.placeholder)
                )
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppTheme.ink)
                    .focused(isQuestionFocused)
                    .submitLabel(.send)
                    .onSubmit(onAsk)
                    .padding(.vertical, 2)
                Button(action: onAsk) {
                    Image(systemName: "paperplane")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 50, height: 50)
                        .background(
                            LinearGradient(
                                colors: [AppTheme.violet, AppTheme.violetDeep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Circle()
                        )
                        .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))
                        .shadow(color: AppTheme.violet.opacity(0.24), radius: 14, y: 8)
                }
                .disabled(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.48 : 1)
                .buttonStyle(ScaleButtonStyle(scale: 0.92))
            }
            .padding(.leading, 20)
            .padding(.trailing, 8)
            .frame(height: 66)
            .background(Color.white, in: Capsule())
            .overlay(Capsule().stroke(Color.black.opacity(0.08), lineWidth: 1))
            .overlay(Capsule().stroke(Color.white.opacity(0.92), lineWidth: 1).padding(1))
            .shadow(color: Color.black.opacity(0.05), radius: 12, y: 6)

            if !answer.isEmpty {
                Text(answer)
                    .font(.system(size: 14))
                    .foregroundStyle(AppTheme.ink.opacity(0.82))
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.70), lineWidth: 1))
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, minHeight: 246, alignment: .topLeading)
        .background(
            ZStack(alignment: .bottomTrailing) {
                LinearGradient(colors: [Color(red: 0.96, green: 1.00, blue: 0.84), AppTheme.mint], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(AppTheme.violet.opacity(0.13))
                    .frame(width: 150, height: 150)
                    .offset(x: 24, y: 54)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(HomeCardFrame(cornerRadius: 34, tint: AppTheme.violet.opacity(0.20)))
        .shadow(color: AppTheme.violet.opacity(0.12), radius: 28, y: 16)
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: answer.isEmpty)
    }
}

private struct TypewriterErasingText: View {
    let fullText: String
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visibleText = ""
    @State private var showCursor = true

    init(_ fullText: String, isActive: Bool = true) {
        self.fullText = fullText
        self.isActive = isActive
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(reduceMotion || !isActive ? fullText : visibleText)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.86)

            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(AppTheme.violetDeep)
                .frame(width: 2.5, height: 19)
                .opacity(reduceMotion || !isActive ? 0 : (showCursor ? 1 : 0.12))
                .offset(y: 3)
        }
        .frame(minWidth: 178, alignment: .leading)
        .task(id: "\(fullText)-\(isActive)-\(reduceMotion)") {
            guard isActive && !reduceMotion else {
                visibleText = fullText
                showCursor = false
                return
            }

            showCursor = true
            await animateTypingLoop()
        }
    }

    private func animateTypingLoop() async {
        let characters = Array(fullText)

        while !Task.isCancelled {
            visibleText = ""

            for index in characters.indices {
                guard !Task.isCancelled else { return }
                visibleText = String(characters[...index])
                await sleep(0.052)
            }

            await blinkCursor(times: 3, interval: 0.22)
            await sleep(0.55)

            for count in stride(from: characters.count - 1, through: 0, by: -1) {
                guard !Task.isCancelled else { return }
                visibleText = String(characters.prefix(count))
                await sleep(0.032)
            }

            await blinkCursor(times: 2, interval: 0.18)
            await sleep(0.28)
        }
    }

    private func blinkCursor(times: Int, interval: Double) async {
        for _ in 0..<times {
            guard !Task.isCancelled else { return }
            showCursor = false
            await sleep(interval)
            showCursor = true
            await sleep(interval)
        }
    }

    private func sleep(_ seconds: Double) async {
        let nanoseconds = UInt64(seconds * 1_000_000_000)
        try? await Task.sleep(nanoseconds: nanoseconds)
    }
}

private struct HomeCardFrame: View {
    let cornerRadius: CGFloat
    var tint: Color = AppTheme.violet.opacity(0.18)

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .stroke(
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.10),
                        tint,
                        Color.white.opacity(0.86)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.35
            )
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.72), tint.opacity(0.80), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 2.2)
                    .padding(.vertical, 20)
                    .padding(.leading, 1)
            }
            .overlay(alignment: .trailing) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.clear, tint.opacity(0.62), Color.white.opacity(0.56)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 2.2)
                    .padding(.vertical, 20)
                    .padding(.trailing, 1)
            }
            .allowsHitTesting(false)
    }
}

private struct ScannerView: View {
    let scanning: Bool
    let onHistory: () -> Void
    let onScan: () -> Void
    let onProductFound: (String) -> Void

    var body: some View {
        VStack(spacing: 16) {
            BarcodeScannerView(onHistory: onHistory, onProductFound: onProductFound)
            if scanning {
                HStack {
                    ProgressView()
                    Text("Сверяем состав, КБЖУ и рейтинг...")
                        .font(.system(size: 14, weight: .semibold))
                }
                .padding(16)
                .frame(maxWidth: .infinity)
                .glassCard(cornerRadius: 24)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct ProductDetailView: View {
    let product: Product
    let showAlternative: Bool
    let onBack: () -> Void
    let onScanner: () -> Void
    let onAlternative: () -> Void

    private var alternative: Product { betterAlternative(for: product) }
    private var hasComposition: Bool {
        !product.ingredients.isEmpty
    }
    private var hasFullNutrition: Bool {
        [product.hasCalories, product.hasProtein, product.hasFat, product.hasCarbs].filter { $0 }.count >= 4
    }
    private var hasAnalysis: Bool {
        hasComposition || hasFullNutrition
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button(action: onBack) { CircleIcon(systemName: "chevron.left") }
                Spacer()
                Button("Сканер", action: onScanner)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AppTheme.violet)
            }

            ProductReferenceCard(product: product)
            if product.hasNutrition {
                NutritionStrip(product: product)
            }

            if hasComposition {
                InfoCard(title: "Состав") {
                    FlowTags(items: product.ingredients)
                }
            }

            InfoCard(title: hasAnalysis ? "AI-анализ состава" : "Недостаточно данных") {
                if hasAnalysis {
                    VStack(alignment: .leading, spacing: 10) {
                        if !product.explanation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text(product.explanation)
                                .foregroundStyle(AppTheme.ink)
                        }
                        if !product.recommendation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("Рекомендация: \(product.recommendation)")
                                .fontWeight(.bold)
                                .foregroundStyle(AppTheme.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(AppTheme.lilac.opacity(0.72), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                    }
                    .font(.system(size: 14, weight: .semibold))
                } else {
                    Text("Товар найден по штрихкоду, но состав и пищевая ценность отсутствуют в базе.")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.ink)
                }
            }

            if hasComposition {
                InfoCard(title: "Халяль-анализ") {
                    HalalAnalysisCard(product: product)
                }
            }

            if !product.betterAlternative.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                InfoCard(title: "Полезные аналоги") {
                    VStack(spacing: 12) {
                        Button("Найти аналог", action: onAlternative)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(AppTheme.violet, in: Capsule())

                        if showAlternative {
                            HStack(spacing: 12) {
                                ProductImage(product: alternative, size: 68)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(product.betterAlternative)
                                        .font(.system(size: 17, weight: .bold))
                                    if !alternative.category.isEmpty {
                                        Text(alternative.category)
                                            .font(.system(size: 14))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                if alternative.hasReliableScore {
                                    RatingPill(score: alternative.score)
                                }
                            }
                            .padding(12)
                            .background(Color.white.opacity(0.58), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct MissingProductView: View {
    let onBack: () -> Void
    let onScanner: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button(action: onBack) { CircleIcon(systemName: "chevron.left") }
                Spacer()
                Button("Сканер", action: onScanner)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AppTheme.violet)
            }

            EmptyState(
                text: "Товар больше недоступен в истории.",
                systemName: "shippingbox",
                actionTitle: "Сканировать снова",
                action: onScanner
            )
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct HistoryView: View {
    let records: [ScanRecord]
    @Binding var filter: RatingBand
    let onBack: () -> Void
    let onProduct: (String) -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("История")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.muted)
                    Text("Все сканирования")
                        .font(.system(size: 31, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                }
                Spacer()
                Button(action: onBack) { CircleIcon(systemName: "chevron.left") }
            }

            Picker("Фильтр", selection: $filter) {
                ForEach(RatingBand.allCases, id: \.self) { band in
                    Text(band.title).tag(band)
                }
            }
            .pickerStyle(.segmented)
            .tint(AppTheme.violet)

            if records.isEmpty {
                EmptyState(
                    text: "В этом фильтре пока нет продуктов.",
                    systemName: "line.3.horizontal.decrease.circle",
                    actionTitle: filter == .all ? nil : "Показать все",
                    action: filter == .all ? nil : { filter = .all }
                )
            } else {
                VStack(spacing: 10) {
                    ForEach(records) { record in
                        if let product = productById(record.productId) {
                            ProductRow(record: record, product: product) { onProduct(record.productId) }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct ProductRow: View {
    let record: ScanRecord
    let product: Product
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 14) {
                ProductImage(product: product, size: 76)
                VStack(alignment: .leading, spacing: 5) {
                    Text(product.name)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.ink)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if product.category.isEmpty {
                        Text(record.timeLabel)
                            .font(.system(size: 14))
                            .foregroundStyle(AppTheme.muted)
                            .lineLimit(1)
                    } else {
                        Text("\(product.category) · \(record.timeLabel)")
                            .font(.system(size: 14))
                            .foregroundStyle(AppTheme.muted)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if product.hasReliableScore {
                    RatingPill(score: product.score)
                        .frame(width: 58, alignment: .trailing)
                } else {
                    Text("—")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.muted)
                        .frame(width: 46, height: 42)
                        .background(AppTheme.lilac.opacity(0.74), in: Capsule())
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(AppTheme.muted)
                    .frame(width: 18, height: 44, alignment: .center)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 104)
            .glassCard(cornerRadius: 24)
        }
        .buttonStyle(ScaleButtonStyle(scale: 0.985))
    }
}

private struct ProductReferenceCard: View {
    let product: Product

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                ProductHeroImage(product: product)
                    .frame(height: UIScreen.main.bounds.height * 0.37)
                    .zIndex(0)

                ScoreRing(score: product.hasReliableScore ? product.score : nil)
                    .padding(10)
                    .background(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.96), AppTheme.lilac.opacity(0.78)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                    .overlay(Circle().stroke(Color.white.opacity(0.88), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.09), radius: 16, y: 9)
                    .shadow(color: (product.hasReliableScore ? ratingColor(product.score) : AppTheme.violet).opacity(0.16), radius: 16, y: 8)
                    .offset(y: 46)
                    .zIndex(2)
            }
            .padding(.top, 4)
            .padding(.bottom, 48)

            if !product.category.isEmpty {
                Text(product.category)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.muted)
            }

            Text(product.name)
                .font(.system(size: product.name.count > 42 ? 24 : 30, weight: .black, design: .rounded))
                .foregroundStyle(AppTheme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(5)
                .minimumScaleFactor(0.62)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)

            ProductSignalPills(product: product)
                .padding(.top, 2)

            VStack(spacing: 3) {
                Text(product.hasReliableScore ? scoreVerdict(product.score) : "Недостаточно данных")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(product.hasReliableScore ? ratingColor(product.score) : AppTheme.muted)
                if !product.recommendation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(product.recommendation)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.muted)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
    }
}

private struct ProductHeroImage: View {
    let product: Product

    var body: some View {
        let ingredient = backgroundIngredient(for: product)

        ZStack {
            BackgroundIngredientView(ingredient: ingredient)
                .frame(width: 230, height: 285)
                .scaleEffect(ingredient.scale)
                .opacity(ingredient.opacity)
                .blur(radius: ingredient.blur)
                .offset(x: ingredient.side == .right ? 86 : -86, y: 0)
                .zIndex(1)

            if let remoteImageURL = product.remoteImageURL {
                BackgroundRemovedRemoteProductImage(url: remoteImageURL, fallbackSystemName: fallbackIcon(for: product.category))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 2)
                .shadow(color: Color.black.opacity(0.13), radius: 22, y: 18)
                .shadow(color: AppTheme.violet.opacity(0.12), radius: 26, y: 12)
                .zIndex(3)
            } else if let assetName = product.assetName {
                BackgroundRemovedProductImage(assetName: assetName)
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 2)
                    .shadow(color: Color.black.opacity(0.13), radius: 22, y: 18)
                    .shadow(color: AppTheme.violet.opacity(0.12), radius: 26, y: 12)
                    .zIndex(3)
            } else {
                Image(systemName: fallbackIcon(for: product.category))
                    .font(.system(size: 92, weight: .semibold))
                    .foregroundStyle(AppTheme.violet)
                    .frame(width: 220, height: 190)
                    .zIndex(3)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct ProductSignalPills: View {
    let product: Product

    private var signals: [(String, String, Color)] {
        var values: [(String, String, Color)] = []
        if product.hasNutrition {
            if product.hasCalories {
                values.append(("\(Int(product.calories.rounded())) ккал", "flame.fill", Color(hex: 0xFF5A2E)))
            }
            if product.hasProtein, product.protein >= 5 {
                values.append(("белок \(format(product.protein)) г", "bolt.heart.fill", Color(red: 0.20, green: 0.48, blue: 0.30)))
            }
            if product.hasCarbs, product.carbs >= 12 {
                values.append(("углеводы \(format(product.carbs)) г", "chart.bar.fill", Color(red: 0.76, green: 0.42, blue: 0.12)))
            }
        }
        if !product.ingredients.isEmpty {
            values.append(("состав есть", "text.page.fill", AppTheme.violet))
        }
        return Array(values.prefix(3))
    }

    var body: some View {
        if !signals.isEmpty {
            HStack(spacing: 8) {
                ForEach(signals, id: \.0) { signal in
                    Label(signal.0, systemImage: signal.1)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(signal.2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.72), in: Capsule())
                        .overlay(Capsule().stroke(signal.2.opacity(0.18), lineWidth: 1))
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }
}

private struct BackgroundRemovedRemoteProductImage: View {
    let url: URL
    let fallbackSystemName: String
    @State private var image: UIImage?
    @State private var isLoading = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .transition(.opacity)
            } else if isLoading {
                ProgressView()
                    .tint(AppTheme.violetDeep)
            } else {
                Image(systemName: fallbackSystemName)
                    .font(.system(size: 92, weight: .semibold))
                    .foregroundStyle(AppTheme.violet)
            }
        }
        .task(id: url) {
            await loadImage()
        }
    }

    private func loadImage() async {
        guard image == nil else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let remoteImage = UIImage(data: data) else { return }
            let processed = await ProductImageProcessingService.foregroundImage(
                from: remoteImage,
                cacheKey: "remote-\(url.absoluteString)"
            )
            image = processed ?? remoteImage
        } catch {
            image = nil
        }
    }
}

private struct BackgroundIngredient {
    enum Side {
        case left
        case right
    }

    let name: String
    let image: String
    let opacity: Double
    let blur: CGFloat
    let scale: CGFloat
    let side: Side
}

private struct BackgroundIngredientView: View {
    let ingredient: BackgroundIngredient

    var body: some View {
        ZStack {
            switch ingredient.image {
            case "milk_bottle":
                MilkBottleIngredient()
            case "potato":
                PotatoIngredient()
            case "cocoa":
                CocoaIngredient()
            case "wheat":
                WheatIngredient()
            case "apple":
                AppleIngredient()
            case "sugar":
                SugarIngredient()
            case "water_ice":
                IceIngredient()
            case "meat_neutral":
                NeutralProteinIngredient()
            default:
                AbstractIngredient()
            }
        }
        .accessibilityHidden(true)
    }
}

private struct MilkBottleIngredient: View {
    var body: some View {
        ZStack {
            Ellipse()
                .fill(AppTheme.violet.opacity(0.26))
                .frame(width: 150, height: 210)
                .blur(radius: 18)

            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [Color.white.opacity(1), Color(hex: 0xC8DCFF).opacity(0.92)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: 58, height: 58)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0x9DB8F2).opacity(0.70), lineWidth: 2))
                RoundedRectangle(cornerRadius: 36, style: .continuous)
                    .fill(LinearGradient(colors: [Color.white.opacity(1), Color(hex: 0xEEF4FF).opacity(0.96), Color(hex: 0xBFD5FF).opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 112, height: 184)
                    .overlay(alignment: .topLeading) {
                        Capsule()
                            .fill(Color.white.opacity(0.86))
                            .frame(width: 18, height: 130)
                            .padding(.leading, 24)
                            .padding(.top, 22)
                    }
                    .overlay(RoundedRectangle(cornerRadius: 36, style: .continuous).stroke(Color(hex: 0x9DB8F2).opacity(0.70), lineWidth: 2))
            }
        }
    }
}

private struct PotatoIngredient: View {
    var body: some View {
        ZStack {
            potato(width: 112, height: 86, angle: -12, x: -24, y: 18)
            potato(width: 98, height: 76, angle: 18, x: 32, y: -18)
            potato(width: 88, height: 70, angle: 2, x: 18, y: 36)
        }
    }

    private func potato(width: CGFloat, height: CGFloat, angle: Double, x: CGFloat, y: CGFloat) -> some View {
        Ellipse()
            .fill(LinearGradient(colors: [Color(hex: 0xD9A76E), Color(hex: 0xB77A42)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: width, height: height)
            .overlay {
                ForEach(0..<6, id: \.self) { index in
                    Circle()
                        .fill(Color(hex: 0x80542D).opacity(0.28))
                        .frame(width: 5, height: 5)
                        .offset(x: CGFloat((index % 3) * 20 - 20), y: CGFloat((index / 3) * 18 - 8))
                }
            }
            .rotationEffect(.degrees(angle))
            .offset(x: x, y: y)
    }
}

private struct CocoaIngredient: View {
    var body: some View {
        ZStack {
            ForEach(0..<9, id: \.self) { index in
                Capsule()
                    .fill(LinearGradient(colors: [Color(hex: 0x7A3F25), Color(hex: 0x3E1E13)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 28, height: 48)
                    .overlay(Capsule().stroke(Color.white.opacity(0.20), lineWidth: 1))
                    .rotationEffect(.degrees(Double(index) * 24 - 45))
                    .offset(x: CGFloat((index % 3) - 1) * 38, y: CGFloat((index / 3) - 1) * 36)
            }
        }
    }
}

private struct WheatIngredient: View {
    var body: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { index in
                WheatStalk()
                    .frame(width: 34, height: 190)
                    .rotationEffect(.degrees(Double(index - 2) * 10))
                    .offset(x: CGFloat(index - 2) * 18, y: CGFloat(abs(index - 2)) * 6)
            }
        }
    }
}

private struct WheatStalk: View {
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: -3) {
                ForEach(0..<7, id: \.self) { index in
                    HStack(spacing: -2) {
                        Capsule()
                            .fill(Color(hex: 0xD9A739))
                            .frame(width: 10, height: 25)
                            .rotationEffect(.degrees(-34))
                        Capsule()
                            .fill(Color(hex: 0xF0C95E))
                            .frame(width: 10, height: 25)
                            .rotationEffect(.degrees(34))
                    }
                    .offset(y: CGFloat(index) * -1.5)
                }
            }
            Rectangle()
                .fill(Color(hex: 0xC59028))
                .frame(width: 3, height: 92)
        }
    }
}

private struct AppleIngredient: View {
    var body: some View {
        ZStack {
            apple(x: -22, y: 8, scale: 1.0)
            apple(x: 34, y: -22, scale: 0.84)
            Circle()
                .trim(from: 0.08, to: 0.92)
                .stroke(Color.white.opacity(0.75), lineWidth: 16)
                .frame(width: 74, height: 74)
                .offset(x: 22, y: 42)
        }
    }

    private func apple(x: CGFloat, y: CGFloat, scale: CGFloat) -> some View {
        ZStack(alignment: .top) {
            Circle()
                .fill(LinearGradient(colors: [Color(hex: 0xFF6A57), Color(hex: 0xB91F2D)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 82, height: 82)
            Capsule()
                .fill(Color(hex: 0x6C3A20))
                .frame(width: 8, height: 24)
                .offset(y: -14)
            Ellipse()
                .fill(Color(hex: 0x78C850))
                .frame(width: 28, height: 14)
                .rotationEffect(.degrees(-24))
                .offset(x: 18, y: -7)
        }
        .scaleEffect(scale)
        .offset(x: x, y: y)
    }
}

private struct SugarIngredient: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(AppTheme.violet.opacity(0.24))
                .frame(width: 168, height: 168)
                .blur(radius: 18)
            ForEach(0..<7, id: \.self) { index in
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(LinearGradient(colors: [Color.white, Color(hex: 0xDAD0FF)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 54, height: 54)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppTheme.violet.opacity(0.22), lineWidth: 1))
                    .rotationEffect(.degrees(Double(index) * 8 - 18))
                    .offset(x: CGFloat((index % 3) - 1) * 42, y: CGFloat(index / 3) * 36 - 28)
            }
        }
    }
}

private struct IceIngredient: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Color(hex: 0x8FDFFF).opacity(0.24))
                .frame(width: 170, height: 170)
                .blur(radius: 16)
            ForEach(0..<5, id: \.self) { index in
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [Color.white.opacity(0.94), Color(hex: 0x8FDFFF).opacity(0.74)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 70, height: 70)
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: 0x64C7F4).opacity(0.34), lineWidth: 1))
                    .rotationEffect(.degrees(Double(index) * 14 - 24))
                    .offset(x: CGFloat((index % 3) - 1) * 42, y: CGFloat(index / 3) * 48 - 18)
            }
            ForEach(0..<4, id: \.self) { index in
                Circle()
                    .fill(Color(hex: 0x9DE4FF).opacity(0.86))
                    .frame(width: CGFloat(12 + index * 3), height: CGFloat(12 + index * 3))
                    .offset(x: CGFloat(index * 27 - 42), y: CGFloat(index % 2 == 0 ? 54 : -58))
            }
        }
    }
}

private struct NeutralProteinIngredient: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xFFD7B0), Color(hex: 0xF2A76F)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 132, height: 88)
                .rotationEffect(.degrees(-12))
            Image(systemName: "leaf.fill")
                .font(.system(size: 58, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.60))
                .offset(x: 42, y: -34)
        }
    }
}

private struct AbstractIngredient: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(AppTheme.violet.opacity(0.68))
                .frame(width: 150, height: 150)
                .offset(x: -28, y: -18)
            Circle()
                .fill(AppTheme.lime.opacity(0.54))
                .frame(width: 112, height: 112)
                .offset(x: 42, y: 34)
        }
    }
}

private struct BackgroundRemovedProductImage: View {
    let assetName: String
    @State private var processedImage: UIImage?

    var body: some View {
        Group {
            if let processedImage {
                Image(uiImage: processedImage)
                    .resizable()
            } else {
                Image(assetName)
                    .resizable()
            }
        }
        .task(id: assetName) {
            await loadForeground()
        }
    }

    private func loadForeground() async {
        guard let removed = await ProductImageProcessingService.foregroundImage(named: assetName) else { return }

        await MainActor.run {
            processedImage = removed
        }
    }
}

private struct NutritionStrip: View {
    let product: Product

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 10)], spacing: 10) {
            if product.hasCalories {
                NutritionItem(systemName: "flame.fill", tint: Color(hex: 0xFF5A2E), value: format(product.calories), unit: "ккал", label: "Калории")
            }
            if product.hasProtein {
                NutritionItem(systemName: "figure.strengthtraining.traditional", tint: AppTheme.violetDeep, value: format(product.protein), unit: "г", label: "Белки")
            }
            if product.hasFat {
                NutritionItem(systemName: "drop.fill", tint: Color(hex: 0xF8C71A), value: format(product.fat), unit: "г", label: "Жиры")
            }
            if product.hasCarbs {
                NutritionItem(systemName: "leaf.fill", tint: Color(hex: 0x5EC026), value: format(product.carbs), unit: "г", label: "Углеводы")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 24)
    }
}

private struct NutritionItem: View {
    let systemName: String
    let tint: Color
    let value: String
    let unit: String
    let label: String

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(tint)
                .frame(height: 22)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundStyle(tint)
                    .minimumScaleFactor(0.82)
                Text(unit)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(tint)
            }
            .lineLimit(1)

            Text(label)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color(hex: 0x35365E))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 108)
        .background(Color.white.opacity(0.64), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AppTheme.stroke.opacity(0.7), lineWidth: 1))
    }
}

private struct HalalAnalysisCard: View {
    let product: Product

    private var hasWarning: Bool {
        let joined = product.ingredients.joined(separator: " ").lowercased()
        return joined.contains("алкоголь")
            || joined.contains("свини")
            || joined.contains("желатин")
            || joined.contains("кармин")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: hasWarning ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(hasWarning ? Color(hex: 0xFF8A3D) : Color(hex: 0x68C933))
                Text(hasWarning ? "Требуется проверка" : "Вероятно халяль")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
            }

            Text(hasWarning ? "В составе есть ингредиенты, которые лучше проверить по сертификату производителя." : "Запрещённых компонентов в составе не обнаружено. Сертификат лучше проверять на упаковке.")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.ink.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [
                    (hasWarning ? Color(hex: 0xFFF0DD) : Color(hex: 0xEAF8DA)).opacity(0.95),
                    Color.white.opacity(0.72)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
    }
}

private struct BottomTabs: View {
    let active: AppScreen
    let onHome: () -> Void
    let onScanner: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOrigin: AppScreen = .home
    @State private var indicatorCenter: CGFloat?
    @State private var isDragging = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let thumbSize: CGFloat = 88
            let slotSize: CGFloat = 88
            let inset: CGFloat = 0
            let tabSpacing: CGFloat = 28
            let leftCenter = inset + slotSize / 2
            let rightCenter = width - inset - slotSize / 2
            let travel = max(1, rightCenter - leftCenter)
            let activeCenter = active == .home ? leftCenter : rightCenter
            let thumbCenter = min(max(indicatorCenter ?? activeCenter, leftCenter), rightCenter)
            let dragDistance = thumbCenter - activeCenter
            let progress = min(abs(dragDistance) / travel, 1)
            let direction: CGFloat = dragDistance == 0 ? 1 : (dragDistance > 0 ? 1 : -1)
            let grabScale: CGFloat = isDragging ? 1.07 + progress * 0.02 : 1
            let stretchX = isDragging ? 1 + progress * 0.22 : 1
            let stretchY = isDragging ? 1 - progress * 0.09 : 1
            let maxTilt: CGFloat = Swift.min(progress * 7.0, 7.0)
            let tilt: CGFloat = isDragging ? direction * maxTilt : 0.0
            let highlightedTab = nearestTab(to: thumbCenter, leftCenter: leftCenter, rightCenter: rightCenter)

            ZStack(alignment: .leading) {
                BottomNavGlassShell()
                    .frame(width: width, height: height)
                    .allowsHitTesting(false)

                HStack(spacing: tabSpacing) {
                    StaticGlassTabCircle()
                        .frame(width: slotSize, height: slotSize)
                    StaticGlassTabCircle()
                        .frame(width: slotSize, height: slotSize)
                }
                .frame(width: width, height: height, alignment: .center)
                .shadow(color: Color.black.opacity(0.18), radius: 24, x: 0, y: 16)
                .shadow(color: AppTheme.violet.opacity(0.15), radius: 22, x: 0, y: 8)
                .shadow(color: Color.white.opacity(0.46), radius: 9, x: -3, y: -3)

                movingThumb(
                    xOffset: thumbCenter - thumbSize / 2,
                    width: thumbSize,
                    height: thumbSize,
                    stretchX: stretchX,
                    stretchY: stretchY,
                    grabScale: grabScale,
                    tilt: tilt,
                    grabbed: isDragging
                )
                .animation(reduceMotion ? nil : .interactiveSpring(response: 0.24, dampingFraction: 0.74, blendDuration: 0.10), value: indicatorCenter)
                .animation(reduceMotion ? nil : .interactiveSpring(response: 0.30, dampingFraction: 0.70, blendDuration: 0.12), value: isDragging)
                .frame(width: width, height: height, alignment: .leading)

                HStack(spacing: tabSpacing) {
                    TabButton(
                        systemName: "house.fill",
                        active: highlightedTab == .home,
                        action: {
                            handleTap(.home)
                        }
                    )
                        .frame(width: slotSize, height: slotSize)
                    TabButton(
                        systemName: "barcode.viewfinder",
                        active: highlightedTab == .scanner,
                        action: {
                            handleTap(.scanner)
                        }
                    )
                        .frame(width: slotSize, height: slotSize)
                }
                .padding(.horizontal, inset)
                .frame(width: width, height: height)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.16, maximumDistance: 24)
                    .onEnded { _ in
                        beginDrag(from: activeCenter)
                    }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { drag in
                        guard isDragging else { return }
                        indicatorCenter = clampedCenter(drag.location.x, leftCenter: leftCenter, rightCenter: rightCenter)
                    }
                    .onEnded { drag in
                        guard isDragging else { return }
                        var releaseCenter = indicatorCenter ?? activeCenter

                        releaseCenter = clampedCenter(drag.location.x, leftCenter: leftCenter, rightCenter: rightCenter)

                        let target = nearestTab(to: releaseCenter, leftCenter: leftCenter, rightCenter: rightCenter)
                        let targetCenter = target == .home ? leftCenter : rightCenter

                        finishDrag(target: target, targetCenter: targetCenter)
                    }
            )
        }
        .frame(width: 204, height: 104)
    }

    @ViewBuilder
    private func movingThumb(
        xOffset: CGFloat,
        width: CGFloat,
        height: CGFloat,
        stretchX: CGFloat,
        stretchY: CGFloat,
        grabScale: CGFloat,
        tilt: CGFloat,
        grabbed: Bool
    ) -> some View {
        LiquidGlassIndicator(grabbed: grabbed)
        .frame(width: width, height: height)
        .scaleEffect(x: stretchX * grabScale, y: stretchY * grabScale, anchor: .center)
        .rotationEffect(.degrees(tilt))
        .offset(x: xOffset)
        .allowsHitTesting(false)
    }

    private func triggerGrabHaptic() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred(intensity: 0.72)
    }

    private func triggerSelectionHaptic() {
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }

    private func handleTap(_ tab: AppScreen) {
        guard !isDragging else { return }
        if tab == active, tab != .home { return }

        triggerSelectionHaptic()

        if reduceMotion {
            select(tab)
        } else {
            withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.72, blendDuration: 0.12)) {
                select(tab)
            }
        }
    }

    private func beginDrag(from activeCenter: CGFloat) {
        guard !isDragging else { return }

        let startDrag = {
            isDragging = true
            dragOrigin = active
            indicatorCenter = activeCenter
        }

        triggerGrabHaptic()

        if reduceMotion {
            startDrag()
        } else {
            withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.72)) {
                startDrag()
            }
        }
    }

    private func finishDrag(target: AppScreen, targetCenter: CGFloat) {
        let updateSelection = {
            if target != active {
                triggerSelectionHaptic()
                select(target)
            }
        }

        let settle = {
            indicatorCenter = nil
            isDragging = false
        }

        if reduceMotion {
            updateSelection()
            settle()
        } else {
            withAnimation(.interpolatingSpring(mass: 0.74, stiffness: 220, damping: 18, initialVelocity: 0.65)) {
                indicatorCenter = targetCenter
            }

            updateSelection()

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                withAnimation(.interpolatingSpring(mass: 0.74, stiffness: 240, damping: 20, initialVelocity: 0.45)) {
                    settle()
                }
            }
        }
    }

    private func select(_ tab: AppScreen) {
        if tab == .home {
            onHome()
        } else {
            onScanner()
        }
    }

    private func clampedCenter(_ x: CGFloat, leftCenter: CGFloat, rightCenter: CGFloat) -> CGFloat {
        min(max(x, leftCenter), rightCenter)
    }

    private func nearestTab(to x: CGFloat, leftCenter: CGFloat, rightCenter: CGFloat) -> AppScreen {
        abs(x - leftCenter) <= abs(x - rightCenter) ? .home : .scanner
    }
}

private struct BottomNavGlassShell: View {
    var body: some View {
        Capsule(style: .continuous)
            .fill(.ultraThinMaterial)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.72),
                                AppTheme.violetSoft.opacity(0.56),
                                Color.white.opacity(0.42)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .clipShape(Capsule(style: .continuous))
            .overlay(
                Capsule(style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.98),
                                AppTheme.violet.opacity(0.34),
                                Color.white.opacity(0.72)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.4
                    )
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Color.white.opacity(0.42), lineWidth: 5)
                    .blur(radius: 8)
                    .padding(3)
            )
            .shadow(color: Color.black.opacity(0.20), radius: 30, x: 0, y: 20)
            .shadow(color: AppTheme.violet.opacity(0.24), radius: 32, x: 0, y: 10)
            .shadow(color: Color.white.opacity(0.55), radius: 10, x: -4, y: -4)
    }
}

private struct LiquidGlassIndicator: View {
    let grabbed: Bool

    var body: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [
                        Color(hex: 0xB7A1FF),
                        AppTheme.violet,
                        AppTheme.violetDeep
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.54),
                                Color.white.opacity(0.18),
                                Color.clear
                            ],
                            center: .topLeading,
                            startRadius: 0,
                            endRadius: 52
                        )
                    )
                    .padding(3)
            )
            .overlay(
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.82), Color.white.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.35
                    )
            )
            .overlay(
                Circle()
                    .stroke(AppTheme.lime.opacity(grabbed ? 0.30 : 0.18), lineWidth: 2)
                    .blur(radius: 5)
                    .padding(6)
            )
            .shadow(color: AppTheme.violet.opacity(grabbed ? 0.56 : 0.42), radius: grabbed ? 34 : 27, x: 0, y: grabbed ? 19 : 14)
            .shadow(color: AppTheme.lime.opacity(grabbed ? 0.24 : 0.16), radius: grabbed ? 18 : 12, x: 0, y: 4)
            .shadow(color: Color.white.opacity(0.44), radius: 9, x: -3, y: -3)
    }
}

private struct StaticGlassTabCircle: View {
    var body: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.78),
                        Color.white.opacity(0.48),
                        AppTheme.violetSoft.opacity(0.24)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(glassOverlay)
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.74), Color.white.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
        )
        .shadow(color: AppTheme.violet.opacity(0.09), radius: 12, x: 0, y: 7)
    }

    private var glassOverlay: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.74),
                        Color.white.opacity(0.38),
                        Color.white.opacity(0.18)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
    }
}

private struct TabButton: View {
    let systemName: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.clear)

            Image(systemName: systemName)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(active ? Color.white : AppTheme.violetDeep.opacity(0.76))
                .opacity(active ? 1 : 0.84)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .shadow(color: active ? Color.black.opacity(0.18) : Color.white.opacity(0.55), radius: active ? 5 : 2, x: 0, y: active ? 2 : 1)
        }
        .contentShape(Circle())
        .onTapGesture(perform: action)
    }
}

private struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0xF8FEFF),
                    Color(hex: 0xECFEFF),
                    Color(hex: 0xF2FFF7)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [AppTheme.violet.opacity(0.10), .clear],
                center: .topTrailing,
                startRadius: 80,
                endRadius: 420
            )
            RadialGradient(
                colors: [AppTheme.lime.opacity(0.12), .clear],
                center: .bottomLeading,
                startRadius: 90,
                endRadius: 390
            )
        }
        .ignoresSafeArea()
    }
}

private struct ProductImage: View {
    let product: Product
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.92), AppTheme.violetSoft.opacity(0.42)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            if let remoteImageURL = product.remoteImageURL {
                AsyncImage(url: remoteImageURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                    case .failure:
                        Image(systemName: fallbackIcon(for: product.category))
                            .font(.system(size: size * 0.42, weight: .semibold))
                            .foregroundStyle(AppTheme.violet)
                    default:
                        ProgressView()
                            .tint(AppTheme.violetDeep)
                    }
                }
                .padding(size * 0.08)
            } else if let assetName = product.assetName {
                Image(assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.07)
            } else {
                Image(systemName: fallbackIcon(for: product.category))
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(AppTheme.violet)
            }
        }
        .frame(width: size, height: size)
        .contentShape(RoundedRectangle(cornerRadius: size * 0.29, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: size * 0.29, style: .continuous).stroke(Color.white.opacity(0.86)))
        .shadow(color: AppTheme.violet.opacity(0.08), radius: 12, y: 7)
    }
}

private struct RatingPill: View {
    let score: Int

    var body: some View {
        Text("\(score)")
            .font(.system(size: 22, weight: .black, design: .rounded))
            .foregroundStyle(AppTheme.ink)
            .frame(minWidth: 58, minHeight: 48)
            .background(ratingColor(score), in: Capsule())
    }
}

private struct ScoreRing: View {
    let score: Int?

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.black.opacity(0.08), lineWidth: 12)
            if let score {
                Circle()
                    .trim(from: 0, to: CGFloat(score) / 100)
                    .stroke(ratingColor(score), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(score)")
                        .font(.system(size: 35, weight: .black, design: .rounded))
                        .foregroundStyle(ratingColor(score))
                    Text("из 100")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(ratingColor(score))
                }
            } else {
                VStack(spacing: 0) {
                    Text("—")
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundStyle(AppTheme.muted)
                    Text("score")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppTheme.muted)
                }
            }
        }
        .frame(width: 112, height: 112)
    }
}

private struct InfoCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(LinearGradient(colors: [AppTheme.violet, AppTheme.lime], startPoint: .top, endPoint: .bottom))
                    .frame(width: 4, height: 18)
                Text(title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(AppTheme.ink)
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 24)
    }
}

private struct MetricView: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AppTheme.muted)
            Text(value)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundStyle(AppTheme.ink)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color.white.opacity(0.86), AppTheme.lilac.opacity(0.46)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.78), lineWidth: 1))
    }
}

private struct FlowTags: View {
    let items: [String]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity)
                    .background(
                        LinearGradient(
                            colors: [Color.white.opacity(0.86), AppTheme.violetSoft.opacity(0.40)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Capsule()
                    )
                    .overlay(Capsule().stroke(Color.white.opacity(0.74), lineWidth: 1))
            }
        }
    }
}

private struct BulletList: View {
    let items: [String]
    let warning: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(items, id: \.self) { item in
                Label(item, systemImage: warning ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(warning ? Color(red: 0.82, green: 0.25, blue: 0.20) : Color(red: 0.22, green: 0.47, blue: 0.13))
            }
        }
    }
}

private struct EmptyState: View {
    let text: String
    var systemName: String = "tray"
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: systemName)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppTheme.violet)
                    .frame(width: 44, height: 44)
                    .background(AppTheme.lilac.opacity(0.86), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text(text)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(AppTheme.violet, in: Capsule())
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 28)
    }
}

private struct IconTile: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 29, weight: .semibold))
            .foregroundStyle(AppTheme.violet)
            .frame(width: 58, height: 58)
            .background(Color.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.78), lineWidth: 1))
            .shadow(color: AppTheme.violet.opacity(0.10), radius: 14, y: 7)
    }
}

private struct CircleIcon: View {
    let systemName: String
    var filled = false

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 48, height: 48)
            .background(
                LinearGradient(
                    colors: filled ? [AppTheme.violet, AppTheme.violetDeep] : [AppTheme.violetDeep, AppTheme.violet],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: Circle()
            )
            .overlay(Circle().stroke(Color.white.opacity(0.28), lineWidth: 1))
            .shadow(color: AppTheme.violet.opacity(filled ? 0.24 : 0.10), radius: 12, y: 6)
    }
}

private struct BarcodeBackdrop: View {
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<16, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white.opacity(index % 3 == 0 ? 0.24 : 0.1))
                    .frame(width: index % 4 == 0 ? 8 : 4, height: CGFloat(150 + (index % 5) * 18))
            }
        }
        .overlay(Image(systemName: "barcode.viewfinder").font(.system(size: 84)).foregroundStyle(.white.opacity(0.16)))
    }
}

private struct ScanLine: View {
    @State private var offset: CGFloat = -92

    var body: some View {
        Rectangle()
            .fill(LinearGradient(colors: [.clear, Color(red: 0.78, green: 0.96, blue: 0.42), .clear], startPoint: .leading, endPoint: .trailing))
            .frame(height: 3)
            .offset(y: offset)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                    offset = 92
                }
            }
    }
}

private extension View {
    func glassCard(cornerRadius: CGFloat = 34) -> some View {
        self
            .background(
                LinearGradient(
                    colors: [Color.white.opacity(0.92), AppTheme.lilac.opacity(0.30)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.white.opacity(0.10))
                    .allowsHitTesting(false)
            )
            .overlay(HomeCardFrame(cornerRadius: cornerRadius, tint: AppTheme.violet.opacity(0.12)))
            .shadow(color: Color.black.opacity(0.045), radius: 12, y: 6)
            .shadow(color: AppTheme.violet.opacity(0.055), radius: 16, y: 9)
    }
}

private struct ScaleButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .brightness(configuration.isPressed ? -0.012 : 0)
            .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.82, blendDuration: 0.08), value: configuration.isPressed)
    }
}

private extension Color {
    init(hex: UInt, opacity: Double = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

private func ratingColor(_ score: Int) -> Color {
    switch ratingBand(for: score) {
    case .good, .all:
        return Color(red: 0.78, green: 0.96, blue: 0.42)
    case .mid:
        return Color(red: 1.0, green: 0.75, blue: 0.28)
    case .bad:
        return Color(red: 1.0, green: 0.45, blue: 0.42)
    }
}

private func scoreVerdict(_ score: Int) -> String {
    switch ratingBand(for: score) {
    case .good, .all:
        return "Отличный выбор"
    case .mid:
        return "Нормальный выбор"
    case .bad:
        return "Лучше заменить"
    }
}

private func backgroundIngredient(for product: Product) -> BackgroundIngredient {
    if let image = product.backgroundIngredientImage, !image.isEmpty {
        return BackgroundIngredient(
            name: product.backgroundIngredientName ?? image,
            image: image,
            opacity: product.backgroundIngredientOpacity ?? 0.48,
            blur: CGFloat(product.backgroundIngredientBlur ?? 8),
            scale: 1.0,
            side: .right
        )
    }

    let category = product.category.lowercased()
    let name = product.name.lowercased()
    let ingredients = product.ingredients.joined(separator: " ").lowercased()
    let text = [category, name, ingredients].joined(separator: " ")

    if text.contains("творог")
        || text.contains("йогурт")
        || text.contains("сыр")
        || text.contains("кефир")
        || text.contains("молоко")
        || text.contains("сливки")
        || text.contains("закваска") {
        return BackgroundIngredient(name: "Молоко", image: "milk_bottle", opacity: 0.52, blur: 6, scale: 1.10, side: .right)
    }

    if text.contains("чипс")
        || text.contains("картоф") {
        return BackgroundIngredient(name: "Картофель", image: "potato", opacity: 0.48, blur: 8, scale: 1.08, side: .left)
    }

    if text.contains("шоколад")
        || text.contains("какао")
        || text.contains("батончик") {
        return BackgroundIngredient(name: "Какао", image: "cocoa", opacity: 0.46, blur: 8, scale: 1.02, side: .right)
    }

    if text.contains("хлеб")
        || text.contains("пшени")
        || text.contains("овес")
        || text.contains("овёс")
        || text.contains("греч")
        || text.contains("круп") {
        return BackgroundIngredient(name: "Злаки", image: "wheat", opacity: 0.48, blur: 7, scale: 1.12, side: .left)
    }

    if text.contains("яблок")
        || text.contains("сок")
        || text.contains("фрукт")
        || text.contains("ягод") {
        return BackgroundIngredient(name: "Фрукты", image: "apple", opacity: 0.46, blur: 8, scale: 1.04, side: .right)
    }

    if text.contains("cola")
        || text.contains("кока")
        || text.contains("сахар")
        || text.contains("сироп") {
        return BackgroundIngredient(name: "Сахар", image: "sugar", opacity: 0.42, blur: 10, scale: 1.0, side: .right)
    }

    if text.contains("вода")
        || text.contains("напиток") {
        return BackgroundIngredient(name: "Вода", image: "water_ice", opacity: 0.46, blur: 8, scale: 1.02, side: .left)
    }

    if text.contains("мяс")
        || text.contains("колбас")
        || text.contains("кур")
        || text.contains("говяд")
        || text.contains("рыба")
        || text.contains("тунец") {
        return BackgroundIngredient(name: "Белковый ингредиент", image: "meat_neutral", opacity: 0.42, blur: 9, scale: 1.0, side: .right)
    }

    return BackgroundIngredient(name: "Мягкий фон", image: "abstract", opacity: 0.42, blur: 10, scale: 1.08, side: .right)
}

private func fallbackIcon(for category: String) -> String {
    if category.contains("Напиток") { return "waterbottle" }
    if category.contains("Рыба") { return "takeoutbag.and.cup.and.straw" }
    if category.contains("Крупа") { return "leaf" }
    if category.contains("батончик") { return "rectangle.roundedtop" }
    if category.contains("Белковый") { return "fork.knife" }
    return "shippingbox"
}

private func format(_ value: Double) -> String {
    value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(value)
}
