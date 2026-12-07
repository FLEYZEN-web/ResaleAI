//
//  AnimatedNumber.swift
//  ResaleAI
//
//  Smooth 0-to-target counting number animation components using SwiftUI Animatable,
//  supporting dynamic currency (₴ / $ / €), tabular figures, and accessibilityReduceMotion.
//

import SwiftUI

// MARK: - Core Animatable Counting Modifier

struct CountingNumberModifier: ViewModifier, Animatable {
    var value: Double
    let formatter: (Double) -> String

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    func body(content: Content) -> some View {
        Text(formatter(value))
            .monospacedDigit()
    }
}

// MARK: - Smooth Counter Text

struct SmoothCounterText: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let target: Double
    let duration: Double
    let formatter: (Double) -> String

    @State private var animatedValue: Double = 0

    init(
        value: Double,
        duration: Double = 0.85,
        formatter: @escaping (Double) -> String
    ) {
        self.target = value
        self.duration = duration
        self.formatter = formatter
    }

    var body: some View {
        EmptyView()
            .modifier(CountingNumberModifier(value: animatedValue, formatter: formatter))
            .onAppear {
                if reduceMotion {
                    animatedValue = target
                } else {
                    animatedValue = 0
                    withAnimation(.easeOut(duration: duration)) {
                        animatedValue = target
                    }
                }
            }
            .onChange(of: target) { _, newValue in
                if reduceMotion {
                    animatedValue = newValue
                } else {
                    withAnimation(.easeOut(duration: 0.6)) {
                        animatedValue = newValue
                    }
                }
            }
    }
}

// MARK: - Convenience Counters

struct AnimatedCurrencyText: View {
    @AppStorage(AppPreferences.currencyKey) private var currencyRaw: String = AppCurrency.uah.rawValue

    let amount: Double
    var signed: Bool = false
    var compact: Bool = false
    var duration: Double = 0.85

    private var activeCurrency: AppCurrency {
        AppCurrency(rawValue: currencyRaw) ?? .uah
    }

    var body: some View {
        let cur = activeCurrency
        SmoothCounterText(value: amount, duration: duration) { val in
            if compact {
                return Self.compactCurrency(val, currency: cur)
            }
            return signed
                ? Formatters.signedCurrencyString(val, currency: cur)
                : Formatters.currencyString(val, currency: cur)
        }
    }

    private static func compactCurrency(_ value: Double, currency: AppCurrency) -> String {
        let absVal = abs(value)
        let sign = value < 0 ? "−" : ""
        if absVal >= 1_000_000 {
            return currency.format("\(String(format: "%.1fM", absVal / 1_000_000))", signPrefix: sign)
        } else if absVal >= 10_000 {
            return currency.format("\(String(format: "%.1fK", absVal / 1_000))", signPrefix: sign)
        } else {
            return Formatters.currencyString(value, currency: currency)
        }
    }
}

struct AnimatedPercentText: View {
    let percent: Double
    var duration: Double = 0.85

    var body: some View {
        SmoothCounterText(value: percent, duration: duration) { val in
            "\(Int(round(val)))%"
        }
    }
}

struct AnimatedIntText: View {
    let count: Int
    var suffix: String = ""
    var duration: Double = 0.75

    var body: some View {
        SmoothCounterText(value: Double(count), duration: duration) { val in
            "\(Int(round(val)))\(suffix)"
        }
    }
}

// MARK: - Smart String Parser Counter (supports prefix $ and suffix ₴ / €)

struct AnimatedFormattedStringText: View {
    let raw: String
    var duration: Double = 0.85

    private static let intGroupingFormatter: NumberFormatter = {
        let nf = NumberFormatter()
        nf.locale = Locale(identifier: "en_US_POSIX")
        nf.numberStyle = .decimal
        nf.usesGroupingSeparator = true
        nf.groupingSeparator = " "
        nf.groupingSize = 3
        nf.minimumFractionDigits = 0
        nf.maximumFractionDigits = 0
        return nf
    }()

    private struct ParsedMetric {
        let prefix: String
        let number: Double
        let decimals: Int
        let suffix: String
        let usesGrouping: Bool
    }

    private var parsed: ParsedMetric? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var idx = trimmed.startIndex
        var prefix = ""
        while idx < trimmed.endIndex {
            let ch = trimmed[idx]
            if ch == "+" || ch == "-" || ch == "−" || ch == "$" || ch == "€" || ch == "₴" {
                prefix.append(ch)
                idx = trimmed.index(after: idx)
            } else {
                break
            }
        }

        var numChars = ""
        var hasDigit = false
        while idx < trimmed.endIndex {
            let ch = trimmed[idx]
            if ch.isNumber || ch == "." || ch == "," || ch == " " || ch == "\u{00A0}" {
                if ch.isNumber { hasDigit = true }
                numChars.append(ch)
                idx = trimmed.index(after: idx)
            } else {
                break
            }
        }

        guard hasDigit else { return nil }

        var trailingSpaces = ""
        while let last = numChars.last, last == " " || last == "\u{00A0}" {
            trailingSpaces.insert(last, at: trailingSpaces.startIndex)
            numChars.removeLast()
        }

        let suffix = trailingSpaces + String(trimmed[idx...])
        let isCurrency = prefix.contains("$") || suffix.contains("₴") || suffix.contains("€")
        let usesGrouping = isCurrency || numChars.contains(" ") || numChars.contains("\u{00A0}")
        let normalized = numChars
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")

        guard let value = Double(normalized), value.isFinite else { return nil }

        let decimals: Int
        if let dotIdx = normalized.firstIndex(of: ".") {
            decimals = normalized.distance(from: normalized.index(after: dotIdx), to: normalized.endIndex)
        } else {
            decimals = 0
        }

        return ParsedMetric(
            prefix: prefix,
            number: value,
            decimals: decimals,
            suffix: suffix,
            usesGrouping: usesGrouping
        )
    }

    var body: some View {
        if let p = parsed {
            SmoothCounterText(value: p.number, duration: duration) { current in
                let formattedNum: String
                if p.usesGrouping && p.decimals == 0 {
                    formattedNum = Self.intGroupingFormatter.string(from: NSNumber(value: round(current))) ?? "\(Int(round(current)))"
                } else if p.usesGrouping {
                    let nf = NumberFormatter()
                    nf.locale = Locale(identifier: "en_US_POSIX")
                    nf.numberStyle = .decimal
                    nf.usesGroupingSeparator = true
                    nf.groupingSeparator = " "
                    nf.groupingSize = 3
                    nf.minimumFractionDigits = p.decimals
                    nf.maximumFractionDigits = p.decimals
                    formattedNum = nf.string(from: NSNumber(value: current)) ?? String(format: "%.\(p.decimals)f", current)
                } else {
                    formattedNum = String(format: "%.\(p.decimals)f", current)
                }
                return "\(p.prefix)\(formattedNum)\(p.suffix)"
            }
        } else {
            Text(raw)
        }
    }
}
