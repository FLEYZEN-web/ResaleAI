//
//  Formatters.swift
//  ResaleAI
//
//  Dynamic currency (₴ / $ / €), locale-aware date, and number helpers used throughout the UI.
//

import Foundation

enum Formatters {

    /// Grouping decimal formatter, e.g. "32 500" (pinned to en_US_POSIX so 4-digit numbers always group consistently)
    static let currency: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = true
        f.groupingSeparator = " "
        f.groupingSize = 3
        f.maximumFractionDigits = 0
        f.minimumFractionDigits = 0
        return f
    }()

    static func currencyString(_ value: Double, currency: AppCurrency = AppPreferences.currentCurrency) -> String {
        let sign = value < 0 ? "−" : ""
        let number = Self.currency.string(from: NSNumber(value: abs(value))) ?? "\(Int(abs(value)))"
        return currency.format(number, signPrefix: sign)
    }

    /// Signed currency string with +/- prefix, used for profit columns.
    static func signedCurrencyString(_ value: Double, currency: AppCurrency = AppPreferences.currentCurrency) -> String {
        let prefix = value > 0 ? "+" : (value < 0 ? "−" : "")
        let number = Self.currency.string(from: NSNumber(value: abs(value))) ?? "\(Int(abs(value)))"
        return currency.format(number, signPrefix: prefix)
    }

    static func percentString(_ value: Double, fractionDigits: Int = 1) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = fractionDigits
        f.maximumFractionDigits = fractionDigits
        f.positivePrefix = "+"
        let number = f.string(from: NSNumber(value: value)) ?? "\(value)"
        return "\(number)%"
    }

    static func shortDateString(_ date: Date, language: AppLanguage = AppPreferences.currentLanguage) -> String {
        let f = DateFormatter()
        f.dateFormat = "d MMM yyyy"
        f.locale = language.locale
        return f.string(from: date)
    }

    static var monthLabel: DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "LLL"
        f.locale = AppPreferences.currentLanguage.locale
        return f
    }

    static var monthYearLabel: DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        f.locale = AppPreferences.currentLanguage.locale
        return f
    }

    static func monthLabelString(_ date: Date, language: AppLanguage = AppPreferences.currentLanguage) -> String {
        let f = DateFormatter()
        f.dateFormat = "LLL"
        f.locale = language.locale
        return f.string(from: date)
    }

    static func monthYearLabelString(_ date: Date, language: AppLanguage = AppPreferences.currentLanguage) -> String {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        f.locale = language.locale
        return f.string(from: date)
    }

    /// Parses a non-negative finite Double from user text within [0, maxValue].
    static func parseNonNegativeDouble(
        _ text: String,
        allowEmpty: Bool = true,
        maxValue: Double = ProfileTransferService.maxFinancialAmount
    ) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return allowEmpty ? 0 : nil
        }
        let normalized = trimmed
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite, value >= 0, value <= maxValue else {
            return nil
        }
        return value
    }

    /// Formats a Double for editable text fields without losing fractional digits.
    static func editableNumberString(_ value: Double) -> String {
        guard value != 0, value.isFinite else { return "" }
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", value)
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.decimalSeparator = "."
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
