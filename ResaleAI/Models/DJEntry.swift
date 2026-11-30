//
//  DJEntry.swift
//  ResaleAI
//
//  SwiftData model for DJ gigs, performances, track sets and audio equipment.
//

import Foundation
import SwiftData
import SwiftUI

enum DJEntryType: String, Codable, CaseIterable, Identifiable {
    case gig = "Выступление / Сет"
    case track = "Трек / Релиз"
    case equipment = "Оборудование"
    case masterclass = "Мастер-класс"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .gig: return "music.note.house.fill"
        case .track: return "waveform.path"
        case .equipment: return "slider.vertical.3"
        case .masterclass: return "person.3.sequence.fill"
        }
    }

    var color: Color {
        switch self {
        case .gig: return Color(red: 0.95, green: 0.35, blue: 0.70) // Neon pink
        case .track: return Color(red: 0.40, green: 0.70, blue: 1.00) // Electric blue
        case .equipment: return Color(red: 1.00, green: 0.75, blue: 0.25) // Warm amber
        case .masterclass: return Color(red: 0.35, green: 0.88, blue: 0.65) // Mint
        }
    }
}

enum DJStatus: String, Codable, CaseIterable, Identifiable {
    case planned = "Запланировано"
    case completed = "Завершено"
    case cancelled = "Отменено"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .planned: return Color(red: 0.36, green: 0.66, blue: 1.0)
        case .completed: return Color(red: 0.30, green: 0.85, blue: 0.55)
        case .cancelled: return Color(red: 0.95, green: 0.38, blue: 0.42)
        }
    }

    var symbol: String {
        switch self {
        case .planned: return "clock.fill"
        case .completed: return "checkmark.seal.fill"
        case .cancelled: return "xmark.circle.fill"
        }
    }
}

@Model
final class DJEntry {
    var id: UUID
    var title: String
    var venueOrPlatform: String
    var typeRaw: String
    var statusRaw: String
    var fee: Double          // Гонорар / Доход
    var tips: Double         // Чай
    var expenses: Double     // Затраты (транспорт, райдер, аренда, покупка треков)
    var date: Date
    var durationMinutes: Int
    var workingHours: String // Время работы, напр. "18:00 - 22:00"
    var bpmRange: String     // Например "124-128"
    var genre: String        // "House", "Melodic Techno", "Hip-Hop", etc.
    var notes: String

    init(
        id: UUID = UUID(),
        title: String,
        venueOrPlatform: String = "",
        type: DJEntryType = .gig,
        status: DJStatus = .planned,
        fee: Double = 0,
        tips: Double = 0,
        expenses: Double = 0,
        date: Date = .now,
        durationMinutes: Int = 120,
        workingHours: String = "",
        bpmRange: String = "124-128",
        genre: String = "House / EDM",
        notes: String = ""
    ) {
        self.id = id
        self.title = title
        self.venueOrPlatform = venueOrPlatform
        self.typeRaw = type.rawValue
        self.statusRaw = status.rawValue
        self.fee = fee
        self.tips = tips
        self.expenses = expenses
        self.date = date
        self.durationMinutes = durationMinutes
        self.workingHours = workingHours
        self.bpmRange = bpmRange
        self.genre = genre
        self.notes = notes
    }

    var type: DJEntryType {
        get { DJEntryType(rawValue: typeRaw) ?? .gig }
        set { typeRaw = newValue.rawValue }
    }

    var status: DJStatus {
        get { DJStatus(rawValue: statusRaw) ?? .planned }
        set { statusRaw = newValue.rawValue }
    }

    /// Чистый доход от мероприятия или релиза (гонорар + чай - расходы)
    var netIncome: Double {
        fee + tips - expenses
    }

    var isCompleted: Bool {
        status == .completed
    }
}
