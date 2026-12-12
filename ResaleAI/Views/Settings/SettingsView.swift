//
//  SettingsView.swift
//  ResaleAI
//
//  Settings: CSV Export, JSON Profile Export/Import (schema v1-v3),
//  Currency (₴/$/€), Language (RU/UA/EN), Theme, Monthly Goal, and App Info.
//  100% offline — makes zero automatic network requests.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @AppStorage("isDarkMode") private var isDarkMode: Bool = false
    @AppStorage("monthlyGoal") private var monthlyGoal: Double = 50000
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue
    @AppStorage(AppPreferences.usdRateKey) private var usdRate: Double = AppPreferences.defaultUsdRate

    @State private var goalText: String = ""
    @State private var usdRateText: String = ""

    @Query private var deals: [Deal]
    @Query(sort: \IncomeStream.sortOrder) private var streams: [IncomeStream]
    @Query private var customEntries: [CustomIncomeEntry]
    @Query private var itEntries: [ITProjectEntry]
    @Query private var djEntries: [DJEntry]
    @Query private var waiterEntries: [WaiterEntry]
    @Query private var sideJobs: [SideJobEntry]

    @State private var exportStatus: String? = nil
    @State private var isStatusError: Bool = false
    @State private var isShowingClearAlert: Bool = false

    private var isDark: Bool { colorScheme == .dark }
    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                // MARK: - Данные и профиль
                GlassCard(cornerRadius: 16, padding: 20) {
                    VStack(alignment: .leading, spacing: 16) {
                        Label(L10n.t(ru: "Данные и профиль", uk: "Дані та профіль", en: "Data & Profile", lang: lang), systemImage: "externaldrive")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))

                        HStack(spacing: 12) {
                            settingsButton(
                                title: L10n.t(ru: "Экспорт CSV", uk: "Експорт CSV", en: "Export CSV", lang: lang),
                                icon: "tablecells",
                                color: DesignTokens.positive(isDark: isDark)
                            ) {
                                exportCSV()
                            }
                            settingsButton(
                                title: L10n.t(ru: "Экспорт профиля", uk: "Експорт профілю", en: "Export Profile", lang: lang),
                                icon: "arrow.down.doc",
                                color: DesignTokens.accent
                            ) {
                                exportBackup()
                            }
                            settingsButton(
                                title: L10n.t(ru: "Импорт профиля", uk: "Імпорт профілю", en: "Import Profile", lang: lang),
                                icon: "arrow.up.doc",
                                color: DesignTokens.warning(isDark: isDark)
                            ) {
                                importBackup()
                            }
                            settingsButton(
                                title: L10n.t(ru: "Очистить всё", uk: "Очистити все", en: "Reset All", lang: lang),
                                icon: "trash",
                                color: DesignTokens.negative(isDark: isDark)
                            ) {
                                isShowingClearAlert = true
                            }
                        }

                        if let status = exportStatus {
                            HStack(spacing: 8) {
                                Image(systemName: isStatusError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                    .font(.system(size: 12))
                                Text(status)
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .foregroundStyle(isStatusError ? DesignTokens.negative(isDark: isDark) : DesignTokens.positive(isDark: isDark))
                            .transition(.opacity)
                        }
                    }
                }

                // MARK: - Настройки приложения
                GlassCard(cornerRadius: 16, padding: 20) {
                    VStack(alignment: .leading, spacing: 16) {
                        Label(L10n.t(ru: "Параметры", uk: "Параметри", en: "Preferences", lang: lang), systemImage: "slider.horizontal.3")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))

                        // Currency
                        HStack {
                            Image(systemName: "banknote")
                                .font(.system(size: 14))
                                .frame(width: 20)
                                .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                            Text(L10n.t(ru: "Валюта", uk: "Валюта", en: "Currency", lang: lang))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                            Spacer()
                            Picker("", selection: $currencyRaw) {
                                ForEach(AppCurrency.allCases) { cur in
                                    Text(cur.displayLabel).tag(cur.rawValue)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 220)
                        }

                        Divider().overlay(Color.primary.opacity(0.08))

                        // Language
                        HStack {
                            Image(systemName: "globe")
                                .font(.system(size: 14))
                                .frame(width: 20)
                                .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                            Text(L10n.t(ru: "Язык интерфейса", uk: "Мова інтерфейсу", en: "Language", lang: lang))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                            Spacer()
                            Picker("", selection: $languageRaw) {
                                ForEach(AppLanguage.allCases) { l in
                                    Text(l.shortLabel).tag(l.rawValue)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 180)
                        }

                        Divider().overlay(Color.primary.opacity(0.08))

                        // Theme
                        HStack {
                            Image(systemName: isDarkMode ? "moon" : "sun.max")
                                .font(.system(size: 14))
                                .frame(width: 20)
                                .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                            Text(L10n.t(ru: "Тема оформления", uk: "Тема оформлення", en: "Appearance", lang: lang))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                            Spacer()
                            Picker("", selection: $isDarkMode) {
                                Text(L10n.t(ru: "Светлая", uk: "Світла", en: "Light", lang: lang)).tag(false)
                                Text(L10n.t(ru: "Тёмная", uk: "Темна", en: "Dark", lang: lang)).tag(true)
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 180)
                        }

                        Divider().overlay(Color.primary.opacity(0.08))

                        // Monthly Goal
                        HStack {
                            Image(systemName: "target")
                                .font(.system(size: 14))
                                .frame(width: 20)
                                .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                            Text(L10n.t(ru: "Месячная цель", uk: "Місячна ціль", en: "Monthly Goal", lang: lang))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                            Spacer()
                            TextField(L10n.t(ru: "Сумма", uk: "Сума", en: "Amount", lang: lang), text: $goalText)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                                .font(.system(size: 12.5))
                                .onAppear { goalText = Formatters.editableNumberString(monthlyGoal) }
                                .onChange(of: goalText) { _, newValue in
                                    if let val = Formatters.parseNonNegativeDouble(newValue, allowEmpty: false) {
                                        monthlyGoal = val
                                    }
                                }
                            Text(currency.symbol)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                        }

                        if currency != .usd {
                            Divider().overlay(Color.primary.opacity(0.08))

                            HStack {
                                Image(systemName: "dollarsign.arrow.circlepath")
                                    .font(.system(size: 14))
                                    .frame(width: 20)
                                    .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                                Text(L10n.t(ru: "Курс USD (для IT и сводки)", uk: "Курс USD (для IT та зведення)", en: "USD Rate (IT & Summary)", lang: lang))
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                                Spacer()
                                TextField("45.21", text: $usdRateText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 96)
                                    .font(.system(size: 12.5))
                                    .onAppear { usdRateText = Formatters.editableNumberString(usdRate) }
                                    .onChange(of: usdRateText) { _, newValue in
                                        if let val = Formatters.parseNonNegativeDouble(newValue, allowEmpty: false), val > 0 {
                                            usdRate = val
                                        }
                                    }
                                Text(currency.symbol)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                            }
                        }
                    }
                }

                // MARK: - О программе
                GlassCard(cornerRadius: 16, padding: 20) {
                    VStack(alignment: .leading, spacing: 14) {
                        Label(L10n.t(ru: "О программе", uk: "Про програму", en: "About", lang: lang), systemImage: "info.circle")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(DesignTokens.primaryText(isDark: isDark))

                        HStack(spacing: 20) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("ResaleAI — Finance & Tracking")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                                Text("\(AppVersion.displayString) • macOS • SwiftUI • SwiftData")
                                    .font(.system(size: 11.5))
                                    .monospacedDigit()
                                    .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                                Text(L10n.t(
                                    ru: "Работает полностью офлайн — данные хранятся локально на вашем Mac",
                                    uk: "Працює повністю офлайн — дані зберігаються локально на вашому Mac",
                                    en: "100% offline — all financial records stay locally on your Mac",
                                    lang: lang
                                ))
                                .font(.system(size: 11))
                                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text("\(L10n.t(ru: "Сделок Resale", uk: "Угод Resale", en: "Resale Deals", lang: lang)): \(deals.count)")
                                Text("\(L10n.t(ru: "Источников дохода", uk: "Джерел доходу", en: "Income Streams", lang: lang)): \(streams.count)")
                                Text("\(L10n.t(ru: "Записей в источниках", uk: "Записів у джерелах", en: "Stream Entries", lang: lang)): \(itEntries.count + djEntries.count + waiterEntries.count + sideJobs.count + customEntries.count)")
                            }
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                        }
                    }
                }

                Spacer(minLength: 32)
            }
            .padding(24)
        }
        .alert(L10n.t(ru: "Очистить все данные?", uk: "Очистити всі дані?", en: "Reset All Data?", lang: lang), isPresented: $isShowingClearAlert) {
            Button(L10n.t(ru: "Отмена", uk: "Скасувати", en: "Cancel", lang: lang), role: .cancel) { }
            Button(L10n.t(ru: "Очистить", uk: "Очистити", en: "Reset", lang: lang), role: .destructive) {
                clearAllData()
            }
        } message: {
            Text(L10n.t(
                ru: "Все сделки, добавленные источники дохода и записи будут удалены. Советуем сначала сделать экспорт профиля.",
                uk: "Усі угоди, додані джерела доходу та записи буде видалено. Радимо спочатку експортувати профіль.",
                en: "All deals, income streams, and entries will be permanently deleted. Consider exporting a profile backup first.",
                lang: lang
            ))
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.t(ru: "Настройки", uk: "Налаштування", en: "Settings", lang: lang))
                .font(.system(size: 26, weight: .semibold, design: .rounded))
                .foregroundStyle(isDark ? DesignTokens.primaryText(isDark: true) : Color.white)
            Text(L10n.t(
                ru: "Валюта, язык, профили данных и параметры приложения",
                uk: "Валюта, мова, профілі даних та параметри застосунку",
                en: "Currency, language, data profiles, and app preferences",
                lang: lang
            ))
            .font(.system(size: 12.5))
            .foregroundStyle(isDark ? DesignTokens.secondaryText(isDark: true) : Color.white.opacity(0.84))
        }
    }

    private func settingsButton(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(color)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(color.opacity(isDark ? 0.14 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(color.opacity(0.20), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func clearAllData() {
        for d in deals { modelContext.delete(d) }
        for s in streams { modelContext.delete(s) }
        for c in customEntries { modelContext.delete(c) }
        for it in itEntries { modelContext.delete(it) }
        for e in djEntries { modelContext.delete(e) }
        for w in waiterEntries { modelContext.delete(w) }
        for j in sideJobs { modelContext.delete(j) }
        do {
            try modelContext.save()
            showStatus(L10n.t(ru: "База очищена — приложение готово к новому профилю", uk: "Базу очищено — застосунок готовий до нового профілю", en: "Database cleared — ready for a fresh profile", lang: lang), isError: false)
        } catch {
            modelContext.rollback()
            showStatus("Reset error: \(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Export CSV

    private func exportCSV() {
        let panel = NSSavePanel()
        panel.title = L10n.t(ru: "Экспорт CSV", uk: "Експорт CSV", en: "Export CSV", lang: lang)
        panel.nameFieldStringValue = "ResaleAI_Export.csv"
        panel.allowedContentTypes = [.commaSeparatedText]

        guard panel.runModal() == .OK, let url = panel.url else { return }

        var lines = ["Section,Title,Date,Amount,Details"]
        let streamNamesByID = Dictionary(uniqueKeysWithValues: streams.map { ($0.id, $0.name) })

        do {
            for deal in deals {
                let dateStr = Formatters.shortDateString(deal.sellDate ?? deal.buyDate, language: lang)
                let details = "\(deal.status.rawValue) | \(deal.condition)"
                lines.append([
                    ProfileTransferService.csvEscape("Resale"),
                    ProfileTransferService.csvEscape(deal.title),
                    ProfileTransferService.csvEscape(dateStr),
                    try ProfileTransferService.csvNumber(deal.isSold ? deal.netProfit : 0),
                    ProfileTransferService.csvEscape(details)
                ].joined(separator: ","))
            }

            for entry in customEntries {
                let dateStr = Formatters.shortDateString(entry.date, language: lang)
                let streamName = streamNamesByID[entry.streamID] ?? "Stream"
                let details = "\(entry.isPaid ? "Paid" : "Pending") | \(entry.clientOrVenue)"
                lines.append([
                    ProfileTransferService.csvEscape(streamName),
                    ProfileTransferService.csvEscape(entry.title),
                    ProfileTransferService.csvEscape(dateStr),
                    try ProfileTransferService.csvNumber(entry.isPaid ? entry.netIncome : 0),
                    ProfileTransferService.csvEscape(details)
                ].joined(separator: ","))
            }

            for entry in itEntries {
                let dateStr = Formatters.shortDateString(entry.billingDate, language: lang)
                let details = "\(entry.status.rawValue) | \(entry.client) | \(entry.projectCurrency.rawValue) net \(Formatters.editableNumberString(entry.netIncomeInProjectCurrency)) | \(entry.taskAndStack)"
                lines.append([
                    ProfileTransferService.csvEscape("IT"),
                    ProfileTransferService.csvEscape(entry.title),
                    ProfileTransferService.csvEscape(dateStr),
                    try ProfileTransferService.csvNumber(entry.netIncomeInBase(baseCurrency: currency)),
                    ProfileTransferService.csvEscape(details)
                ].joined(separator: ","))
            }

            for entry in djEntries {
                let dateStr = Formatters.shortDateString(entry.date, language: lang)
                lines.append([
                    ProfileTransferService.csvEscape("Event DJ"),
                    ProfileTransferService.csvEscape(entry.title),
                    ProfileTransferService.csvEscape(dateStr),
                    try ProfileTransferService.csvNumber(entry.isCompleted ? entry.netIncome : 0),
                    ProfileTransferService.csvEscape("\(entry.status.rawValue) | \(entry.workingHours)")
                ].joined(separator: ","))
            }

            for entry in waiterEntries {
                let dateStr = Formatters.shortDateString(entry.date, language: lang)
                lines.append([
                    ProfileTransferService.csvEscape("Waiter"),
                    ProfileTransferService.csvEscape(entry.venue),
                    ProfileTransferService.csvEscape(dateStr),
                    try ProfileTransferService.csvNumber(entry.totalEarnings),
                    ProfileTransferService.csvEscape("Tips: \(Formatters.editableNumberString(entry.tips))")
                ].joined(separator: ","))
            }

            for job in sideJobs {
                let dateStr = Formatters.shortDateString(job.date, language: lang)
                lines.append([
                    ProfileTransferService.csvEscape("SideJob"),
                    ProfileTransferService.csvEscape(job.title),
                    ProfileTransferService.csvEscape(dateStr),
                    try ProfileTransferService.csvNumber(job.pay),
                    ProfileTransferService.csvEscape(job.isPaid ? "Paid" : "Pending")
                ].joined(separator: ","))
            }

            try (ProfileTransferService.utf8BOM + lines.joined(separator: "\n")).write(to: url, atomically: true, encoding: .utf8)
            showStatus("\(L10n.t(ru: "CSV сохранён", uk: "CSV збережено", en: "CSV saved", lang: lang)): \(url.lastPathComponent)", isError: false)
        } catch {
            showStatus("CSV error: \(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Export Profile JSON (Schema v3)

    private func exportBackup() {
        let panel = NSSavePanel()
        panel.title = L10n.t(ru: "Экспорт профиля (JSON)", uk: "Експорт профілю (JSON)", en: "Export Profile (JSON)", lang: lang)
        panel.nameFieldStringValue = "ResaleAI_Profile.json"
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }

        let payload = BackupPayload(
            schemaVersion: 4,
            appVersion: AppVersion.shortVersion,
            exportedAt: Date(),
            incomeStreams: streams.map {
                BackupPayload.IncomeStreamDTO(
                    id: $0.id,
                    name: $0.name,
                    icon: $0.icon,
                    template: $0.templateRaw,
                    sortOrder: $0.sortOrder,
                    createdAt: $0.createdAt
                )
            },
            deals: deals.map {
                BackupPayload.DealDTO(
                    id: $0.id,
                    title: $0.title,
                    category: $0.category,
                    buyPrice: $0.buyPrice,
                    sellPrice: $0.sellPrice,
                    deliveryCost: $0.deliveryCost,
                    repairCost: $0.repairCost,
                    status: $0.statusRaw,
                    platform: $0.platformRaw,
                    buyDate: $0.buyDate,
                    sellDate: $0.sellDate,
                    serialNumber: $0.serialNumber,
                    batteryHealth: $0.batteryHealth,
                    condition: $0.condition,
                    notes: $0.notes
                )
            },
            customEntries: customEntries.map {
                BackupPayload.CustomIncomeEntryDTO(
                    id: $0.id,
                    streamID: $0.streamID,
                    date: $0.date,
                    title: $0.title,
                    clientOrVenue: $0.clientOrVenue,
                    amount: $0.amount,
                    tipsOrBonus: $0.tipsOrBonus,
                    expenses: $0.expenses,
                    workingHours: $0.workingHours,
                    isPaid: $0.isPaid,
                    notes: $0.notes
                )
            },
            itEntries: itEntries.map {
                BackupPayload.ITProjectDTO(
                    id: $0.id,
                    title: $0.title,
                    client: $0.client,
                    status: $0.statusRaw,
                    currency: $0.currencyRaw,
                    exchangeRate: $0.exchangeRate,
                    contractPrice: $0.contractPrice,
                    receivedAmount: $0.receivedAmount,
                    expenses: $0.expenses,
                    billingDate: $0.billingDate,
                    startDate: $0.startDate,
                    endDate: $0.endDate,
                    manualDaysSpent: $0.manualDaysSpent,
                    taskAndStack: $0.taskAndStack,
                    paymentNotes: $0.paymentNotes
                )
            },
            djEntries: djEntries.map {
                BackupPayload.DJEntryDTO(
                    id: $0.id,
                    title: $0.title,
                    venueOrPlatform: $0.venueOrPlatform,
                    type: $0.typeRaw,
                    status: $0.statusRaw,
                    fee: $0.fee,
                    pay: nil,
                    tips: $0.tips,
                    expenses: $0.expenses,
                    durationMinutes: $0.durationMinutes,
                    workingHours: $0.workingHours,
                    bpmRange: $0.bpmRange,
                    genre: $0.genre,
                    date: $0.date,
                    notes: $0.notes
                )
            },
            waiterEntries: waiterEntries.map {
                BackupPayload.WaiterEntryDTO(
                    id: $0.id,
                    date: $0.date,
                    shiftBasePay: $0.shiftBasePay,
                    tips: $0.tips,
                    bonus: $0.bonus,
                    totalReported: $0.totalReported,
                    venue: $0.venue,
                    notes: $0.notes
                )
            },
            sideJobs: sideJobs.map {
                BackupPayload.SideJobDTO(
                    id: $0.id,
                    date: $0.date,
                    title: $0.title,
                    workingHours: $0.workingHours,
                    pay: $0.pay,
                    isPaid: $0.isPaid,
                    notes: $0.notes
                )
            }
        )

        do {
            let data = try ProfileTransferService.encode(payload)
            try data.write(to: url, options: .atomic)
            showStatus("\(L10n.t(ru: "Профиль сохранён", uk: "Профіль збережено", en: "Profile saved", lang: lang)): \(url.lastPathComponent)", isError: false)
        } catch {
            showStatus("Export error: \(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Import Profile (v1, v2 & v3)

    private func importBackup() {
        let panel = NSOpenPanel()
        panel.title = L10n.t(ru: "Импорт профиля", uk: "Імпорт профілю", en: "Import Profile", lang: lang)
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            let payload = try ProfileTransferService.decode(from: data)

            let cal = Calendar.current
            var existingStreamIDs = Set(streams.map(\.id))
            var existingStreamTemplates = Set(streams.filter { $0.template != .custom }.map(\.template))
            var existingDealIDs = Set(deals.map(\.id))
            var existingCustomIDs = Set(customEntries.map(\.id))
            var existingITIDs = Set(itEntries.map(\.id))
            var existingDJIDs = Set(djEntries.map(\.id))
            var existingWaiterIDs = Set(waiterEntries.map(\.id))
            var existingSideIDs = Set(sideJobs.map(\.id))

            var importedStreams = 0
            var importedCount = 0
            var skippedDuplicates = 0

            if let streamDTOs = payload.incomeStreams {
                for dto in streamDTOs {
                    let tpl = IncomeStreamTemplate(rawValue: dto.template) ?? .custom
                    let isDup = existingStreamIDs.contains(dto.id) || (tpl != .custom && existingStreamTemplates.contains(tpl))
                    if isDup { continue }
                    let stream = IncomeStream(
                        id: dto.id,
                        name: dto.name.trimmingCharacters(in: .whitespacesAndNewlines),
                        icon: dto.icon,
                        template: tpl,
                        sortOrder: dto.sortOrder,
                        createdAt: dto.createdAt ?? .now
                    )
                    modelContext.insert(stream)
                    existingStreamIDs.insert(dto.id)
                    if tpl != .custom { existingStreamTemplates.insert(tpl) }
                    importedStreams += 1
                }
            } else {
                var nextOrder = (streams.map(\.sortOrder).max() ?? -1) + 1
                if !payload.djEntries.isEmpty && !existingStreamTemplates.contains(.dj) {
                    modelContext.insert(IncomeStream(name: "Event DJ", icon: "music.note.house.fill", template: .dj, sortOrder: nextOrder))
                    existingStreamTemplates.insert(.dj)
                    nextOrder += 1
                    importedStreams += 1
                }
                if !payload.waiterEntries.isEmpty && !existingStreamTemplates.contains(.waiter) {
                    modelContext.insert(IncomeStream(name: "Официант (Фицом)", icon: "fork.knife", template: .waiter, sortOrder: nextOrder))
                    existingStreamTemplates.insert(.waiter)
                    nextOrder += 1
                    importedStreams += 1
                }
                if !payload.sideJobs.isEmpty && !existingStreamTemplates.contains(.sideJobs) {
                    modelContext.insert(IncomeStream(name: "Доп. заработок", icon: "wrench.and.screwdriver.fill", template: .sideJobs, sortOrder: nextOrder))
                    existingStreamTemplates.insert(.sideJobs)
                    nextOrder += 1
                    importedStreams += 1
                }
                if !(payload.itEntries ?? []).isEmpty && !existingStreamTemplates.contains(.it) {
                    modelContext.insert(IncomeStream(name: "IT", icon: "laptopcomputer", template: .it, sortOrder: nextOrder))
                    existingStreamTemplates.insert(.it)
                    importedStreams += 1
                }
            }

            for dto in payload.deals {
                let candidateID = dto.id ?? UUID()
                let buyPrice = ProfileTransferService.sanitizeAmount(dto.buyPrice)
                let isDup = existingDealIDs.contains(candidateID) || deals.contains {
                    $0.title == dto.title &&
                    $0.buyPrice == buyPrice &&
                    cal.isDate($0.buyDate, inSameDayAs: dto.buyDate)
                }
                if isDup { skippedDuplicates += 1; continue }
                modelContext.insert(Deal(
                    id: candidateID,
                    title: dto.title.trimmingCharacters(in: .whitespacesAndNewlines),
                    category: dto.category,
                    buyPrice: buyPrice,
                    sellPrice: ProfileTransferService.sanitizeAmount(dto.sellPrice),
                    deliveryCost: ProfileTransferService.sanitizeAmount(dto.deliveryCost),
                    repairCost: ProfileTransferService.sanitizeAmount(dto.repairCost),
                    status: DealStatus(rawValue: dto.status) ?? .inStock,
                    platform: SalePlatform(rawValue: dto.platform) ?? .other,
                    buyDate: dto.buyDate,
                    sellDate: dto.sellDate,
                    serialNumber: dto.serialNumber ?? "",
                    batteryHealth: dto.batteryHealth ?? "",
                    condition: dto.condition ?? "",
                    notes: dto.notes ?? ""
                ))
                existingDealIDs.insert(candidateID)
                importedCount += 1
            }

            for dto in (payload.customEntries ?? []) {
                let candidateID = dto.id ?? UUID()
                let title = dto.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let isDup = existingCustomIDs.contains(candidateID) || customEntries.contains {
                    $0.streamID == dto.streamID && $0.title == title && cal.isDate($0.date, inSameDayAs: dto.date)
                }
                if isDup { skippedDuplicates += 1; continue }
                modelContext.insert(CustomIncomeEntry(
                    id: candidateID,
                    streamID: dto.streamID,
                    date: dto.date,
                    title: title,
                    clientOrVenue: dto.clientOrVenue ?? "",
                    amount: ProfileTransferService.sanitizeAmount(dto.amount),
                    tipsOrBonus: ProfileTransferService.sanitizeAmount(dto.tipsOrBonus),
                    expenses: ProfileTransferService.sanitizeAmount(dto.expenses),
                    workingHours: dto.workingHours ?? "",
                    isPaid: dto.isPaid ?? true,
                    notes: dto.notes ?? ""
                ))
                existingCustomIDs.insert(candidateID)
                importedCount += 1
            }

            for dto in (payload.itEntries ?? []) {
                let candidateID = dto.id ?? UUID()
                let title = dto.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let isDup = existingITIDs.contains(candidateID) || itEntries.contains {
                    $0.title == title && cal.isDate($0.billingDate, inSameDayAs: dto.billingDate)
                }
                if isDup { skippedDuplicates += 1; continue }
                let sanitizedPrice: Double? = dto.contractPrice.map { ProfileTransferService.sanitizeAmount($0) }
                let rate = ProfileTransferService.sanitizeAmount(dto.exchangeRate)
                modelContext.insert(ITProjectEntry(
                    id: candidateID,
                    title: title,
                    client: (dto.client ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                    status: ITProjectStatus(rawValue: dto.status ?? "") ?? .planned,
                    currency: AppCurrency(rawValue: dto.currency ?? "") ?? .usd,
                    exchangeRate: rate > 0 ? rate : AppPreferences.defaultUsdRate,
                    contractPrice: (sanitizedPrice ?? 0) > 0 ? sanitizedPrice : nil,
                    receivedAmount: ProfileTransferService.sanitizeAmount(dto.receivedAmount),
                    expenses: ProfileTransferService.sanitizeAmount(dto.expenses),
                    billingDate: dto.billingDate,
                    startDate: dto.startDate,
                    endDate: dto.endDate,
                    manualDaysSpent: (dto.manualDaysSpent ?? 0) > 0 ? dto.manualDaysSpent : nil,
                    taskAndStack: (dto.taskAndStack ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                    paymentNotes: (dto.paymentNotes ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                ))
                existingITIDs.insert(candidateID)
                importedCount += 1
            }

            for dto in payload.djEntries {
                let candidateID = dto.id ?? UUID()
                let isDup = existingDJIDs.contains(candidateID) || djEntries.contains {
                    $0.title == dto.title && cal.isDate($0.date, inSameDayAs: dto.date)
                }
                if isDup { skippedDuplicates += 1; continue }
                modelContext.insert(DJEntry(
                    id: candidateID,
                    title: dto.title.trimmingCharacters(in: .whitespacesAndNewlines),
                    venueOrPlatform: dto.venueOrPlatform ?? "",
                    type: DJEntryType(rawValue: dto.type ?? "") ?? .gig,
                    status: DJStatus(rawValue: dto.status ?? "") ?? .planned,
                    fee: ProfileTransferService.sanitizeAmount(dto.fee ?? dto.pay),
                    tips: ProfileTransferService.sanitizeAmount(dto.tips),
                    expenses: ProfileTransferService.sanitizeAmount(dto.expenses),
                    date: dto.date,
                    durationMinutes: max(dto.durationMinutes ?? 120, 1),
                    workingHours: dto.workingHours ?? "",
                    bpmRange: dto.bpmRange ?? "124-128",
                    genre: dto.genre ?? "House / EDM",
                    notes: dto.notes ?? ""
                ))
                existingDJIDs.insert(candidateID)
                importedCount += 1
            }

            for dto in payload.waiterEntries {
                let candidateID = dto.id ?? UUID()
                let venue = (dto.venue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let isDup = existingWaiterIDs.contains(candidateID) || waiterEntries.contains {
                    cal.isDate($0.date, inSameDayAs: dto.date) && $0.venue == venue
                }
                if isDup { skippedDuplicates += 1; continue }
                let rep = ProfileTransferService.sanitizeAmount(dto.totalReported)
                modelContext.insert(WaiterEntry(
                    id: candidateID,
                    date: dto.date,
                    shiftBasePay: ProfileTransferService.sanitizeAmount(dto.shiftBasePay),
                    tips: ProfileTransferService.sanitizeAmount(dto.tips),
                    bonus: ProfileTransferService.sanitizeAmount(dto.bonus),
                    totalReported: rep > 0 ? rep : nil,
                    venue: venue,
                    notes: dto.notes ?? ""
                ))
                existingWaiterIDs.insert(candidateID)
                importedCount += 1
            }

            for dto in payload.sideJobs {
                let candidateID = dto.id ?? UUID()
                let title = dto.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let isDup = existingSideIDs.contains(candidateID) || sideJobs.contains {
                    $0.title == title && cal.isDate($0.date, inSameDayAs: dto.date)
                }
                if isDup { skippedDuplicates += 1; continue }
                modelContext.insert(SideJobEntry(
                    id: candidateID,
                    date: dto.date,
                    title: title,
                    workingHours: dto.workingHours ?? "",
                    pay: ProfileTransferService.sanitizeAmount(dto.pay),
                    isPaid: dto.isPaid ?? true,
                    notes: dto.notes ?? ""
                ))
                existingSideIDs.insert(candidateID)
                importedCount += 1
            }

            try modelContext.save()
            showStatus(L10n.t(
                ru: "Импортировано: источников \(importedStreams), записей \(importedCount), дублей \(skippedDuplicates)",
                uk: "Імпортовано: джерел \(importedStreams), записів \(importedCount), дублів \(skippedDuplicates)",
                en: "Imported: \(importedStreams) streams, \(importedCount) records, \(skippedDuplicates) duplicates skipped",
                lang: lang
            ), isError: false)
        } catch {
            modelContext.rollback()
            showStatus("Import error: \(error.localizedDescription)", isError: true)
        }
    }

    private func showStatus(_ message: String, isError: Bool) {
        withAnimation {
            isStatusError = isError
            exportStatus = message
        }
    }
}

#Preview {
    SettingsView()
        .modelContainer(MockData.previewContainer)
        .frame(width: 900, height: 700)
}
