//
//  CategoryDonutChart.swift
//  ResaleAI
//
//  Donut chart showing net profit distribution by product category.
//

import SwiftUI
import Charts

struct CategoryProfitSlice: Identifiable {
    let id = UUID()
    let category: String
    let profit: Double
    let color: Color
}

struct CategoryDonutChart: View {
    let slices: [CategoryProfitSlice]

    private var total: Double {
        slices.reduce(0) { $0 + max($1.profit, 0) }
    }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Профит по категориям")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Доля чистой прибыли")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chart.pie.fill")
                        .foregroundStyle(.secondary)
                }

                if slices.isEmpty || total <= 0 {
                    emptyState
                } else {
                    HStack(spacing: 20) {
                        ZStack {
                            Chart(slices) { slice in
                                SectorMark(
                                    angle: .value("Профит", max(slice.profit, 0)),
                                    innerRadius: .ratio(0.62),
                                    angularInset: 1.5
                                )
                                .cornerRadius(4)
                                .foregroundStyle(slice.color)
                            }
                            .frame(width: 140, height: 140)

                            VStack(spacing: 2) {
                                Text(Formatters.currencyString(total))
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                Text("всего")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(slices.prefix(6)) { slice in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(slice.color)
                                        .frame(width: 8, height: 8)
                                    Text(slice.category)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(percentLabel(for: slice))
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private func percentLabel(for slice: CategoryProfitSlice) -> String {
        guard total > 0 else { return "0%" }
        let pct = (max(slice.profit, 0) / total) * 100
        return String(format: "%.0f%%", pct)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "chart.pie")
                .font(.system(size: 26))
                .foregroundStyle(.secondary)
            Text("Нет проданных позиций")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 140)
    }
}

#Preview {
    CategoryDonutChart(slices: [
        CategoryProfitSlice(category: "Смартфоны", profit: 12500, color: .blue),
        CategoryProfitSlice(category: "Ноутбуки", profit: 9500, color: .purple),
        CategoryProfitSlice(category: "Аудио", profit: 3200, color: .orange),
        CategoryProfitSlice(category: "Комплектующие", profit: 5500, color: .green)
    ])
    .padding(40)
    .background(AmbientBackground())
}
