//
//  ResaleAITests.swift
//  ResaleAITests
//
//  Unit tests covering JSON Profile v1-v3 import/export, schema migration,
//  CSV escaping & formula-injection defense, profit/ROI calculations,
//  number parsing, currency formatting, and RU/UA/EN localization.
//

import XCTest
@testable import ResaleAI

final class ResaleAITests: XCTestCase {

    // MARK: - JSON Profile Export / Import & Schema Migrations

    func testBackupPayloadV3RoundTrip() throws {
        let streamID = UUID()
        let dealID = UUID()
        let entryID = UUID()
        let refDate = ISO8601DateFormatter().date(from: "2026-11-15T12:00:00Z")!

        let payload = BackupPayload(
            schemaVersion: 3,
            appVersion: "1.3",
            exportedAt: refDate,
            incomeStreams: [
                .init(id: streamID, name: "Freelance", icon: "laptopcomputer", template: "custom", sortOrder: 0, createdAt: refDate)
            ],
            deals: [
                .init(
                    id: dealID,
                    title: "MacBook Air M2",
                    category: "Ноутбуки",
                    buyPrice: 24000,
                    sellPrice: 31000,
                    deliveryCost: 300,
                    repairCost: 200,
                    status: DealStatus.sold.rawValue,
                    platform: SalePlatform.olx.rawValue,
                    buyDate: refDate,
                    sellDate: refDate,
                    serialNumber: "SN123",
                    batteryHealth: "95%",
                    condition: "Mint",
                    notes: "Fast flip"
                )
            ],
            customEntries: [
                .init(
                    id: entryID,
                    streamID: streamID,
                    date: refDate,
                    title: "Dashboard UI",
                    clientOrVenue: "Client A",
                    amount: 15000,
                    tipsOrBonus: 1000,
                    expenses: 500,
                    workingHours: "10h",
                    isPaid: true,
                    notes: ""
                )
            ],
            djEntries: [],
            waiterEntries: [],
            sideJobs: []
        )

        let data = try ProfileTransferService.encode(payload)
        let decoded = try ProfileTransferService.decode(from: data)

        XCTAssertEqual(decoded.schemaVersion, 3)
        XCTAssertEqual(decoded.appVersion, "1.3")
        XCTAssertEqual(decoded.incomeStreams?.count, 1)
        XCTAssertEqual(decoded.incomeStreams?.first?.id, streamID)
        XCTAssertEqual(decoded.deals.count, 1)
        XCTAssertEqual(decoded.deals.first?.title, "MacBook Air M2")
        XCTAssertEqual(decoded.customEntries?.count, 1)
        XCTAssertEqual(decoded.customEntries?.first?.amount, 15000)
    }

    func testLegacySchemaV1DecodingWithPayFallback() throws {
        let v1JSON = """
        {
          "schemaVersion": 1,
          "appVersion": "1.0",
          "exportedAt": "2026-05-01T12:00:00Z",
          "deals": [],
          "djEntries": [
            {
              "title": "Club Set",
              "pay": 4500,
              "date": "2026-05-01T12:00:00Z"
            }
          ],
          "waiterEntries": [],
          "sideJobs": []
        }
        """.data(using: .utf8)!

        let decoded = try ProfileTransferService.decode(from: v1JSON)
        XCTAssertEqual(decoded.schemaVersion, 1)
        XCTAssertNil(decoded.incomeStreams)
        XCTAssertEqual(decoded.djEntries.count, 1)
        XCTAssertNil(decoded.djEntries.first?.fee)
        XCTAssertEqual(decoded.djEntries.first?.pay, 4500)
    }

    func testUnsupportedSchemaVersionThrows() {
        let invalidJSON = """
        {
          "schemaVersion": 99,
          "appVersion": "9.0",
          "exportedAt": "2026-05-01T12:00:00Z",
          "deals": [],
          "djEntries": [],
          "waiterEntries": [],
          "sideJobs": []
        }
        """.data(using: .utf8)!

        XCTAssertThrowsError(try ProfileTransferService.decode(from: invalidJSON)) { error in
            XCTAssertEqual(error as? ProfileTransferError, .unsupportedSchemaVersion(99))
        }
    }

    func testSanitizeAmountClampsInvalidAndNegativeValues() {
        XCTAssertEqual(ProfileTransferService.sanitizeAmount(nil), 0)
        XCTAssertEqual(ProfileTransferService.sanitizeAmount(-500), 0)
        XCTAssertEqual(ProfileTransferService.sanitizeAmount(.nan), 0)
        XCTAssertEqual(ProfileTransferService.sanitizeAmount(.infinity), 0)
        XCTAssertEqual(ProfileTransferService.sanitizeAmount(1234.5), 1234.5)
    }

    // MARK: - CSV Escaping & Formula Injection Defense

    func testCSVEscapingAndFormulaInjectionProtection() {
        XCTAssertEqual(ProfileTransferService.csvEscape("MacBook Air"), "MacBook Air")
        XCTAssertEqual(ProfileTransferService.csvEscape("Air, M2"), "\"Air, M2\"")
        XCTAssertEqual(ProfileTransferService.csvEscape("13\" Pro"), "\"13\"\" Pro\"")
        XCTAssertEqual(ProfileTransferService.csvEscape("Line1\nLine2"), "\"Line1\nLine2\"")

        // Formula injection prefixes neutralized with leading apostrophe in text cells
        XCTAssertEqual(ProfileTransferService.csvEscape("=SUM(A1:A5)"), "'=SUM(A1:A5)")
        XCTAssertEqual(ProfileTransferService.csvEscape(" =SUM(A1:A5)"), "' =SUM(A1:A5)")
        XCTAssertEqual(ProfileTransferService.csvEscape("  +1+1"), "'  +1+1")
        XCTAssertEqual(ProfileTransferService.utf8BOM, "\u{FEFF}")
        XCTAssertEqual(ProfileTransferService.csvEscape("+cmd|' /C calc'!A0"), "'+cmd|' /C calc'!A0")
        XCTAssertEqual(ProfileTransferService.csvEscape("-2+3"), "'-2+3")
        XCTAssertEqual(ProfileTransferService.csvEscape("@SUM(1,2)"), "\"'@SUM(1,2)\"")
    }

    func testCSVNumericExportPreservesNegativeNumbersAndRejectsOverflow() throws {
        XCTAssertEqual(try ProfileTransferService.csvNumber(12500.5), "12500.50")
        XCTAssertEqual(try ProfileTransferService.csvNumber(-1500.25), "-1500.25")
        XCTAssertEqual(try ProfileTransferService.csvNumber(0), "0.00")
        XCTAssertThrowsError(try ProfileTransferService.csvNumber(.nan))
        XCTAssertThrowsError(try ProfileTransferService.csvNumber(.infinity))
        XCTAssertThrowsError(try ProfileTransferService.csvNumber(ProfileTransferService.maxFinancialAmount + 1))
    }

    // MARK: - Profit, Cost & ROI Calculations

    func testDealProfitAndROICalculations() {
        let deal = Deal(
            title: "iPhone 15 Pro",
            buyPrice: 20000,
            sellPrice: 26000,
            deliveryCost: 500,
            repairCost: 500,
            status: .sold,
            platform: .olx
        )

        XCTAssertEqual(deal.totalCost, 21000, accuracy: 0.001)
        XCTAssertEqual(deal.netProfit, 5000, accuracy: 0.001)
        XCTAssertEqual(deal.roi, (5000.0 / 21000.0) * 100.0, accuracy: 0.01)
        XCTAssertTrue(deal.isSold)
    }

    func testCustomAndDJAndWaiterNetIncomeCalculations() {
        let dj = DJEntry(title: "Event", status: .completed, fee: 5000, tips: 800, expenses: 300)
        XCTAssertEqual(dj.netIncome, 5500, accuracy: 0.001)

        let waiterCalculated = WaiterEntry(shiftBasePay: 1000, tips: 650, bonus: 150, totalReported: nil)
        XCTAssertEqual(waiterCalculated.totalEarnings, 1800, accuracy: 0.001)

        let waiterReported = WaiterEntry(shiftBasePay: 1000, tips: 650, bonus: 150, totalReported: 2000)
        XCTAssertEqual(waiterReported.totalEarnings, 2000, accuracy: 0.001)

        let custom = CustomIncomeEntry(streamID: UUID(), title: "Audit", amount: 12000, tipsOrBonus: 1000, expenses: 400)
        XCTAssertEqual(custom.netIncome, 12600, accuracy: 0.001)
    }

    // MARK: - Number Parsing, Currency & Localization

    func testParseNonNegativeDouble() {
        XCTAssertEqual(Formatters.parseNonNegativeDouble(""), 0)
        XCTAssertNil(Formatters.parseNonNegativeDouble("", allowEmpty: false))
        XCTAssertEqual(Formatters.parseNonNegativeDouble("12 500,50"), 12500.5)
        XCTAssertEqual(Formatters.parseNonNegativeDouble("1000000000000"), ProfileTransferService.maxFinancialAmount)
        XCTAssertNil(Formatters.parseNonNegativeDouble("1000000000001"))
        XCTAssertNil(Formatters.parseNonNegativeDouble("1e300"))
        XCTAssertNil(Formatters.parseNonNegativeDouble("-100"))
        XCTAssertNil(Formatters.parseNonNegativeDouble("abc"))
    }

    func testCurrencyFormatting() {
        XCTAssertEqual(Formatters.currencyString(32500, currency: .uah), "32 500 ₴")
        XCTAssertEqual(Formatters.currencyString(32500, currency: .usd), "$32 500")
        XCTAssertEqual(Formatters.currencyString(32500, currency: .eur), "32 500 €")
        XCTAssertEqual(Formatters.signedCurrencyString(1500, currency: .usd), "+$1 500")
        XCTAssertEqual(Formatters.signedCurrencyString(-500, currency: .eur), "−500 €")
    }

    func testLocalizationMonthsAndStrings() {
        for month in 1...12 {
            XCTAssertFalse(AppLanguage.ru.shortMonth(month).isEmpty)
            XCTAssertFalse(AppLanguage.uk.shortMonth(month).isEmpty)
            XCTAssertFalse(AppLanguage.en.shortMonth(month).isEmpty)
            XCTAssertFalse(AppLanguage.ru.fullMonth(month).isEmpty)
            XCTAssertFalse(AppLanguage.uk.fullMonth(month).isEmpty)
            XCTAssertFalse(AppLanguage.en.fullMonth(month).isEmpty)
        }
        XCTAssertEqual(AppLanguage.ru.fullMonth(1), "Январь")
        XCTAssertEqual(AppLanguage.uk.fullMonth(1), "Січень")
        XCTAssertEqual(AppLanguage.en.fullMonth(1), "January")
        XCTAssertEqual(L10n.t(ru: "Финансы", uk: "Фінанси", en: "Finance", lang: .en), "Finance")
    }

    // MARK: - IT Projects & Schema v4

    func testITProjectCalculationsAndCurrencyConversion() {
        let start = MockData.calendarDate(year: 2026, month: 12, day: 8)
        let end = MockData.calendarDate(year: 2026, month: 12, day: 12)
        let project = ITProjectEntry(
            title: "Map Vorex Express LLC",
            client: "Vorex Express LLC",
            status: .inProgress,
            currency: .usd,
            exchangeRate: 45.20710345,
            contractPrice: 600,
            receivedAmount: 300,
            expenses: 10,
            billingDate: end,
            startDate: start,
            endDate: end,
            taskAndStack: "Next.js 15, TypeScript, MapLibre GL",
            paymentNotes: "50% prepayment"
        )

        XCTAssertEqual(project.netIncomeInProjectCurrency, 290, accuracy: 0.001)
        XCTAssertEqual(project.remainingInProjectCurrency, 300, accuracy: 0.001)
        XCTAssertEqual(project.effectiveDaysSpent, 4)
        XCTAssertEqual(project.netIncomeInBase(baseCurrency: .uah), 13110.06, accuracy: 0.01)
        XCTAssertEqual(project.netIncomeInBase(baseCurrency: .usd), 290, accuracy: 0.001)
        XCTAssertTrue(project.countsTowardIncome)

        let planned = ITProjectEntry(
            title: "Tg bot",
            status: .planned,
            currency: .usd,
            contractPrice: nil,
            receivedAmount: 0,
            expenses: 0
        )
        XCTAssertEqual(planned.remainingInProjectCurrency, 0, accuracy: 0.001)
        XCTAssertNil(planned.effectiveDaysSpent)
        XCTAssertFalse(planned.countsTowardIncome)
    }

    func testBackupPayloadV4WithITProjectsRoundTrip() throws {
        let streamID = UUID()
        let itID = UUID()
        let start = ISO8601DateFormatter().date(from: "2026-12-08T12:00:00Z")!
        let end = ISO8601DateFormatter().date(from: "2026-12-12T12:00:00Z")!

        let payload = BackupPayload(
            schemaVersion: 4,
            appVersion: "1.4",
            exportedAt: end,
            incomeStreams: [
                .init(id: streamID, name: "IT", icon: "laptopcomputer", template: "it", sortOrder: 0, createdAt: start)
            ],
            deals: [],
            customEntries: [],
            itEntries: [
                .init(
                    id: itID,
                    title: "Map Vorex Express LLC",
                    client: "Vorex Express LLC",
                    status: ITProjectStatus.inProgress.rawValue,
                    currency: AppCurrency.usd.rawValue,
                    exchangeRate: 45.20710345,
                    contractPrice: 600,
                    receivedAmount: 300,
                    expenses: 10,
                    billingDate: end,
                    startDate: start,
                    endDate: end,
                    manualDaysSpent: nil,
                    taskAndStack: "Next.js 15, MapLibre GL",
                    paymentNotes: "50% prepayment"
                )
            ],
            djEntries: [],
            waiterEntries: [],
            sideJobs: []
        )

        let data = try ProfileTransferService.encode(payload)
        let decoded = try ProfileTransferService.decode(from: data)

        XCTAssertEqual(decoded.schemaVersion, 4)
        XCTAssertEqual(decoded.incomeStreams?.first?.template, "it")
        XCTAssertEqual(decoded.itEntries?.count, 1)
        XCTAssertEqual(decoded.itEntries?.first?.contractPrice, 600)
        XCTAssertEqual(decoded.itEntries?.first?.receivedAmount, 300)
    }
}
