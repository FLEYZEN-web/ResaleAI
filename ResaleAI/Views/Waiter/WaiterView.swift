//
//  WaiterView.swift
//  ResaleAI
//
//  Monochrome View for Waiter shifts (Официант / Фицом).
//

import SwiftUI
import SwiftData

struct WaiterView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue
    @Query(sort: \WaiterEntry.date, order: .reverse) private var shifts: [WaiterEntry]

    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    @State private var showingAddSheet = false
    @State private var editingShift: WaiterEntry?
    @State private var selectedMonth: Int? = nil
    @State private var shiftPendingDeletion: WaiterEntry?
    @State private var errorMessage: String?

    private var filteredShifts: [WaiterEntry] {
        if let selectedMonth = selectedMonth {
            return shifts.filter {
                Calendar.current.component(.month, from: $0.date) == selectedMonth
            }
        }
        return shifts
    }

    private var totalEarnings: Double {
        filteredShifts.reduce(0) { $0 + $1.totalEarnings }
    }

    private var totalTips: Double {
        filteredShifts.reduce(0) { $0 + $1.tips }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerView

                // Summary
                HStack(spacing: 14) {
                    MetricCard(
                        title: "Общий заработок",
                        value: Formatters.currencyString(totalEarnings, currency: currency),
                        symbol: "tray.fill",
                        subtext: "Ставка + Чай + Премии"
                    )
                    MetricCard(
                        title: "Чаевые",
                        value: Formatters.currencyString(totalTips, currency: currency),
                        symbol: "banknote",
                        subtext: "Зафиксированный чай"
                    )
                    MetricCard(
                        title: "Смен отработано",
                        value: "\(filteredShifts.count)",
                        symbol: "calendar.badge.checkmark",
                        subtext: L10n.t(ru: "За выбранный период", uk: "За обраний період", en: "Selected period", lang: lang)
                    )
                }

                // Month Filter & Actions
                HStack(spacing: 12) {
                    Picker(L10n.t(ru: "Месяц", uk: "Місяць", en: "Month", lang: lang), selection: $selectedMonth) {
                        Text(L10n.t(ru: "Все месяцы", uk: "Усі місяці", en: "All months", lang: lang)).tag(nil as Int?)
                        ForEach(1...12, id: \.self) { month in
                            Text("\(lang.fullMonth(month)) (\(String(format: "%02d", month)))").tag(month as Int?)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 170)

                    Spacer()

                    Button {
                        showingAddSheet = true
                    } label: {
                        Label("Добавить смену", systemImage: "plus")
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Color.primary.opacity(0.12))
                            .foregroundStyle(.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.20), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }

                // List
                if filteredShifts.isEmpty {
                    emptyPlaceholder
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(filteredShifts) { shift in
                            shiftRow(shift)
                        }
                    }
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $showingAddSheet) {
            WaiterEntryFormSheet()
        }
        .sheet(item: $editingShift) { shift in
            WaiterEntryFormSheet(shiftToEdit: shift)
        }
        .alert("Удалить смену?", isPresented: Binding(
            get: { shiftPendingDeletion != nil },
            set: { if !$0 { shiftPendingDeletion = nil } }
        )) {
            Button("Отмена", role: .cancel) { shiftPendingDeletion = nil }
            Button("Удалить", role: .destructive) {
                if let shift = shiftPendingDeletion {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        modelContext.delete(shift)
                        do {
                            try modelContext.save()
                        } catch {
                            modelContext.rollback()
                            errorMessage = "Не удалось удалить смену: \(error.localizedDescription)"
                        }
                    }
                    shiftPendingDeletion = nil
                }
            }
        } message: {
            Text("Смена от \(shiftPendingDeletion.map { Formatters.shortDateString($0.date) } ?? "") будет удалена.")
        }
        .alert("Ошибка", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var headerView: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Официант (Фицом)")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("Учёт рабочих смен, чаевых и премий")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.primary.opacity(0.45))
            }
            Spacer()
        }
    }

    private func shiftRow(_ shift: WaiterEntry) -> some View {
        GlassCard(cornerRadius: 14, padding: 14) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: 40, height: 40)
                    Image(systemName: "fork.knife")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary.opacity(0.9))
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(Formatters.shortDateString(shift.date, language: lang))
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                        GlassBadge(
                            "Отработано",
                            symbol: "checkmark.circle.fill",
                            color: Color(red: 0.30, green: 0.85, blue: 0.55),
                            tinted: true
                        )
                        if !shift.venue.isEmpty {
                            Text("• \(shift.venue)")
                                .font(.system(size: 12))
                                .foregroundStyle(Color.primary.opacity(0.45))
                        }
                    }

                    HStack(spacing: 10) {
                        Text("Ставка: \(Formatters.currencyString(shift.shiftBasePay, currency: currency))")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.primary.opacity(0.55))

                        if shift.tips > 0 {
                            Text("Чай: +\(Formatters.currencyString(shift.tips, currency: currency))")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.primary)
                        }

                        if shift.bonus > 0 {
                            Text("Премия: +\(Formatters.currencyString(shift.bonus, currency: currency))")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color.primary.opacity(0.85))
                        }

                        if !shift.notes.isEmpty {
                            Text("• \(shift.notes)")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.primary.opacity(0.45))
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    Text(Formatters.currencyString(shift.totalEarnings, currency: currency))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    HStack(spacing: 6) {
                        Button {
                            editingShift = shift
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.primary.opacity(0.6))
                                .padding(6)
                                .background(Color.primary.opacity(0.06), in: Circle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            shiftPendingDeletion = shift
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.primary.opacity(0.45))
                                .padding(6)
                                .background(Color.primary.opacity(0.06), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var emptyPlaceholder: some View {
        GlassCard(cornerRadius: 14, padding: 32) {
            VStack(spacing: 10) {
                Image(systemName: "tray")
                    .font(.system(size: 36))
                    .foregroundStyle(Color.primary.opacity(0.3))
                Text("Нет записей смен")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("Добавляйте смены официанта, фиксируйте ставку и чай.")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.primary.opacity(0.45))
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct WaiterEntryFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue

    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    var shiftToEdit: WaiterEntry?

    @State private var date: Date = .now
    @State private var shiftBasePayString: String = "1100"
    @State private var tipsString: String = ""
    @State private var bonusString: String = ""
    @State private var totalReportedString: String = ""
    @State private var venue: String = "Ресторан"
    @State private var notes: String = ""
    @State private var errorMessage: String?

    private var base: Double { Formatters.parseNonNegativeDouble(shiftBasePayString) ?? 0 }
    private var tips: Double { Formatters.parseNonNegativeDouble(tipsString) ?? 0 }
    private var bonus: Double { Formatters.parseNonNegativeDouble(bonusString) ?? 0 }
    private var totalCalc: Double {
        if let rep = Formatters.parseNonNegativeDouble(totalReportedString), rep > 0 {
            return rep
        }
        return base + tips + bonus
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Смена") {
                    DatePicker("Дата смены", selection: $date, displayedComponents: .date)
                    TextField("Заведение / Банкет", text: $venue)
                }

                Section("\(L10n.t(ru: "Оплата и чаевые", uk: "Оплата та чайові", en: "Pay & Tips", lang: lang)) (\(currency.symbol))") {
                    TextField("\(L10n.t(ru: "Ставка за смену", uk: "Ставка за зміну", en: "Shift base pay", lang: lang)) (\(currency.symbol))", text: $shiftBasePayString)
                    TextField("\(L10n.t(ru: "Чаевые", uk: "Чайові", en: "Tips", lang: lang)) (\(currency.symbol))", text: $tipsString)
                    TextField("\(L10n.t(ru: "Премия", uk: "Премія", en: "Bonus", lang: lang)) (\(currency.symbol))", text: $bonusString)
                    TextField("Общий фиксированный итог (если отличается)", text: $totalReportedString)

                    HStack {
                        Text("Итоговый заработок:")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(Formatters.currencyString(totalCalc, currency: currency))
                            .font(.system(.body, design: .rounded).weight(.bold))
                            .foregroundStyle(.primary)
                    }
                }

                Section("Заметки") {
                    TextField("Заметки к смене", text: $notes)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(shiftToEdit == nil ? "Новая смена" : "Редактировать смену")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        save()
                    }
                }
            }
            .onAppear {
                if let s = shiftToEdit {
                    date = s.date
                    shiftBasePayString = Formatters.editableNumberString(s.shiftBasePay)
                    tipsString = Formatters.editableNumberString(s.tips)
                    bonusString = Formatters.editableNumberString(s.bonus)
                    if let rep = s.totalReported, rep > 0 {
                        totalReportedString = Formatters.editableNumberString(rep)
                    }
                    venue = s.venue
                    notes = s.notes
                }
            }
            .alert("Ошибка", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .frame(minWidth: 480, minHeight: 460)
    }

    private func save() {
        guard let parsedBase = Formatters.parseNonNegativeDouble(shiftBasePayString),
              let parsedTips = Formatters.parseNonNegativeDouble(tipsString),
              let parsedBonus = Formatters.parseNonNegativeDouble(bonusString),
              let parsedRep = Formatters.parseNonNegativeDouble(totalReportedString) else {
            errorMessage = "Проверьте числовые поля: суммы должны быть корректными неотрицательными числами."
            return
        }

        let normalizedRep: Double? = parsedRep > 0 ? parsedRep : nil
        let trimmedVenue = venue.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        if let s = shiftToEdit {
            s.date = date
            s.shiftBasePay = parsedBase
            s.tips = parsedTips
            s.bonus = parsedBonus
            s.totalReported = normalizedRep
            s.venue = trimmedVenue
            s.notes = trimmedNotes
        } else {
            let entry = WaiterEntry(
                date: date,
                shiftBasePay: parsedBase,
                tips: parsedTips,
                bonus: parsedBonus,
                totalReported: normalizedRep,
                venue: trimmedVenue,
                notes: trimmedNotes
            )
            modelContext.insert(entry)
        }

        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = "Не удалось сохранить смену: \(error.localizedDescription)"
        }
    }
}
