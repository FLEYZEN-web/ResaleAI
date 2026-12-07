//
//  DealFormSheet.swift
//  ResaleAI
//
//  Floating glass modal for creating or editing a Deal, with a live
//  cost / profit / ROI calculator that updates as the user types.
//

import SwiftUI
import SwiftData

struct DealFormSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue
    @AppStorage(AppPreferences.languageKey) private var languageRaw: String = AppLanguage.ru.rawValue

    private var currency: AppCurrency { AppCurrency(rawValue: currencyRaw) ?? .uah }
    private var lang: AppLanguage { AppLanguage(rawValue: languageRaw) ?? .ru }

    /// Pass nil to create a new deal, or an existing Deal to edit it.
    let deal: Deal?

    // MARK: - Form state

    @State private var title: String = ""
    @State private var category: DealCategory = .other
    @State private var platform: SalePlatform = .olx
    @State private var serialNumber: String = ""

    @State private var buyPriceText: String = ""
    @State private var deliveryCostText: String = ""
    @State private var repairCostText: String = ""
    @State private var sellPriceText: String = ""

    @State private var status: DealStatus = .inStock
    @State private var buyDate: Date = .now
    @State private var sellDate: Date = .now

    @State private var notes: String = ""
    @State private var validationError: String?

    private var isEditing: Bool { deal != nil }

    // MARK: - Live calculator values

    private var buyPrice: Double { Formatters.parseNonNegativeDouble(buyPriceText) ?? 0 }
    private var deliveryCost: Double { Formatters.parseNonNegativeDouble(deliveryCostText) ?? 0 }
    private var repairCost: Double { Formatters.parseNonNegativeDouble(repairCostText) ?? 0 }
    private var sellPrice: Double { Formatters.parseNonNegativeDouble(sellPriceText) ?? 0 }

    private var liveTotalCost: Double { buyPrice + repairCost + deliveryCost }
    private var liveNetProfit: Double { sellPrice - liveTotalCost }
    private var liveROI: Double { liveTotalCost > 0 ? (liveNetProfit / liveTotalCost) * 100 : 0 }

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                formHeader

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        mainInfoSection
                        financeSection
                        statusSection
                        notesSection
                    }
                    .padding(24)
                }
                .scrollContentBackground(.hidden)

                liveCalculator
                footerButtons
            }
        }
        .frame(width: 560, height: 680)
        .onAppear(perform: populateIfEditing)
        .alert("Ошибка ввода", isPresented: Binding(
            get: { validationError != nil },
            set: { if !$0 { validationError = nil } }
        )) {
            Button("OK", role: .cancel) { validationError = nil }
        } message: {
            Text(validationError ?? "")
        }
    }

    // MARK: - Header

    private var formHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(isEditing ? "Редактировать сделку" : "Новая сделка")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Text(isEditing ? "Обновите данные по товару" : "Добавьте закупленный товар в учёт")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(8)
                    .background(Circle().fill(Color.primary.opacity(0.08)))
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background(.ultraThinMaterial)
    }

    // MARK: - Sections

    private var mainInfoSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionTitle("Основное", symbol: "tag.fill")

                labeledField("Название товара") {
                    TextField("Напр. MacBook Air M2 16/256GB", text: $title)
                        .textFieldStyle(.plain)
                }

                HStack(spacing: 14) {
                    labeledField("Категория") {
                        Picker("", selection: $category) {
                            ForEach(DealCategory.allCases) { cat in
                                Label(cat.rawValue, systemImage: cat.symbol).tag(cat)
                            }
                        }
                        .labelsHidden()
                    }
                    labeledField("Площадка") {
                        Picker("", selection: $platform) {
                            ForEach(SalePlatform.allCases) { p in
                                Label(p.rawValue, systemImage: p.symbol).tag(p)
                            }
                        }
                        .labelsHidden()
                    }
                }

                labeledField("Серийник / IMEI / Артикул") {
                    TextField("Необязательно", text: $serialNumber)
                        .textFieldStyle(.plain)
                }
            }
        }
    }

    private var financeSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionTitle("Финансы", symbol: "banknote.fill")

                HStack(spacing: 14) {
                    labeledField("\(L10n.t(ru: "Цена закупки", uk: "Ціна закупівлі", en: "Buy price", lang: lang)), \(currency.symbol)") {
                        TextField("0", text: $buyPriceText)
                            .textFieldStyle(.plain)
                    }
                    labeledField("\(L10n.t(ru: "Доставка", uk: "Доставка", en: "Delivery", lang: lang)), \(currency.symbol)") {
                        TextField("0", text: $deliveryCostText)
                            .textFieldStyle(.plain)
                    }
                }
                HStack(spacing: 14) {
                    labeledField("\(L10n.t(ru: "Ремонт / запчасти", uk: "Ремонт / запчастини", en: "Repair / parts", lang: lang)), \(currency.symbol)") {
                        TextField("0", text: $repairCostText)
                            .textFieldStyle(.plain)
                    }
                    labeledField("Дата покупки") {
                        DatePicker("", selection: $buyDate, displayedComponents: .date)
                            .labelsHidden()
                    }
                }
            }
        }
    }

    private var statusSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                sectionTitle("Статус и продажа", symbol: "flag.fill")

                labeledField("Статус") {
                    Picker("", selection: $status) {
                        ForEach(DealStatus.allCases) { s in
                            Label(s.rawValue, systemImage: s.symbol).tag(s)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }

                if status == .sold {
                    HStack(spacing: 14) {
                        labeledField("\(L10n.t(ru: "Цена продажи", uk: "Ціна продажу", en: "Sale price", lang: lang)), \(currency.symbol)") {
                            TextField("0", text: $sellPriceText)
                                .textFieldStyle(.plain)
                        }
                        labeledField("Дата продажи") {
                            DatePicker("", selection: $sellDate, displayedComponents: .date)
                                .labelsHidden()
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(.easeInOut(duration: 0.22), value: status)
        }
    }

    private var notesSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Заметки", symbol: "note.text")
                TextEditor(text: $notes)
                    .scrollContentBackground(.hidden)
                    .frame(height: 70)
                    .font(.system(size: 12.5))
                    .overlay(alignment: .topLeading) {
                        if notes.isEmpty {
                            Text("Состояние, комплект, дефекты…")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary.opacity(0.6))
                                .padding(.top, 8)
                                .padding(.leading, 5)
                                .allowsHitTesting(false)
                        }
                    }
            }
        }
    }

    // MARK: - Live calculator

    private var liveCalculator: some View {
        HStack(spacing: 0) {
            calcColumn(title: "Себестоимость", value: Formatters.currencyString(liveTotalCost, currency: currency), color: .blue)
            Divider().frame(height: 34).overlay(Color.primary.opacity(0.1))
            calcColumn(title: "Профит", value: Formatters.signedCurrencyString(liveNetProfit, currency: currency), color: liveNetProfit >= 0 ? .green : .red)
            Divider().frame(height: 34).overlay(Color.primary.opacity(0.1))
            calcColumn(title: "ROI", value: Formatters.percentString(liveROI, fractionDigits: 1), color: liveROI >= 0 ? .green : .red)
        }
        .padding(.vertical, 14)
        .background(.ultraThinMaterial)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.primary.opacity(0.08)), alignment: .top)
    }

    private func calcColumn(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Footer

    private var footerButtons: some View {
        HStack(spacing: 12) {
            Button("Отмена") {
                dismiss()
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            Spacer()

            Button {
                save()
            } label: {
                Text(isEditing ? "Сохранить изменения" : "Добавить сделку")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .background(Capsule().fill(title.trimmingCharacters(in: .whitespaces).isEmpty ? Color.gray.opacity(0.4) : Color.green.opacity(0.85)))
            .foregroundStyle(.black)
            .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(20)
        .background(.ultraThinMaterial)
    }

    // MARK: - Helpers

    @ViewBuilder
    private func sectionTitle(_ text: String, symbol: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
        }
    }

    @ViewBuilder
    private func labeledField<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            content()
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.06)))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func populateIfEditing() {
        guard let deal else { return }
        title = deal.title
        category = DealCategory(rawValue: deal.category) ?? .other
        platform = deal.platform
        serialNumber = deal.serialNumber
        buyPriceText = Formatters.editableNumberString(deal.buyPrice)
        deliveryCostText = Formatters.editableNumberString(deal.deliveryCost)
        repairCostText = Formatters.editableNumberString(deal.repairCost)
        sellPriceText = Formatters.editableNumberString(deal.sellPrice)
        status = deal.status
        buyDate = deal.buyDate
        sellDate = deal.sellDate ?? .now
        notes = deal.notes
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        guard let parsedBuy = Formatters.parseNonNegativeDouble(buyPriceText),
              let parsedDelivery = Formatters.parseNonNegativeDouble(deliveryCostText),
              let parsedRepair = Formatters.parseNonNegativeDouble(repairCostText),
              let parsedSell = Formatters.parseNonNegativeDouble(sellPriceText) else {
            validationError = "Проверьте числовые поля: суммы должны быть корректными неотрицательными числами."
            return
        }

        let trimmedSerial = serialNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        if let deal {
            // Edit existing
            deal.title = trimmedTitle
            deal.category = category.rawValue
            deal.platform = platform
            deal.serialNumber = trimmedSerial
            deal.buyPrice = parsedBuy
            deal.deliveryCost = parsedDelivery
            deal.repairCost = parsedRepair
            deal.sellPrice = status == .sold ? parsedSell : 0
            deal.status = status
            deal.buyDate = buyDate
            deal.sellDate = status == .sold ? sellDate : nil
            deal.notes = trimmedNotes
        } else {
            // Create new
            let newDeal = Deal(
                title: trimmedTitle,
                category: category.rawValue,
                buyPrice: parsedBuy,
                sellPrice: status == .sold ? parsedSell : 0,
                deliveryCost: parsedDelivery,
                repairCost: parsedRepair,
                status: status,
                platform: platform,
                buyDate: buyDate,
                sellDate: status == .sold ? sellDate : nil,
                serialNumber: trimmedSerial,
                notes: trimmedNotes
            )
            modelContext.insert(newDeal)
        }

        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            validationError = "Не удалось сохранить сделку: \(error.localizedDescription)"
        }
    }
}

#Preview("Новая сделка") {
    DealFormSheet(deal: nil)
        .modelContainer(MockData.previewContainer)
}

#Preview("Редактирование") {
    DealFormSheet(deal: MockData.deals.first)
        .modelContainer(MockData.previewContainer)
}
