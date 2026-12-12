//
//  MockData.swift
//  ResaleAI
//
//  Clean empty seed & preview data container.
//  Personal data has been exported to Profiles/FLEYZEN_Profile.json
//  and can be imported anytime via Настройки → Импорт профиля.
//

import Foundation
import SwiftData

enum MockData {

    /// Helper to build specific dates
    static func calendarDate(year: Int, month: Int, day: Int) -> Date {
        var comp = DateComponents()
        comp.year = year
        comp.month = month
        comp.day = day
        comp.hour = 12
        return Calendar.current.date(from: comp) ?? .now
    }

    // MARK: - Empty Default Collections

    static var deals: [Deal] { [] }
    static var djEntries: [DJEntry] { [] }
    static var waiterEntries: [WaiterEntry] { [] }
    static var sideJobEntries: [SideJobEntry] { [] }

    /// In-memory container for SwiftUI previews
    @MainActor
    static var previewContainer: ModelContainer = {
        let schema = Schema([
            Deal.self,
            IncomeStream.self,
            CustomIncomeEntry.self,
            ITProjectEntry.self,
            DJEntry.self,
            WaiterEntry.self,
            SideJobEntry.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [config])
        return container
    }()
}
