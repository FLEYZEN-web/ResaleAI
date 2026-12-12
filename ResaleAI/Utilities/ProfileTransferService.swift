//
//  ProfileTransferService.swift
//  ResaleAI
//
//  Testable, pure-Swift JSON Profile (v1-v3) & RFC 4180 CSV serialization/sanitization helpers.
//

import Foundation

// MARK: - Single Source of Truth for App Version

enum AppVersion {
    static var shortVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.4"
    }

    static var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "4"
    }

    static var displayString: String {
        "v\(shortVersion) (\(buildNumber))"
    }
}

// MARK: - Backup / Profile Codable Schema (v4, backward-compatible with v1–v3)

struct BackupPayload: Codable {
    var schemaVersion: Int
    var appVersion: String
    var exportedAt: Date
    var incomeStreams: [IncomeStreamDTO]?
    var deals: [DealDTO]
    var customEntries: [CustomIncomeEntryDTO]?
    var itEntries: [ITProjectDTO]?
    var djEntries: [DJEntryDTO]
    var waiterEntries: [WaiterEntryDTO]
    var sideJobs: [SideJobDTO]

    struct IncomeStreamDTO: Codable, Equatable {
        var id: UUID
        var name: String
        var icon: String
        var template: String
        var sortOrder: Int
        var createdAt: Date?
    }

    struct CustomIncomeEntryDTO: Codable, Equatable {
        var id: UUID?
        var streamID: UUID
        var date: Date
        var title: String
        var clientOrVenue: String?
        var amount: Double
        var tipsOrBonus: Double?
        var expenses: Double?
        var workingHours: String?
        var isPaid: Bool?
        var notes: String?
    }

    struct DealDTO: Codable, Equatable {
        var id: UUID?
        var title: String
        var category: String
        var buyPrice: Double
        var sellPrice: Double
        var deliveryCost: Double
        var repairCost: Double
        var status: String
        var platform: String
        var buyDate: Date
        var sellDate: Date?
        var serialNumber: String?
        var batteryHealth: String?
        var condition: String?
        var notes: String?
    }

    struct DJEntryDTO: Codable, Equatable {
        var id: UUID?
        var title: String
        var venueOrPlatform: String?
        var type: String?
        var status: String?
        var fee: Double?
        var pay: Double? // legacy v1 fallback
        var tips: Double?
        var expenses: Double?
        var durationMinutes: Int?
        var workingHours: String?
        var bpmRange: String?
        var genre: String?
        var date: Date
        var notes: String?
    }

    struct WaiterEntryDTO: Codable, Equatable {
        var id: UUID?
        var date: Date
        var shiftBasePay: Double?
        var tips: Double?
        var bonus: Double?
        var totalReported: Double?
        var venue: String?
        var notes: String?
    }

    struct SideJobDTO: Codable, Equatable {
        var id: UUID?
        var date: Date
        var title: String
        var workingHours: String?
        var pay: Double
        var isPaid: Bool?
        var notes: String?
    }

    struct ITProjectDTO: Codable, Equatable {
        var id: UUID?
        var title: String
        var client: String?
        var status: String?
        var currency: String?
        var exchangeRate: Double?
        var contractPrice: Double?
        var receivedAmount: Double
        var expenses: Double?
        var billingDate: Date
        var startDate: Date?
        var endDate: Date?
        var manualDaysSpent: Int?
        var taskAndStack: String?
        var paymentNotes: String?
    }
}

// MARK: - Pure Transfer & Sanitization Helpers

enum ProfileTransferService {
    static let supportedSchemaVersions = 1...4
    /// Reasonable upper bound (1 trillion) to prevent Double overflow in financial calculations and exports.
    static let maxFinancialAmount: Double = 1_000_000_000_000

    /// Clamps nil, non-finite, negative, or out-of-bounds values to valid range [0, maxFinancialAmount].
    static func sanitizeAmount(_ value: Double?) -> Double {
        guard let v = value, v.isFinite, v >= 0 else { return 0 }
        return min(v, maxFinancialAmount)
    }

    /// Formats a numeric CSV cell without adding formula-escape quotes to legitimate negative numbers.
    /// Throws an explicit error on non-finite or out-of-bounds values instead of silently substituting 0.00.
    static func csvNumber(_ value: Double) throws -> String {
        guard value.isFinite, abs(value) <= maxFinancialAmount else {
            throw ProfileTransferError.invalidNumericValue(value)
        }
        return String(format: "%.2f", value)
    }

    /// UTF-8 BOM prefix so Microsoft Excel renders Cyrillic characters properly.
    static let utf8BOM = "\u{FEFF}"

    /// RFC 4180 CSV escaping for text cells with spreadsheet formula-injection neutralization
    /// (including leading whitespace before formula trigger characters).
    static func csvEscape(_ raw: String) -> String {
        var value = raw
        let triggers: Set<Character> = ["=", "+", "-", "@", "\t", "\r"]
        let firstChar = value.first
        let firstNonSpace = value.drop(while: { $0 == " " || $0 == "\t" || $0 == "\r" || $0 == "\n" }).first
        if (firstChar.map { triggers.contains($0) } ?? false) ||
           (firstNonSpace.map { triggers.contains($0) } ?? false) {
            value = "'" + value
        }
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        if escaped.contains(",") || escaped.contains("\"") || escaped.contains("\n") || escaped.contains("\r") {
            return "\"\(escaped)\""
        }
        return escaped
    }

    /// Encodes a BackupPayload using ISO 8601 dates and deterministic sorted keys.
    static func encode(_ payload: BackupPayload) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    /// Decodes a BackupPayload (v1-v3) and validates its schemaVersion.
    static func decode(from data: Data) throws -> BackupPayload {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(BackupPayload.self, from: data)
        guard supportedSchemaVersions.contains(payload.schemaVersion) else {
            throw ProfileTransferError.unsupportedSchemaVersion(payload.schemaVersion)
        }
        return payload
    }
}

enum ProfileTransferError: LocalizedError, Equatable {
    case unsupportedSchemaVersion(Int)
    case invalidNumericValue(Double)

    static func == (lhs: ProfileTransferError, rhs: ProfileTransferError) -> Bool {
        switch (lhs, rhs) {
        case (.unsupportedSchemaVersion(let a), .unsupportedSchemaVersion(let b)):
            return a == b
        case (.invalidNumericValue(let a), .invalidNumericValue(let b)):
            return (a.isNaN && b.isNaN) || a == b
        default:
            return false
        }
    }

    var errorDescription: String? {
        switch self {
        case .unsupportedSchemaVersion(let version):
            return "Unsupported profile schema version: \(version)"
        case .invalidNumericValue(let value):
            return "Invalid or out-of-bounds financial amount: \(value)"
        }
    }
}
