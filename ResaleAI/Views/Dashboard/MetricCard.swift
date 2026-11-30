//
//  MetricCard.swift
//  ResaleAI
//
//  Glass KPI card on a 4px spacing grid: crisp icon badge, optional semantic pill,
//  high-contrast tabular counter animating smoothly from 0.
//

import SwiftUI

struct MetricCard: View {
    let title: String
    let value: String
    var subtitle: String? = nil
    let symbol: String
    var tint: Color = DesignTokens.accent
    var trendIsPositive: Bool? = nil
    var badgeText: String? = nil

    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    init(
        title: String,
        value: String,
        subtitle: String? = nil,
        symbol: String,
        tint: Color = DesignTokens.accent,
        trendIsPositive: Bool? = nil,
        subtext: String? = nil,
        badgeText: String? = nil
    ) {
        self.title = title
        self.value = value
        self.subtitle = subtitle ?? subtext
        self.symbol = symbol
        self.tint = tint
        self.trendIsPositive = trendIsPositive
        self.badgeText = badgeText
    }

    var body: some View {
        GlassCard(cornerRadius: 16, padding: 20, enableHoverLift: true) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center) {
                    ZStack {
                        Circle()
                            .fill(isDark ? Color.white.opacity(0.08) : Color(red: 0.06, green: 0.09, blue: 0.16).opacity(0.06))
                            .frame(width: 36, height: 36)
                        Image(systemName: symbol)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                    }

                    Spacer()

                    if let badgeText, !badgeText.isEmpty {
                        let isPos = trendIsPositive ?? true
                        let pillColor = isPos ? DesignTokens.positive(isDark: isDark) : DesignTokens.negative(isDark: isDark)
                        HStack(spacing: 4) {
                            Image(systemName: isPos ? "arrow.up.right" : "arrow.down.right")
                                .font(.system(size: 10, weight: .semibold))
                            Text(badgeText)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundStyle(pillColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(pillColor.opacity(isDark ? 0.16 : 0.12))
                        )
                    } else if let trendIsPositive {
                        Image(systemName: trendIsPositive ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(
                                trendIsPositive
                                    ? DesignTokens.positive(isDark: isDark)
                                    : DesignTokens.mutedText(isDark: isDark)
                            )
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    AnimatedFormattedStringText(raw: value)
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundStyle(DesignTokens.primaryText(isDark: isDark))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(DesignTokens.secondaryText(isDark: isDark))
                        .lineLimit(1)

                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundStyle(DesignTokens.mutedText(isDark: isDark))
                            .lineLimit(1)
                    }
                }
            }
        }
    }
}
