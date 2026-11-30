//
//  QuickTurnoverView.swift
//  ResaleAI
//
//  "Быстрый оборот" — top 3 fastest / most profitable deals closed this month.
//

import SwiftUI

struct QuickTurnoverView: View {
    let deals: [Deal]

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Быстрый оборот")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Топ-3 сделки этого месяца")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "bolt.fill")
                        .foregroundStyle(.yellow)
                }

                if deals.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "bolt.slash")
                            .font(.system(size: 24))
                            .foregroundStyle(.secondary)
                        Text("В этом месяце ещё нет продаж")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                } else {
                    VStack(spacing: 10) {
                        ForEach(Array(deals.prefix(3).enumerated()), id: \.element.id) { index, deal in
                            TurnoverRow(rank: index + 1, deal: deal)
                        }
                    }
                }
            }
        }
    }
}

private struct TurnoverRow: View {
    let rank: Int
    let deal: Deal

    private var rankColor: Color {
        switch rank {
        case 1: return Color(red: 1.0, green: 0.84, blue: 0.3)
        case 2: return Color(red: 0.78, green: 0.82, blue: 0.86)
        default: return Color(red: 0.8, green: 0.55, blue: 0.35)
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(rankColor.opacity(0.18))
                    .frame(width: 28, height: 28)
                Text("\(rank)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(rankColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(deal.title)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                Text("\(deal.daysInStock) дн. · ROI \(Formatters.percentString(deal.roi, fractionDigits: 0))")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(Formatters.signedCurrencyString(deal.netProfit))
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundStyle(deal.netProfit >= 0 ? Color.green : Color.red)
        }
    }
}

#Preview {
    QuickTurnoverView(deals: MockData.deals.filter { $0.isSold })
        .padding(40)
        .background(AmbientBackground())
}
