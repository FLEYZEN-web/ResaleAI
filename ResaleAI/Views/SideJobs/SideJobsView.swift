//
//  SideJobsView.swift
//  ResaleAI
//
//  Monochrome View for freelance & gig jobs (Монтаж, Демонтаж, Лабы).
//

import SwiftUI
import SwiftData

struct SideJobsView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue
    @Query(sort: \SideJobEntry.date, order: .reverse) private var jobs: [SideJobEntry]

    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    @State private var showingAddSheet = false
    @State private var editingJob: SideJobEntry?
    @State private var jobPendingDeletion: SideJobEntry?
    @State private var errorMessage: String?

    private var totalEarned: Double {
        jobs.filter { $0.isPaid }.reduce(0) { $0 + $1.pay }
    }

    private var pendingPaymentTotal: Double {
        jobs.filter { !$0.isPaid }.reduce(0) { $0 + $1.pay }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerView

                // Summary
                HStack(spacing: 14) {
                    MetricCard(
                        title: "Доп. заработок",
                        value: Formatters.currencyString(totalEarned, currency: currency),
                        symbol: "wrench.and.screwdriver",
                        subtext: pendingPaymentTotal > 0 ? "Ожидает: \(Formatters.currencyString(pendingPaymentTotal, currency: currency))" : "Оплаченные задачи"
                    )
                    MetricCard(
                        title: "Всего задач",
                        value: "\(jobs.count)",
                        symbol: "checkmark.circle",
                        subtext: "Выполненных подработок"
                    )
                    MetricCard(
                        title: "Средний чек",
                        value: jobs.filter { $0.isPaid }.isEmpty ? Formatters.currencyString(0, currency: currency) : Formatters.currencyString(totalEarned / Double(jobs.filter { $0.isPaid }.count), currency: currency),
                        symbol: "chart.line.uptrend.xyaxis",
                        subtext: "За оплаченную задачу"
                    )
                }

                // Actions
                HStack {
                    Spacer()
                    Button {
                        showingAddSheet = true
                    } label: {
                        Label("Добавить подработку", systemImage: "plus")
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
                if jobs.isEmpty {
                    emptyPlaceholder
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(jobs) { job in
                            jobRow(job)
                        }
                    }
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $showingAddSheet) {
            SideJobFormSheet()
        }
        .sheet(item: $editingJob) { job in
            SideJobFormSheet(jobToEdit: job)
        }
        .alert("Удалить подработку?", isPresented: Binding(
            get: { jobPendingDeletion != nil },
            set: { if !$0 { jobPendingDeletion = nil } }
        )) {
            Button("Отмена", role: .cancel) { jobPendingDeletion = nil }
            Button("Удалить", role: .destructive) {
                if let job = jobPendingDeletion {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        modelContext.delete(job)
                        do {
                            try modelContext.save()
                        } catch {
                            modelContext.rollback()
                            errorMessage = "Не удалось удалить запись: \(error.localizedDescription)"
                        }
                    }
                    jobPendingDeletion = nil
                }
            }
        } message: {
            Text("Запись «\(jobPendingDeletion?.title ?? "")» будет удалена без возможности восстановления.")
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
                Text("Доп. заработок")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("Монтаж, демонтаж, технические задания и учебные работы")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.primary.opacity(0.45))
            }
            Spacer()
        }
    }

    private func jobRow(_ job: SideJobEntry) -> some View {
        GlassCard(cornerRadius: 14, padding: 14) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: 40, height: 40)
                    Image(systemName: "wrench.adjustable")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary.opacity(0.9))
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(job.title)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                job.isPaid.toggle()
                                do {
                                    try modelContext.save()
                                } catch {
                                    modelContext.rollback()
                                    errorMessage = "Не удалось сохранить статус оплаты: \(error.localizedDescription)"
                                }
                            }
                        } label: {
                            GlassBadge(
                                job.isPaid ? "Оплачено" : "Ожидает оплаты",
                                symbol: job.isPaid ? "checkmark.seal.fill" : "clock.fill",
                                color: job.isPaid ? Color(red: 0.30, green: 0.85, blue: 0.55) : Color(red: 0.98, green: 0.72, blue: 0.30),
                                tinted: true
                            )
                        }
                        .buttonStyle(.plain)
                        .help(job.isPaid ? "Нажмите чтобы отметить как неоплачено" : "Нажмите чтобы отметить как оплачено")
                        Text("• \(Formatters.shortDateString(job.date, language: lang))")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.primary.opacity(0.45))
                    }

                    if !job.workingHours.isEmpty {
                        Text("Время: \(job.workingHours)")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.primary.opacity(0.55))
                    }

                    if !job.notes.isEmpty {
                        Text(job.notes)
                            .font(.system(size: 11))
                            .foregroundStyle(Color.primary.opacity(0.45))
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    Text(Formatters.currencyString(job.pay, currency: currency))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    HStack(spacing: 6) {
                        Button {
                            editingJob = job
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.primary.opacity(0.6))
                                .padding(6)
                                .background(Color.primary.opacity(0.06), in: Circle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            jobPendingDeletion = job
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
                Image(systemName: "wrench")
                    .font(.system(size: 36))
                    .foregroundStyle(Color.primary.opacity(0.3))
                Text("Нет записей подработок")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("Фиксируйте монтажи, демонтажи и разовые заказы.")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.primary.opacity(0.45))
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct SideJobFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue

    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    var jobToEdit: SideJobEntry?

    @State private var title: String = ""
    @State private var date: Date = .now
    @State private var workingHours: String = ""
    @State private var payString: String = ""
    @State private var notes: String = ""
    @State private var errorMessage: String?

    private var pay: Double { Formatters.parseNonNegativeDouble(payString) ?? 0 }

    var body: some View {
        NavigationStack {
            Form {
                Section("Задание") {
                    TextField("Название (напр. Монтаж, Демонтаж)", text: $title)
                    DatePicker("Дата", selection: $date, displayedComponents: .date)
                    TextField("Время работы (напр. 14:00 - 16:00)", text: $workingHours)
                }

                Section("\(L10n.t(ru: "Оплата", uk: "Оплата", en: "Payment", lang: lang)) (\(currency.symbol))") {
                    TextField("\(L10n.t(ru: "Сумма оплаты", uk: "Сума оплати", en: "Amount", lang: lang)) (\(currency.symbol))", text: $payString)
                }

                Section("Заметки") {
                    TextField("Заметки / Описание", text: $notes)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(jobToEdit == nil ? "Новая подработка" : "Редактировать")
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
                if let j = jobToEdit {
                    title = j.title
                    date = j.date
                    workingHours = j.workingHours
                    payString = Formatters.editableNumberString(j.pay)
                    notes = j.notes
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
        .frame(minWidth: 480, minHeight: 420)
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        guard let parsedPay = Formatters.parseNonNegativeDouble(payString) else {
            errorMessage = "Сумма оплаты должна быть корректным неотрицательным числом."
            return
        }

        let trimmedHours = workingHours.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        if let j = jobToEdit {
            j.title = trimmedTitle
            j.date = date
            j.workingHours = trimmedHours
            j.pay = parsedPay
            j.notes = trimmedNotes
        } else {
            let entry = SideJobEntry(
                date: date,
                title: trimmedTitle,
                workingHours: trimmedHours,
                pay: parsedPay,
                notes: trimmedNotes
            )
            modelContext.insert(entry)
        }

        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = "Не удалось сохранить подработку: \(error.localizedDescription)"
        }
    }
}
