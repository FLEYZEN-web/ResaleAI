//
//  ContentView.swift
//  ResaleAI
//
//  Root NavigationSplitView shell with localized navigation (RU/UA/EN),
//  dynamic currency inventory readout, and user-added income streams.
//

import SwiftUI
import SwiftData

enum AppNavigationItem: Hashable {
    case dashboard
    case resale
    case stream(UUID)
    case settings
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("isDarkMode") private var isDarkMode: Bool = false
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue
    @State private var selection: AppNavigationItem? = .dashboard
    @State private var isShowingAddStream = false
    @State private var streamPendingDelete: IncomeStream? = nil
    @State private var saveErrorMessage: String? = nil

    @Query private var deals: [Deal]
    @Query(sort: \IncomeStream.sortOrder) private var streams: [IncomeStream]
    @Query private var customEntries: [CustomIncomeEntry]
    @Query private var itEntries: [ITProjectEntry]
    @Query private var djEntries: [DJEntry]
    @Query private var waiterEntries: [WaiterEntry]
    @Query private var sideJobs: [SideJobEntry]

    private var isDark: Bool { colorScheme == .dark }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    private func entryCount(for stream: IncomeStream) -> Int {
        switch stream.template {
        case .it:       return itEntries.count
        case .dj:       return djEntries.count
        case .waiter:   return waiterEntries.count
        case .sideJobs: return sideJobs.count
        case .custom:   return customEntries.filter { $0.streamID == stream.id }.count
        }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
                .toolbarBackground(.hidden, for: .windowToolbar)
        }
        .navigationSplitViewStyle(.balanced)
        .background(AmbientBackground())
        .sheet(isPresented: $isShowingAddStream) {
            AddIncomeStreamSheet(existingStreams: streams) { created in
                selection = .stream(created.id)
            }
        }
        .alert(L10n.t(ru: "Удалить раздел?", uk: "Видалити розділ?", en: "Delete Stream?", lang: lang), isPresented: Binding(
            get: { streamPendingDelete != nil },
            set: { if !$0 { streamPendingDelete = nil } }
        )) {
            Button(L10n.t(ru: "Отмена", uk: "Скасувати", en: "Cancel", lang: lang), role: .cancel) { streamPendingDelete = nil }
            Button(L10n.t(ru: "Удалить", uk: "Видалити", en: "Delete", lang: lang), role: .destructive) {
                if let s = streamPendingDelete {
                    deleteStream(s)
                }
                streamPendingDelete = nil
            }
        } message: {
            if let s = streamPendingDelete {
                Text(L10n.t(
                    ru: "Раздел «\(s.name)» будет удалён из меню.",
                    uk: "Розділ «\(s.name)» буде видалено з меню.",
                    en: "Stream “\(s.name)” will be removed from the sidebar.",
                    lang: lang
                ))
            }
        }
        .alert(L10n.t(ru: "Ошибка сохранения", uk: "Помилка збереження", en: "Save Error", lang: lang), isPresented: Binding(
            get: { saveErrorMessage != nil },
            set: { if !$0 { saveErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "")
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            appHeader

            List(selection: $selection) {
                Section {
                    NavigationLink(value: AppNavigationItem.dashboard) {
                        sidebarRow(title: L10n.t(ru: "Финансы", uk: "Фінанси", en: "Finance", lang: lang), icon: "chart.pie", count: nil)
                    }
                    NavigationLink(value: AppNavigationItem.resale) {
                        sidebarRow(title: "Resale", icon: "macbook.and.iphone", count: deals.isEmpty ? nil : deals.count)
                    }
                } header: {
                    Text(L10n.t(ru: "Основное", uk: "Основне", en: "Main", lang: lang))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                }

                if !streams.isEmpty {
                    Section {
                        ForEach(streams, id: \.id) { stream in
                            NavigationLink(value: AppNavigationItem.stream(stream.id)) {
                                let cnt = entryCount(for: stream)
                                sidebarRow(title: stream.name, icon: stream.icon, count: cnt > 0 ? cnt : nil)
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    streamPendingDelete = stream
                                } label: {
                                    Label(L10n.t(ru: "Удалить раздел", uk: "Видалити розділ", en: "Delete Stream", lang: lang), systemImage: "trash")
                                }
                            }
                        }
                    } header: {
                        Text(L10n.t(ru: "Источники дохода", uk: "Джерела доходу", en: "Income Streams", lang: lang))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)

            VStack(spacing: 4) {
                Button {
                    isShowingAddStream = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 20, alignment: .center)
                            .foregroundStyle(DesignTokens.accent)
                        Text(L10n.t(ru: "Добавить источник", uk: "Додати джерело", en: "Add Stream", lang: lang))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(DesignTokens.accent.opacity(isDark ? 0.16 : 0.10))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(DesignTokens.accent.opacity(0.24), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t(ru: "Добавить новый источник дохода", uk: "Додати нове джерело доходу", en: "Add new income stream", lang: lang))

                Button {
                    selection = .settings
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 13, weight: .medium))
                            .frame(width: 20, alignment: .center)
                            .foregroundStyle(selection == .settings ? DesignTokens.accent : DesignTokens.secondaryText(isDark: isDark))
                        Text(L10n.t(ru: "Настройки", uk: "Налаштування", en: "Settings", lang: lang))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(selection == .settings ? DesignTokens.accent : DesignTokens.primaryText(isDark: isDark))
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(selection == .settings ? DesignTokens.accent.opacity(0.12) : Color.clear)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t(ru: "Открыть настройки", uk: "Відкрити налаштування", en: "Open Settings", lang: lang))
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            sidebarFooter
        }
        .background(
            isDark
                ? Color(red: 0.05, green: 0.11, blue: 0.14).opacity(0.78)
                : Color.white.opacity(0.58)
        )
        .background(.ultraThinMaterial)
        .navigationSplitViewColumnWidth(min: 232, ideal: 248, max: 276)
    }

    private func sidebarRow(title: String, icon: String, count: Int?) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 20, alignment: .center)
                .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                .lineLimit(1)
            Spacer()
            if let count {
                Text("\(count)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
            }
        }
        .frame(height: 28)
    }

    private func deleteStream(_ stream: IncomeStream) {
        if selection == .stream(stream.id) {
            selection = .dashboard
        }
        if stream.template == .custom {
            for entry in customEntries where entry.streamID == stream.id {
                modelContext.delete(entry)
            }
        }
        modelContext.delete(stream)
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            saveErrorMessage = error.localizedDescription
        }
    }

    private var appHeader: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(DesignTokens.accent)
                    .frame(width: 32, height: 32)
                Image(systemName: "square.grid.2x2")
                    .foregroundStyle(Color.white)
                    .font(.system(size: 14, weight: .semibold))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("ResaleAI")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                Text(L10n.t(ru: "Учёт доходов", uk: "Облік доходів", en: "Income Tracker", lang: lang))
                    .font(.system(size: 11))
                    .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    private var sidebarFooter: some View {
        let inStockCapital = deals.filter { $0.status == .inStock }.reduce(0) { $0 + $1.totalCost }
        return VStack(alignment: .leading, spacing: 12) {
            Divider().overlay(Color.primary.opacity(0.08))

            Button {
                withAnimation(.easeOut(duration: 0.2)) {
                    isDarkMode.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isDarkMode ? "moon" : "sun.max")
                        .font(.system(size: 13, weight: .medium))
                        .frame(width: 20, alignment: .center)
                        .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                    Text(isDarkMode
                         ? L10n.t(ru: "Тёмная тема", uk: "Темна тема", en: "Dark Mode", lang: lang)
                         : L10n.t(ru: "Светлая тема", uk: "Світла тема", en: "Light Mode", lang: lang))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                    Spacer()
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(isDark ? 0.06 : 0.05))
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t(ru: "Переключить тему оформления", uk: "Перемкнути тему оформлення", en: "Toggle theme", lang: lang))
            .padding(.horizontal, 12)

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.t(ru: "Капитал в товаре", uk: "Капітал у товарі", en: "Inventory Capital", lang: lang))
                    .font(.system(size: 11))
                    .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                AnimatedCurrencyText(amount: inStockCapital, duration: 0.8)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        switch selection ?? .dashboard {
        case .dashboard:
            DashboardView(onAddStream: { isShowingAddStream = true })
        case .resale:
            DealsTableView()
        case .stream(let id):
            if let stream = streams.first(where: { $0.id == id }) {
                switch stream.template {
                case .it:
                    ITView()
                case .dj:
                    DJView()
                case .waiter:
                    WaiterView()
                case .sideJobs:
                    SideJobsView()
                case .custom:
                    CustomStreamView(stream: stream)
                }
            } else {
                DashboardView(onAddStream: { isShowingAddStream = true })
            }
        case .settings:
            SettingsView()
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(MockData.previewContainer)
        .frame(width: 1280, height: 860)
}
