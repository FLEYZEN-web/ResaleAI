//
//  Deal.swift
//  ResaleAI
//
//  SwiftData model representing a single flip / resale deal.
//

import Foundation
import SwiftData
import SwiftUI

// MARK: - DealStatus

enum DealStatus: String, Codable, CaseIterable, Identifiable {
    case inStock = "В наличии"
    case sold = "Продано"
    case reserved = "Забронировано"
    case returned = "Возврат"

    var id: String { rawValue }

    /// Accent color used for badges, table rows and charts.
    var color: Color {
        switch self {
        case .inStock:  return Color(red: 0.36, green: 0.66, blue: 1.0)   // soft blue
        case .sold:     return Color(red: 0.30, green: 0.85, blue: 0.55)  // mint green
        case .reserved: return Color(red: 0.98, green: 0.72, blue: 0.30)  // amber
        case .returned: return Color(red: 0.95, green: 0.38, blue: 0.42)  // red
        }
    }

    var symbol: String {
        switch self {
        case .inStock:  return "shippingbox.fill"
        case .sold:     return "checkmark.seal.fill"
        case .reserved: return "clock.badge.checkmark.fill"
        case .returned: return "arrow.uturn.backward.circle.fill"
        }
    }
}

// MARK: - SalePlatform

enum SalePlatform: String, Codable, CaseIterable, Identifiable {
    case olx = "OLX"
    case telegram = "Telegram"
    case meeting = "Личная встреча"
    case other = "Другое"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .olx:      return "cart.fill"
        case .telegram: return "paperplane.fill"
        case .meeting:  return "person.2.fill"
        case .other:    return "ellipsis.circle.fill"
        }
    }
}

// MARK: - DealCategory

/// Kept as plain strings per spec, but centralised here so pickers stay in sync.
enum DealCategory: String, CaseIterable, Identifiable {
    case smartphones = "Смартфоны"
    case laptops = "Ноутбуки"
    case audio = "Аудио"
    case components = "Комплектующие"
    case accessories = "Аксессуары"
    case other = "Другое"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .smartphones: return "iphone"
        case .laptops:      return "laptopcomputer"
        case .audio:        return "headphones"
        case .components:   return "cpu.fill"
        case .accessories:  return "cable.connector"
        case .other:        return "shippingbox"
        }
    }
}

// MARK: - Deal

@Model
final class Deal {
    var id: UUID
    var title: String
    var category: String
    var buyPrice: Double
    var sellPrice: Double
    var deliveryCost: Double
    var repairCost: Double
    var statusRaw: String
    var platformRaw: String
    var buyDate: Date
    var sellDate: Date?
    var serialNumber: String
    var batteryHealth: String // Емкость аккумулятора / АКБ (напр. "94%", "100%", "83%")
    var condition: String     // Состояние (напр. "Идеал", "Как новый", "Следы от наклеек")
    var notes: String

    init(
        id: UUID = UUID(),
        title: String,
        category: String = DealCategory.other.rawValue,
        buyPrice: Double,
        sellPrice: Double = 0,
        deliveryCost: Double = 0,
        repairCost: Double = 0,
        status: DealStatus = .inStock,
        platform: SalePlatform = .olx,
        buyDate: Date = .now,
        sellDate: Date? = nil,
        serialNumber: String = "",
        batteryHealth: String = "",
        condition: String = "",
        notes: String = ""
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.buyPrice = buyPrice
        self.sellPrice = sellPrice
        self.deliveryCost = deliveryCost
        self.repairCost = repairCost
        self.statusRaw = status.rawValue
        self.platformRaw = platform.rawValue
        self.buyDate = buyDate
        self.sellDate = sellDate
        self.serialNumber = serialNumber
        self.batteryHealth = batteryHealth
        self.condition = condition
        self.notes = notes
    }

    // MARK: Enum bridges (SwiftData stores raw String/enum-friendly types)

    var status: DealStatus {
        get { DealStatus(rawValue: statusRaw) ?? .inStock }
        set { statusRaw = newValue.rawValue }
    }

    var platform: SalePlatform {
        get { SalePlatform(rawValue: platformRaw) ?? .other }
        set { platformRaw = newValue.rawValue }
    }

    // MARK: - Computed financial properties

    /// Полная себестоимость товара: закупка + ремонт/запчасти + доставка.
    var totalCost: Double {
        buyPrice + repairCost + deliveryCost
    }

    /// Чистый профит. Для непроданных позиций считается как потенциальный
    /// (использует sellPrice, которая по умолчанию 0, если ещё не продано).
    var netProfit: Double {
        sellPrice - totalCost
    }

    /// Рентабельность инвестиций в %.
    var roi: Double {
        guard totalCost > 0 else { return 0 }
        return (netProfit / totalCost) * 100
    }

    /// Число дней между датой покупки и датой продажи (или сегодня, если ещё не продано).
    var daysInStock: Int {
        let endDate = sellDate ?? .now
        let days = Calendar.current.dateComponents([.day], from: buyDate, to: endDate).day ?? 0
        return max(days, 0)
    }

    /// Удобный флаг для UI: сделка реально закрыта продажей.
    var isSold: Bool {
        status == .sold
    }
}
