//
//  ProfitBarChart.swift
//  ResaleAI
//
//  "Glowing" monthly profit bar chart built with Swift Charts.
//

import SwiftUI
import Charts

struct MonthlyProfitPoint: Identifiable {
    let id = UUID()
    let month: Date
    let profit: Double

    var label: String {
        Formatters.monthLabel.string(from: month).capitalized
    }
}

struct ProfitBarChart: View {
    let points: [MonthlyProfitPoint]

    private var maxProfit: Double {
        max(points.map(\.profit).max() ?? 0, 1)
    }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Прибыль по месяцам")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Чистый профит, ₴")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chart.bar.fill")
                        .foregroundStyle(.secondary)
                }

                if points.isEmpty {
                    emptyState
                } else {
                    Chart(points) { point in
                        BarMark(
                            x: .value("Месяц", point.label),
                            y: .value("Профит", point.profit)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.42, green: 0.88, blue: 0.62),
                                    Color(red: 0.42, green: 0.88, blue: 0.62).opacity(0.15)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .cornerRadius(8)
                        .shadow(color: Color(red: 0.42, green: 0.88, blue: 0.62).opacity(0.55), radius: 6, x: 0, y: 0)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            AxisGridLine().foregroundStyle(Color.primary.opacity(0.08))
                            AxisValueLabel()
                                .foregroundStyle(Color.primary.opacity(0.5))
                                .font(.system(size: 10))
                        }
                    }
                    .chartXAxis {
                        AxisMarks { value in
                            AxisValueLabel()
                                .foregroundStyle(Color.primary.opacity(0.6))
                                .font(.system(size: 10, weight: .medium))
                        }
                    }
                    .frame(height: 200)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "chart.bar")
                .font(.system(size: 26))
                .foregroundStyle(.secondary)
            Text("Нет данных для отображения")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
    }
}

#Preview {
    ProfitBarChart(points: [
        MonthlyProfitPoint(month: Date(), profit: 12400),
        MonthlyProfitPoint(month: Date(), profit: 8200),
        MonthlyProfitPoint(month: Date(), profit: 21500),
        MonthlyProfitPoint(month: Date(), profit: 5100)
    ])
    .padding(40)
    .background(AmbientBackground())
}
