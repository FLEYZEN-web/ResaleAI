//
//  ResaleAIApp.swift
//  ResaleAI
//
//  Native macOS app for товарный учёт, флиппинг и ресейл.
//

import SwiftUI
import SwiftData

@main
struct ResaleAIApp: App {
    @AppStorage("isDarkMode") private var isDarkMode: Bool = false
    @State private var containerErrorMessage: String?

    private let sharedModelContainer: ModelContainer

    init() {
        let schema = Schema([
            Deal.self,
            IncomeStream.self,
            CustomIncomeEntry.self,
            ITProjectEntry.self,
            DJEntry.self,
            WaiterEntry.self,
            SideJobEntry.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            self.sharedModelContainer = container
        } catch {
            // Graceful fallback to an in-memory container so the app shows a recovery message instead of crashing.
            let memoryConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            if let fallback = try? ModelContainer(for: schema, configurations: [memoryConfig]) {
                self.sharedModelContainer = fallback
            } else {
                fatalError("Не удалось инициализировать хранилище: \(error)")
            }
            _containerErrorMessage = State(initialValue: "Не удалось открыть базу данных: \(error.localizedDescription). Запущен временный режим без сохранения на диск.")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(isDarkMode ? .dark : .light)
                .alert("Ошибка базы данных", isPresented: Binding(
                    get: { containerErrorMessage != nil },
                    set: { if !$0 { containerErrorMessage = nil } }
                )) {
                    Button("Понятно", role: .cancel) {
                        containerErrorMessage = nil
                    }
                } message: {
                    Text(containerErrorMessage ?? "")
                }
        }
        .modelContainer(sharedModelContainer)
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unifiedCompact)
        .defaultSize(width: 1280, height: 860)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}
