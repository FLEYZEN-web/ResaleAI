//
//  CustomStreamView.swift
//  ResaleAI
//
//  Universal view for any user-created custom income stream + Add Stream sheet.
//  Refined with 4px grid, AA contrast tokens, typographic ellipsis, accessibility labels,
//  and destructive confirmation alert.
//

import SwiftUI
import SwiftData

// MARK: - CustomStreamView

struct CustomStreamView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue
    let stream: IncomeStream

    @Query(sort: \CustomIncomeEntry.date, order: .reverse)
    private var allEntries: [CustomIncomeEntry]

    @State private var searchText: String = ""
    @State private var isShowingAddSheet = false
    @State private var editingEntry: CustomIncomeEntry? = nil
    @State private var entryPendingDelete: CustomIncomeEntry? = nil
    @State private var saveErrorMessage: String? = nil

    private var isDark: Bool { colorScheme == .dark }
    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    private var entries: [CustomIncomeEntry] {
        allEntries.filter { $0.streamID == stream.id }
    }

    private var filteredEntries: [CustomIncomeEntry] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return entries }
        return entries.filter {
            $0.title.lowercased().contains(q) ||
            $0.clientOrVenue.lowercased().contains(q) ||
            $0.notes.lowercased().contains(q)
        }
    }

    private var totalPaidIncome: Double {
        entries.filter(\.isPaid).reduce(0) { $0 + $1.netIncome }
    }

    private var pendingIncome: Double {
        entries.filter { !$0.isPaid }.reduce(0) { $0 + $1.netIncome }
    }

    private var averageIncome: Double {
        let paid = entries.filter(\.isPaid)
        guard !paid.isEmpty else { return 0 }
        return totalPaidIncome / Double(paid.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                    MetricCard(
                        title: "Всего заработано",
                        value: Formatters.currencyString(totalPaidIncome, currency: currency),
                        subtitle: "Оплаченных записей: \(entries.filter(\.isPaid).count)",
                        symbol: stream.icon,
                        trendIsPositive: true
                    )
                    MetricCard(
                        title: "Средний доход",
                        value: Formatters.currencyString(averageIncome, currency: currency),
                        subtitle: "За одну запись",
                        symbol: "chart.bar",
                        trendIsPositive: true
                    )
                    MetricCard(
                        title: "Ожидается оплата",
                        value: Formatters.currencyString(pendingIncome, currency: currency),
                        subtitle: "Не оплачено: \(entries.filter { !$0.isPaid }.count)",
                        symbol: "clock",
                        trendIsPositive: pendingIncome == 0
                    )
                }

                GlassCard(cornerRadius: 16, padding: 20) {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Записи (\(filteredEntries.count))")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                            Spacer()
                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 12))
                                    .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                                TextField("Поиск…", text: $searchText)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12.5))
                                    .frame(width: 184)
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.primary.opacity(isDark ? 0.08 : 0.05))
                            )
                        }

                        Divider().overlay(Color.primary.opacity(0.08))

                        if filteredEntries.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: stream.icon)
                                    .font(.system(size: 24))
                                    .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                                Text(entries.isEmpty ? "Пока нет записей в «\(stream.name)»" : "Ничего не найдено")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                                if entries.isEmpty {
                                    Text("Нажми «Добавить запись», чтобы начать учёт доходов")
                                        .font(.system(size: 12))
                                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 36)
                        } else {
                            ForEach(filteredEntries, id: \.id) { entry in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 8) {
                                            Text(entry.title)
                                                .font(.system(size: 13, weight: .medium))
                                                .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                                            if !entry.isPaid {
                                                Text("Не оплачено")
                                                    .font(.system(size: 10.5, weight: .medium))
                                                    .foregroundStyle(DesignTokens.warning(isDark: isDark))
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 2)
                                                    .background(Capsule().fill(DesignTokens.warning(isDark: isDark).opacity(0.14)))
                                            }
                                        }
                                        HStack(spacing: 8) {
                                            Text(Formatters.shortDateString(entry.date, language: lang))
                                            if !entry.clientOrVenue.isEmpty {
                                                Text("• \(entry.clientOrVenue)")
                                            }
                                            if !entry.workingHours.isEmpty {
                                                Text("• \(entry.workingHours)")
                                            }
                                            if !entry.notes.isEmpty {
                                                Text("• \(entry.notes)")
                                                    .lineLimit(1)
                                            }
                                        }
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(Formatters.currencyString(entry.netIncome, currency: currency))
                                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(entry.isPaid ? DesignTokens.primaryText(isDark: isDark) : DesignTokens.warning(isDark: isDark))
                                        if entry.tipsOrBonus > 0 || entry.expenses > 0 {
                                            Text("+\(Formatters.editableNumberString(entry.tipsOrBonus)) / -\(Formatters.editableNumberString(entry.expenses))")
                                                .font(.system(size: 10.5))
                                                .monospacedDigit()
                                                .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                                        }
                                    }

                                    Button {
                                        editingEntry = entry
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 12))
                                            .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                                            .frame(width: 28, height: 28)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Редактировать запись \(entry.title)")

                                    Button {
                                        entryPendingDelete = entry
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 12))
                                            .foregroundStyle(DesignTokens.negative(isDark: isDark))
                                            .frame(width: 28, height: 28)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Удалить запись \(entry.title)")
                                }
                                .padding(.vertical, 6)
                                Divider().overlay(Color.primary.opacity(0.06))
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $isShowingAddSheet) {
            CustomIncomeEntryFormSheet(streamID: stream.id, entry: nil)
        }
        .sheet(item: $editingEntry) { entry in
            CustomIncomeEntryFormSheet(streamID: stream.id, entry: entry)
        }
        .alert("Удалить запись?", isPresented: Binding(
            get: { entryPendingDelete != nil },
            set: { if !$0 { entryPendingDelete = nil } }
        )) {
            Button("Отмена", role: .cancel) { entryPendingDelete = nil }
            Button("Удалить", role: .destructive) {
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
                Text("Запись «\(e.title)» будет удалена без возможности восстановления.")
            }
        }
        .alert("Ошибка сохранения", isPresented: Binding(
            get: { saveErrorMessage != nil },
            set: { if !$0 { saveErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "")
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: stream.icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(isDark ? DesignTokens.primaryText(isDark: true) : Color.white)
                    Text(stream.name)
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .foregroundStyle(isDark ? DesignTokens.primaryText(isDark: true) : Color.white)
                }
                Text("Пользовательский источник дохода")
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
                    Text("Добавить запись")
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
}

// MARK: - CustomIncomeEntryFormSheet

struct CustomIncomeEntryFormSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue

    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    let streamID: UUID
    let entry: CustomIncomeEntry?

    @State private var title: String = ""
    @State private var clientOrVenue: String = ""
    @State private var date: Date = .now
    @State private var amountText: String = ""
    @State private var tipsText: String = "0"
    @State private var expensesText: String = "0"
    @State private var workingHours: String = ""
    @State private var isPaid: Bool = true
    @State private var notes: String = ""
    @State private var saveErrorMessage: String? = nil

    private var parsedAmount: Double { Formatters.parseNonNegativeDouble(amountText) ?? 0 }
    private var parsedTips: Double { Formatters.parseNonNegativeDouble(tipsText) ?? 0 }
    private var parsedExpenses: Double { Formatters.parseNonNegativeDouble(expensesText) ?? 0 }
    private var netTotal: Double { parsedAmount + parsedTips - parsedExpenses }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(entry == nil ? "Новая запись" : "Редактировать запись")
                .font(.system(size: 18, weight: .semibold, design: .rounded))

            Form {
                TextField("Название", text: $title)
                TextField("Клиент / Локация", text: $clientOrVenue)
                DatePicker("Дата", selection: $date, displayedComponents: .date)
                TextField("\(L10n.t(ru: "Основная сумма", uk: "Основна сума", en: "Base amount", lang: lang)) (\(currency.symbol))", text: $amountText)
                TextField("\(L10n.t(ru: "Чаевые / Бонус", uk: "Чайові / Бонус", en: "Tips / Bonus", lang: lang)) (\(currency.symbol))", text: $tipsText)
                TextField("\(L10n.t(ru: "Расходы", uk: "Витрати", en: "Expenses", lang: lang)) (\(currency.symbol))", text: $expensesText)
                TextField("Время / Часы (необязательно)", text: $workingHours)
                Toggle("Оплачено", isOn: $isPaid)
                TextField("Заметки", text: $notes)
            }
            .formStyle(.grouped)

            if let saveErrorMessage {
                Text("Ошибка сохранения: \(saveErrorMessage)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.red)
            }

            HStack {
                Text("Чистый доход: \(Formatters.currencyString(netTotal, currency: currency))")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Spacer()
                Button("Отмена") { dismiss() }
                Button(entry == nil ? "Добавить" : "Сохранить") {
                    save()
                }
                .buttonStyle(.borderedProminent)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440, height: 480)
        .onAppear {
            if let e = entry {
                title = e.title
                clientOrVenue = e.clientOrVenue
                date = e.date
                amountText = Formatters.editableNumberString(e.amount)
                tipsText = Formatters.editableNumberString(e.tipsOrBonus)
                expensesText = Formatters.editableNumberString(e.expenses)
                workingHours = e.workingHours
                isPaid = e.isPaid
                notes = e.notes
            }
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        guard let validAmount = Formatters.parseNonNegativeDouble(amountText),
              let validTips = Formatters.parseNonNegativeDouble(tipsText),
              let validExpenses = Formatters.parseNonNegativeDouble(expensesText) else {
            saveErrorMessage = L10n.t(
                ru: "Проверьте числовые поля: суммы должны быть корректными неотрицательными числами в пределах лимита.",
                uk: "Перевірте числові поля: суми мають бути коректними невід'ємними числами в межах ліміту.",
                en: "Check numeric fields: amounts must be valid non-negative numbers within limits.",
                lang: lang
            )
            return
        }
        saveErrorMessage = nil

        if let e = entry {
            e.title = trimmed
            e.clientOrVenue = clientOrVenue.trimmingCharacters(in: .whitespacesAndNewlines)
            e.date = date
            e.amount = validAmount
            e.tipsOrBonus = validTips
            e.expenses = validExpenses
            e.workingHours = workingHours.trimmingCharacters(in: .whitespacesAndNewlines)
            e.isPaid = isPaid
            e.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            let newEntry = CustomIncomeEntry(
                streamID: streamID,
                date: date,
                title: trimmed,
                clientOrVenue: clientOrVenue.trimmingCharacters(in: .whitespacesAndNewlines),
                amount: validAmount,
                tipsOrBonus: validTips,
                expenses: validExpenses,
                workingHours: workingHours.trimmingCharacters(in: .whitespacesAndNewlines),
                isPaid: isPaid,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)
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

// MARK: - AddIncomeStreamSheet

struct AddIncomeStreamSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let existingStreams: [IncomeStream]
    var onCreated: ((IncomeStream) -> Void)? = nil

    @State private var selectedTemplate: IncomeStreamTemplate = .custom
    @State private var name: String = ""
    @State private var selectedIcon: String = "briefcase.fill"
    @State private var saveErrorMessage: String? = nil

    private let iconOptions = [
        "briefcase.fill",
        "laptopcomputer",
        "fork.knife",
        "music.note.house.fill",
        "wrench.and.screwdriver.fill",
        "car.fill",
        "camera.fill",
        "paintbrush.fill",
        "dollarsign.circle.fill",
        "chart.line.uptrend.xyaxis",
        "graduationcap.fill",
        "cart.fill"
    ]

    private func isTemplateAlreadyAdded(_ template: IncomeStreamTemplate) -> Bool {
        guard template != .custom else { return false }
        return existingStreams.contains { $0.template == template }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Новый источник дохода")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                Text("Resale всегда встроен, а остальные направления добавляются по желанию")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.primary.opacity(0.55))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Тип раздела")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.primary.opacity(0.70))

                ForEach(IncomeStreamTemplate.allCases) { tpl in
                    let alreadyAdded = isTemplateAlreadyAdded(tpl)
                    Button {
                        guard !alreadyAdded else { return }
                        selectedTemplate = tpl
                        selectedIcon = tpl.defaultIcon
                        if name.isEmpty || IncomeStreamTemplate.allCases.map(\.defaultName).contains(name) {
                            name = tpl.defaultName
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: tpl.defaultIcon)
                                .font(.system(size: 14))
                                .frame(width: 24)
                                .foregroundStyle(selectedTemplate == tpl ? DesignTokens.accent : Color.primary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tpl.displayName)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(Color.primary)
                                Text(alreadyAdded ? "Уже добавлен в меню" : tpl.descriptionText)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Color.primary.opacity(0.55))
                            }
                            Spacer()
                            if selectedTemplate == tpl {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(DesignTokens.accent)
                            }
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(selectedTemplate == tpl ? DesignTokens.accent.opacity(0.10) : Color.primary.opacity(0.04))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(selectedTemplate == tpl ? DesignTokens.accent.opacity(0.40) : Color.primary.opacity(0.08), lineWidth: 1)
                        )
                        .opacity(alreadyAdded ? 0.45 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .disabled(alreadyAdded)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Название")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.primary.opacity(0.70))
                TextField("Например: Фриланс, Официант, Курьер…", text: $name)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Иконка")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.primary.opacity(0.70))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 8) {
                    ForEach(iconOptions, id: \.self) { sym in
                        Button {
                            selectedIcon = sym
                        } label: {
                            Image(systemName: sym)
                                .font(.system(size: 14))
                                .frame(width: 36, height: 32)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(selectedIcon == sym ? DesignTokens.accent.opacity(0.16) : Color.primary.opacity(0.05))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(selectedIcon == sym ? DesignTokens.accent : Color.clear, lineWidth: 1.2)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Выбрать иконку \(sym)")
                    }
                }
            }

            if let saveErrorMessage {
                Text("Ошибка сохранения: \(saveErrorMessage)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.red)
            }

            Spacer()

            HStack {
                Spacer()
                Button("Отмена") { dismiss() }
                Button("Добавить") {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let nextOrder = (existingStreams.map(\.sortOrder).max() ?? -1) + 1
                    let stream = IncomeStream(
                        name: trimmed,
                        icon: selectedIcon,
                        template: selectedTemplate,
                        sortOrder: nextOrder
                    )
                    modelContext.insert(stream)
                    do {
                        try modelContext.save()
                        onCreated?(stream)
                        dismiss()
                    } catch {
                        modelContext.rollback()
                        saveErrorMessage = error.localizedDescription
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 460, height: 540)
    }
}
