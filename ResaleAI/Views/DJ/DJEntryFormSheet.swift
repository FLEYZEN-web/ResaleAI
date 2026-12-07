//
//  DJEntryFormSheet.swift
//  ResaleAI
//
//  Modal form for creating / editing a DJ gig or session.
//

import SwiftUI
import SwiftData

struct DJEntryFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue

    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    var entryToEdit: DJEntry?

    @State private var title: String = ""
    @State private var venueOrPlatform: String = ""
    @State private var type: DJEntryType = .gig
    @State private var status: DJStatus = .planned
    @State private var feeString: String = ""
    @State private var tipsString: String = ""
    @State private var expensesString: String = ""
    @State private var date: Date = .now
    @State private var durationMinutes: Int = 120
    @State private var bpmRange: String = "126-128"
    @State private var genre: String = "House / Club"
    @State private var notes: String = ""
    @State private var errorMessage: String?

    private var fee: Double { Formatters.parseNonNegativeDouble(feeString) ?? 0 }
    private var tips: Double { Formatters.parseNonNegativeDouble(tipsString) ?? 0 }
    private var expenses: Double { Formatters.parseNonNegativeDouble(expensesString) ?? 0 }
    private var netIncome: Double { fee + tips - expenses }

    var body: some View {
        NavigationStack {
            Form {
                Section("Основная информация") {
                    TextField("Название события / сета", text: $title)
                    TextField("Клуб / Площадка / Локация", text: $venueOrPlatform)
                    Picker("Тип записи", selection: $type) {
                        ForEach(DJEntryType.allCases) { t in
                            Label(t.rawValue, systemImage: t.symbol).tag(t)
                        }
                    }
                    Picker("Статус", selection: $status) {
                        ForEach(DJStatus.allCases) { s in
                            Label(s.rawValue, systemImage: s.symbol).tag(s)
                        }
                    }
                }

                Section("Музыка и сет") {
                    TextField("Жанр (напр. EDM / House / Hip-Hop)", text: $genre)
                    TextField("BPM (напр. 124-128)", text: $bpmRange)
                    Stepper("Длительность: \(durationMinutes) мин (\(durationMinutes / 60) ч \(durationMinutes % 60) мин)", value: $durationMinutes, in: 15...720, step: 15)
                    DatePicker("Дата и время", selection: $date)
                }

                Section("\(L10n.t(ru: "Финансы", uk: "Фінанси", en: "Finances", lang: lang)) (\(currency.symbol))") {
                    TextField("\(L10n.t(ru: "Гонорар / Доход", uk: "Гонорар / Дохід", en: "Fee / Income", lang: lang)) (\(currency.symbol))", text: $feeString)
                    TextField("\(L10n.t(ru: "Чаевые", uk: "Чайові", en: "Tips", lang: lang)) (\(currency.symbol))", text: $tipsString)
                    TextField("\(L10n.t(ru: "Расходы на сет / дорогу", uk: "Витрати на сет / дорогу", en: "Expenses", lang: lang)) (\(currency.symbol))", text: $expensesString)

                    HStack {
                        Text("Чистая прибыль сета:")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(Formatters.currencyString(netIncome, currency: currency))
                            .font(.system(.body, design: .rounded).weight(.bold))
                            .foregroundStyle(netIncome >= 0 ? .green : .red)
                    }
                }

                Section("Заметки и треклист") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 80)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(entryToEdit == nil ? "Новый DJ-сет / Ивент" : "Редактировать запись")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        save()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let entry = entryToEdit {
                    title = entry.title
                    venueOrPlatform = entry.venueOrPlatform
                    type = entry.type
                    status = entry.status
                    feeString = Formatters.editableNumberString(entry.fee)
                    tipsString = Formatters.editableNumberString(entry.tips)
                    expensesString = Formatters.editableNumberString(entry.expenses)
                    date = entry.date
                    durationMinutes = entry.durationMinutes
                    bpmRange = entry.bpmRange
                    genre = entry.genre
                    notes = entry.notes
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
        .frame(minWidth: 540, minHeight: 600)
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        guard let parsedFee = Formatters.parseNonNegativeDouble(feeString),
              let parsedTips = Formatters.parseNonNegativeDouble(tipsString),
              let parsedExpenses = Formatters.parseNonNegativeDouble(expensesString) else {
            errorMessage = "Проверьте суммы гонорара, чаевых и расходов: они должны быть корректными неотрицательными числами."
            return
        }

        let trimmedVenue = venueOrPlatform.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBPM = bpmRange.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedGenre = genre.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        if let entry = entryToEdit {
            entry.title = trimmedTitle
            entry.venueOrPlatform = trimmedVenue
            entry.type = type
            entry.status = status
            entry.fee = parsedFee
            entry.tips = parsedTips
            entry.expenses = parsedExpenses
            entry.date = date
            entry.durationMinutes = durationMinutes
            entry.bpmRange = trimmedBPM
            entry.genre = trimmedGenre
            entry.notes = trimmedNotes
        } else {
            let newEntry = DJEntry(
                title: trimmedTitle,
                venueOrPlatform: trimmedVenue,
                type: type,
                status: status,
                fee: parsedFee,
                tips: parsedTips,
                expenses: parsedExpenses,
                date: date,
                durationMinutes: durationMinutes,
                bpmRange: trimmedBPM,
                genre: trimmedGenre,
                notes: trimmedNotes
            )
            modelContext.insert(newEntry)
        }

        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = "Не удалось сохранить запись DJ: \(error.localizedDescription)"
        }
    }
}
