//
//  DealsTableView.swift
//  ResaleAI
//
//  Реестр сделок — searchable, filterable, sortable glass table.
//

import SwiftUI
import SwiftData

private enum StatusFilter: String, CaseIterable, Identifiable {
    case all = "Все"
    case inStock = "В наличии"
    case sold = "Продано"
    case reserved = "Забронировано"
    case returned = "Возврат"

    var id: String { rawValue }

    var dealStatus: DealStatus? {
        switch self {
        case .all: return nil
        case .inStock: return .inStock
        case .sold: return .sold
        case .reserved: return .reserved
        case .returned: return .returned
        }
    }
}

private enum PlatformFilter: String, CaseIterable, Identifiable {
    case all = "Все площадки"
    case olx = "OLX"
    case telegram = "Telegram"
    case meeting = "Личная встреча"
    case other = "Другое"

    var id: String { rawValue }

    var salePlatform: SalePlatform? {
        switch self {
        case .all: return nil
        case .olx: return .olx
        case .telegram: return .telegram
        case .meeting: return .meeting
        case .other: return .other
        }
    }
}

private enum SortOption: String, CaseIterable, Identifiable {
    case dateDesc = "Дата (новые)"
    case dateAsc = "Дата (старые)"
    case buyPriceDesc = "Цена закупки ↓"
    case buyPriceAsc = "Цена закупки ↑"
    case profitDesc = "Прибыль ↓"
    case profitAsc = "Прибыль ↑"

    var id: String { rawValue }
}

struct DealsTableView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue
    @Query private var allDeals: [Deal]

    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    @State private var searchText = ""
    @State private var statusFilter: StatusFilter = .all
    @State private var platformFilter: PlatformFilter = .all
    @State private var sortOption: SortOption = .dateDesc

    @State private var isPresentingNewDeal = false
    @State private var editingDeal: Deal?
    @State private var dealPendingSaleConfirmation: Deal?
    @State private var quickSalePriceText = ""
    @State private var dealPendingDeletion: Deal?
    @State private var errorMessage: String?
    @State private var selection = Set<Deal.ID>()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            controls
            table
        }
        .padding(28)
        .background(AmbientBackground())
        .sheet(isPresented: $isPresentingNewDeal) {
            DealFormSheet(deal: nil)
        }
        .sheet(item: $editingDeal) { deal in
            DealFormSheet(deal: deal)
        }
        .alert("Отметить как продано", isPresented: Binding(
            get: { dealPendingSaleConfirmation != nil },
            set: { if !$0 { dealPendingSaleConfirmation = nil } }
        )) {
            TextField("\(L10n.t(ru: "Цена продажи", uk: "Ціна продажу", en: "Sale price", lang: lang)), \(currency.symbol)", text: $quickSalePriceText)
            Button("Отмена", role: .cancel) {
                dealPendingSaleConfirmation = nil
            }
            Button("Подтвердить") {
                confirmQuickSale()
            }
        } message: {
            Text("Укажите итоговую цену продажи для «\(dealPendingSaleConfirmation?.title ?? "")»")
        }
        .alert("Удалить сделку?", isPresented: Binding(
            get: { dealPendingDeletion != nil },
            set: { if !$0 { dealPendingDeletion = nil } }
        )) {
            Button("Отмена", role: .cancel) {
                dealPendingDeletion = nil
            }
            Button("Удалить", role: .destructive) {
                if let deal = dealPendingDeletion {
                    delete(deal)
                    dealPendingDeletion = nil
                }
            }
        } message: {
            Text("Сделка «\(dealPendingDeletion?.title ?? "")» будет удалена без возможности восстановления.")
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

    // MARK: - Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t(ru: "Реестр сделок", uk: "Реєстр угод", en: "Deals Registry", lang: lang))
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                Text("\(filteredDeals.count) из \(allDeals.count) сделок")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                isPresentingNewDeal = true
            } label: {
                Label(L10n.t(ru: "Новая сделка", uk: "Нова угода", en: "New Deal", lang: lang), systemImage: "plus")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
            }
            .buttonStyle(.plain)
            .background(
                Capsule().fill(Color.green.opacity(0.85))
            )
            .foregroundStyle(.black)
        }
    }

    // MARK: - Controls (search + filters + sort)

    private var controls: some View {
        GlassCard(padding: 14) {
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Поиск по названию, заметкам, серийнику или IMEI", text: $searchText)
                        .textFieldStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.06)))
                .frame(maxWidth: .infinity)

                Picker("", selection: $statusFilter) {
                    ForEach(StatusFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .labelsHidden()
                .frame(width: 150)

                Picker("", selection: $platformFilter) {
                    ForEach(PlatformFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .labelsHidden()
                .frame(width: 150)

                Picker("", selection: $sortOption) {
                    ForEach(SortOption.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .labelsHidden()
                .frame(width: 170)
            }
        }
    }

    // MARK: - Table

    private var table: some View {
        GlassCard(padding: 0) {
            Table(filteredDeals, selection: $selection) {
                TableColumn("Товар") { deal in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(deal.title)
                            .font(.system(size: 12.5, weight: .medium))
                            .lineLimit(1)
                        HStack(spacing: 6) {
                            if !deal.batteryHealth.isEmpty {
                                let cleanBattery = deal.batteryHealth.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "%"))
                                Text("\(L10n.t(ru: "АКБ", uk: "АКБ", en: "Bat", lang: lang)): \(cleanBattery)%")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.green)
                            }
                            if !deal.condition.isEmpty {
                                Text(deal.condition)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .contextMenu { contextMenu(for: deal) }
                }
                .width(min: 190, ideal: 225)

                TableColumn("Статус") { deal in
                    Button {
                        if deal.status != .sold {
                            dealPendingSaleConfirmation = deal
                            quickSalePriceText = ""
                        }
                    } label: {
                        StatusBadge(status: deal.status)
                    }
                    .buttonStyle(.plain)
                    .help(deal.status == .sold ? "Продано" : "Нажмите чтобы отметить как продано")
                    .contextMenu { contextMenu(for: deal) }
                }
                .width(min: 115, ideal: 130)

                TableColumn("Категория") { deal in
                    Text(deal.category)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .contextMenu { contextMenu(for: deal) }
                }
                .width(min: 95, ideal: 110)

                TableColumn("Закупка") { deal in
                    Text(Formatters.currencyString(deal.buyPrice, currency: currency))
                        .font(.system(size: 12, design: .rounded))
                        .contextMenu { contextMenu(for: deal) }
                }
                .width(min: 85, ideal: 95)

                TableColumn("Продажа") { deal in
                    Text(deal.isSold ? Formatters.currencyString(deal.sellPrice, currency: currency) : "—")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundStyle(deal.isSold ? .primary : .secondary)
                        .contextMenu { contextMenu(for: deal) }
                }
                .width(min: 85, ideal: 95)

                TableColumn("Себестоимость") { deal in
                    Text(Formatters.currencyString(deal.totalCost, currency: currency))
                        .font(.system(size: 12, design: .rounded))
                        .foregroundStyle(.secondary)
                        .contextMenu { contextMenu(for: deal) }
                }
                .width(min: 95, ideal: 110)

                TableColumn("Чистый профит") { deal in
                    Text(deal.isSold ? Formatters.signedCurrencyString(deal.netProfit, currency: currency) : "—")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(deal.isSold ? (deal.netProfit >= 0 ? Color.green : Color.red) : .secondary)
                        .contextMenu { contextMenu(for: deal) }
                }
                .width(min: 100, ideal: 115)

                TableColumn("ROI %") { deal in
                    Text(deal.isSold ? Formatters.percentString(deal.roi, fractionDigits: 0) : "—")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(deal.isSold ? (deal.roi >= 0 ? Color.green : Color.red) : .secondary)
                        .contextMenu { contextMenu(for: deal) }
                }
                .width(min: 65, ideal: 75)

                TableColumn("Дней на складе") { deal in
                    Text("\(deal.daysInStock)")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundStyle(.secondary)
                        .contextMenu { contextMenu(for: deal) }
                }
                .width(min: 90, ideal: 110)
            }
            .tableStyle(.inset)
            .scrollContentBackground(.hidden)
            .frame(minHeight: 420)
        }
    }

    // MARK: - Context menu actions

    @ViewBuilder
    private func contextMenu(for deal: Deal) -> some View {
        if deal.status != .sold {
            Button {
                dealPendingSaleConfirmation = deal
                quickSalePriceText = ""
            } label: {
                Label("Отметить как продано", systemImage: "checkmark.seal")
            }
        }
        Button {
            editingDeal = deal
        } label: {
            Label("Редактировать", systemImage: "pencil")
        }
        Button {
            duplicate(deal)
        } label: {
            Label("Дублировать", systemImage: "plus.square.on.square")
        }
        Divider()
        Button(role: .destructive) {
            dealPendingDeletion = deal
        } label: {
            Label("Удалить", systemImage: "trash")
        }
    }

    private func confirmQuickSale() {
        guard let deal = dealPendingSaleConfirmation else { return }
        guard let price = Formatters.parseNonNegativeDouble(quickSalePriceText, allowEmpty: false) else {
            errorMessage = "Укажите корректную неотрицательную цену продажи."
            dealPendingSaleConfirmation = nil
            quickSalePriceText = ""
            return
        }
        deal.sellPrice = price
        deal.status = .sold
        if deal.sellDate == nil {
            deal.sellDate = .now
        }
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            errorMessage = "Не удалось сохранить продажу: \(error.localizedDescription)"
        }
        dealPendingSaleConfirmation = nil
        quickSalePriceText = ""
    }

    private func duplicate(_ deal: Deal) {
        let copy = Deal(
            title: deal.title + " (копия)",
            category: deal.category,
            buyPrice: deal.buyPrice,
            sellPrice: 0,
            deliveryCost: deal.deliveryCost,
            repairCost: deal.repairCost,
            status: .inStock,
            platform: deal.platform,
            buyDate: .now,
            sellDate: nil,
            serialNumber: "",
            batteryHealth: deal.batteryHealth,
            condition: deal.condition,
            notes: deal.notes
        )
        modelContext.insert(copy)
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            errorMessage = "Не удалось дублировать сделку: \(error.localizedDescription)"
        }
    }

    private func delete(_ deal: Deal) {
        modelContext.delete(deal)
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            errorMessage = "Не удалось удалить сделку: \(error.localizedDescription)"
        }
    }

    // MARK: - Filtering + sorting

    private var filteredDeals: [Deal] {
        var result = allDeals

        if let status = statusFilter.dealStatus {
            result = result.filter { $0.status == status }
        }
        if let platform = platformFilter.salePlatform {
            result = result.filter { $0.platform == platform }
        }
        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            let query = searchText.lowercased()
            result = result.filter { deal in
                deal.title.lowercased().contains(query)
                || deal.notes.lowercased().contains(query)
                || deal.serialNumber.lowercased().contains(query)
            }
        }

        switch sortOption {
        case .dateDesc:
            result.sort { $0.buyDate > $1.buyDate }
        case .dateAsc:
            result.sort { $0.buyDate < $1.buyDate }
        case .buyPriceDesc:
            result.sort { $0.buyPrice > $1.buyPrice }
        case .buyPriceAsc:
            result.sort { $0.buyPrice < $1.buyPrice }
        case .profitDesc:
            result.sort { $0.netProfit > $1.netProfit }
        case .profitAsc:
            result.sort { $0.netProfit < $1.netProfit }
        }

        return result
    }
}

#Preview {
    DealsTableView()
        .modelContainer(MockData.previewContainer)
        .frame(width: 1200, height: 800)
}
