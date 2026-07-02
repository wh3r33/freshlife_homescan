import AVFoundation
import SwiftUI
import Vision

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

enum ScanCodeFormat: String, CaseIterable, Codable {
    case ean13
    case ean8
    case upca
    case upce
    case code128
    case qr
    case gs1DataMatrix
    case pdf417
    case dataMatrix
    case unknown

    var title: String {
        switch self {
        case .ean13: "Ean-13"
        case .ean8: "Ean-8"
        case .upca: "UPC-A"
        case .upce: "UPC-E"
        case .code128: "Code 128"
        case .qr: "QR"
        case .gs1DataMatrix: "GS1 DataMatrix"
        case .pdf417: "PDF417"
        case .dataMatrix: "DataMatrix"
        case .unknown: "Код"
        }
    }

    var foundTitle: String {
        "\(title) найден"
    }
}

struct BarcodePayload: Equatable {
    var qrURL: URL?
    var qrJSON: String?
    var qrText: String?
    var gs1: GS1Data?
    var pdf417JSON: String?
    var ocr: OCRPackageData?
}

struct BarcodeScanResult: Identifiable, Equatable {
    let id = UUID()
    let value: String
    let format: ScanCodeFormat
    let bounds: CGRect
    var payload = BarcodePayload()
    var detectedAt = Date()
}

struct DetectedMetadataBarcode: Equatable {
    let value: String
    let format: ScanCodeFormat
    let bounds: CGRect
    let detectedAt: Date

    var result: BarcodeScanResult {
        BarcodeScanResult(value: value, format: format, bounds: bounds, detectedAt: detectedAt)
    }
}

struct GS1Data: Equatable {
    var gtin: String?
    var lot: String?
    var productionDate: Date?
    var expirationDate: Date?
    var serial: String?

    var freshness: FreshnessState {
        guard let expirationDate else { return .unknown }
        let days = Calendar.current.dateComponents([.day], from: Date(), to: expirationDate).day ?? 0
        if days < 0 { return .expired }
        if days <= 7 { return .soon }
        return .fresh
    }

    var expirationText: String? {
        guard let expirationDate else { return nil }
        let days = Calendar.current.dateComponents([.day], from: Date(), to: expirationDate).day ?? 0
        return days < 0 ? "Срок годности истек" : "До окончания срока годности осталось \(days) дней"
    }
}

enum FreshnessState {
    case fresh
    case soon
    case expired
    case unknown

    var color: Color {
        switch self {
        case .fresh: Color(hex: 0x78D63A)
        case .soon: Color(hex: 0xFFCC36)
        case .expired: Color(hex: 0xFF4D4D)
        case .unknown: Color.white.opacity(0.72)
        }
    }

    var title: String {
        switch self {
        case .fresh: "Свежий"
        case .soon: "Скоро истекает"
        case .expired: "Истек"
        case .unknown: "Нет срока"
        }
    }
}

enum BarcodeScannerMode: String, CaseIterable, Equatable {
    case classic
    case internalComposition

    static var allCases: [BarcodeScannerMode] {
        [.internalComposition]
    }

    var title: String {
        switch self {
        case .classic: "Классика"
        case .internalComposition: "Состав+КБЖУ"
        }
    }

    var subtitle: String {
        switch self {
        case .classic: "Поиск товара"
        case .internalComposition: "Код → состав → КБЖУ"
        }
    }
}

enum OCRScanStage: Equatable {
    case composition
    case nutrition
}

struct OCRPackageData: Equatable {
    var productionDate: String? = nil
    var expirationDate: String? = nil
    var weight: String? = nil
    var volume: String? = nil
    var ingredients: String? = nil
    var nutrition: BarcodeProductNutrition? = nil
    var recognizedText: String? = nil
}

@MainActor
final class BarcodeScannerViewModel: ObservableObject {
    @Published var result: BarcodeScanResult?
    @Published var overlayFrame: CGRect?
    @Published var overlayVisible = false
    @Published var product: Product?
    @Published var statusText = "Поиск кода"
    @Published var scanHistory: [BarcodeScanResult] = []
    @Published var isLocked = false
    @Published var isPresented = false
    @Published var previewMessage: String?
    @Published var capturedResult: BarcodeScanResult?
    @Published var showCapturedSheet = false
    @Published var isCaptured = false
    @Published var barcodeSearchItems: [BarcodeSearchItem] = []
    @Published var barcodeSearchCode: String?
    @Published var isSearchingBarcode = false
    @Published var barcodeSearchMessage: String?
    @Published var isScanningComposition = false
    @Published var ocrScanStage: OCRScanStage = .composition
    @Published var mode: BarcodeScannerMode = .internalComposition

    let camera = CameraManager()

    private let barcodeHistoryStore = BarcodeHistoryStore.shared
    private let barcodeSearchService = BarcodeSearchService()
    private let scanner = VisionScannerService()
    private let ocr = OCRService()
    private var lastOCR = Date.distantPast
    private var isProcessing = false
    private var lastValue = ""
    private var candidateValue = ""
    private var candidateFormat: ScanCodeFormat = .unknown
    private var candidateFrames = 0
    private var isScanFrozen = false
    private var lostOverlayTask: Task<Void, Never>?
    private var latestMetadataBarcode: DetectedMetadataBarcode?
    private var pendingCompositionResult: BarcodeScanResult?
    private var pendingCompositionCode: String?
    private var pendingCompositionItem: BarcodeSearchItem?
    private var pendingCompositionIndex = 0
    private var pendingNutrition: BarcodeProductNutrition?
    private var pendingCompositionText: String?
    private var lastBarcodeFocusAt = Date.distantPast
    private var lastVisionBarcodeScanAt = Date.distantPast
    private var lastLostUIUpdateAt = Date.distantPast

    init() {
        scanHistory = barcodeHistoryStore.loadResults()
    }

    func start(onProductFound: @escaping (String) -> Void) {
        isScanFrozen = false
        lastValue = ""
        candidateValue = ""
        candidateFormat = .unknown
        candidateFrames = 0
        latestMetadataBarcode = nil
        capturedResult = nil
        showCapturedSheet = false
        isCaptured = false
        barcodeSearchItems = []
        barcodeSearchCode = nil
        isSearchingBarcode = false
        barcodeSearchMessage = nil
        isScanningComposition = false
        pendingCompositionResult = nil
        pendingCompositionCode = nil
        pendingCompositionItem = nil
        pendingCompositionIndex = 0
        pendingNutrition = nil
        pendingCompositionText = nil
        ocrScanStage = .composition
        lastBarcodeFocusAt = .distantPast
        lastVisionBarcodeScanAt = .distantPast
        lastLostUIUpdateAt = .distantPast
        camera.onFrame = { [weak self] pixelBuffer, previewLayer in
            Task { await self?.processFrame(pixelBuffer, previewLayer: previewLayer, onProductFound: onProductFound) }
        }
        camera.onMetadataBarcode = { [weak self] barcode in
            self?.latestMetadataBarcode = barcode
        }
        camera.start()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
            isPresented = true
        }
    }

    func stop() {
        isScanFrozen = false
        isCaptured = false
        isScanningComposition = false
        camera.stop()
        lostOverlayTask?.cancel()
        lostOverlayTask = nil
        latestMetadataBarcode = nil
        isPresented = false
    }

    func toggleTorch() {
        camera.toggleTorch()
    }

    func switchCamera() {
        camera.switchCamera()
    }

    func rescan(onProductFound: @escaping (String) -> Void) {
        stop()
        result = nil
        overlayFrame = nil
        overlayVisible = false
        product = nil
        statusText = "Поиск кода"
        isLocked = false
        previewMessage = nil
        isCaptured = false
        barcodeSearchItems = []
        barcodeSearchCode = nil
        isSearchingBarcode = false
        barcodeSearchMessage = nil
        isScanningComposition = false
        pendingCompositionResult = nil
        pendingCompositionCode = nil
        pendingCompositionItem = nil
        pendingCompositionIndex = 0
        pendingNutrition = nil
        pendingCompositionText = nil
        ocrScanStage = .composition
        lastBarcodeFocusAt = .distantPast
        lastVisionBarcodeScanAt = .distantPast
        lastLostUIUpdateAt = .distantPast
        start(onProductFound: onProductFound)
    }

    private func processFrame(_ pixelBuffer: CVPixelBuffer, previewLayer: AVCaptureVideoPreviewLayer, onProductFound: @escaping (String) -> Void) async {
        guard !isProcessing, !isScanFrozen else { return }
        isProcessing = true
        defer { isProcessing = false }

        if isScanningComposition {
            await processCompositionFrame(pixelBuffer, onProductFound: onProductFound)
            return
        }

        if let metadataBarcode = latestMetadataBarcode, Date().timeIntervalSince(metadataBarcode.detectedAt) < 0.28 {
            var detected = metadataBarcode.result
            detected.payload.gs1 = detected.format == .gs1DataMatrix ? GS1Parser.parse(detected.value) : nil
            detected.payload = enrichPayload(detected.payload, result: detected)
            await handleDetected(detected, onProductFound: onProductFound)
            return
        }

        guard Date().timeIntervalSince(lastVisionBarcodeScanAt) > 0.22 else {
            await handleLost(pixelBuffer: pixelBuffer)
            return
        }
        lastVisionBarcodeScanAt = Date()

        do {
            if var detected = try await scanner.scan(pixelBuffer: pixelBuffer, previewLayer: previewLayer) {
                guard let metadataBarcode = latestMetadataBarcode, Date().timeIntervalSince(metadataBarcode.detectedAt) < 0.35 else {
                    await handleLost(pixelBuffer: pixelBuffer)
                    return
                }
                detected = BarcodeScanResult(
                    value: detected.value,
                    format: detected.format,
                    bounds: metadataBarcode.bounds,
                    detectedAt: detected.detectedAt
                )
                detected.payload.gs1 = detected.format == .gs1DataMatrix ? GS1Parser.parse(detected.value) : nil
                detected.payload = enrichPayload(detected.payload, result: detected)
                await handleDetected(detected, onProductFound: onProductFound)
            } else {
                await handleLost(pixelBuffer: pixelBuffer)
            }
        } catch {
            await handleLost(pixelBuffer: pixelBuffer)
        }
    }

    private func handleDetected(_ detected: BarcodeScanResult, onProductFound: @escaping (String) -> Void) async {
        lostOverlayTask?.cancel()
        lostOverlayTask = nil

        if detected.value == candidateValue && detected.format == candidateFormat {
            candidateFrames = min(candidateFrames + 1, 8)
        } else {
            candidateValue = detected.value
            candidateFormat = detected.format
            candidateFrames = 1
        }

        let isConfirmed = candidateFrames >= 2
        product = nil

        withAnimation(.easeOut(duration: 0.17)) {
            overlayFrame = detected.bounds
            overlayVisible = true
        }

        if isConfirmed {
            withAnimation(.interactiveSpring(response: 0.18, dampingFraction: 0.76)) {
                result = detected
                statusText = detected.format.foundTitle
                isLocked = true
                previewMessage = previewText(for: detected)
            }
        } else {
            withAnimation(.easeOut(duration: 0.14)) {
                result = nil
                statusText = "Фокусируем код"
                isLocked = false
                previewMessage = nil
            }
        }

        if isConfirmed && detected.value != lastValue {
            lastValue = detected.value
            isScanFrozen = true
            isCaptured = true
            triggerSuccessHaptic()
            capturedResult = detected
            camera.stop()
            let didOpenProduct: Bool
            switch mode {
            case .classic:
                didOpenProduct = await searchBarcode(detected, onProductFound: onProductFound)
            case .internalComposition:
                didOpenProduct = await scanInternalComposition(detected, onProductFound: onProductFound)
            }
            showCapturedSheet = !didOpenProduct
        }
    }

    private func searchBarcode(_ detected: BarcodeScanResult, onProductFound: @escaping (String) -> Void) async -> Bool {
        isSearchingBarcode = true
        barcodeSearchMessage = "Ищем товар по штрихкоду..."
        barcodeSearchItems = []
        barcodeSearchCode = nil

        do {
            let response = try await barcodeSearchService.search(code: detected.value)
            barcodeSearchItems = response.items
            barcodeSearchCode = response.code
            barcodeSearchMessage = response.items.isEmpty ? "Товара нет в базе." : "Найдено товаров: \(response.count)"

            if response.items.count == 1, let firstItem = response.items.first {
                let dynamicProduct = DynamicProductCatalog.shared.register(item: firstItem, code: response.code, index: 0)
                product = dynamicProduct
                barcodeHistoryStore.append(detected, productId: dynamicProduct.id)
                scanHistory = barcodeHistoryStore.loadResults()
                isSearchingBarcode = false
                onProductFound(dynamicProduct.id)
                return true
            } else if response.items.isEmpty {
                product = nil
                barcodeHistoryStore.append(detected, productId: nil)
            } else if response.items.count > 1 {
                product = nil
                barcodeHistoryStore.append(detected, productId: nil)
            } else {
                product = nil
                barcodeHistoryStore.append(detected, productId: nil)
            }
        } catch {
            product = nil
            barcodeSearchItems = []
            barcodeSearchCode = nil
            barcodeSearchMessage = "Товара нет в базе."
            barcodeHistoryStore.append(detected, productId: nil)
        }

        scanHistory = barcodeHistoryStore.loadResults()
        isSearchingBarcode = false
        return false
    }

    private func scanInternalComposition(_ detected: BarcodeScanResult, onProductFound: @escaping (String) -> Void) async -> Bool {
        isSearchingBarcode = true
        barcodeSearchMessage = "Берём название из нац. каталога..."
        barcodeSearchItems = []
        barcodeSearchCode = detected.value

        let item: BarcodeSearchItem?
        do {
            let response = try await barcodeSearchService.search(code: detected.value)
            barcodeSearchCode = response.code
            item = response.items.first.map { source in
                BarcodeSearchItem(
                    name: source.name,
                    manufacturer: source.manufacturer,
                    country: source.country,
                    gtin: source.gtin,
                    ntin: source.ntin,
                    tnved: source.tnved,
                    composition: "",
                    imageUrl: source.imageUrl,
                    volume: source.volume,
                    servingSize: source.servingSize,
                    packageSize: source.packageSize,
                    nutrition: source.nutrition
                )
            }
        } catch {
            item = nil
        }

        let code = barcodeSearchCode ?? detected.value
        let baseItem = item ?? BarcodeSearchItem(name: "Товар \(code)", composition: "", imageUrl: nil)
        barcodeSearchItems = [baseItem]
        product = nil
        barcodeHistoryStore.append(detected, productId: nil)
        scanHistory = barcodeHistoryStore.loadResults()
        isSearchingBarcode = false
        barcodeSearchMessage = "Название: \(baseItem.name). Сначала наведи камеру телефона на состав."
        beginCompositionScan(result: detected, code: code, item: baseItem, index: 0)
        return true
    }

    private func beginCompositionScan(result: BarcodeScanResult, code: String, item: BarcodeSearchItem?, index: Int) {
        pendingCompositionResult = result
        pendingCompositionCode = code
        pendingCompositionItem = item
        pendingCompositionIndex = index
        pendingNutrition = nil
        pendingCompositionText = nil
        ocrScanStage = .composition
        isScanFrozen = false
        isCaptured = true
        isScanningComposition = true
        statusText = "Сканируем состав"
        previewMessage = "Наведи камеру на текст состава"
        if barcodeSearchMessage == nil {
            barcodeSearchMessage = "Наведи камеру телефона на состав. После состава отдельно отсканируем КБЖУ."
        }
        camera.start()
    }

    private func processCompositionFrame(_ pixelBuffer: CVPixelBuffer, onProductFound: @escaping (String) -> Void) async {
        guard Date().timeIntervalSince(lastOCR) > 0.75 else { return }
        lastOCR = Date()

        guard let ocrData = try? await ocr.recognizePackageData(pixelBuffer: pixelBuffer) else {
            barcodeSearchMessage = ocrScanStage == .composition ? "Ищем строку с составом..." : "Ищем пищевую ценность и КБЖУ..."
            return
        }

        switch ocrScanStage {
        case .composition:
            guard let composition = normalizedComposition(ocrData.ingredients) else {
                let textVisible = !(ocrData.recognizedText ?? "").isEmpty
                barcodeSearchMessage = textVisible
                    ? "Текст вижу. Наведи ближе на строку «Состав»."
                    : "Ищем строку с составом..."
                return
            }

            pendingCompositionText = composition
            ocrScanStage = .nutrition
            pendingNutrition = ocrData.nutrition
            statusText = "Сканируем КБЖУ"
            previewMessage = "Состав найден. Наведи камеру на КБЖУ"
            barcodeSearchMessage = "Состав найден и скопирован. Теперь наведи камеру на таблицу пищевой ценности: ккал, белки, жиры, углеводы."
            copyComposition(composition)

        case .nutrition:
            guard let nutrition = ocrData.nutrition else {
                let textVisible = !(ocrData.recognizedText ?? "").isEmpty
                barcodeSearchMessage = textVisible
                    ? "Текст вижу. Наведи ближе на ккал, белки, жиры и углеводы."
                    : "Ищем пищевую ценность и КБЖУ..."
                return
            }

            pendingNutrition = mergedNutrition(primary: nutrition, fallback: pendingNutrition)
            guard let composition = pendingCompositionText else {
                ocrScanStage = .composition
                barcodeSearchMessage = "Сначала отсканируй состав."
                return
            }
            finishCompositionScan(composition: composition, nutrition: pendingNutrition, onProductFound: onProductFound)
        }
    }

    private func finishCompositionScan(composition: String, nutrition: BarcodeProductNutrition?, onProductFound: @escaping (String) -> Void) {
        let code = pendingCompositionCode ?? capturedResult?.value ?? ""
        let item = pendingCompositionItem?.replacingComposition(composition, nutrition: nutrition)
            ?? BarcodeSearchItem(
                name: code.isEmpty ? "Товар без названия" : "Товар \(code)",
                manufacturer: nil,
                country: nil,
                gtin: nil,
                ntin: nil,
                tnved: nil,
                composition: composition,
                imageUrl: nil,
                volume: nil,
                servingSize: nil,
                packageSize: nil,
                nutrition: nutrition
            )
        let dynamicProduct = DynamicProductCatalog.shared.register(item: item, code: code, index: pendingCompositionIndex)

        product = dynamicProduct
        isScanningComposition = false
        isScanFrozen = true
        barcodeSearchItems = [item]
        barcodeSearchCode = code
        barcodeSearchMessage = nutrition == nil
            ? "Состав найден. Отправляем на бек..."
            : "Состав и КБЖУ найдены. Отправляем на бек..."
        previewMessage = nutrition == nil ? "Состав найден и скопирован" : "Состав и КБЖУ найдены"
        copyComposition(composition)
        camera.stop()

        if let result = pendingCompositionResult ?? capturedResult {
            barcodeHistoryStore.append(result, productId: dynamicProduct.id)
            scanHistory = barcodeHistoryStore.loadResults()
        }

        submitScannedProductData(code: code, item: item)
    }

    private func submitScannedProductData(code: String, item: BarcodeSearchItem) {
        Task {
            let didSend = await barcodeSearchService.submitScannedProductDataParts(code: code, item: item)
            if didSend {
                barcodeSearchMessage = "Все отправилось"
                previewMessage = "Все отправилось"
            } else {
                barcodeSearchMessage = "Не удалось отправить на бек"
                previewMessage = "Ошибка отправки"
            }
        }
    }

    private func mergedNutrition(primary: BarcodeProductNutrition, fallback: BarcodeProductNutrition?) -> BarcodeProductNutrition {
        BarcodeProductNutrition(
            calories: primary.calories ?? fallback?.calories,
            proteins: primary.proteins ?? fallback?.proteins,
            fats: primary.fats ?? fallback?.fats,
            carbohydrates: primary.carbohydrates ?? fallback?.carbohydrates,
            sugars: primary.sugars ?? fallback?.sugars,
            salt: primary.salt ?? fallback?.salt,
            unit: primary.unit ?? fallback?.unit ?? "per_100g",
            source: primary.source ?? fallback?.source ?? "ocr"
        )
    }

    private func normalizedComposition(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lowered = trimmed.lowercased()
        guard lowered != "состав не найден", lowered != "состав не указан" else { return nil }
        return trimmed
    }

    private func copyComposition(_ composition: String) {
        UIPasteboard.general.string = composition
    }

    private func handleLost(pixelBuffer: CVPixelBuffer) async {
        candidateValue = ""
        candidateFormat = .unknown
        candidateFrames = 0

        let shouldUpdateUI = overlayVisible || isLocked || result != nil || statusText != "Поиск кода"
        if shouldUpdateUI && Date().timeIntervalSince(lastLostUIUpdateAt) > 0.24 {
            lastLostUIUpdateAt = Date()
            withAnimation(.easeOut(duration: 0.15)) {
                overlayVisible = false
                isLocked = false
                result = nil
                statusText = "Поиск кода"
            }
        }

        guard overlayFrame != nil, lostOverlayTask == nil else { return }
        lostOverlayTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.12)) {
                overlayFrame = nil
                previewMessage = nil
            }
            lostOverlayTask = nil
        }
    }

    private func enrichPayload(_ payload: BarcodePayload, result: BarcodeScanResult) -> BarcodePayload {
        var payload = payload
        switch result.format {
        case .qr:
            if let url = URL(string: result.value), url.scheme?.hasPrefix("http") == true {
                payload.qrURL = url
            } else if let data = result.value.data(using: .utf8),
                      let object = try? JSONSerialization.jsonObject(with: data),
                      let json = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted]),
                      let string = String(data: json, encoding: .utf8) {
                payload.qrJSON = string
            } else {
                payload.qrText = result.value
            }
        case .pdf417:
            payload.pdf417JSON = PDF417Parser.exportJSON(from: result.value)
        default:
            break
        }
        return payload
    }

    private func previewText(for result: BarcodeScanResult) -> String {
        if let gs1 = result.payload.gs1, let expiration = gs1.expirationText {
            return expiration
        }
        if result.format == .qr, result.payload.qrURL != nil {
            return "QR содержит ссылку"
        }
        if result.format == .pdf417 {
            return "PDF417 распознан, доступен JSON"
        }
        return "Штрихкод распознан. Ищем товар на сервере..."
    }

    private func triggerSuccessHaptic() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }
}

final class CameraManager: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureMetadataOutputObjectsDelegate {
    let session = AVCaptureSession()
    @Published private(set) var isAuthorized = true
    @Published private(set) var hasTorch = false
    @Published private(set) var isTorchOn = false
    @Published private(set) var position: AVCaptureDevice.Position = .back

    var onFrame: ((CVPixelBuffer, AVCaptureVideoPreviewLayer) -> Void)?
    var onMetadataBarcode: ((DetectedMetadataBarcode?) -> Void)?

    private let sessionQueue = DispatchQueue(label: "FreshLife.Camera.Session")
    private let videoQueue = DispatchQueue(label: "FreshLife.Camera.Video")
    private let metadataQueue = DispatchQueue(label: "FreshLife.Camera.Metadata")
    private weak var videoDevice: AVCaptureDevice?
    private weak var previewLayer: AVCaptureVideoPreviewLayer?
    private var configured = false
    private var lastAnalyzedFrameAt = Date.distantPast

    func attachPreviewLayer(_ layer: AVCaptureVideoPreviewLayer) {
        previewLayer = layer
    }

    func focus(at point: CGPoint) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.videoDevice else { return }

            do {
                try device.lockForConfiguration()

                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = point
                    if device.isFocusModeSupported(.continuousAutoFocus) {
                        device.focusMode = .continuousAutoFocus
                    } else if device.isFocusModeSupported(.autoFocus) {
                        device.focusMode = .autoFocus
                    }
                }

                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = point
                    if device.isExposureModeSupported(.continuousAutoExposure) {
                        device.exposureMode = .continuousAutoExposure
                    }
                }

                device.unlockForConfiguration()
            } catch {
                return
            }
        }
    }

    func focus(atPreviewPoint point: CGPoint) {
        guard let previewLayer else { return }
        let devicePoint = previewLayer.captureDevicePointConverted(fromLayerPoint: point)
        focus(at: devicePoint)
    }

    func start() {
        updateAuthorization()
        guard isAuthorized else { return }

        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.configureIfNeeded(position: self.position)
            guard !self.session.isRunning else { return }
            self.session.startRunning()
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            self.setTorch(false)
        }
    }

    func toggleTorch() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.setTorch(!self.isTorchOn)
        }
    }

    func switchCamera() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.position = self.position == .back ? .front : .back
            self.configured = false
            self.configureIfNeeded(position: self.position)
        }
    }

    private func updateAuthorization() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            DispatchQueue.main.async { self.isAuthorized = true }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { self.isAuthorized = granted }
                if granted { self.start() }
            }
        default:
            DispatchQueue.main.async { self.isAuthorized = false }
        }
    }

    private func configureIfNeeded(position: AVCaptureDevice.Position) {
        guard !configured else { return }

        session.beginConfiguration()
        session.inputs.forEach(session.removeInput)
        session.outputs.forEach(session.removeOutput)
        session.sessionPreset = session.canSetSessionPreset(.hd1280x720) ? .hd1280x720 : .medium

        defer {
            session.commitConfiguration()
            configured = true
        }

        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else {
            DispatchQueue.main.async { self.isAuthorized = false }
            return
        }

        videoDevice = device
        session.addInput(input)

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        output.setSampleBufferDelegate(self, queue: videoQueue)
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        if let connection = output.connection(with: .video) {
            if connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }

        let metadataOutput = AVCaptureMetadataOutput()
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: metadataQueue)
            let requestedTypes: [AVMetadataObject.ObjectType] = [
                .ean13,
                .ean8,
                .upce,
                .code128,
                .qr,
                .dataMatrix,
                .pdf417
            ]
            metadataOutput.metadataObjectTypes = requestedTypes.filter { metadataOutput.availableMetadataObjectTypes.contains($0) }
        }

        DispatchQueue.main.async {
            self.hasTorch = device.hasTorch
            self.isTorchOn = device.torchMode == .on
            self.position = position
        }

        configureStableFocus(for: device)
    }

    private func configureStableFocus(for device: AVCaptureDevice) {
        do {
            try device.lockForConfiguration()

            if device.isSmoothAutoFocusSupported {
                device.isSmoothAutoFocusEnabled = true
            }

            if device.isFocusPointOfInterestSupported {
                device.focusPointOfInterest = CGPoint(x: 0.5, y: 0.5)
            }

            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            } else if device.isFocusModeSupported(.autoFocus) {
                device.focusMode = .autoFocus
            }

            if device.isExposurePointOfInterestSupported {
                device.exposurePointOfInterest = CGPoint(x: 0.5, y: 0.5)
            }

            if device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
            }

            device.unlockForConfiguration()
        } catch {
            return
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard Date().timeIntervalSince(lastAnalyzedFrameAt) > 0.08 else { return }
        lastAnalyzedFrameAt = Date()

        guard
            let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer),
            let previewLayer
        else { return }

        onFrame?(pixelBuffer, previewLayer)
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard let previewLayer = self.previewLayer else {
                self.onMetadataBarcode?(nil)
                return
            }

            let previewBounds = previewLayer.bounds
            let center = CGPoint(x: previewBounds.midX, y: previewBounds.midY)
            let candidates = metadataObjects.compactMap { object -> DetectedMetadataBarcode? in
                guard
                    let readable = object as? AVMetadataMachineReadableCodeObject,
                    let value = readable.stringValue,
                    !value.isEmpty,
                    let transformed = previewLayer.transformedMetadataObject(for: readable) as? AVMetadataMachineReadableCodeObject
                else { return nil }

                let rawBounds = transformed.bounds.standardized
                guard rawBounds.width > 8, rawBounds.height > 8 else { return nil }

                let expanded = rawBounds
                    .insetBy(dx: -10, dy: -10)
                    .intersection(previewBounds)
                    .standardized
                guard
                    expanded.width > 8,
                    expanded.height > 8,
                    previewBounds.contains(CGPoint(x: expanded.midX, y: expanded.midY)),
                    expanded.contains(CGPoint(x: rawBounds.midX, y: rawBounds.midY))
                else { return nil }

                return DetectedMetadataBarcode(
                    value: Self.normalizedMetadataValue(value, type: readable.type),
                    format: Self.format(for: readable.type, value: value),
                    bounds: expanded,
                    detectedAt: Date()
                )
            }

            let selected = candidates.max { lhs, rhs in
                let lhsArea = lhs.bounds.width * lhs.bounds.height
                let rhsArea = rhs.bounds.width * rhs.bounds.height
                let lhsDistance = hypot(lhs.bounds.midX - center.x, lhs.bounds.midY - center.y)
                let rhsDistance = hypot(rhs.bounds.midX - center.x, rhs.bounds.midY - center.y)
                let lhsScore = lhsArea - lhsDistance * 0.45
                let rhsScore = rhsArea - rhsDistance * 0.45
                return lhsScore < rhsScore
            }

            self.onMetadataBarcode?(selected)
        }
    }

    private static func format(for type: AVMetadataObject.ObjectType, value: String) -> ScanCodeFormat {
        switch type {
        case .ean13:
            return value.count == 12 ? .upca : .ean13
        case .ean8:
            return .ean8
        case .upce:
            return .upce
        case .code128:
            return .code128
        case .qr:
            return .qr
        case .dataMatrix:
            return GS1Parser.parse(value).gtin == nil ? .dataMatrix : .gs1DataMatrix
        case .pdf417:
            return .pdf417
        default:
            return .unknown
        }
    }

    private static func normalizedMetadataValue(_ value: String, type: AVMetadataObject.ObjectType) -> String {
        guard type == .ean13, value.count == 12 else { return value }
        return "0" + value
    }

    private func setTorch(_ enabled: Bool) {
        guard let device = videoDevice, device.hasTorch else {
            DispatchQueue.main.async {
                self.hasTorch = false
                self.isTorchOn = false
            }
            return
        }

        do {
            try device.lockForConfiguration()
            if enabled {
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            } else {
                device.torchMode = .off
            }
            device.unlockForConfiguration()
            DispatchQueue.main.async {
                self.hasTorch = true
                self.isTorchOn = enabled
            }
        } catch {
            DispatchQueue.main.async {
                self.isTorchOn = device.torchMode == .on
            }
        }
    }
}

actor VisionScannerService {
    func scan(pixelBuffer: CVPixelBuffer, previewLayer: AVCaptureVideoPreviewLayer) async throws -> BarcodeScanResult? {
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNDetectBarcodesRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let observations = (request.results as? [VNBarcodeObservation]) ?? []
                let observation = observations
                    .filter { observation in
                        observation.payloadStringValue?.isEmpty == false && !observation.boundingBox.isEmpty
                    }
                    .max { lhs, rhs in
                        let lhsScore = Double(lhs.confidence) + Double(lhs.boundingBox.width * lhs.boundingBox.height)
                        let rhsScore = Double(rhs.confidence) + Double(rhs.boundingBox.width * rhs.boundingBox.height)
                        return lhsScore < rhsScore
                    }

                guard let observation,
                      let value = observation.payloadStringValue
                else {
                    continuation.resume(returning: nil)
                    return
                }

                let format = Self.format(for: observation, value: value)
                let frame = Self.previewFrame(for: observation.boundingBox, previewLayer: previewLayer)
                continuation.resume(returning: BarcodeScanResult(value: Self.normalizedValue(value, format: format), format: format, bounds: frame))
            }

            request.symbologies = [
                .ean13,
                .ean8,
                .upce
            ]

            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private static func format(for observation: VNBarcodeObservation, value: String) -> ScanCodeFormat {
        switch observation.symbology {
        case .ean13:
            return .ean13
        case .ean8:
            return .ean8
        case .upce:
            return .upce
        case .code128:
            return .code128
        case .qr:
            return .qr
        case .dataMatrix:
            return GS1Parser.parse(value).gtin == nil ? .dataMatrix : .gs1DataMatrix
        case .pdf417:
            return .pdf417
        default:
            return .unknown
        }
    }

    private static func normalizedValue(_ value: String, format: ScanCodeFormat) -> String {
        return value
    }

    private static func previewFrame(for normalizedBox: CGRect, previewLayer: AVCaptureVideoPreviewLayer) -> CGRect {
        let metadataRect = CGRect(
            x: normalizedBox.minX,
            y: 1 - normalizedBox.maxY,
            width: normalizedBox.width,
            height: normalizedBox.height
        )
        let frame = previewLayer.layerRectConverted(fromMetadataOutputRect: metadataRect).standardized
        return frame.intersection(previewLayer.bounds)
    }
}

actor OCRService {
    func recognizePackageData(pixelBuffer: CVPixelBuffer) async throws -> OCRPackageData {
        try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let text = (request.results as? [VNRecognizedTextObservation])?
                    .compactMap { $0.topCandidates(1).first?.string }
                    .joined(separator: "\n") ?? ""

                continuation.resume(returning: Self.parse(text))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["ru-RU", "en-US"]

            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private static func parse(_ text: String) -> OCRPackageData {
        let lower = text.lowercased()
        let datePattern = #"(\d{2}[./-]\d{2}[./-]\d{2,4})"#
        let dates = matches(datePattern, in: lower)
        let weight = matches(#"(\d+(?:[,.]\d+)?)\s?(г|кг|g|kg)"#, in: lower).first
        let volume = matches(#"(\d+(?:[,.]\d+)?)\s?(мл|л|ml|l)"#, in: lower).first

        let ingredients = extractIngredients(from: text, lowercased: lower)
        let nutrition = extractNutrition(from: text)

        return OCRPackageData(
            productionDate: dates.first,
            expirationDate: dates.dropFirst().first,
            weight: weight,
            volume: volume,
            ingredients: ingredients,
            nutrition: nutrition,
            recognizedText: text.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    private static func extractNutrition(from text: String) -> BarcodeProductNutrition? {
        let flat = text
            .lowercased()
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "ё", with: "е")
            .replacingOccurrences(of: "  ", with: " ")

        let calories = firstNumber(
            in: flat,
            patterns: [
                #"(?:энергетическая\s+ценность|калорийность|energy)[^\d]{0,50}\d+(?:\.\d+)?\s*(?:кдж|kj)?[^\d]{0,30}(\d{1,4}(?:\.\d+)?)\s*(?:ккал|kcal)"#,
                #"(\d{1,4}(?:\.\d+)?)\s*(?:ккал|kcal)"#
            ]
        )
        let proteins = firstNumber(
            in: flat,
            patterns: [
                #"(?:белки|белок|protein|proteins)[^\d]{0,30}(\d{1,3}(?:\.\d+)?)"#
            ]
        )
        let fats = firstNumber(
            in: flat,
            patterns: [
                #"(?:жиры|жир|fat|fats)[^\d]{0,30}(\d{1,3}(?:\.\d+)?)"#
            ]
        )
        let carbohydrates = firstNumber(
            in: flat,
            patterns: [
                #"(?:углеводы|углеводов|carbohydrates|carbs)[^\d]{0,30}(\d{1,3}(?:\.\d+)?)"#
            ]
        )
        let sugars = firstNumber(
            in: flat,
            patterns: [
                #"(?:сахара|сахар|sugars)[^\d]{0,30}(\d{1,3}(?:\.\d+)?)"#
            ]
        )
        let salt = firstNumber(
            in: flat,
            patterns: [
                #"(?:соль|salt)[^\d]{0,30}(\d{1,3}(?:\.\d+)?)"#
            ]
        )

        guard calories != nil || proteins != nil || fats != nil || carbohydrates != nil else {
            return nil
        }

        return BarcodeProductNutrition(
            calories: calories,
            proteins: proteins,
            fats: fats,
            carbohydrates: carbohydrates,
            sugars: sugars,
            salt: salt,
            unit: "per_100g",
            source: "ocr"
        )
    }

    private static func extractIngredients(from text: String, lowercased lower: String) -> String? {
        let markers = ["состав", "ingredients", "ингредиенты", "құрамы", "состав продукта"]
        let stopWords = [
            "пищевая ценность",
            "энергетическая ценность",
            "белки",
            "жиры",
            "углеводы",
            "калорийность",
            "ккал",
            "срок годности",
            "дата",
            "хранить",
            "условия хранения",
            "nutrition",
            "best before"
        ]

        let lines = text
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard let markerLineIndex = lines.firstIndex(where: { line in
            let lowered = line.lowercased()
            return markers.contains { lowered.contains($0) }
        }) else {
            return nil
        }

        var values: [String] = []
        for index in markerLineIndex..<min(lines.count, markerLineIndex + 7) {
            let line = lines[index]
            let lowered = line.lowercased()
            if index > markerLineIndex, stopWords.contains(where: { lowered.contains($0) }) {
                break
            }

            if index == markerLineIndex {
                if let value = valueAfterMarker(in: line, markers: markers) {
                    values.append(value)
                }
            } else {
                values.append(line)
            }
        }

        let cleaned = values
            .joined(separator: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
        guard cleaned.count >= 8 else { return nil }
        return String(cleaned.prefix(420))
    }

    private static func valueAfterMarker(in line: String, markers: [String]) -> String? {
        guard let range = markers.compactMap({ line.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) }).first else {
            return nil
        }

        let sameLine = String(line[range.upperBound...])
            .replacingOccurrences(of: ":", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return sameLine.isEmpty ? nil : sameLine
    }

    private static func matches(_ pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard let range = Range(match.range, in: text) else { return nil }
            return String(text[range])
        }
    }

    private static func firstNumber(in text: String, patterns: [String]) -> Double? {
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
                continue
            }
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            guard let match = regex.firstMatch(in: text, range: range),
                  match.numberOfRanges > 1,
                  let valueRange = Range(match.range(at: 1), in: text)
            else {
                continue
            }
            if let value = Double(text[valueRange].replacingOccurrences(of: ",", with: ".")) {
                return value
            }
        }
        return nil
    }
}

enum GS1Parser {
    static func parse(_ value: String) -> GS1Data {
        let text = value.replacingOccurrences(of: "\u{1D}", with: "|")
        var data = GS1Data()

        data.gtin = ai("01", fixed: 14, in: text)
        data.productionDate = parseYYMMDD(ai("11", fixed: 6, in: text))
        data.expirationDate = parseYYMMDD(ai("17", fixed: 6, in: text))
        data.lot = ai("10", fixed: nil, in: text)
        data.serial = ai("21", fixed: nil, in: text)

        return data
    }

    private static func ai(_ code: String, fixed: Int?, in text: String) -> String? {
        if let range = text.range(of: "(\(code))") {
            let tail = String(text[range.upperBound...])
            return fixedValue(tail, fixed: fixed)
        }
        if let range = text.range(of: code) {
            let tail = String(text[range.upperBound...])
            return fixedValue(tail, fixed: fixed)
        }
        return nil
    }

    private static func fixedValue(_ text: String, fixed: Int?) -> String? {
        let clean = text.split(separator: "|").first.map(String.init) ?? text
        if let fixed {
            guard clean.count >= fixed else { return nil }
            return String(clean.prefix(fixed))
        }
        let stop = clean.range(of: #"\(\d{2}\)"#, options: .regularExpression)?.lowerBound ?? clean.endIndex
        let value = String(clean[..<stop]).prefix(24)
        return value.isEmpty ? nil : String(value)
    }

    private static func parseYYMMDD(_ string: String?) -> Date? {
        guard let string, string.count == 6 else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyMMdd"
        formatter.timeZone = .current
        return formatter.date(from: string)
    }
}

enum PDF417Parser {
    static func exportJSON(from value: String) -> String {
        let lines = value.split(whereSeparator: \.isNewline).map(String.init)
        let payload: [String: Any] = [
            "raw": value,
            "lineCount": lines.count,
            "lines": lines,
            "containsStructuredSeparators": value.contains("|") || value.contains("\n")
        ]
        guard
            let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted]),
            let json = String(data: data, encoding: .utf8)
        else {
            return #"{"raw":""}"#
        }
        return json
    }
}

struct ProductLookupService {
    private let barcodeMap: [String: String] = [
        "4601234567890": "cottage",
        "4600987654321": "activia",
        "046000123456": "lays",
        "012345678905": "lays",
        "5901234123457": "cottage",
        "96385074": "activia"
    ]

    func product(for result: BarcodeScanResult) -> Product? {
        let candidates = normalizedCandidates(value: result.value, format: result.format)
        guard let productId = candidates.compactMap({ barcodeMap[$0] }).first else { return nil }
        return productById(productId)
    }

    private func normalizedCandidates(value: String, format: ScanCodeFormat) -> [String] {
        let digits = value.filter(\.isNumber)
        var values = [value, digits]

        if format == .upca, digits.count == 12 {
            values.append("0" + digits)
        }
        if format == .ean13, digits.count == 13, digits.hasPrefix("0") {
            values.append(String(digits.dropFirst()))
        }
        if format == .upce {
            values.append(expandUPCE(digits))
        }

        return Array(Set(values.filter { !$0.isEmpty }))
    }

    private func expandUPCE(_ value: String) -> String {
        guard value.count == 8 else { return value }
        return value
    }
}

struct BarcodeScannerView: View {
    @StateObject private var viewModel = BarcodeScannerViewModel()
    let onHistory: () -> Void
    let onProductFound: (String) -> Void

    private var showsCapturedOverlay: Bool {
        viewModel.isCaptured && !viewModel.isScanningComposition
    }

    var body: some View {
        VStack(spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("FreshLife Scanner")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x5F6368))
                    Text(viewModel.mode == .classic ? "Наведи камеру на код" : "Код, состав и КБЖУ")
                        .font(.system(size: 31, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: 0x111111))
                        .lineLimit(2)
                }
                Spacer()
                Button("История", action: onHistory)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color(hex: 0x6D45D6))
                    .zIndex(4)
            }

            HStack(spacing: 8) {
                ForEach(BarcodeScannerMode.allCases, id: \.self) { mode in
                    Button {
                        guard !viewModel.isCaptured else { return }
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            viewModel.mode = mode
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Text(mode.title)
                                .font(.system(size: 14, weight: .black, design: .rounded))
                            Text(mode.subtitle)
                                .font(.system(size: 11, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .foregroundStyle(viewModel.mode == mode ? .white : Color(hex: 0x5F6368))
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(
                            viewModel.mode == mode
                                ? Color(hex: 0x0891B2)
                                : Color.white.opacity(0.72),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(viewModel.mode == mode ? Color.white.opacity(0.42) : Color.black.opacity(0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isCaptured)
                    .opacity(viewModel.isCaptured && viewModel.mode != mode ? 0.45 : 1)
                }
            }

            ZStack(alignment: .bottom) {
                CameraPreviewContainer(manager: viewModel.camera)
                    .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                    .blur(radius: showsCapturedOverlay ? 12 : 0)
                    .scaleEffect(showsCapturedOverlay ? 1.025 : 1)
                    .opacity(viewModel.isPresented ? 1 : 0)

                LinearGradient(
                    colors: [
                        Color.black.opacity(showsCapturedOverlay ? 0.40 : 0.24),
                        Color.black.opacity(showsCapturedOverlay ? 0.12 : 0.00),
                        Color.black.opacity(showsCapturedOverlay ? 0.52 : 0.36)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))

                ProductFocusBackdrop()
                    .allowsHitTesting(false)
                    .opacity(showsCapturedOverlay ? 0 : 1)
                    .zIndex(2)

                BarcodeOverlayView(frame: viewModel.overlayFrame, isVisible: viewModel.overlayVisible, isLocked: viewModel.isLocked)
                    .zIndex(3)

                if showsCapturedOverlay {
                    CapturedCameraOverlay(
                        result: viewModel.capturedResult,
                        product: viewModel.product,
                        isSearching: viewModel.isSearchingBarcode,
                        message: viewModel.barcodeSearchMessage,
                        onRescan: {
                            viewModel.showCapturedSheet = false
                            viewModel.rescan(onProductFound: onProductFound)
                        }
                    )
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                    .zIndex(4)
                }

                VStack(spacing: 12) {
                    if let result = viewModel.result {
                        ScanResultView(result: result, product: viewModel.product, message: viewModel.previewMessage)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else {
                        Text(viewModel.statusText)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.92))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Color.white.opacity(0.16), in: Capsule())
                    }

                    if !showsCapturedOverlay {
                        HStack(spacing: 12) {
                        ScannerGlassButton(systemName: viewModel.camera.isTorchOn ? "bolt.fill" : "bolt.slash.fill", active: viewModel.camera.isTorchOn, action: viewModel.toggleTorch)
                            .disabled(!viewModel.camera.hasTorch)
                            .opacity(viewModel.camera.hasTorch ? 1 : 0.45)

                            Button(action: onHistory) {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 19, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 52, height: 52)
                                    .background(Color.white.opacity(0.16), in: Circle())
                                    .overlay(Circle().stroke(Color.white.opacity(0.36), lineWidth: 1))
                            }
                        }
                    }
                }
                .padding(16)
                .zIndex(5)

                if !viewModel.camera.isAuthorized {
                    Text("Разреши доступ к камере, чтобы сканировать коды.")
                        .font(.system(size: 15, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                        .padding(18)
                        .background(Color.black.opacity(0.38), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .padding()
                        .zIndex(5)
                }
            }
            .frame(height: 520)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .shadow(color: Color.black.opacity(0.12), radius: 24, y: 16)
            .onAppear { viewModel.start(onProductFound: onProductFound) }
            .onDisappear { viewModel.stop() }
            .animation(.spring(response: 0.32, dampingFraction: 0.82), value: viewModel.result)
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: viewModel.isCaptured)
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: viewModel.isScanningComposition)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .sheet(isPresented: $viewModel.showCapturedSheet) {
            CapturedBarcodeSheet(
                result: viewModel.capturedResult,
                product: viewModel.product,
                apiItems: viewModel.barcodeSearchItems,
                apiCode: viewModel.barcodeSearchCode,
                searchMessage: viewModel.barcodeSearchMessage,
                history: viewModel.scanHistory,
                onOpenProduct: { productId in
                    viewModel.showCapturedSheet = false
                    onProductFound(productId)
                },
                onRescan: {
                    viewModel.showCapturedSheet = false
                    viewModel.rescan(onProductFound: onProductFound)
                }
            )
            .presentationDetents([.height(430)])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(34)
        }
    }
}

struct CapturedCameraOverlay: View {
    let result: BarcodeScanResult?
    let product: Product?
    let isSearching: Bool
    let message: String?
    let onRescan: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            if isSearching {
                ProgressView()
                    .tint(.white)
                    .controlSize(.large)
            } else {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color(hex: 0x82F044))
                    .shadow(color: Color(hex: 0x82F044).opacity(0.42), radius: 16, y: 4)
            }

            VStack(spacing: 5) {
                Text(isSearching ? "Ищем товар" : "Штрихкод сохранён")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                if let result {
                    Text(result.value)
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }

                if let product {
                    Text(product.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                } else if let message {
                    Text(message)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.72))
                        .multilineTextAlignment(.center)
                }
            }

            Button(action: onRescan) {
                Label("Повторить скан", systemImage: "barcode.viewfinder")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color(hex: 0x111111))
                    .padding(.horizontal, 18)
                    .frame(height: 52)
                    .background(.white.opacity(0.92), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.82), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.18), radius: 18, y: 10)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.34), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.24), radius: 26, y: 16)
        .padding(.horizontal, 26)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

struct CapturedBarcodeSheet: View {
    let result: BarcodeScanResult?
    let product: Product?
    let apiItems: [BarcodeSearchItem]
    let apiCode: String?
    let searchMessage: String?
    let history: [BarcodeScanResult]
    let onOpenProduct: (String) -> Void
    let onRescan: () -> Void

    private var displayCode: String {
        apiCode ?? result?.value ?? ""
    }

    private var apiProducts: [(BarcodeSearchItem, Product)] {
        let code = displayCode
        guard !code.isEmpty else { return [] }
        return apiItems.enumerated().map { index, item in
            let product = DynamicProductCatalog.shared.register(item: item, code: code, index: index)
            return (item, product)
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0xFBFAFF),
                    Color(hex: 0xF1EBFF),
                    Color.white
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Штрихкод сохранён", systemImage: "checkmark.seal.fill")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0x43B66F))

                    Text(displayCode.isEmpty ? "Код не найден" : displayCode)
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0x111111))
                        .lineLimit(1)
                        .minimumScaleFactor(0.62)
                        .textSelection(.enabled)

                    Text(result?.format.title ?? "Штрихкод")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(hex: 0x5F6368))
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Найденные товары")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0x111111))

                    if !apiProducts.isEmpty {
                        VStack(spacing: 10) {
                            ForEach(apiProducts, id: \.1.id) { item, product in
                                CapturedAPIProductRow(product: product, item: item, code: displayCode) {
                                    onOpenProduct(product.id)
                                }
                            }
                        }
                    } else if let product {
                        CapturedProductRow(product: product, code: displayCode) {
                            onOpenProduct(product.id)
                        }
                    } else {
                        Text(searchMessage ?? "По этому штрихкоду товаров пока нет. Код сохранён, можно добавить продукт позже.")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x5F6368))
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.86), lineWidth: 1))
                    }

                }

                Spacer(minLength: 0)

                Button(action: onRescan) {
                    Label("Сканировать снова", systemImage: "barcode.viewfinder")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Color(hex: 0x6D45D6), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(22)
        }
    }
}

struct CapturedProductRow: View {
    let product: Product
    let code: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                CapturedProductThumb(product: product, size: 58)
                VStack(alignment: .leading, spacing: 5) {
                    Text(product.name)
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0x111111))
                        .lineLimit(2)
                    Text(code)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color(hex: 0x5F6368))
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(Color(hex: 0x6D45D6))
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 86)
            .background(Color.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.90), lineWidth: 1))
            .shadow(color: Color(hex: 0x6D45D6).opacity(0.10), radius: 18, y: 10)
        }
        .buttonStyle(.plain)
    }
}

struct CapturedAPIProductRow: View {
    let product: Product
    let item: BarcodeSearchItem
    let code: String
    let action: () -> Void

    private var compositionText: String? {
        let value = item.composition.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        let lowered = value.lowercased()
        return lowered == "состав не найден" || lowered == "состав не указан" ? nil : value
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                CapturedProductThumb(product: product, size: 58)

                VStack(alignment: .leading, spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0x111111))
                        .lineLimit(2)

                    if let compositionText {
                        Text(compositionText)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color(hex: 0x5F6368))
                            .lineLimit(3)
                    }

                    Text(code)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color(hex: 0x7A7A7A))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(Color(hex: 0x6D45D6))
                    .frame(height: 58)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.80), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.92), lineWidth: 1))
            .shadow(color: Color(hex: 0x6D45D6).opacity(0.10), radius: 18, y: 10)
        }
        .buttonStyle(.plain)
    }
}

struct CapturedProductThumb: View {
    let product: Product
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.94), Color(hex: 0xEAE4FF).opacity(0.58)],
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
                            .padding(size * 0.10)
                    case .failure:
                        Image(systemName: "shippingbox.fill")
                            .font(.system(size: size * 0.42, weight: .bold))
                            .foregroundStyle(Color(hex: 0x6D45D6))
                    default:
                        ProgressView()
                            .tint(Color(hex: 0x6D45D6))
                    }
                }
            } else if let assetName = product.assetName {
                Image(assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.13)
            } else {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(Color(hex: 0x6D45D6))
            }
        }
        .frame(width: size, height: size)
        .overlay(RoundedRectangle(cornerRadius: size * 0.30, style: .continuous).stroke(Color.white.opacity(0.86), lineWidth: 1))
    }
}

struct ProductFocusBackdrop: View {
    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let focusWidth = min(width * 0.74, 310)
            let focusHeight = min(height * 0.54, 300)
            let focusRect = CGRect(
                x: (width - focusWidth) / 2,
                y: max(86, (height - focusHeight) / 2 - 18),
                width: focusWidth,
                height: focusHeight
            )

            ZStack {
                Rectangle()
                    .fill(Color.black.opacity(0.18))
                    .mask(FocusCutoutShape(focusRect: focusRect, cornerRadius: 30).fill(style: FillStyle(eoFill: true)))

                RadialGradient(
                    colors: [
                        Color.clear,
                        Color.black.opacity(0.06),
                        Color.black.opacity(0.22)
                    ],
                    center: .center,
                    startRadius: min(focusRect.width, focusRect.height) * 0.36,
                    endRadius: max(width, height) * 0.62
                )

                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.72), .white.opacity(0.20), .white.opacity(0.58)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.3
                    )
                    .frame(width: focusRect.width, height: focusRect.height)
                    .position(x: focusRect.midX, y: focusRect.midY)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
    }
}

struct FocusCutoutShape: Shape {
    let focusRect: CGRect
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(rect)
        path.addRoundedRect(in: focusRect, cornerSize: CGSize(width: cornerRadius, height: cornerRadius))
        return path
    }
}

struct CameraPreviewContainer: UIViewRepresentable {
    let manager: CameraManager

    func makeUIView(context: Context) -> ScannerPreviewView {
        let view = ScannerPreviewView(session: manager.session)
        view.onFocusPoint = { [manager] viewPoint, devicePoint in
            manager.focus(at: devicePoint)
        }
        manager.attachPreviewLayer(view.previewLayer)
        return view
    }

    func updateUIView(_ uiView: ScannerPreviewView, context: Context) {
        uiView.previewLayer.session = manager.session
        uiView.onFocusPoint = { [manager] viewPoint, devicePoint in
            manager.focus(at: devicePoint)
        }
        manager.attachPreviewLayer(uiView.previewLayer)
    }
}

final class ScannerPreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    var onFocusPoint: ((CGPoint, CGPoint) -> Void)?
    private let focusRing = UIView(frame: CGRect(x: 0, y: 0, width: 74, height: 74))

    init(session: AVCaptureSession) {
        super.init(frame: .zero)
        previewLayer.session = session
        previewLayer.videoGravity = .resizeAspectFill
        backgroundColor = .black
        setupFocusRing()
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap(_:))))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        previewLayer.frame = bounds
    }

    private func setupFocusRing() {
        focusRing.isHidden = true
        focusRing.isUserInteractionEnabled = false
        focusRing.layer.borderColor = UIColor.white.withAlphaComponent(0.95).cgColor
        focusRing.layer.borderWidth = 2
        focusRing.layer.cornerRadius = 14
        focusRing.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        addSubview(focusRing)
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        let viewPoint = recognizer.location(in: self)
        let devicePoint = previewLayer.captureDevicePointConverted(fromLayerPoint: viewPoint)
        onFocusPoint?(viewPoint, devicePoint)
        showFocusRing(at: viewPoint)
    }

    private func showFocusRing(at point: CGPoint) {
        focusRing.center = point
        focusRing.transform = CGAffineTransform(scaleX: 1.22, y: 1.22)
        focusRing.alpha = 0
        focusRing.isHidden = false

        UIView.animate(withDuration: 0.18, delay: 0, options: [.curveEaseOut]) {
            self.focusRing.transform = .identity
            self.focusRing.alpha = 1
        } completion: { _ in
            UIView.animate(withDuration: 0.28, delay: 0.55, options: [.curveEaseIn]) {
                self.focusRing.alpha = 0
            } completion: { _ in
                self.focusRing.isHidden = true
            }
        }
    }
}

struct BarcodeOverlayView: View {
    let frame: CGRect?
    let isVisible: Bool
    let isLocked: Bool
    @State private var searching = false
    @State private var successPulse = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let frame, frame.width > 8, frame.height > 8 {
                    BarcodeTargetFrame(isLocked: isLocked, pulse: successPulse)
                        .frame(width: frame.width, height: frame.height)
                        .position(x: frame.midX, y: frame.midY)
                        .opacity(isVisible ? 1 : 0)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 1.05).combined(with: .opacity),
                            removal: .scale(scale: 0.96).combined(with: .opacity)
                        ))
                        .onChange(of: isLocked) { _, locked in
                            guard locked else { successPulse = false; return }
                            let animation = Animation.easeInOut(duration: 0.18).repeatCount(2, autoreverses: true)
                            withAnimation(animation) {
                                successPulse = true
                            }
                            Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 420_000_000)
                                guard !Task.isCancelled else { return }
                                withAnimation(.easeOut(duration: 0.12)) {
                                    successPulse = false
                                }
                            }
                        }
                } else {
                    ZStack {
                        ScanningAura(active: searching)
                        SearchCorners()
                            .scaleEffect(searching ? 1.018 : 0.985)
                            .opacity(searching ? 1 : 0.82)
                            .onAppear {
                                withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: true)) {
                                    searching = true
                                }
                            }
                    }
                    .frame(width: max(230, proxy.size.width - 76), height: min(240, proxy.size.height * 0.48))
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
                }
            }
        }
        .animation(.easeOut(duration: 0.17), value: frame)
        .animation(.easeOut(duration: 0.20), value: isVisible)
    }
}

struct BarcodeTargetFrame: View {
    let isLocked: Bool
    let pulse: Bool

    var body: some View {
        GeometryReader { proxy in
            let corner = min(30, max(12, min(proxy.size.width, proxy.size.height) * 0.42))
            let lineWidth = min(4, max(2.4, min(proxy.size.width, proxy.size.height) * 0.10))

            ZStack {
                RoundedRectangle(cornerRadius: min(14, min(proxy.size.width, proxy.size.height) * 0.24), style: .continuous)
                    .stroke(Color(hex: 0x82F044).opacity(isLocked ? 0.58 : 0.30), lineWidth: 1.2)
                    .background(
                        RoundedRectangle(cornerRadius: min(14, min(proxy.size.width, proxy.size.height) * 0.24), style: .continuous)
                            .fill(Color(hex: 0x82F044).opacity(isLocked ? 0.10 : 0.04))
                    )

                VStack {
                    HStack {
                        TargetCorner(size: corner, lineWidth: lineWidth)
                        Spacer(minLength: 0)
                        TargetCorner(size: corner, lineWidth: lineWidth).rotationEffect(.degrees(90))
                    }
                    Spacer(minLength: 0)
                    HStack {
                        TargetCorner(size: corner, lineWidth: lineWidth).rotationEffect(.degrees(270))
                        Spacer(minLength: 0)
                        TargetCorner(size: corner, lineWidth: lineWidth).rotationEffect(.degrees(180))
                    }
                }
            }
        }
        .scaleEffect(isLocked ? (pulse ? 1.05 : 1.0) : 1.0)
        .shadow(color: Color(hex: 0x82F044).opacity(isLocked ? 0.72 : 0.40), radius: isLocked ? 16 : 9)
        .shadow(color: Color.white.opacity(0.24), radius: 5)
    }
}

struct TargetCorner: View {
    let size: CGFloat
    let lineWidth: CGFloat

    var body: some View {
        Path { path in
            let inset = lineWidth / 2
            let radius = size * 0.28
            path.move(to: CGPoint(x: inset, y: size - inset))
            path.addLine(to: CGPoint(x: inset, y: radius))
            path.addQuadCurve(to: CGPoint(x: radius, y: inset), control: CGPoint(x: inset, y: inset))
            path.addLine(to: CGPoint(x: size - inset, y: inset))
        }
        .stroke(
            LinearGradient(colors: [Color.white, Color(hex: 0x82F044)], startPoint: .topLeading, endPoint: .bottomTrailing),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
        )
        .frame(width: size, height: size)
    }
}

struct ScanningAura: View {
    let active: Bool
    @State private var phase = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.06),
                            Color(hex: 0x82F044).opacity(active ? 0.34 : 0.16),
                            Color.white.opacity(0.06)
                        ],
                        startPoint: phase ? .topLeading : .bottomTrailing,
                        endPoint: phase ? .bottomTrailing : .topLeading
                    ),
                    lineWidth: 2
                )
                .shadow(color: Color(hex: 0x82F044).opacity(active ? 0.36 : 0.18), radius: active ? 18 : 8)

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [
                            Color(hex: 0x82F044).opacity(active ? 0.10 : 0.04),
                            Color.clear
                        ],
                        center: phase ? .topTrailing : .bottomLeading,
                        startRadius: 12,
                        endRadius: 180
                    )
                )
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                phase = true
            }
        }
    }
}

struct SearchCorners: View {
    var body: some View {
        VStack {
            HStack {
                CameraCorner()
                Spacer()
                CameraCorner().rotationEffect(.degrees(90))
            }
            Spacer()
            HStack {
                CameraCorner().rotationEffect(.degrees(270))
                Spacer()
                CameraCorner().rotationEffect(.degrees(180))
            }
        }
        .shadow(color: Color(hex: 0x82F044).opacity(0.54), radius: 10)
    }
}

struct CameraCorner: View {
    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 2, y: 42))
            path.addLine(to: CGPoint(x: 2, y: 13))
            path.addQuadCurve(to: CGPoint(x: 13, y: 2), control: CGPoint(x: 2, y: 2))
            path.addLine(to: CGPoint(x: 42, y: 2))
        }
        .stroke(LinearGradient(colors: [.white, Color(hex: 0x82F044)], startPoint: .topLeading, endPoint: .bottomTrailing), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        .frame(width: 44, height: 44)
    }
}

struct ScannerGlassButton: View {
    let systemName: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(active ? Color(hex: 0xFFF4A8) : .white)
                .frame(width: 52, height: 52)
                .background(Color.white.opacity(active ? 0.26 : 0.16), in: Circle())
                .overlay(Circle().stroke(Color.white.opacity(active ? 0.68 : 0.36), lineWidth: 1))
                .shadow(color: active ? Color(hex: 0xFFE66A).opacity(0.30) : .clear, radius: 14, y: 7)
        }
        .buttonStyle(.plain)
    }
}

struct ScannerFormatIndicator: View {
    let format: ScanCodeFormat?

    var body: some View {
        Text(format?.title ?? "AUTO")
            .font(.system(size: 13, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .frame(minWidth: 92, minHeight: 52)
            .background(Color.white.opacity(0.16), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.36), lineWidth: 1))
    }
}

struct ScanResultView: View {
    let result: BarcodeScanResult
    let product: Product?
    let message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(result.format.foundTitle, systemImage: "checkmark.seal.fill")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: 0x82F044))
                Spacer()
                if let freshness = result.payload.gs1?.freshness, freshness != .unknown {
                    Text(freshness.title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.black.opacity(0.78))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(freshness.color, in: Capsule())
                }
            }

            Text(product?.name ?? (message ?? result.value))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(2)

            if let gtin = result.payload.gs1?.gtin {
                Text("GTIN \(gtin)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.70))
            } else {
                Text(result.value)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.70))
                    .lineLimit(1)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.34), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Color.white.opacity(0.28), lineWidth: 1))
    }
}
