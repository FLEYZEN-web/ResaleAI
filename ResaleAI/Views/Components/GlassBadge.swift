//
//  GlassBadge.swift
//  ResaleAI
//
//  Monochrome & subtle status indicators with clean transparent pills.
//

import SwiftUI

struct GlassBadge: View {
    let label: String
    let symbol: String?
    var color: Color = .primary
    var tinted: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    private var isDark: Bool { colorScheme == .dark }

    init(_ label: String, symbol: String? = nil, color: Color = .primary, tinted: Bool = false) {
        self.label = label
        self.symbol = symbol
        self.color = color
        self.tinted = tinted
    }

    var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(tinted ? color : Color.primary.opacity(0.92))
            }
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(tinted ? (isDark ? color : color.opacity(0.95)) : Color.primary.opacity(0.92))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(tinted ? color.opacity(isDark ? 0.18 : 0.13) : Color.primary.opacity(0.08))
        )
        .overlay(
            Capsule()
                .strokeBorder(tinted ? color.opacity(isDark ? 0.40 : 0.30) : Color.primary.opacity(0.14), lineWidth: 1)
        )
    }
}

struct StatusBadge: View {
    let status: DealStatus

    var body: some View {
        GlassBadge(status.rawValue, symbol: status.symbol, color: status.color, tinted: true)
    }
}

struct PlatformBadge: View {
    let platform: SalePlatform

    var body: some View {
        GlassBadge(platform.rawValue, symbol: platform.symbol)
    }
}
