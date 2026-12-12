//
//  IncomeStream.swift
//  ResaleAI
//
//  User-configurable income streams (beyond mandatory Resale) and generic entries.
//

import Foundation
import SwiftData
import SwiftUI

// MARK: - IncomeStreamTemplate

enum IncomeStreamTemplate: String, Codable, CaseIterable, Identifiable {
    case custom = "custom"
    case it = "it"
    case dj = "dj"
    case waiter = "waiter"
    case sideJobs = "sideJobs"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .custom:   return "Свой источник (универсальный)"
        case .it:       return "IT / Фриланс (Проекты)"
        case .waiter:   return "Смены и чаевые (Официант)"
        case .dj:       return "Event DJ / Выступления"
        case .sideJobs: return "Подработки / Разовые задачи"
        }
    }

    var descriptionText: String {
        switch self {
        case .custom:   return "Услуги, доставка, дизайн или любой другой заработок"
        case .it:       return "Заказы в $ / ₴ / €, предоплата, остаток, статусы, сроки и стек"
        case .waiter:   return "Ставка за смену, чаевые, премии и локации"
        case .dj:       return "Гонорары, чаевые, расходы, длительность и жанры"
        case .sideJobs: return "Задачи, рабочие часы, оплата и статус выплаты"
        }
    }

    var defaultIcon: String {
        switch self {
        case .custom:   return "briefcase.fill"
        case .it:       return "laptopcomputer"
        case .waiter:   return "fork.knife"
        case .dj:       return "music.note.house.fill"
        case .sideJobs: return "wrench.and.screwdriver.fill"
        }
    }

    var defaultName: String {
        switch self {
        case .custom:   return ""
        case .it:       return "IT"
        case .waiter:   return "Официант (Фицом)"
        case .dj:       return "Event DJ"
        case .sideJobs: return "Доп. заработок"
        }
    }
}

// MARK: - IncomeStream

@Model
final class IncomeStream {
    var id: UUID
    var name: String
    var icon: String
    var templateRaw: String
    var sortOrder: Int
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        icon: String = "briefcase.fill",
        template: IncomeStreamTemplate = .custom,
        sortOrder: Int = 0,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.templateRaw = template.rawValue
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    var template: IncomeStreamTemplate {
        get { IncomeStreamTemplate(rawValue: templateRaw) ?? .custom }
        set { templateRaw = newValue.rawValue }
    }
}

// MARK: - CustomIncomeEntry

@Model
final class CustomIncomeEntry {
    var id: UUID
    var streamID: UUID
    var date: Date
    var title: String
    var clientOrVenue: String
    var amount: Double
    var tipsOrBonus: Double
    var expenses: Double
    var workingHours: String
    var isPaid: Bool
    var notes: String

    init(
        id: UUID = UUID(),
        streamID: UUID,
        date: Date = .now,
        title: String,
        clientOrVenue: String = "",
        amount: Double = 0,
        tipsOrBonus: Double = 0,
        expenses: Double = 0,
        workingHours: String = "",
        isPaid: Bool = true,
        notes: String = ""
    ) {
        self.id = id
        self.streamID = streamID
        self.date = date
        self.title = title
        self.clientOrVenue = clientOrVenue
        self.amount = amount
        self.tipsOrBonus = tipsOrBonus
        self.expenses = expenses
        self.workingHours = workingHours
        self.isPaid = isPaid
        self.notes = notes
    }

    var netIncome: Double {
        amount + tipsOrBonus - expenses
    }
}
