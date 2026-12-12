//
//  ITProjectEntry.swift
//  ResaleAI
//
//  Dedicated SwiftData model for IT / Freelance projects with per-entry currency,
//  exchange rate conversion, project stages, contract price vs received prepayment,
//  start/end dates, automatic day counting, and tech stack metadata.
//

import Foundation
import SwiftData
import SwiftUI

// MARK: - ITProjectStatus

enum ITProjectStatus: String, Codable, CaseIterable, Identifiable {
    case planned = "В планах"
    case inProgress = "В работе"
    case review = "На проверке"
    case completed = "Сдан"
    case cancelled = "Отменён"

    var id: String { rawValue }

    func label(lang: AppLanguage) -> String {
        switch self {
        case .planned:    return L10n.t(ru: "В планах", uk: "У планах", en: "Planned", lang: lang)
        case .inProgress: return L10n.t(ru: "В работе", uk: "В роботі", en: "In Progress", lang: lang)
        case .review:     return L10n.t(ru: "На проверке", uk: "На перевірці", en: "In Review", lang: lang)
        case .completed:  return L10n.t(ru: "Сдан", uk: "Здано", en: "Completed", lang: lang)
        case .cancelled:  return L10n.t(ru: "Отменён", uk: "Скасовано", en: "Cancelled", lang: lang)
        }
    }

    func tintColor(isDark: Bool) -> Color {
        switch self {
        case .planned:    return Color(red: 0.44, green: 0.54, blue: 0.68)
        case .inProgress: return DesignTokens.accent
        case .review:     return DesignTokens.warning(isDark: isDark)
        case .completed:  return DesignTokens.positive(isDark: isDark)
        case .cancelled:  return DesignTokens.negative(isDark: isDark)
        }
    }
}

// MARK: - ITProjectEntry

@Model
final class ITProjectEntry {
    var id: UUID
    var title: String
    var client: String
    var statusRaw: String
    var currencyRaw: String
    var exchangeRate: Double
    var contractPrice: Double?
    var receivedAmount: Double
    var expenses: Double
    var billingDate: Date
    var startDate: Date?
    var endDate: Date?
    var manualDaysSpent: Int?
    var taskAndStack: String
    var paymentNotes: String

    init(
        id: UUID = UUID(),
        title: String,
        client: String = "",
        status: ITProjectStatus = .inProgress,
        currency: AppCurrency = .usd,
        exchangeRate: Double = 45.21,
        contractPrice: Double? = nil,
        receivedAmount: Double = 0,
        expenses: Double = 0,
        billingDate: Date = .now,
        startDate: Date? = nil,
        endDate: Date? = nil,
        manualDaysSpent: Int? = nil,
        taskAndStack: String = "",
        paymentNotes: String = ""
    ) {
        self.id = id
        self.title = title
        self.client = client
        self.statusRaw = status.rawValue
        self.currencyRaw = currency.rawValue
        self.exchangeRate = exchangeRate
        self.contractPrice = contractPrice
        self.receivedAmount = receivedAmount
        self.expenses = expenses
        self.billingDate = billingDate
        self.startDate = startDate
        self.endDate = endDate
        self.manualDaysSpent = manualDaysSpent
        self.taskAndStack = taskAndStack
        self.paymentNotes = paymentNotes
    }

    var status: ITProjectStatus {
        get { ITProjectStatus(rawValue: statusRaw) ?? .planned }
        set { statusRaw = newValue.rawValue }
    }

    var projectCurrency: AppCurrency {
        get { AppCurrency(rawValue: currencyRaw) ?? .usd }
        set { currencyRaw = newValue.rawValue }
    }

    /// Net income in the project's native currency (received - expenses).
    var netIncomeInProjectCurrency: Double {
        receivedAmount - expenses
    }

    /// Remaining unpaid balance in the project's native currency.
    var remainingInProjectCurrency: Double {
        guard status != .cancelled, let price = contractPrice, price > 0 else { return 0 }
        return max(0, price - receivedAmount)
    }

    /// Automatic days between startDate and endDate, or manual override if set.
    var effectiveDaysSpent: Int? {
        if let manual = manualDaysSpent, manual > 0 {
            return manual
        }
        guard let start = startDate, let end = endDate else { return nil }
        let cal = Calendar.current
        let startDay = cal.startOfDay(for: start)
        let endDay = cal.startOfDay(for: end)
        let diff = cal.dateComponents([.day], from: startDay, to: endDay).day ?? 0
        return max(diff, 1)
    }

    /// Average net rate per spent day in project currency.
    var dailyRateInProjectCurrency: Double? {
        guard let days = effectiveDaysSpent, days > 0, netIncomeInProjectCurrency > 0 else { return nil }
        return netIncomeInProjectCurrency / Double(days)
    }

    /// Whether this entry contributes financially to dashboard totals.
    var countsTowardIncome: Bool {
        status != .cancelled && (receivedAmount > 0 || expenses > 0)
    }

    /// Converts an amount from this project's currency into the app's base currency.
    func convertToBase(_ amount: Double, baseCurrency: AppCurrency) -> Double {
        if projectCurrency == baseCurrency {
            return amount
        }
        let rate = exchangeRate > 0 && exchangeRate.isFinite ? exchangeRate : 1.0
        return amount * rate
    }

    func netIncomeInBase(baseCurrency: AppCurrency) -> Double {
        guard status != .cancelled else { return 0 }
        return convertToBase(netIncomeInProjectCurrency, baseCurrency: baseCurrency)
    }

    func remainingInBase(baseCurrency: AppCurrency) -> Double {
        convertToBase(remainingInProjectCurrency, baseCurrency: baseCurrency)
    }
}
