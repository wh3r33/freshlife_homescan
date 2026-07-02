import CoreGraphics
import Foundation

struct BarcodeHistoryRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let value: String
    let format: ScanCodeFormat
    let productId: String?
    let scannedAt: Date

    init(id: UUID = UUID(), value: String, format: ScanCodeFormat, productId: String?, scannedAt: Date = Date()) {
        self.id = id
        self.value = value
        self.format = format
        self.productId = productId
        self.scannedAt = scannedAt
    }

    init(result: BarcodeScanResult, productId: String?) {
        self.init(value: result.value, format: result.format, productId: productId, scannedAt: result.detectedAt)
    }

    var scanResult: BarcodeScanResult {
        BarcodeScanResult(
            value: value,
            format: format,
            bounds: .zero,
            detectedAt: scannedAt
        )
    }
}

final class BarcodeHistoryStore {
    static let shared = BarcodeHistoryStore()

    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let fileManager: FileManager

    private init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    var fileURL: URL {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("freshlife_barcode_history.json")
    }

    func loadRecords() -> [BarcodeHistoryRecord] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? decoder.decode([BarcodeHistoryRecord].self, from: data)) ?? []
    }

    func loadResults() -> [BarcodeScanResult] {
        loadRecords().map(\.scanResult)
    }

    func append(_ result: BarcodeScanResult, productId: String?) {
        var records = loadRecords()
        records.insert(BarcodeHistoryRecord(result: result, productId: productId), at: 0)
        save(records)
    }

    func clear() {
        save([])
    }

    private func save(_ records: [BarcodeHistoryRecord]) {
        guard let data = try? encoder.encode(records) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }
}
