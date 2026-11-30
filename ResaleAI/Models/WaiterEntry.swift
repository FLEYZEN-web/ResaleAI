//
//  WaiterEntry.swift
//  ResaleAI
//
//  SwiftData model for Waiter / Hospitality shifts (Фици / Официант).
//

import Foundation
import SwiftData
import SwiftUI

@Model
final class WaiterEntry {
    var id: UUID
    var date: Date
    var shiftBasePay: Double     // Ставка за смену (1100 ₴)
    var tips: Double             // Чай / Чаевые
    var bonus: Double            // Премия / Доплата
    var totalReported: Double?   // Если в таблице указан фиксированный «Общий» итог
    var venue: String            // Заведение / Локация
    var notes: String

    init(
        id: UUID = UUID(),
        date: Date = .now,
        shiftBasePay: Double = 1100,
        tips: Double = 0,
        bonus: Double = 0,
        totalReported: Double? = nil,
        venue: String = "",
        notes: String = ""
    ) {
        self.id = id
        self.date = date
        self.shiftBasePay = shiftBasePay
        self.tips = tips
        self.bonus = bonus
        self.totalReported = (totalReported ?? 0) > 0 ? totalReported : nil
        self.venue = venue
        self.notes = notes
    }

    /// Итоговый заработок за смену: если есть явно записанный `totalReported`, используем его,
    /// иначе сумма ставки + чая + премии.
    var totalEarnings: Double {
        if let totalReported = totalReported, totalReported > 0 {
            return totalReported
        }
        return shiftBasePay + tips + bonus
    }
}
