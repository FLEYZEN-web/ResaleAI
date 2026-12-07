//
//  DJView.swift
//  ResaleAI
//
//  Monochrome Minimalist DJ Dashboard & Performances log.
//

import SwiftUI
import SwiftData

struct DJView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue
    @Query(sort: \DJEntry.date, order: .reverse) private var entries: [DJEntry]

    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    @State private var showingAddSheet = false
    @State private var editingEntry: DJEntry?
    @State private var selectedFilter: DJEntryType?
    @State private var searchText = ""
    @State private var entryPendingDeletion: DJEntry?
    @State private var errorMessage: String?

    private var filteredEntries: [DJEntry] {
        entries.filter { entry in
            let matchesType = selectedFilter == nil || entry.type == selectedFilter
            let matchesSearch = searchText.isEmpty ||
                entry.title.localizedCaseInsensitiveContains(searchText) ||
                entry.venueOrPlatform.localizedCaseInsensitiveContains(searchText) ||
                entry.genre.localizedCaseInsensitiveContains(searchText)
            return matchesType && matchesSearch
        }
    }

    private var totalEarned: Double {
        entries.filter { $0.isCompleted }.reduce(0) { $0 + $1.netIncome }
    }

    private var totalTips: Double {
        entries.reduce(0) { $0 + $1.tips }
    }

    private var totalHours: Double {
        Double(entries.filter { $0.isCompleted }.reduce(0) { $0 + $1.durationMinutes }) / 60.0
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerView

                // Minimalist KPI Cards
                HStack(spacing: 14) {
                    MetricCard(
                        title: "Доход с сетов",
                        value: Formatters.currencyString(totalEarned, currency: currency),
                        symbol: "sparkles",
                        subtext: "Оплата + Чай"
                    )
                    MetricCard(
                        title: "Чаевые",
                        value: Formatters.currencyString(totalTips, currency: currency),
                        symbol: "banknote",
                        subtext: "Зафиксировано от гостей"
                    )
                    MetricCard(
                        title: "Отыграно времени",
                        value: String(format: "%.0f ч", totalHours),
                        symbol: "headphones",
                        subtext: "\(entries.count) сетов в графике"
                    )
                }

                // Controls
                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Color.primary.opacity(0.4))
                            .font(.system(size: 13))
                        TextField("Поиск по трекам, клубам, заметкам...", text: $searchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                    )

                    Picker("Тип", selection: $selectedFilter) {
                        Text("Все категории").tag(nil as DJEntryType?)
                        ForEach(DJEntryType.allCases) { t in
                            Text(t.rawValue).tag(t as DJEntryType?)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 170)

                    Spacer()

                    Button {
                        showingAddSheet = true
                    } label: {
                        Label("Добавить сет", systemImage: "plus")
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

                // Gigs List
                if filteredEntries.isEmpty {
                    emptyPlaceholder
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(filteredEntries) { entry in
                            djRow(entry)
                        }
                    }
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $showingAddSheet) {
            DJEntryFormSheet()
        }
        .sheet(item: $editingEntry) { entry in
            DJEntryFormSheet(entryToEdit: entry)
        }
        .alert("Удалить запись?", isPresented: Binding(
            get: { entryPendingDeletion != nil },
            set: { if !$0 { entryPendingDeletion = nil } }
        )) {
            Button("Отмена", role: .cancel) { entryPendingDeletion = nil }
            Button("Удалить", role: .destructive) {
                if let entry = entryPendingDeletion {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        modelContext.delete(entry)
                        do {
                            try modelContext.save()
                        } catch {
                            modelContext.rollback()
                            errorMessage = "Не удалось удалить запись: \(error.localizedDescription)"
                        }
                    }
                    entryPendingDeletion = nil
                }
            }
        } message: {
            Text("Запись «\(entryPendingDeletion?.title ?? "")» будет удалена без возможности восстановления.")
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
                Text("Event DJ")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("Календарь заказов, отработанные часы и оплата")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.primary.opacity(0.45))
            }
            Spacer()
        }
    }

    private func djRow(_ entry: DJEntry) -> some View {
        GlassCard(cornerRadius: 14, padding: 14) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: 40, height: 40)
                    Image(systemName: "music.note")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.primary.opacity(0.9))
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(entry.title)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                        GlassBadge(
                            entry.status.rawValue,
                            symbol: entry.status.symbol,
                            color: entry.status.color,
                            tinted: true
                        )
                        if !entry.venueOrPlatform.isEmpty {
                            Text("• \(entry.venueOrPlatform)")
                                .font(.system(size: 12))
                                .foregroundStyle(Color.primary.opacity(0.45))
                        }
                    }

                    HStack(spacing: 8) {
                        Text(Formatters.shortDateString(entry.date, language: lang))
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08), in: Capsule())

                        if !entry.workingHours.isEmpty {
                            Text(entry.workingHours)
                                .font(.system(size: 11))
                                .foregroundStyle(Color.primary.opacity(0.55))
                        }

                        Text("• \(entry.durationMinutes / 60) ч")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.primary.opacity(0.55))

                        if entry.tips > 0 {
                            Text("• Чай: +\(Formatters.currencyString(entry.tips, currency: currency))")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.primary)
                        }

                        if !entry.notes.isEmpty {
                            Text("• \(entry.notes)")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.primary.opacity(0.45))
                                .lineLimit(1)
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    Text(Formatters.currencyString(entry.netIncome, currency: currency))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    HStack(spacing: 6) {
                        Button {
                            editingEntry = entry
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 11))
                                .foregroundStyle(Color.primary.opacity(0.6))
                                .padding(6)
                                .background(Color.primary.opacity(0.06), in: Circle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            entryPendingDeletion = entry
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
                Image(systemName: "music.mic")
                    .font(.system(size: 36))
                    .foregroundStyle(Color.primary.opacity(0.3))
                Text("Нет записей в Event DJ")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("Добавляйте сеты и выступления.")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.primary.opacity(0.45))
            }
            .frame(maxWidth: .infinity)
        }
    }
}
