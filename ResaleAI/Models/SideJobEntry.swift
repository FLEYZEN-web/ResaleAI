//
//  SideJobEntry.swift
//  ResaleAI
//
//  SwiftData model for additional side jobs (Монтаж, Демонтаж, Лабы, фриланс).
//

import Foundation
import SwiftData
import SwiftUI

@Model
final class SideJobEntry {
    var id: UUID
    var date: Date
    var title: String            // "Демонтаж", "Монтаж", "4 Лабы", etc.
    var workingHours: String     // "14-16", "23:25-00:00", "9-11, 22-23"
    var pay: Double              // Оплата (₴)
    var isPaid: Bool
    var notes: String

    init(
        id: UUID = UUID(),
        date: Date = .now,
        title: String,
        workingHours: String = "",
        pay: Double = 0,
        isPaid: Bool = true,
        notes: String = ""
    ) {
        self.id = id
        self.date = date
        self.title = title
        self.workingHours = workingHours
        self.pay = pay
        self.isPaid = isPaid
        self.notes = notes
    }
}
