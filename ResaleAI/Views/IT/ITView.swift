//
//  ITView.swift
//  ResaleAI
//
//  Dedicated IT / Freelance projects view with monthly grouped tables,
//  multi-currency support ($ / ₴ / € + exchange rate), project statuses,
//  contract price vs received prepayment, start/end dates, and stack notes.
//

import SwiftUI
import SwiftData

private struct ITMonthGroup: Identifiable {
    var id: String { "\(year)-\(String(format: "%02d", month))" }
    let year: Int
    let month: Int
    let entries: [ITProjectEntry]
}

// MARK: - ITView

struct ITView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue
    @AppStorage(AppPreferences.usdRateKey) private var defaultUsdRate: Double = AppPreferences.defaultUsdRate

    @Query(sort: \ITProjectEntry.billingDate, order: .reverse)
    private var entries: [ITProjectEntry]

    @State private var searchText: String = ""
    @State private var selectedStatus: ITProjectStatus? = nil
    @State private var selectedYear: Int? = nil
    @State private var isShowingAddSheet = false
    @State private var editingEntry: ITProjectEntry? = nil
    @State private var entryPendingDelete: ITProjectEntry? = nil
    @State private var saveErrorMessage: String? = nil

    private var isDark: Bool { colorScheme == .dark }
    private var baseCurrency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    private var availableYears: [Int] {
        let cal = Calendar.current
        let years = Set(entries.map { cal.component(.year, from: $0.billingDate) })
        return years.sorted(by: >)
    }

    private var filteredEntries: [ITProjectEntry] {
        let cal = Calendar.current
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return entries.filter { e in
            if let status = selectedStatus, e.status != status {
                return false
            }
            if let year = selectedYear, cal.component(.year, from: e.billingDate) != year {
                return false
            }
            if !q.isEmpty {
                let matches =
                    e.title.lowercased().contains(q) ||
                    e.client.lowercased().contains(q) ||
                    e.taskAndStack.lowercased().contains(q) ||
                    e.paymentNotes.lowercased().contains(q)
                if !matches { return false }
            }
            return true
        }
    }

    private var monthGroups: [ITMonthGroup] {
        let cal = Calendar.current
        var map: [String: (Int, Int, [ITProjectEntry])] = [:]
        for e in filteredEntries {
            let y = cal.component(.year, from: e.billingDate)
            let m = cal.component(.month, from: e.billingDate)
            let key = "\(y)-\(String(format: "%02d", m))"
            var bucket = map[key] ?? (y, m, [])
            bucket.2.append(e)
            map[key] = bucket
        }
        return map.values
            .sorted { a, b in
                a.0 != b.0 ? a.0 > b.0 : a.1 > b.1
            }
            .map { ITMonthGroup(year: $0.0, month: $0.1, entries: $0.2) }
    }

    // MARK: - KPIs

    private var totalNetBase: Double {
        filteredEntries.reduce(0) { $0 + $1.netIncomeInBase(baseCurrency: baseCurrency) }
    }

    private var totalNetUSD: Double {
        filteredEntries
            .filter { $0.status != .cancelled && $0.projectCurrency == .usd }
            .reduce(0) { $0 + $1.netIncomeInProjectCurrency }
    }

    private var totalRemainingBase: Double {
        filteredEntries.reduce(0) { $0 + $1.remainingInBase(baseCurrency: baseCurrency) }
    }

    private var totalRemainingUSD: Double {
        filteredEntries
            .filter { $0.projectCurrency == .usd }
            .reduce(0) { $0 + $1.remainingInProjectCurrency }
    }

    private var totalDaysSpent: Int {
        filteredEntries.compactMap(\.effectiveDaysSpent).reduce(0, +)
    }

    private var avgDailyBase: Double {
        guard totalDaysSpent > 0 else { return 0 }
        return totalNetBase / Double(totalDaysSpent)
    }

    private var inProgressCount: Int {
        filteredEntries.filter { $0.status == .inProgress || $0.status == .review }.count
    }

    private var plannedCount: Int {
        filteredEntries.filter { $0.status == .planned }.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                // 4 KPI Cards
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 4),
                    spacing: 16
                ) {
                    MetricCard(
                        title: L10n.t(ru: "Чистая прибыль", uk: "Чистий прибуток", en: "Net Income", lang: lang),
                        value: Formatters.currencyString(totalNetBase, currency: baseCurrency),
                        subtitle: totalNetUSD > 0 && baseCurrency != .usd
                            ? "\(L10n.t(ru: "В долларах", uk: "У доларах", en: "In USD", lang: lang)): \(Formatters.currencyString(totalNetUSD, currency: .usd))"
                            : L10n.t(ru: "Проектов: \(filteredEntries.count)", uk: "Проєктів: \(filteredEntries.count)", en: "Projects: \(filteredEntries.count)", lang: lang),
                        symbol: "laptopcomputer",
                        trendIsPositive: totalNetBase >= 0
                    )

                    MetricCard(
                        title: L10n.t(ru: "Ожидается доплата", uk: "Очікується доплата", en: "Remaining Balance", lang: lang),
                        value: totalRemainingUSD > 0 && baseCurrency != .usd
                            ? Formatters.currencyString(totalRemainingUSD, currency: .usd)
                            : Formatters.currencyString(totalRemainingBase, currency: baseCurrency),
                        subtitle: totalRemainingUSD > 0 && baseCurrency != .usd
                            ? "≈ \(Formatters.currencyString(totalRemainingBase, currency: baseCurrency))"
                            : L10n.t(ru: "Остаток по контрактам", uk: "Залишок за контрактами", en: "Unpaid contract balance", lang: lang),
                        symbol: "clock.badge.checkmark",
                        trendIsPositive: totalRemainingBase == 0
                    )

                    MetricCard(
                        title: L10n.t(ru: "Ставка в день", uk: "Ставка на день", en: "Daily Rate", lang: lang),
                        value: Formatters.currencyString(avgDailyBase, currency: baseCurrency),
                        subtitle: L10n.t(
                            ru: "Потрачено дней: \(totalDaysSpent)",
                            uk: "Витрачено днів: \(totalDaysSpent)",
                            en: "Days spent: \(totalDaysSpent)",
                            lang: lang
                        ),
                        symbol: "calendar.badge.clock",
                        trendIsPositive: avgDailyBase > 0
                    )

                    MetricCard(
                        title: L10n.t(ru: "Активные проекты", uk: "Активні проєкти", en: "Active Projects", lang: lang),
                        value: "\(inProgressCount)",
                        subtitle: L10n.t(
                            ru: "В планах: \(plannedCount)",
                            uk: "У планах: \(plannedCount)",
                            en: "Planned: \(plannedCount)",
                            lang: lang
                        ),
                        symbol: "hammer.fill",
                        trendIsPositive: true
                    )
                }

                // Filter bar
                filterBar

                // Monthly Grouped Tables
                if monthGroups.isEmpty {
                    GlassCard(cornerRadius: 16, padding: 24) {
                        VStack(spacing: 8) {
                            Image(systemName: "laptopcomputer")
                                .font(.system(size: 28))
                                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                            Text(entries.isEmpty
                                 ? L10n.t(ru: "Пока нет IT-проектов", uk: "Поки немає IT-проєктів", en: "No IT projects yet", lang: lang)
                                 : L10n.t(ru: "Ничего не найдено", uk: "Нічого не знайдено", en: "No matching projects", lang: lang))
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                            if entries.isEmpty {
                                Text(L10n.t(
                                    ru: "Нажми «Добавить проект», чтобы вести заказы в $ / ₴ / €, предоплаты, статусы и стек",
                                    uk: "Натисни «Додати проєкт», щоб вести замовлення у $ / ₴ / €, передоплати, статуси та стек",
                                    en: "Click “Add Project” to track orders in $ / ₴ / €, prepayments, statuses, and tech stack",
                                    lang: lang
                                ))
                                .font(.system(size: 12))
                                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                    }
                } else {
                    ForEach(monthGroups) { group in
                        monthTableCard(group)
                    }
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $isShowingAddSheet) {
            ITProjectFormSheet(entry: nil, defaultUsdRate: defaultUsdRate)
        }
        .sheet(item: $editingEntry) { entry in
            ITProjectFormSheet(entry: entry, defaultUsdRate: defaultUsdRate)
        }
        .alert(L10n.t(ru: "Удалить проект?", uk: "Видалити проєкт?", en: "Delete Project?", lang: lang), isPresented: Binding(
            get: { entryPendingDelete != nil },
            set: { if !$0 { entryPendingDelete = nil } }
        )) {
            Button(L10n.t(ru: "Отмена", uk: "Скасувати", en: "Cancel", lang: lang), role: .cancel) {
                entryPendingDelete = nil
            }
            Button(L10n.t(ru: "Удалить", uk: "Видалити", en: "Delete", lang: lang), role: .destructive) {
                if let e = entryPendingDelete {
                    modelContext.delete(e)
                    do {
                        try modelContext.save()
                    } catch {
                        modelContext.rollback()
                        saveErrorMessage = error.localizedDescription
                    }
                }
                entryPendingDelete = nil
            }
        } message: {
            if let e = entryPendingDelete {
                Text(L10n.t(
                    ru: "Проект «\(e.title)» будет удалён без возможности восстановления.",
                    uk: "Проєкт «\(e.title)» буде видалено без можливості відновлення.",
                    en: "Project “\(e.title)” will be permanently deleted.",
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

    // MARK: - Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: "laptopcomputer")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(isDark ? DesignTokens.primaryText(isDark: true) : Color.white)
                    Text("IT")
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .foregroundStyle(isDark ? DesignTokens.primaryText(isDark: true) : Color.white)
                }
                Text(L10n.t(
                    ru: "Заказы, предоплаты, статусы, сроки и стек в $ / ₴ / €",
                    uk: "Замовлення, передоплати, статуси, терміни та стек у $ / ₴ / €",
                    en: "Projects, prepayments, stages, timelines, and stack in $ / ₴ / €",
                    lang: lang
                ))
                .font(.system(size: 12.5))
                .foregroundStyle(isDark ? DesignTokens.secondaryText(isDark: true) : Color.white.opacity(0.84))
            }
            Spacer()
            Button {
                isShowingAddSheet = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text(L10n.t(ru: "Добавить проект", uk: "Додати проєкт", en: "Add Project", lang: lang))
                        .font(.system(size: 12.5, weight: .medium))
                }
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(
                    Capsule()
                        .fill(isDark ? DesignTokens.accent : Color(red: 0.06, green: 0.09, blue: 0.16))
                )
                .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Filter Bar

    private var filterBar: some View {
        GlassCard(cornerRadius: 14, padding: 14) {
            HStack(spacing: 12) {
                // Status pills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        statusPill(title: L10n.t(ru: "Все", uk: "Усі", en: "All", lang: lang), status: nil)
                        ForEach(ITProjectStatus.allCases) { st in
                            statusPill(title: st.label(lang: lang), status: st)
                        }
                    }
                }

                Spacer(minLength: 8)

                // Year filter
                if availableYears.count > 1 {
                    Picker("", selection: $selectedYear) {
                        Text(L10n.t(ru: "Все годы", uk: "Усі роки", en: "All Years", lang: lang)).tag(Int?.none)
                        ForEach(availableYears, id: \.self) { y in
                            Text("\(y)").tag(Int?.some(y))
                        }
                    }
                    .labelsHidden()
                    .frame(width: 100)
                }

                // Search
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    TextField(L10n.t(ru: "Проект, клиент, стек…", uk: "Проєкт, клієнт, стек…", en: "Project, client, stack…", lang: lang), text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .frame(width: 190)
                }
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(isDark ? 0.08 : 0.05))
                )
            }
        }
    }

    private func statusPill(title: String, status: ITProjectStatus?) -> some View {
        let active = selectedStatus == status
        return Button {
            withAnimation(.easeOut(duration: 0.16)) {
                selectedStatus = status
            }
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(active ? Color.white : DesignTokens.secondaryText(isDark: isDark))
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(
                    Capsule()
                        .fill(active
                              ? (isDark ? DesignTokens.accent : Color(red: 0.06, green: 0.09, blue: 0.16))
                              : Color.primary.opacity(isDark ? 0.07 : 0.05))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Monthly Table Card

    private func monthTableCard(_ group: ITMonthGroup) -> some View {
        let monthTitle = "\(lang.fullMonth(group.month)) \(group.year) (\(String(format: "%02d", group.month)))"
        let monthNetBase = group.entries.reduce(0) { $0 + $1.netIncomeInBase(baseCurrency: baseCurrency) }
        let monthNetUSD = group.entries.filter { $0.status != .cancelled && $0.projectCurrency == .usd }.reduce(0) { $0 + $1.netIncomeInProjectCurrency }
        let monthReceivedUSD = group.entries.filter { $0.status != .cancelled && $0.projectCurrency == .usd }.reduce(0) { $0 + $1.receivedAmount }
        let monthExpensesUSD = group.entries.filter { $0.status != .cancelled && $0.projectCurrency == .usd }.reduce(0) { $0 + $1.expenses }
        let monthDays = group.entries.compactMap(\.effectiveDaysSpent).reduce(0, +)

        return GlassCard(cornerRadius: 16, padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(monthTitle)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                    Spacer()
                    Text("\(group.entries.count) \(L10n.t(ru: "пр.", uk: "пр.", en: "proj.", lang: lang))")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                }

                // Column Headers
                HStack(spacing: 10) {
                    Text(L10n.t(ru: "Проект / Клиент", uk: "Проєкт / Клієнт", en: "Project / Client", lang: lang))
                        .frame(minWidth: 160, maxWidth: .infinity, alignment: .leading)
                    Text(L10n.t(ru: "Статус", uk: "Статус", en: "Status", lang: lang))
                        .frame(width: 96, alignment: .leading)
                    Text(L10n.t(ru: "Цена", uk: "Ціна", en: "Price", lang: lang))
                        .frame(width: 74, alignment: .trailing)
                    Text(L10n.t(ru: "Получено", uk: "Отримано", en: "Received", lang: lang))
                        .frame(width: 80, alignment: .trailing)
                    Text(L10n.t(ru: "Расходы", uk: "Витрати", en: "Expenses", lang: lang))
                        .frame(width: 72, alignment: .trailing)
                    Text(L10n.t(ru: "Чистая", uk: "Чиста", en: "Net", lang: lang))
                        .frame(width: 94, alignment: .trailing)
                    Text(L10n.t(ru: "Сроки", uk: "Терміни", en: "Timeline", lang: lang))
                        .frame(width: 110, alignment: .trailing)
                    Spacer().frame(width: 58)
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))

                Divider().overlay(Color.primary.opacity(0.08))

                // Rows
                ForEach(group.entries, id: \.id) { entry in
                    projectRow(entry)
                    Divider().overlay(Color.primary.opacity(0.06))
                }

                // Month Summary Footer
                HStack(spacing: 12) {
                    Text(L10n.t(
                        ru: "Чистая за \(lang.fullMonth(group.month)) (\(String(format: "%02d", group.month))):",
                        uk: "Чиста за \(lang.fullMonth(group.month)) (\(String(format: "%02d", group.month))):",
                        en: "Net for \(lang.fullMonth(group.month)) (\(String(format: "%02d", group.month))):",
                        lang: lang
                    ))
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(DesignTokens.primaryText(isDark: isDark))

                    Spacer()

                    if monthReceivedUSD > 0 {
                        Text("\(L10n.t(ru: "Получено", uk: "Отримано", en: "Rec.", lang: lang)): \(Formatters.currencyString(monthReceivedUSD, currency: .usd))")
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                    }
                    if monthExpensesUSD > 0 {
                        Text("\(L10n.t(ru: "Расходы", uk: "Витрати", en: "Exp.", lang: lang)): \(Formatters.currencyString(monthExpensesUSD, currency: .usd))")
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                    if monthDays > 0 {
                        Text("• \(monthDays) \(L10n.t(ru: "дн.", uk: "дн.", en: "d", lang: lang))")
                            .font(.system(size: 11.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                    }

                    HStack(spacing: 6) {
                        if monthNetUSD > 0 && baseCurrency != .usd {
                            Text(Formatters.currencyString(monthNetUSD, currency: .usd))
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(DesignTokens.positive(isDark: isDark))
                            Text("(\(Formatters.currencyString(monthNetBase, currency: baseCurrency)))")
                                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                        } else {
                            Text(Formatters.currencyString(monthNetBase, currency: baseCurrency))
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(DesignTokens.positive(isDark: isDark))
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private func projectRow(_ entry: ITProjectEntry) -> some View {
        let pCur = entry.projectCurrency
        let tint = entry.status.tintColor(isDark: isDark)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                // Project / Client
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        .lineLimit(1)
                    if !entry.client.isEmpty {
                        Text(entry.client)
                            .font(.system(size: 11))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                            .lineLimit(1)
                    }
                }
                .frame(minWidth: 160, maxWidth: .infinity, alignment: .leading)

                // Status badge
                Text(entry.status.label(lang: lang))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(tint.opacity(0.14)))
                    .frame(width: 96, alignment: .leading)

                // Contract Price
                Group {
                    if let price = entry.contractPrice, price > 0 {
                        Text(Formatters.currencyString(price, currency: pCur))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                    } else {
                        Text("?")
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                }
                .font(.system(size: 12.5, design: .rounded))
                .monospacedDigit()
                .frame(width: 74, alignment: .trailing)

                // Received
                Text(Formatters.currencyString(entry.receivedAmount, currency: pCur))
                    .font(.system(size: 12.5, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(entry.receivedAmount > 0 ? DesignTokens.primaryText(isDark: isDark) : DesignTokens.mutedText(isDark: isDark))
                    .frame(width: 80, alignment: .trailing)

                // Expenses
                Text(entry.expenses > 0 ? "−\(Formatters.currencyString(entry.expenses, currency: pCur))" : "0")
                    .font(.system(size: 12, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(entry.expenses > 0 ? DesignTokens.negative(isDark: isDark) : DesignTokens.mutedText(isDark: isDark))
                    .frame(width: 72, alignment: .trailing)

                // Net (+ base currency equivalent if foreign currency)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Formatters.currencyString(entry.netIncomeInProjectCurrency, currency: pCur))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(entry.netIncomeInProjectCurrency > 0 ? DesignTokens.positive(isDark: isDark) : DesignTokens.mutedText(isDark: isDark))
                    if pCur != baseCurrency && entry.netIncomeInProjectCurrency != 0 {
                        Text("≈ \(Formatters.currencyString(entry.netIncomeInBase(baseCurrency: baseCurrency), currency: baseCurrency))")
                            .font(.system(size: 10, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                }
                .frame(width: 94, alignment: .trailing)

                // Timeline & Days
                VStack(alignment: .trailing, spacing: 1) {
                    if let days = entry.effectiveDaysSpent {
                        Text("\(days) \(L10n.t(ru: "дн.", uk: "дн.", en: "d", lang: lang))")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                    } else {
                        Text("—")
                            .font(.system(size: 12))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                    if let start = entry.startDate {
                        let startStr = compactDayMonth(start)
                        let endStr = entry.endDate.map { compactDayMonth($0) } ?? "…"
                        Text("\(startStr)–\(endStr)")
                            .font(.system(size: 10))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                    }
                }
                .frame(width: 110, alignment: .trailing)

                // Actions
                HStack(spacing: 4) {
                    Button {
                        editingEntry = entry
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 12))
                            .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Edit \(entry.title)")

                    Button {
                        entryPendingDelete = entry
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundStyle(DesignTokens.negative(isDark: isDark))
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Delete \(entry.title)")
                }
                .frame(width: 58, alignment: .trailing)
            }

            // Secondary metadata strip: Stack, Notes, Remaining balance
            if !entry.taskAndStack.isEmpty || !entry.paymentNotes.isEmpty || entry.remainingInProjectCurrency > 0 {
                HStack(spacing: 10) {
                    if !entry.taskAndStack.isEmpty {
                        Label(entry.taskAndStack, systemImage: "chevron.left.forwardslash.chevron.right")
                            .font(.system(size: 11))
                            .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                            .lineLimit(2)
                    }
                    Spacer(minLength: 8)
                    if !entry.paymentNotes.isEmpty {
                        Text(entry.paymentNotes)
                            .font(.system(size: 11))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                            .lineLimit(1)
                    }
                    if entry.remainingInProjectCurrency > 0 {
                        Text("\(L10n.t(ru: "Остаток", uk: "Залишок", en: "Left", lang: lang)): \(Formatters.currencyString(entry.remainingInProjectCurrency, currency: pCur))")
                            .font(.system(size: 10.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.warning(isDark: isDark))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(DesignTokens.warning(isDark: isDark).opacity(0.13)))
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.vertical, 6)
    }

    private func compactDayMonth(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "dd.MM"
        return f.string(from: date)
    }
}

// MARK: - ITProjectFormSheet

struct ITProjectFormSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @AppStorage(AppPreferences.currencyKey) private var baseCurrencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue

    let entry: ITProjectEntry?
    let defaultUsdRate: Double

    @State private var title: String = ""
    @State private var client: String = ""
    @State private var status: ITProjectStatus = .inProgress
    @State private var projectCurrency: AppCurrency = .usd
    @State private var exchangeRateText: String = ""
    @State private var contractPriceText: String = ""
    @State private var receivedText: String = "0"
    @State private var expensesText: String = "0"
    @State private var billingDate: Date = .now
    @State private var hasStartDate: Bool = false
    @State private var startDate: Date = .now
    @State private var hasEndDate: Bool = false
    @State private var endDate: Date = .now
    @State private var manualDaysText: String = ""
    @State private var taskAndStack: String = ""
    @State private var paymentNotes: String = ""
    @State private var saveErrorMessage: String? = nil

    private var baseCurrency: AppCurrency { AppCurrency(rawValue: baseCurrencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    private var parsedPrice: Double? {
        let trimmed = contractPriceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "?" else { return nil }
        return Formatters.parseNonNegativeDouble(trimmed, allowEmpty: false)
    }
    private var parsedReceived: Double { Formatters.parseNonNegativeDouble(receivedText) ?? 0 }
    private var parsedExpenses: Double { Formatters.parseNonNegativeDouble(expensesText) ?? 0 }
    private var parsedRate: Double { Formatters.parseNonNegativeDouble(exchangeRateText, allowEmpty: false) ?? 1.0 }
    private var previewNet: Double { parsedReceived - parsedExpenses }
    private var previewNetBase: Double {
        projectCurrency == baseCurrency ? previewNet : previewNet * (parsedRate > 0 ? parsedRate : 1.0)
    }
    private var previewRemaining: Double {
        guard status != .cancelled, let price = parsedPrice, price > 0 else { return 0 }
        return max(0, price - parsedReceived)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(entry == nil
                 ? L10n.t(ru: "Новый IT-проект", uk: "Новий IT-проєкт", en: "New IT Project", lang: lang)
                 : L10n.t(ru: "Редактировать проект", uk: "Редагувати проєкт", en: "Edit Project", lang: lang))
                .font(.system(size: 18, weight: .semibold, design: .rounded))

            Form {
                Section(L10n.t(ru: "Основное", uk: "Основне", en: "General", lang: lang)) {
                    TextField(L10n.t(ru: "Название проекта", uk: "Назва проєкту", en: "Project Name", lang: lang), text: $title)
                    TextField(L10n.t(ru: "Клиент", uk: "Клієнт", en: "Client", lang: lang), text: $client)
                    Picker(L10n.t(ru: "Статус", uk: "Статус", en: "Status", lang: lang), selection: $status) {
                        ForEach(ITProjectStatus.allCases) { st in
                            Text(st.label(lang: lang)).tag(st)
                        }
                    }
                    DatePicker(L10n.t(ru: "Месяц учёта", uk: "Місяць обліку", en: "Billing Month", lang: lang), selection: $billingDate, displayedComponents: .date)
                }

                Section(L10n.t(ru: "Финансы и валюта", uk: "Фінанси та валюта", en: "Finances & Currency", lang: lang)) {
                    Picker(L10n.t(ru: "Валюта заказа", uk: "Валюта замовлення", en: "Order Currency", lang: lang), selection: $projectCurrency) {
                        ForEach(AppCurrency.allCases) { cur in
                            Text(cur.displayLabel).tag(cur)
                        }
                    }
                    .pickerStyle(.segmented)

                    if projectCurrency != baseCurrency {
                        TextField(
                            "\(L10n.t(ru: "Курс", uk: "Курс", en: "Rate", lang: lang)) (1 \(projectCurrency.symbol) → \(baseCurrency.symbol))",
                            text: $exchangeRateText
                        )
                    }

                    TextField(
                        "\(L10n.t(ru: "Цена заказа (пусто = ?)", uk: "Ціна замовлення (порожньо = ?)", en: "Contract Price (blank = ?)", lang: lang)) (\(projectCurrency.symbol))",
                        text: $contractPriceText
                    )
                    TextField(
                        "\(L10n.t(ru: "Получено", uk: "Отримано", en: "Received", lang: lang)) (\(projectCurrency.symbol))",
                        text: $receivedText
                    )
                    TextField(
                        "\(L10n.t(ru: "Расходы", uk: "Витрати", en: "Expenses", lang: lang)) (\(projectCurrency.symbol))",
                        text: $expensesText
                    )
                }

                Section(L10n.t(ru: "Сроки", uk: "Терміни", en: "Timeline", lang: lang)) {
                    Toggle(L10n.t(ru: "Указать дату взятия заказа", uk: "Вказати дату взяття замовлення", en: "Set Start Date", lang: lang), isOn: $hasStartDate)
                    if hasStartDate {
                        DatePicker(L10n.t(ru: "Взял заказ", uk: "Взяв замовлення", en: "Start Date", lang: lang), selection: $startDate, displayedComponents: .date)
                    }
                    Toggle(L10n.t(ru: "Указать дату сдачи", uk: "Вказати дату здачі", en: "Set End Date", lang: lang), isOn: $hasEndDate)
                    if hasEndDate {
                        DatePicker(L10n.t(ru: "Сдал заказ", uk: "Здав замовлення", en: "End Date", lang: lang), selection: $endDate, displayedComponents: .date)
                    }
                    TextField(L10n.t(ru: "Потрачено дней (авто, если пусто)", uk: "Витрачено днів (авто, якщо порожньо)", en: "Days spent (auto if blank)", lang: lang), text: $manualDaysText)
                }

                Section(L10n.t(ru: "Задача, стек и оплата", uk: "Задача, стек і оплата", en: "Scope, Stack & Notes", lang: lang)) {
                    TextField(L10n.t(ru: "Задача и стек", uk: "Задача та стек", en: "Task & Tech Stack", lang: lang), text: $taskAndStack)
                    TextField(L10n.t(ru: "Заметки / Оплата", uk: "Нотатки / Оплата", en: "Notes / Payment", lang: lang), text: $paymentNotes)
                }
            }
            .formStyle(.grouped)

            if let saveErrorMessage {
                Text(saveErrorMessage)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.red)
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(L10n.t(ru: "Чистая", uk: "Чиста", en: "Net", lang: lang)): \(Formatters.currencyString(previewNet, currency: projectCurrency))" + (projectCurrency != baseCurrency ? " (≈ \(Formatters.currencyString(previewNetBase, currency: baseCurrency)))" : ""))
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    if previewRemaining > 0 {
                        Text("\(L10n.t(ru: "Остаток к получению", uk: "Залишок до отримання", en: "Remaining", lang: lang)): \(Formatters.currencyString(previewRemaining, currency: projectCurrency))")
                            .font(.system(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(Color.orange)
                    }
                }
                Spacer()
                Button(L10n.t(ru: "Отмена", uk: "Скасувати", en: "Cancel", lang: lang)) { dismiss() }
                Button(entry == nil
                       ? L10n.t(ru: "Добавить", uk: "Додати", en: "Add", lang: lang)
                       : L10n.t(ru: "Сохранить", uk: "Зберегти", en: "Save", lang: lang)) {
                    save()
                }
                .buttonStyle(.borderedProminent)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 520, height: 640)
        .onAppear {
            if let e = entry {
                title = e.title
                client = e.client
                status = e.status
                projectCurrency = e.projectCurrency
                exchangeRateText = Formatters.editableNumberString(e.exchangeRate)
                contractPriceText = e.contractPrice.map { Formatters.editableNumberString($0) } ?? ""
                receivedText = Formatters.editableNumberString(e.receivedAmount)
                expensesText = Formatters.editableNumberString(e.expenses)
                billingDate = e.billingDate
                if let sd = e.startDate {
                    hasStartDate = true
                    startDate = sd
                }
                if let ed = e.endDate {
                    hasEndDate = true
                    endDate = ed
                }
                if let md = e.manualDaysSpent, md > 0 {
                    manualDaysText = "\(md)"
                }
                taskAndStack = e.taskAndStack
                paymentNotes = e.paymentNotes
            } else {
                exchangeRateText = Formatters.editableNumberString(defaultUsdRate)
            }
        }
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        let trimmedPrice = contractPriceText.trimmingCharacters(in: .whitespacesAndNewlines)
        var validContractPrice: Double? = nil
        if !trimmedPrice.isEmpty && trimmedPrice != "?" {
            guard let p = Formatters.parseNonNegativeDouble(trimmedPrice, allowEmpty: false) else {
                saveErrorMessage = L10n.t(
                    ru: "Проверьте поле «Цена заказа»: введите корректное неотрицательное число или оставьте пустым.",
                    uk: "Перевірте поле «Ціна замовлення»: введіть коректне невід'ємне число або залиште порожнім.",
                    en: "Check Contract Price: enter a valid non-negative number or leave blank.",
                    lang: lang
                )
                return
            }
            validContractPrice = p
        }

        guard let validReceived = Formatters.parseNonNegativeDouble(receivedText),
              let validExpenses = Formatters.parseNonNegativeDouble(expensesText) else {
            saveErrorMessage = L10n.t(
                ru: "Проверьте суммы «Получено» и «Расходы».",
                uk: "Перевірте суми «Отримано» та «Витрати».",
                en: "Check Received and Expenses numeric fields.",
                lang: lang
            )
            return
        }

        var validRate: Double = 1.0
        if projectCurrency != baseCurrency {
            guard let r = Formatters.parseNonNegativeDouble(exchangeRateText, allowEmpty: false), r > 0 else {
                saveErrorMessage = L10n.t(
                    ru: "Укажите корректный курс валюты больше 0.",
                    uk: "Вкажіть коректний курс валюти більший за 0.",
                    en: "Enter a valid exchange rate greater than 0.",
                    lang: lang
                )
                return
            }
            validRate = r
        }

        var validManualDays: Int? = nil
        let trimmedDays = manualDaysText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedDays.isEmpty {
            guard let d = Int(trimmedDays), d > 0, d <= 3650 else {
                saveErrorMessage = L10n.t(
                    ru: "Количество дней должно быть целым числом от 1 до 3650.",
                    uk: "Кількість днів має бути цілим числом від 1 до 3650.",
                    en: "Days spent must be an integer between 1 and 3650.",
                    lang: lang
                )
                return
            }
            validManualDays = d
        }

        saveErrorMessage = nil

        if let e = entry {
            e.title = trimmedTitle
            e.client = client.trimmingCharacters(in: .whitespacesAndNewlines)
            e.status = status
            e.projectCurrency = projectCurrency
            e.exchangeRate = validRate
            e.contractPrice = validContractPrice
            e.receivedAmount = validReceived
            e.expenses = validExpenses
            e.billingDate = billingDate
            e.startDate = hasStartDate ? startDate : nil
            e.endDate = hasEndDate ? endDate : nil
            e.manualDaysSpent = validManualDays
            e.taskAndStack = taskAndStack.trimmingCharacters(in: .whitespacesAndNewlines)
            e.paymentNotes = paymentNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            let newEntry = ITProjectEntry(
                title: trimmedTitle,
                client: client.trimmingCharacters(in: .whitespacesAndNewlines),
                status: status,
                currency: projectCurrency,
                exchangeRate: validRate,
                contractPrice: validContractPrice,
                receivedAmount: validReceived,
                expenses: validExpenses,
                billingDate: billingDate,
                startDate: hasStartDate ? startDate : nil,
                endDate: hasEndDate ? endDate : nil,
                manualDaysSpent: validManualDays,
                taskAndStack: taskAndStack.trimmingCharacters(in: .whitespacesAndNewlines),
                paymentNotes: paymentNotes.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            modelContext.insert(newEntry)
        }

        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            saveErrorMessage = error.localizedDescription
        }
    }
}
