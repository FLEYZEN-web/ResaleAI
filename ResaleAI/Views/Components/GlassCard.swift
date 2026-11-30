//
//  GlassCard.swift
//  ResaleAI
//
//  Layered glassmorphic design system tokens, frosted card surfaces, and calm ocean-teal backdrop.
//

import SwiftUI

// MARK: - Design Tokens

enum DesignTokens {
    /// Primary brand accent (ocean teal, AA-compliant)
    static let accent = Color(red: 0.05, green: 0.52, blue: 0.64)
    static let accentLight = Color(red: 0.22, green: 0.74, blue: 0.84)

    /// High-contrast text roles on frosted cards
    static func primaryText(isDark: Bool) -> Color {
        isDark ? Color(red: 0.95, green: 0.97, blue: 0.98) : Color(red: 0.06, green: 0.09, blue: 0.16)
    }

    static func secondaryText(isDark: Bool) -> Color {
        isDark ? Color(red: 0.68, green: 0.76, blue: 0.80) : Color(red: 0.28, green: 0.34, blue: 0.42)
    }

    static func mutedText(isDark: Bool) -> Color {
        isDark ? Color(red: 0.50, green: 0.59, blue: 0.64) : Color(red: 0.42, green: 0.48, blue: 0.56)
    }

    /// Semantic status colors (toned down to sit cleanly inside the palette)
    static func positive(isDark: Bool) -> Color {
        isDark ? Color(red: 0.28, green: 0.82, blue: 0.64) : Color(red: 0.06, green: 0.48, blue: 0.36)
    }

    static func negative(isDark: Bool) -> Color {
        isDark ? Color(red: 0.94, green: 0.46, blue: 0.48) : Color(red: 0.74, green: 0.16, blue: 0.20)
    }

    static func warning(isDark: Bool) -> Color {
        isDark ? Color(red: 0.95, green: 0.72, blue: 0.32) : Color(red: 0.72, green: 0.44, blue: 0.06)
    }
}

// MARK: - Frosted Glass Card

/// Layered frosted glass panel on a strict 4px grid with crisp hairline border and restrained hover elevation.
struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 16
    var padding: CGFloat = 20
    var enableHoverLift: Bool = false
    @ViewBuilder var content: Content

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        isDark
                            ? Color(red: 0.08, green: 0.14, blue: 0.18).opacity(isHovering ? 0.82 : 0.74)
                            : Color.white.opacity(isHovering ? 0.84 : 0.76)
                    )
            )
            .background(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        isDark
                            ? Color.white.opacity(isHovering ? 0.20 : 0.10)
                            : Color.white.opacity(isHovering ? 0.88 : 0.64),
                        lineWidth: 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(
                color: isDark
                    ? Color.black.opacity(isHovering ? 0.36 : 0.22)
                    : Color(red: 0.04, green: 0.23, blue: 0.29).opacity(isHovering ? 0.14 : 0.08),
                radius: isHovering ? 18 : 10,
                x: 0,
                y: isHovering ? 8 : 4
            )
            .offset(y: (enableHoverLift && isHovering && !reduceMotion) ? -3 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isHovering)
            .onHover { hovering in
                isHovering = hovering
            }
    }
}

struct GlassBackgroundModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        isDark
                            ? Color(red: 0.08, green: 0.14, blue: 0.18).opacity(0.74)
                            : Color.white.opacity(0.76)
                    )
            )
            .background(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        isDark ? Color.white.opacity(0.10) : Color.white.opacity(0.64),
                        lineWidth: 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

extension View {
    func glassPanel(cornerRadius: CGFloat = 16) -> some View {
        modifier(GlassBackgroundModifier(cornerRadius: cornerRadius))
    }
}

// MARK: - Calm Atmospheric Ocean-Teal Canvas

struct AmbientBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: isDark
                    ? [
                        Color(red: 0.04, green: 0.09, blue: 0.12),
                        Color(red: 0.06, green: 0.14, blue: 0.18),
                        Color(red: 0.04, green: 0.10, blue: 0.14)
                      ]
                    : [
                        Color(red: 0.16, green: 0.42, blue: 0.50),
                        Color(red: 0.44, green: 0.65, blue: 0.72),
                        Color(red: 0.76, green: 0.85, blue: 0.89)
                      ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
    }
}
