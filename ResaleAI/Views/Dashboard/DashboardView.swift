//
//  DashboardView.swift
//  ResaleAI
//
//  Glass Admin Dashboard V2 with dynamic Currency (₴/$/€), Language (RU/UA/EN),
//  first-launch Onboarding Card, and smooth 0-to-value counting animations.
//

import SwiftUI
import SwiftData
import Charts

struct MonthSummary: Identifiable {
    var id: String { "\(year)-\(String(format: "%02d", month))" }
    let year: Int
    let month: Int
    let monthName: String
    let resale: Double
    let streamTotals: [UUID: Double]

    var total: Double {
        resale + streamTotals.values.reduce(0, +)
    }
}

enum StatsPeriodFilter: Hashable, Identifiable {
    case year(Int)
    case all

    var id: String {
        switch self {
        case .year(let y): return "\(y)"
        case .all:         return "ALL"
        }
    }

    func label(lang: AppLanguage) -> String {
        switch self {
        case .year(let y): return "\(y)"
        case .all:         return L10n.t(ru: "Все", uk: "Усі", en: "All", lang: lang)
        }
    }
}

private enum BottomTableTab: String, CaseIterable, Identifiable {
    case monthly
    case topResale
    case recent

    var id: String { rawValue }

    func label(lang: AppLanguage) -> String {
        switch self {
        case .monthly:   return L10n.t(ru: "По месяцам", uk: "За місяцями", en: "By Month", lang: lang)
        case .topResale: return L10n.t(ru: "Топ Resale", uk: "Топ Resale", en: "Top Resale", lang: lang)
        case .recent:    return L10n.t(ru: "Последние", uk: "Останні", en: "Recent", lang: lang)
        }
    }
}

private struct DonutSlice: Identifiable {
    let id: String
    let name: String
    let amount: Double
    let color: Color
}

private struct RecentStreamActivity: Identifiable {
    let id: UUID
    let title: String
    let subtitle: String
    let category: String
    let icon: String
    let date: Date
    let amount: Double
}

struct DashboardView: View {
    var onAddStream: (() -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue
    @AppStorage(AppPreferences.usdRateKey) private var usdRate: Double = AppPreferences.defaultUsdRate
    @AppStorage("monthlyGoal") private var monthlyGoal: Double = 50000

    @Query private var deals: [Deal]
    @Query(sort: \IncomeStream.sortOrder) private var streams: [IncomeStream]
    @Query private var customEntries: [CustomIncomeEntry]
    @Query private var itEntries: [ITProjectEntry]
    @Query private var djEntries: [DJEntry]
    @Query private var waiterEntries: [WaiterEntry]
    @Query private var sideJobs: [SideJobEntry]

    @State private var selectedPeriod: StatsPeriodFilter = .year(Calendar.current.component(.year, from: .now))
    @State private var selectedBottomTab: BottomTableTab = .monthly
    @State private var hoveredMonthID: String? = nil
    @State private var chartReveal: Double = 0.0
    @State private var goalBarReveal: Double = 0.0
    @State private var isEditingGoal = false
    @State private var goalEditText = ""
    @State private var isShowingAddDeal = false
    @State private var demoLoadError: String? = nil

    private var isDark: Bool { colorScheme == .dark }
    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    private var isCompletelyEmpty: Bool {
        deals.isEmpty && streams.isEmpty && customEntries.isEmpty && itEntries.isEmpty &&
        djEntries.isEmpty && waiterEntries.isEmpty && sideJobs.isEmpty
    }

    private static let streamPalette: [Color] = [
        Color(red: 0.22, green: 0.68, blue: 0.76),
        Color(red: 0.20, green: 0.46, blue: 0.74),
        Color(red: 0.24, green: 0.66, blue: 0.50),
        Color(red: 0.44, green: 0.54, blue: 0.66),
        Color(red: 0.80, green: 0.56, blue: 0.24)
    ]

    private var availablePeriods: [StatsPeriodFilter] {
        let cal = Calendar.current
        var years = Set<Int>([cal.component(.year, from: .now)])
        for d in deals { years.insert(cal.component(.year, from: d.sellDate ?? d.buyDate)) }
        for e in djEntries { years.insert(cal.component(.year, from: e.date)) }
        for e in waiterEntries { years.insert(cal.component(.year, from: e.date)) }
        for j in sideJobs { years.insert(cal.component(.year, from: j.date)) }
        for c in customEntries { years.insert(cal.component(.year, from: c.date)) }
        for it in itEntries { years.insert(cal.component(.year, from: it.billingDate)) }
        let sortedYears = years.sorted(by: >).prefix(4).map { StatsPeriodFilter.year($0) }
        return sortedYears + [.all]
    }

    private func matchesPeriod(_ date: Date) -> Bool {
        let year = Calendar.current.component(.year, from: date)
        switch selectedPeriod {
        case .year(let target): return year == target
        case .all:              return true
        }
    }

    // MARK: - Totals

    private var resaleProfit: Double {
        deals.filter { $0.isSold && matchesPeriod($0.sellDate ?? $0.buyDate) }
            .reduce(0) { $0 + $1.netProfit }
    }

    private var inStockCapital: Double {
        deals.filter { $0.status == .inStock }.reduce(0) { $0 + $1.totalCost }
    }

    private func periodTotal(for stream: IncomeStream) -> Double {
        switch stream.template {
        case .it:
            return itEntries.filter { $0.countsTowardIncome && matchesPeriod($0.billingDate) }
                .reduce(0) { $0 + $1.netIncomeInBase(baseCurrency: currency) }
        case .dj:
            return djEntries.filter { $0.isCompleted && matchesPeriod($0.date) }
                .reduce(0) { $0 + $1.netIncome }
        case .waiter:
            return waiterEntries.filter { matchesPeriod($0.date) }
                .reduce(0) { $0 + $1.totalEarnings }
        case .sideJobs:
            return sideJobs.filter { $0.isPaid && matchesPeriod($0.date) }
                .reduce(0) { $0 + $1.pay }
        case .custom:
            return customEntries.filter { $0.streamID == stream.id && $0.isPaid && matchesPeriod($0.date) }
                .reduce(0) { $0 + $1.netIncome }
        }
    }

    private func streamSubtitle(for stream: IncomeStream) -> String {
        switch stream.template {
        case .it:
            let count = itEntries.filter { $0.countsTowardIncome && matchesPeriod($0.billingDate) }.count
            return L10n.t(ru: "Проектов: \(count)", uk: "Проєктів: \(count)", en: "Projects: \(count)", lang: lang)
        case .dj:
            let hrs = Double(djEntries.filter { $0.isCompleted && matchesPeriod($0.date) }
                .reduce(0) { $0 + $1.durationMinutes }) / 60.0
            return L10n.t(
                ru: "\(String(format: "%.0f", hrs)) ч отыграно",
                uk: "\(String(format: "%.0f", hrs)) год відіграно",
                en: "\(String(format: "%.0f", hrs)) hrs played",
                lang: lang
            )
        case .waiter:
            let count = waiterEntries.filter { matchesPeriod($0.date) }.count
            return L10n.t(ru: "Смен: \(count)", uk: "Змін: \(count)", en: "Shifts: \(count)", lang: lang)
        case .sideJobs:
            let count = sideJobs.filter { $0.isPaid && matchesPeriod($0.date) }.count
            return L10n.t(ru: "Выполнено: \(count)", uk: "Виконано: \(count)", en: "Completed: \(count)", lang: lang)
        case .custom:
            let count = customEntries.filter { $0.streamID == stream.id && $0.isPaid && matchesPeriod($0.date) }.count
            return L10n.t(ru: "Записей: \(count)", uk: "Записів: \(count)", en: "Entries: \(count)", lang: lang)
        }
    }

    private var extraStreamsTotal: Double {
        streams.reduce(0) { $0 + periodTotal(for: $1) }
    }

    private var grandTotalIncome: Double {
        resaleProfit + extraStreamsTotal
    }

    private var totalOperationsCount: Int {
        let soldDeals = deals.filter { $0.isSold && matchesPeriod($0.sellDate ?? $0.buyDate) }.count
        let streamOps = streams.reduce(0) { acc, stream in
            switch stream.template {
            case .it:       return acc + itEntries.filter { $0.countsTowardIncome && matchesPeriod($0.billingDate) }.count
            case .dj:       return acc + djEntries.filter { $0.isCompleted && matchesPeriod($0.date) }.count
            case .waiter:   return acc + waiterEntries.filter { matchesPeriod($0.date) }.count
            case .sideJobs: return acc + sideJobs.filter { $0.isPaid && matchesPeriod($0.date) }.count
            case .custom:   return acc + customEntries.filter { $0.streamID == stream.id && $0.isPaid && matchesPeriod($0.date) }.count
            }
        }
        return soldDeals + streamOps
    }

    private func sharePercent(_ part: Double) -> Double {
        guard grandTotalIncome > 0 else { return 0 }
        return max(0, min(100, (part / grandTotalIncome) * 100))
    }

    private var grandTotalSubtitle: String {
        if streams.isEmpty {
            return L10n.t(ru: "Resale (Флиппинг)", uk: "Resale (Фліпінг)", en: "Resale & Flipping", lang: lang)
        }
        return (["Resale"] + streams.map(\.name)).joined(separator: " • ")
    }

    private var donutSlices: [DonutSlice] {
        var result: [DonutSlice] = []
        if resaleProfit > 0 {
            result.append(DonutSlice(
                id: "resale",
                name: "Resale",
                amount: resaleProfit,
                color: DesignTokens.accent
            ))
        }
        for (idx, stream) in streams.enumerated() {
            let val = periodTotal(for: stream)
            if val > 0 {
                let color = Self.streamPalette[idx % Self.streamPalette.count]
                result.append(DonutSlice(id: stream.id.uuidString, name: stream.name, amount: val, color: color))
            }
        }
        if result.isEmpty {
            result.append(DonutSlice(
                id: "empty",
                name: L10n.t(ru: "Нет данных", uk: "Немає даних", en: "No data", lang: lang),
                amount: 1,
                color: Color.primary.opacity(0.10)
            ))
        }
        return result
    }

    // MARK: - Monthly Breakdown

    private var monthlySummaries: [MonthSummary] {
        let cal = Calendar.current
        struct Key: Hashable, Comparable {
            let year: Int
            let month: Int
            static func < (lhs: Key, rhs: Key) -> Bool {
                lhs.year != rhs.year ? lhs.year < rhs.year : lhs.month < rhs.month
            }
        }

        var resaleMap: [Key: Double] = [:]
        var streamMap: [Key: [UUID: Double]] = [:]

        func matchesYear(_ year: Int) -> Bool {
            switch selectedPeriod {
            case .year(let target): return year == target
            case .all:              return true
            }
        }

        for deal in deals where deal.isSold {
            let date = deal.sellDate ?? deal.buyDate
            let y = cal.component(.year, from: date)
            let m = cal.component(.month, from: date)
            guard matchesYear(y) else { continue }
            resaleMap[Key(year: y, month: m), default: 0] += deal.netProfit
        }

        for stream in streams {
            switch stream.template {
            case .it:
                for entry in itEntries where entry.countsTowardIncome {
                    let y = cal.component(.year, from: entry.billingDate)
                    let m = cal.component(.month, from: entry.billingDate)
                    guard matchesYear(y) else { continue }
                    streamMap[Key(year: y, month: m), default: [:]][stream.id, default: 0] += entry.netIncomeInBase(baseCurrency: currency)
                }
            case .dj:
                for entry in djEntries where entry.isCompleted {
                    let y = cal.component(.year, from: entry.date)
                    let m = cal.component(.month, from: entry.date)
                    guard matchesYear(y) else { continue }
                    streamMap[Key(year: y, month: m), default: [:]][stream.id, default: 0] += entry.netIncome
                }
            case .waiter:
                for entry in waiterEntries {
                    let y = cal.component(.year, from: entry.date)
                    let m = cal.component(.month, from: entry.date)
                    guard matchesYear(y) else { continue }
                    streamMap[Key(year: y, month: m), default: [:]][stream.id, default: 0] += entry.totalEarnings
                }
            case .sideJobs:
                for job in sideJobs where job.isPaid {
                    let y = cal.component(.year, from: job.date)
                    let m = cal.component(.month, from: job.date)
                    guard matchesYear(y) else { continue }
                    streamMap[Key(year: y, month: m), default: [:]][stream.id, default: 0] += job.pay
                }
            case .custom:
                for entry in customEntries where entry.streamID == stream.id && entry.isPaid {
                    let y = cal.component(.year, from: entry.date)
                    let m = cal.component(.month, from: entry.date)
                    guard matchesYear(y) else { continue }
                    streamMap[Key(year: y, month: m), default: [:]][stream.id, default: 0] += entry.netIncome
                }
            }
        }

        let allKeys = Set(resaleMap.keys).union(streamMap.keys).sorted()
        return allKeys.map { key in
            let shortName = lang.shortMonth(key.month)
            let label = selectedPeriod == .all ? "\(shortName) \(key.year % 100)" : shortName
            return MonthSummary(
                year: key.year,
                month: key.month,
                monthName: label,
                resale: resaleMap[key] ?? 0,
                streamTotals: streamMap[key] ?? [:]
            )
        }
    }

    private var hoveredSummary: MonthSummary? {
        guard let id = hoveredMonthID else { return nil }
        return monthlySummaries.first { $0.id == id }
    }

    private var recentActivities: [RecentStreamActivity] {
        var items: [RecentStreamActivity] = []
        for d in deals where d.isSold {
            items.append(RecentStreamActivity(
                id: d.id,
                title: d.title,
                subtitle: d.condition.isEmpty ? d.platform.rawValue : d.condition,
                category: "Resale",
                icon: "macbook.and.iphone",
                date: d.sellDate ?? d.buyDate,
                amount: d.netProfit
            ))
        }
        for stream in streams {
            switch stream.template {
            case .it:
                for e in itEntries where e.countsTowardIncome {
                    items.append(RecentStreamActivity(
                        id: e.id,
                        title: e.title,
                        subtitle: e.client.isEmpty ? e.status.label(lang: lang) : "\(e.client) • \(e.status.label(lang: lang))",
                        category: stream.name,
                        icon: stream.icon,
                        date: e.billingDate,
                        amount: e.netIncomeInBase(baseCurrency: currency)
                    ))
                }
            case .dj:
                for e in djEntries {
                    items.append(RecentStreamActivity(
                        id: e.id,
                        title: e.title,
                        subtitle: e.venueOrPlatform.isEmpty ? e.genre : e.venueOrPlatform,
                        category: stream.name,
                        icon: stream.icon,
                        date: e.date,
                        amount: e.netIncome
                    ))
                }
            case .waiter:
                for e in waiterEntries {
                    items.append(RecentStreamActivity(
                        id: e.id,
                        title: e.venue.isEmpty ? stream.name : e.venue,
                        subtitle: "\(L10n.t(ru: "Чаевые", uk: "Чайові", en: "Tips", lang: lang)): \(Formatters.currencyString(e.tips, currency: currency))",
                        category: stream.name,
                        icon: stream.icon,
                        date: e.date,
                        amount: e.totalEarnings
                    ))
                }
            case .sideJobs:
                for j in sideJobs {
                    items.append(RecentStreamActivity(
                        id: j.id,
                        title: j.title,
                        subtitle: j.workingHours.isEmpty ? L10n.t(ru: "Подработка", uk: "Підробіток", en: "Side job", lang: lang) : j.workingHours,
                        category: stream.name,
                        icon: stream.icon,
                        date: j.date,
                        amount: j.pay
                    ))
                }
            case .custom:
                for e in customEntries where e.streamID == stream.id {
                    items.append(RecentStreamActivity(
                        id: e.id,
                        title: e.title,
                        subtitle: e.clientOrVenue.isEmpty ? stream.name : e.clientOrVenue,
                        category: stream.name,
                        icon: stream.icon,
                        date: e.date,
                        amount: e.netIncome
                    ))
                }
            }
        }
        return items.sorted { $0.date > $1.date }
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                // First-Launch Onboarding Card when database is empty
                if isCompletelyEmpty {
                    onboardingCard
                }

                // 1. 4-Column Frosted Glass KPI Row
                let kpiColumns = Array(repeating: GridItem(.flexible(), spacing: 16), count: min(max(2 + streams.count, 2), 4))
                LazyVGrid(columns: kpiColumns, spacing: 16) {
                    MetricCard(
                        title: L10n.t(ru: "Общий доход", uk: "Загальний дохід", en: "Total Income", lang: lang),
                        value: Formatters.currencyString(grandTotalIncome, currency: currency),
                        subtitle: L10n.t(
                            ru: "Операций за период: \(totalOperationsCount)",
                            uk: "Операцій за період: \(totalOperationsCount)",
                            en: "Operations: \(totalOperationsCount)",
                            lang: lang
                        ),
                        symbol: "chart.pie",
                        trendIsPositive: true,
                        badgeText: selectedPeriod.label(lang: lang)
                    )
                    MetricCard(
                        title: L10n.t(ru: "Resale (Флиппинг)", uk: "Resale (Фліпінг)", en: "Resale", lang: lang),
                        value: Formatters.currencyString(resaleProfit, currency: currency),
                        subtitle: "\(L10n.t(ru: "В товаре", uk: "У товарі", en: "In stock", lang: lang)): \(Formatters.currencyString(inStockCapital, currency: currency))",
                        symbol: "macbook.and.iphone",
                        trendIsPositive: resaleProfit >= 0,
                        badgeText: "\(Int(round(sharePercent(resaleProfit))))%"
                    )
                    ForEach(streams, id: \.id) { stream in
                        let val = periodTotal(for: stream)
                        MetricCard(
                            title: stream.name,
                            value: Formatters.currencyString(val, currency: currency),
                            subtitle: streamSubtitle(for: stream),
                            symbol: stream.icon,
                            trendIsPositive: val >= 0,
                            badgeText: "\(Int(round(sharePercent(val))))%"
                        )
                    }
                }

                // 2. Asymmetric 2-Column Analytics Row (Bar Chart Left + Donut Right)
                HStack(alignment: .top, spacing: 16) {
                    statisticsChartCard
                        .frame(maxWidth: .infinity)

                    incomeSplitDonutCard
                        .frame(width: 320)
                }

                // 3. Monthly Goal Progress Card
                monthlyGoalCard

                // 4. Data Table Card with Pill Filters
                bottomTableCard
            }
            .padding(24)
        }
        .sheet(isPresented: $isShowingAddDeal) {
            DealFormSheet(deal: nil)
        }
        .alert(L10n.t(ru: "Ошибка сохранения", uk: "Помилка збереження", en: "Save Error", lang: lang), isPresented: Binding(
            get: { demoLoadError != nil },
            set: { if !$0 { demoLoadError = nil } }
        )) {
            Button("OK", role: .cancel) { demoLoadError = nil }
        } message: {
            Text(demoLoadError ?? "")
        }
        .onAppear {
            triggerRevealAnimations()
        }
        .onChange(of: selectedPeriod) { _, _ in
            triggerRevealAnimations()
        }
        .onChange(of: deals.count) { _, _ in
            triggerRevealAnimations()
        }
    }

    private func triggerRevealAnimations() {
        if reduceMotion {
            chartReveal = 1.0
            goalBarReveal = 1.0
        } else {
            chartReveal = 0.0
            goalBarReveal = 0.0
            withAnimation(.easeOut(duration: 0.85)) {
                chartReveal = 1.0
                goalBarReveal = 1.0
            }
        }
    }

    // MARK: - First-Launch Onboarding Card

    private var onboardingCard: some View {
        GlassCard(cornerRadius: 16, padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t(
                        ru: "Быстрый старт в ResaleAI",
                        uk: "Швидкий старт у ResaleAI",
                        en: "Quick Start with ResaleAI",
                        lang: lang
                    ))
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(DesignTokens.primaryText(isDark: isDark))

                    Text(L10n.t(
                        ru: "База сейчас пуста. Добавь первую сделку, подключи дополнительный источник дохода или загрузи демо-данные для просмотра аналитики.",
                        uk: "База зараз порожня. Додай першу угоду, підключи додаткове джерело доходу або завантаж демо-дані для перегляду аналітики.",
                        en: "Your workspace is clean. Add your first resale deal, connect a custom income stream, or load sample data to explore analytics.",
                        lang: lang
                    ))
                    .font(.system(size: 12.5))
                    .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                }

                HStack(spacing: 12) {
                    Button {
                        isShowingAddDeal = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 13))
                            Text(L10n.t(
                                ru: "Добавить первую сделку",
                                uk: "Додати першу угоду",
                                en: "Add First Deal",
                                lang: lang
                            ))
                            .font(.system(size: 12.5, weight: .medium))
                        }
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .background(
                            Capsule()
                                .fill(isDark ? DesignTokens.accent : Color(red: 0.06, green: 0.09, blue: 0.16))
                        )
                    }
                    .buttonStyle(.plain)

                    if let onAddStream {
                        Button(action: onAddStream) {
                            HStack(spacing: 8) {
                                Image(systemName: "tray.and.arrow.down")
                                    .font(.system(size: 12.5))
                                Text(L10n.t(
                                    ru: "Подключить источник дохода",
                                    uk: "Підключити джерело доходу",
                                    en: "Add Income Stream",
                                    lang: lang
                                ))
                                .font(.system(size: 12.5, weight: .medium))
                            }
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                            .padding(.horizontal, 16)
                            .frame(height: 36)
                            .background(
                                Capsule()
                                    .fill(Color.primary.opacity(isDark ? 0.10 : 0.07))
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        do {
                            try DemoDataLoader.loadDemo(into: modelContext)
                            triggerRevealAnimations()
                        } catch {
                            modelContext.rollback()
                            demoLoadError = error.localizedDescription
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 12.5))
                                .foregroundStyle(DesignTokens.accent)
                            Text(L10n.t(
                                ru: "Загрузить демо-профиль",
                                uk: "Завантажити демо-профіль",
                                en: "Load Demo Profile",
                                lang: lang
                            ))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .background(
                            Capsule()
                                .fill(DesignTokens.accent.opacity(isDark ? 0.16 : 0.10))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(DesignTokens.accent.opacity(0.28), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t(ru: "Финансы", uk: "Фінанси", en: "Finance", lang: lang))
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .foregroundStyle(isDark ? DesignTokens.primaryText(isDark: true) : Color.white)
                Text(grandTotalSubtitle)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(isDark ? DesignTokens.secondaryText(isDark: true) : Color.white.opacity(0.84))
            }

            Spacer()

            HStack(spacing: 4) {
                ForEach(availablePeriods) { period in
                    let active = selectedPeriod == period
                    Button {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            selectedPeriod = period
                        }
                    } label: {
                        Text(period.label(lang: lang))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(
                                active
                                    ? Color.white
                                    : (isDark ? DesignTokens.secondaryText(isDark: true) : Color(red: 0.06, green: 0.09, blue: 0.16))
                            )
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .background(
                                Capsule()
                                    .fill(
                                        active
                                            ? (isDark ? DesignTokens.accent : Color(red: 0.06, green: 0.09, blue: 0.16))
                                            : Color.clear
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(
                Capsule()
                    .fill(isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.76))
            )
            .overlay(
                Capsule()
                    .strokeBorder(isDark ? Color.white.opacity(0.14) : Color.white.opacity(0.85), lineWidth: 1)
            )

            if let onAddStream {
                Button(action: onAddStream) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                        Text(L10n.t(ru: "Источник", uk: "Джерело", en: "Stream", lang: lang))
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(
                        Capsule()
                            .fill(isDark ? DesignTokens.accent : Color(red: 0.06, green: 0.09, blue: 0.16))
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.t(ru: "Добавить новый источник дохода", uk: "Додати нове джерело доходу", en: "Add new income stream", lang: lang))
            }
        }
    }

    // MARK: - Bar Chart Card

    private var statisticsChartCard: some View {
        let summaries = monthlySummaries
        let periodSum = summaries.reduce(0) { $0 + $1.total }

        return GlassCard(cornerRadius: 16, padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t(ru: "Доходы по месяцам", uk: "Доходи за місяцями", en: "Income by Month", lang: lang))
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        HStack(spacing: 4) {
                            Text("\(L10n.t(ru: "Итого за", uk: "Разом за", en: "Total for", lang: lang)) \(selectedPeriod.label(lang: lang)):")
                                .font(.system(size: 12))
                                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                            AnimatedCurrencyText(amount: periodSum, duration: 0.85)
                                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        }
                    }

                    Spacer()

                    if let hovered = hoveredSummary {
                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(hovered.monthName)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                                Text(Formatters.currencyString(hovered.total, currency: currency))
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(DesignTokens.accent)
                            }
                            HStack(spacing: 8) {
                                if hovered.resale > 0 {
                                    Text("Resale \(Formatters.currencyString(hovered.resale, currency: currency))")
                                        .font(.system(size: 10.5))
                                        .monospacedDigit()
                                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                                }
                                ForEach(streams, id: \.id) { stream in
                                    let val = hovered.streamTotals[stream.id] ?? 0
                                    if val > 0 {
                                        Text("\(stream.name) \(Formatters.currencyString(val, currency: currency))")
                                            .font(.system(size: 10.5))
                                            .monospacedDigit()
                                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.primary.opacity(isDark ? 0.08 : 0.05))
                        )
                    }
                }

                if summaries.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "chart.bar")
                            .font(.system(size: 24))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                        Text(L10n.t(ru: "Нет данных за выбранный период", uk: "Немає даних за обраний період", en: "No data for this period", lang: lang))
                            .font(.system(size: 12.5))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                    .frame(maxWidth: .infinity, minHeight: 232)
                } else {
                    Chart(summaries) { item in
                        BarMark(
                            x: .value("Month", item.monthName),
                            y: .value("Income", item.total * chartReveal)
                        )
                        .foregroundStyle(
                            hoveredMonthID == item.id
                                ? DesignTokens.accent
                                : DesignTokens.accentLight.opacity(isDark ? 0.85 : 0.90)
                        )
                        .cornerRadius(6)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
                                .foregroundStyle(Color.primary.opacity(0.08))
                            AxisValueLabel {
                                if let num = value.as(Double.self) {
                                    Text(num >= 1000 ? "\(Int(num / 1000))K" : "\(Int(num))")
                                        .font(.system(size: 10.5, weight: .regular, design: .monospaced))
                                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                                }
                            }
                        }
                    }
                    .chartXAxis {
                        AxisMarks { _ in
                            AxisValueLabel()
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                        }
                    }
                    .chartOverlay { proxy in
                        GeometryReader { geo in
                            Rectangle()
                                .fill(.clear)
                                .contentShape(Rectangle())
                                .onContinuousHover { phase in
                                    switch phase {
                                    case .active(let location):
                                        guard let plotFrame = proxy.plotFrame else { return }
                                        let origin = geo[plotFrame].origin
                                        let x = location.x - origin.x
                                        if let monthName: String = proxy.value(atX: x, as: String.self),
                                           let match = summaries.first(where: { $0.monthName == monthName }) {
                                            hoveredMonthID = match.id
                                        }
                                    case .ended:
                                        hoveredMonthID = nil
                                    }
                                }
                        }
                    }
                    .frame(height: 232)
                }
            }
        }
    }

    // MARK: - Donut Card

    private var incomeSplitDonutCard: some View {
        let resaleShare = sharePercent(resaleProfit)
        let slices = donutSlices

        return GlassCard(cornerRadius: 16, padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t(ru: "Структура доходов", uk: "Структура доходів", en: "Income Breakdown", lang: lang))
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                    Text("\(L10n.t(ru: "Распределение за", uk: "Розподіл за", en: "Distribution for", lang: lang)) \(selectedPeriod.label(lang: lang))")
                        .font(.system(size: 12))
                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                }

                ZStack {
                    Chart(slices) { slice in
                        SectorMark(
                            angle: .value("Amount", slice.amount * max(chartReveal, 0.01)),
                            innerRadius: .ratio(0.68),
                            angularInset: 2.0
                        )
                        .foregroundStyle(slice.color)
                        .cornerRadius(4)
                    }
                    .frame(height: 156)

                    VStack(spacing: 2) {
                        AnimatedPercentText(percent: resaleShare, duration: 0.9)
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        Text(L10n.t(ru: "доля Resale", uk: "частка Resale", en: "Resale share", lang: lang))
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                }

                HStack(spacing: 8) {
                    miniStatTile(label: "Resale") {
                        AnimatedCurrencyText(amount: resaleProfit, compact: true, duration: 0.85)
                    }
                    miniStatTile(label: L10n.t(ru: "Источники", uk: "Джерела", en: "Streams", lang: lang)) {
                        AnimatedCurrencyText(amount: extraStreamsTotal, compact: true, duration: 0.85)
                    }
                    miniStatTile(label: L10n.t(ru: "Операций", uk: "Операцій", en: "Deals", lang: lang)) {
                        AnimatedIntText(count: totalOperationsCount, duration: 0.75)
                    }
                }
            }
        }
    }

    private func miniStatTile<ValueView: View>(label: String, @ViewBuilder value: () -> ValueView) -> some View {
        VStack(spacing: 4) {
            value()
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .font(.system(size: 10.5, weight: .regular))
                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(isDark ? 0.06 : 0.04))
        )
    }

    // MARK: - Monthly Goal Card

    private var monthlyGoalCard: some View {
        let cal = Calendar.current
        let now = Date()
        let currentMonth = cal.component(.month, from: now)
        let currentYear = cal.component(.year, from: now)

        func isCurrentMonth(_ date: Date) -> Bool {
            cal.component(.month, from: date) == currentMonth && cal.component(.year, from: date) == currentYear
        }

        let monthResale = deals.filter { $0.isSold && isCurrentMonth($0.sellDate ?? $0.buyDate) }
            .reduce(0.0) { $0 + $1.netProfit }

        let monthStreams = streams.reduce(0.0) { acc, stream in
            switch stream.template {
            case .it:
                return acc + itEntries.filter { $0.countsTowardIncome && isCurrentMonth($0.billingDate) }.reduce(0.0) { $0 + $1.netIncomeInBase(baseCurrency: currency) }
            case .dj:
                return acc + djEntries.filter { $0.isCompleted && isCurrentMonth($0.date) }.reduce(0.0) { $0 + $1.netIncome }
            case .waiter:
                return acc + waiterEntries.filter { isCurrentMonth($0.date) }.reduce(0.0) { $0 + $1.totalEarnings }
            case .sideJobs:
                return acc + sideJobs.filter { $0.isPaid && isCurrentMonth($0.date) }.reduce(0.0) { $0 + $1.pay }
            case .custom:
                return acc + customEntries.filter { $0.streamID == stream.id && $0.isPaid && isCurrentMonth($0.date) }.reduce(0.0) { $0 + $1.netIncome }
            }
        }

        let earned = monthResale + monthStreams
        let progress = monthlyGoal > 0 ? min(earned / monthlyGoal, 1.0) : 0
        let monthName = lang.fullMonth(currentMonth)

        let totalDaysInMonth = cal.range(of: .day, in: .month, for: now)?.count ?? 30
        let currentDay = cal.component(.day, from: now)
        let daysLeft = max(totalDaysInMonth - currentDay, 0)

        return GlassCard(cornerRadius: 16, padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("\(L10n.t(ru: "Цель на", uk: "Ціль на", en: "Goal for", lang: lang)) \(monthName)")
                        .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))

                    Spacer()

                    if isEditingGoal {
                        HStack(spacing: 8) {
                            TextField(L10n.t(ru: "Цель", uk: "Ціль", en: "Goal", lang: lang), text: $goalEditText)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 104)
                                .font(.system(size: 12))
                            Button(L10n.t(ru: "Сохранить", uk: "Зберегти", en: "Save", lang: lang)) {
                                if let val = Formatters.parseNonNegativeDouble(goalEditText, allowEmpty: false) {
                                    monthlyGoal = val
                                }
                                isEditingGoal = false
                            }
                            .font(.system(size: 11.5, weight: .medium))
                        }
                    } else {
                        Button {
                            goalEditText = Formatters.editableNumberString(monthlyGoal)
                            isEditingGoal = true
                        } label: {
                            HStack(spacing: 4) {
                                Text("\(L10n.t(ru: "Цель", uk: "Ціль", en: "Target", lang: lang)): \(Formatters.currencyString(monthlyGoal, currency: currency))")
                                    .font(.system(size: 12))
                                    .monospacedDigit()
                                    .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                                Image(systemName: "pencil")
                                    .font(.system(size: 10))
                                    .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.t(ru: "Изменить месячную цель", uk: "Змінити місячну ціль", en: "Edit monthly goal", lang: lang))
                    }
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(isDark ? 0.10 : 0.08))
                            .frame(height: 16)
                        Capsule()
                            .fill(progress >= 1.0 ? DesignTokens.positive(isDark: isDark) : DesignTokens.accent)
                            .frame(width: max(geo.size.width * progress * goalBarReveal, 0), height: 16)
                        HStack {
                            Spacer()
                            AnimatedPercentText(percent: progress * 100, duration: 0.85)
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(progress > 0.48 ? Color.white : DesignTokens.primaryText(isDark: isDark))
                            Spacer()
                        }
                    }
                }
                .frame(height: 16)

                HStack {
                    HStack(spacing: 4) {
                        Text("\(L10n.t(ru: "Заработано", uk: "Зароблено", en: "Earned", lang: lang)):")
                            .font(.system(size: 12))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                        AnimatedCurrencyText(amount: earned, duration: 0.85)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                    }
                    Spacer()
                    let remaining = max(monthlyGoal - earned, 0)
                    HStack(spacing: 8) {
                        Text("\(L10n.t(ru: "Осталось", uk: "Залишилось", en: "Remaining", lang: lang)):")
                            .font(.system(size: 12))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                        AnimatedCurrencyText(amount: remaining, duration: 0.85)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(remaining > 0 ? DesignTokens.warning(isDark: isDark) : DesignTokens.positive(isDark: isDark))
                        Text("• \(daysLeft) \(L10n.t(ru: "дн.", uk: "дн.", en: "d left", lang: lang))")
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                }
            }
        }
    }

    // MARK: - Bottom Data Table Card

    private var bottomTableCard: some View {
        GlassCard(cornerRadius: 16, padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t(ru: "Детализация доходов", uk: "Деталізація доходів", en: "Income Details", lang: lang))
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        Text(L10n.t(
                            ru: "Сводка по месяцам, лучшие сделки и последние поступления",
                            uk: "Зведення за місяцями, найкращі угоди та останні надходження",
                            en: "Monthly summary, top resale flips, and recent entries",
                            lang: lang
                        ))
                        .font(.system(size: 12))
                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }

                    Spacer()

                    HStack(spacing: 4) {
                        ForEach(BottomTableTab.allCases) { tab in
                            let active = selectedBottomTab == tab
                            Button {
                                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                                    selectedBottomTab = tab
                                }
                            } label: {
                                Text(tab.label(lang: lang))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(active ? Color.white : DesignTokens.secondaryText(isDark: isDark))
                                    .padding(.horizontal, 12)
                                    .frame(height: 28)
                                    .background(
                                        Capsule()
                                            .fill(
                                                active
                                                    ? (isDark ? DesignTokens.accent : Color(red: 0.06, green: 0.09, blue: 0.16))
                                                    : Color.clear
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(isDark ? 0.06 : 0.05))
                    )
                }

                Divider().overlay(Color.primary.opacity(0.08))

                switch selectedBottomTab {
                case .monthly:
                    monthlyBreakdownRows
                case .topResale:
                    topResaleRows
                case .recent:
                    recentActivityRows
                }
            }
        }
    }

    @ViewBuilder
    private var monthlyBreakdownRows: some View {
        HStack {
            Text(L10n.t(ru: "Месяц", uk: "Місяць", en: "Month", lang: lang)).frame(width: 112, alignment: .leading)
            Text("Resale").frame(width: 108, alignment: .trailing)
            ForEach(streams, id: \.id) { stream in
                Text(stream.name)
                    .lineLimit(1)
                    .frame(width: 108, alignment: .trailing)
            }
            Spacer()
            Text(L10n.t(ru: "Итого", uk: "Разом", en: "Total", lang: lang)).frame(width: 112, alignment: .trailing)
            if currency != .usd && usdRate > 0 {
                Text("USD (~)").frame(width: 88, alignment: .trailing)
            }
        }
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))

        if monthlySummaries.isEmpty {
            Text(L10n.t(ru: "Нет записей за выбранный период", uk: "Немає записів за обраний період", en: "No entries for this period", lang: lang))
                .font(.system(size: 12.5))
                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                .padding(.vertical, 12)
        } else {
            ForEach(monthlySummaries) { m in
                HStack {
                    Text(m.monthName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        .frame(width: 112, alignment: .leading)

                    Text(m.resale > 0 ? Formatters.currencyString(m.resale, currency: currency) : "—")
                        .font(.system(size: 12.5, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(m.resale > 0 ? DesignTokens.primaryText(isDark: isDark) : DesignTokens.mutedText(isDark: isDark))
                        .frame(width: 108, alignment: .trailing)

                    ForEach(streams, id: \.id) { stream in
                        let val = m.streamTotals[stream.id] ?? 0
                        Text(val > 0 ? Formatters.currencyString(val, currency: currency) : "—")
                            .font(.system(size: 12.5, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(val > 0 ? DesignTokens.primaryText(isDark: isDark) : DesignTokens.mutedText(isDark: isDark))
                            .frame(width: 108, alignment: .trailing)
                    }

                    Spacer()

                    Text(Formatters.currencyString(m.total, currency: currency))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        .frame(width: 112, alignment: .trailing)

                    if currency != .usd && usdRate > 0 {
                        Text(Formatters.currencyString(m.total / usdRate, currency: .usd))
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                            .frame(width: 88, alignment: .trailing)
                    }
                }
                .padding(.vertical, 6)
                Divider().overlay(Color.primary.opacity(0.06))
            }
        }
    }

    @ViewBuilder
    private var topResaleRows: some View {
        let topDeals: [Deal] = deals.filter { $0.isSold }.sorted { $0.netProfit > $1.netProfit }.prefix(8).map { $0 }
        if topDeals.isEmpty {
            Text(L10n.t(ru: "Проданных сделок пока нет", uk: "Проданих угод поки немає", en: "No sold deals yet", lang: lang))
                .font(.system(size: 12.5))
                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                .padding(.vertical, 12)
        } else {
            ForEach(topDeals, id: \.id) { deal in
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(DesignTokens.accent.opacity(isDark ? 0.16 : 0.10))
                            .frame(width: 32, height: 32)
                        Image(systemName: "macbook.and.iphone")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(DesignTokens.accent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(deal.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        Text("\(deal.platform.rawValue) • \(Formatters.shortDateString(deal.sellDate ?? deal.buyDate, language: lang))")
                            .font(.system(size: 11.5))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                    Spacer()
                    Text("ROI \(Int(round(deal.roi)))%")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(DesignTokens.positive(isDark: isDark))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(DesignTokens.positive(isDark: isDark).opacity(0.12)))
                    Text(Formatters.signedCurrencyString(deal.netProfit, currency: currency))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        .frame(width: 116, alignment: .trailing)
                }
                .padding(.vertical, 6)
                Divider().overlay(Color.primary.opacity(0.06))
            }
        }
    }

    @ViewBuilder
    private var recentActivityRows: some View {
        let items: [RecentStreamActivity] = recentActivities.prefix(10).map { $0 }
        if items.isEmpty {
            Text(L10n.t(ru: "Операций пока нет", uk: "Операцій поки немає", en: "No operations yet", lang: lang))
                .font(.system(size: 12.5))
                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                .padding(.vertical, 12)
        } else {
            ForEach(items, id: \.id) { item in
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color.primary.opacity(isDark ? 0.08 : 0.05))
                            .frame(width: 32, height: 32)
                        Image(systemName: item.icon)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                            .lineLimit(1)
                        Text("\(item.subtitle) • \(Formatters.shortDateString(item.date, language: lang))")
                            .font(.system(size: 11.5))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(item.category)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.primary.opacity(0.06)))
                    Text(Formatters.currencyString(item.amount, currency: currency))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        .frame(width: 116, alignment: .trailing)
                }
                .padding(.vertical, 6)
                Divider().overlay(Color.primary.opacity(0.06))
            }
        }
    }
}
