//
//  AppPreferences.swift
//  ResaleAI
//
//  Global currency (₴ / $ / €), interface language (RU / UA / EN),
//  localized month names, and 1-click anonymized Demo Profile loader.
//

import Foundation
import SwiftData
import SwiftUI

// MARK: - Currency

enum AppCurrency: String, CaseIterable, Identifiable {
    case uah = "UAH"
    case usd = "USD"
    case eur = "EUR"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .uah: return "₴"
        case .usd: return "$"
        case .eur: return "€"
        }
    }

    var displayLabel: String {
        switch self {
        case .uah: return "₴ UAH"
        case .usd: return "$ USD"
        case .eur: return "€ EUR"
        }
    }

    var isPrefix: Bool {
        self == .usd
    }

    func format(_ formattedNumber: String, signPrefix: String = "") -> String {
        if isPrefix {
            return "\(signPrefix)\(symbol)\(formattedNumber)"
        } else {
            return "\(signPrefix)\(formattedNumber) \(symbol)"
        }
    }
}

// MARK: - Language

enum AppLanguage: String, CaseIterable, Identifiable {
    case ru = "ru"
    case uk = "uk"
    case en = "en"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .ru: return "RU"
        case .uk: return "UA"
        case .en: return "EN"
        }
    }

    var localeIdentifier: String {
        switch self {
        case .ru: return "ru_RU"
        case .uk: return "uk_UA"
        case .en: return "en_US"
        }
    }

    var locale: Locale {
        Locale(identifier: localeIdentifier)
    }

    func shortMonth(_ month: Int) -> String {
        switch self {
        case .ru:
            return [1: "Янв", 2: "Фев", 3: "Мар", 4: "Апр", 5: "Май", 6: "Июн",
                    7: "Июл", 8: "Авг", 9: "Сен", 10: "Окт", 11: "Ноя", 12: "Дек"][month] ?? "\(month)"
        case .uk:
            return [1: "Січ", 2: "Лют", 3: "Бер", 4: "Кві", 5: "Тра", 6: "Чер",
                    7: "Лип", 8: "Сер", 9: "Вер", 10: "Жов", 11: "Лис", 12: "Гру"][month] ?? "\(month)"
        case .en:
            return [1: "Jan", 2: "Feb", 3: "Mar", 4: "Apr", 5: "May", 6: "Jun",
                    7: "Jul", 8: "Aug", 9: "Sep", 10: "Oct", 11: "Nov", 12: "Dec"][month] ?? "\(month)"
        }
    }

    func fullMonth(_ month: Int) -> String {
        switch self {
        case .ru:
            return [1: "Январь", 2: "Февраль", 3: "Март", 4: "Апрель", 5: "Май", 6: "Июнь",
                    7: "Июль", 8: "Август", 9: "Сентябрь", 10: "Октябрь", 11: "Ноябрь", 12: "Декабрь"][month] ?? "\(month)"
        case .uk:
            return [1: "Січень", 2: "Лютий", 3: "Березень", 4: "Квітень", 5: "Травень", 6: "Червень",
                    7: "Липень", 8: "Серпень", 9: "Вересень", 10: "Жовтень", 11: "Листопад", 12: "Грудень"][month] ?? "\(month)"
        case .en:
            return [1: "January", 2: "February", 3: "March", 4: "April", 5: "May", 6: "June",
                    7: "July", 8: "August", 9: "September", 10: "October", 11: "November", 12: "December"][month] ?? "\(month)"
        }
    }
}

// MARK: - AppPreferences Accessor

enum AppPreferences {
    static let currencyKey = "appCurrency"
    static let languageKey = "appLanguage"
    static let usdRateKey = "usdToBaseRate"
    static let defaultUsdRate: Double = 45.21

    static var currentCurrency: AppCurrency {
        let raw = UserDefaults.standard.string(forKey: currencyKey) ?? AppCurrency.uah.rawValue
        return AppCurrency(rawValue: raw) ?? .uah
    }

    static var currentLanguage: AppLanguage {
        let raw = UserDefaults.standard.string(forKey: languageKey) ?? AppLanguage.ru.rawValue
        return AppLanguage(rawValue: raw) ?? .ru
    }

    static var currentUsdRate: Double {
        let val = UserDefaults.standard.double(forKey: usdRateKey)
        return val > 0 ? val : defaultUsdRate
    }
}

// MARK: - Localization Helper

enum L10n {
    static func t(ru: String, uk: String, en: String, lang: AppLanguage = AppPreferences.currentLanguage) -> String {
        switch lang {
        case .ru: return ru
        case .uk: return uk
        case .en: return en
        }
    }
}

// MARK: - Demo Profile Loader (Anonymized Sample Data for Onboarding)

enum DemoDataLoader {
    @MainActor
    static func loadDemo(into context: ModelContext) throws {
        let cal = Calendar.current
        let now = Date()
        func daysAgo(_ days: Int) -> Date {
            cal.date(byAdding: .day, value: -days, to: now) ?? now
        }

        // 1. Sample Resale Deals
        let demoDeals: [Deal] = [
            Deal(
                title: "MacBook Air M2 13\" 8/256",
                category: "Ноутбуки",
                buyPrice: 24500,
                sellPrice: 31500,
                deliveryCost: 350,
                repairCost: 0,
                status: .sold,
                platform: .olx,
                buyDate: daysAgo(54),
                sellDate: daysAgo(48),
                batteryHealth: "94%",
                condition: "Отличное, полный комплект"
            ),
            Deal(
                title: "iPhone 15 Pro 256GB Natural",
                category: "Смартфоны",
                buyPrice: 28000,
                sellPrice: 34200,
                deliveryCost: 250,
                repairCost: 400,
                status: .sold,
                platform: .other,
                buyDate: daysAgo(38),
                sellDate: daysAgo(31),
                batteryHealth: "91%",
                condition: "Идеальное состояние"
            ),
            Deal(
                title: "iPad Air M1 64GB Wi-Fi",
                category: "Планшеты",
                buyPrice: 14200,
                sellPrice: 18500,
                deliveryCost: 200,
                repairCost: 0,
                status: .sold,
                platform: .olx,
                buyDate: daysAgo(24),
                sellDate: daysAgo(18),
                batteryHealth: "96%",
                condition: "Как новый, с чехлом"
            ),
            Deal(
                title: "MacBook Pro 14\" M3 16/512",
                category: "Ноутбуки",
                buyPrice: 48000,
                sellPrice: 57500,
                deliveryCost: 450,
                repairCost: 0,
                status: .sold,
                platform: .telegram,
                buyDate: daysAgo(15),
                sellDate: daysAgo(7),
                batteryHealth: "98%",
                condition: "Коробка, зарядка"
            ),
            Deal(
                title: "AirPods Pro 2 (USB-C)",
                category: "Аксессуары",
                buyPrice: 6800,
                sellPrice: 8900,
                deliveryCost: 150,
                repairCost: 0,
                status: .sold,
                platform: .olx,
                buyDate: daysAgo(9),
                sellDate: daysAgo(4),
                condition: "Запечатанные"
            ),
            Deal(
                title: "MacBook Air M3 13\" 16/256",
                category: "Ноутбуки",
                buyPrice: 36500,
                sellPrice: 0,
                deliveryCost: 300,
                repairCost: 0,
                status: .inStock,
                platform: .olx,
                buyDate: daysAgo(2),
                batteryHealth: "100%",
                condition: "В наличии, выставлен на продажу"
            )
        ]

        for d in demoDeals {
            context.insert(d)
        }

        // 2. Sample Custom Income Streams
        let freelanceStream = IncomeStream(
            name: "Фриланс",
            icon: "laptopcomputer",
            template: .custom,
            sortOrder: 0
        )
        let servicesStream = IncomeStream(
            name: "Услуги и настройка",
            icon: "wrench.and.screwdriver.fill",
            template: .custom,
            sortOrder: 1
        )
        context.insert(freelanceStream)
        context.insert(servicesStream)

        // 3. Sample Custom Stream Entries
        let demoEntries: [CustomIncomeEntry] = [
            CustomIncomeEntry(
                streamID: freelanceStream.id,
                date: daysAgo(42),
                title: "Лендинг для локального бренда",
                clientOrVenue: "Studio North",
                amount: 14000,
                tipsOrBonus: 1500,
                expenses: 0,
                workingHours: "12 ч",
                isPaid: true
            ),
            CustomIncomeEntry(
                streamID: freelanceStream.id,
                date: daysAgo(19),
                title: "Редизайн интерфейса дашборда",
                clientOrVenue: "FinTrack",
                amount: 18500,
                tipsOrBonus: 0,
                expenses: 500,
                workingHours: "16 ч",
                isPaid: true
            ),
            CustomIncomeEntry(
                streamID: servicesStream.id,
                date: daysAgo(27),
                title: "Чистка и замена термопасты MacBook",
                clientOrVenue: "Частный клиент",
                amount: 2200,
                tipsOrBonus: 300,
                expenses: 250,
                workingHours: "2 ч",
                isPaid: true
            ),
            CustomIncomeEntry(
                streamID: servicesStream.id,
                date: daysAgo(5),
                title: "Настройка рабочего Mac и перенос данных",
                clientOrVenue: "Офис на Подоле",
                amount: 3500,
                tipsOrBonus: 500,
                expenses: 0,
                workingHours: "3 ч",
                isPaid: true
            )
        ]

        for e in demoEntries {
            context.insert(e)
        }

        try context.save()
    }
}
