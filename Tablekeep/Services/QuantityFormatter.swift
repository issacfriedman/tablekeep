import Foundation

enum MeasurementSystemPreference: String, CaseIterable, Identifiable {
    case original = "Recipe original"
    case us = "US customary"
    case metric = "Metric"
    var id: String { rawValue }
}

enum KitchenQuantityFormatter {
    private static let fractions: [(Double, String)] = [
        (0.125, "⅛"), (0.25, "¼"), (1.0 / 3.0, "⅓"), (0.375, "⅜"),
        (0.5, "½"), (0.625, "⅝"), (2.0 / 3.0, "⅔"), (0.75, "¾"), (0.875, "⅞")
    ]

    static func display(_ ingredient: RecipeIngredient, multiplier: Double, preference: MeasurementSystemPreference) -> String {
        guard let low = ingredient.quantity else { return ingredient.originalText.isEmpty ? ingredient.name : ingredient.originalText }
        let high = ingredient.upperQuantity.map { $0 * multiplier }
        let scaled = low * multiplier
        let converted = convert(quantity: scaled, upper: high, unit: ingredient.unit, preference: preference)
        let amount = high == nil ? friendly(converted.low) : "\(friendly(converted.low))–\(friendly(converted.high ?? converted.low))"
        return [amount, converted.unit, ingredient.name, ingredient.preparation].filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func exact(_ ingredient: RecipeIngredient, multiplier: Double) -> String {
        guard let quantity = ingredient.quantity else { return ingredient.originalText }
        let low = quantity * multiplier
        if let upper = ingredient.upperQuantity {
            return String(format: "%.3g–%.3g %@", low, upper * multiplier, ingredient.unit)
        }
        return String(format: "%.3g %@", low, ingredient.unit)
    }

    static func friendly(_ value: Double) -> String {
        guard value.isFinite else { return "" }
        let whole = Int(floor(value + 0.0001))
        let remainder = value - Double(whole)
        if remainder < 0.04 { return "\(whole)" }
        if let match = fractions.min(by: { abs($0.0 - remainder) < abs($1.0 - remainder) }), abs(match.0 - remainder) <= 0.07 {
            return whole == 0 ? match.1 : "\(whole)\(match.1)"
        }
        return String(format: value < 10 ? "%.2g" : "%.0f", value)
    }

    private static func convert(quantity: Double, upper: Double?, unit: String, preference: MeasurementSystemPreference) -> (low: Double, high: Double?, unit: String) {
        let normalized = unit.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if preference == .metric {
            let factor: Double?
            let output: String
            switch normalized {
            case "cup", "cups", "c": factor = 236.588; output = "mL"
            case "tablespoon", "tablespoons", "tbsp", "tbs": factor = 14.7868; output = "mL"
            case "teaspoon", "teaspoons", "tsp": factor = 4.92892; output = "mL"
            case "ounce", "ounces", "oz": factor = 28.3495; output = "g"
            case "pound", "pounds", "lb", "lbs": factor = 453.592; output = "g"
            default: factor = nil; output = unit
            }
            if let factor { return (sensibleMetric(quantity * factor), upper.map { sensibleMetric($0 * factor) }, output) }
        }
        if preference != .metric && ["tablespoon", "tablespoons", "tbsp", "tbs"].contains(normalized) && quantity < 1 {
            return (quantity * 3, upper.map { $0 * 3 }, "tsp")
        }
        return (quantity, upper, unit)
    }

    private static func sensibleMetric(_ value: Double) -> Double {
        if value >= 100 { return (value / 10).rounded() * 10 }
        if value >= 10 { return value.rounded() }
        return (value * 2).rounded() / 2
    }
}

enum QuantityParser {
    static func parse(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Double(cleaned) { return value }
        let glyphs: [Character: Double] = ["⅛": 0.125, "¼": 0.25, "⅓": 1.0/3.0, "⅜": 0.375, "½": 0.5, "⅝": 0.625, "⅔": 2.0/3.0, "¾": 0.75, "⅞": 0.875]
        var total = 0.0
        var found = false
        let parts = cleaned.split(separator: " ")
        for part in parts {
            if let value = Double(part) { total += value; found = true; continue }
            if part.contains("/"), let slash = part.firstIndex(of: "/"),
               let numerator = Double(part[..<slash]), let denominator = Double(part[part.index(after: slash)...]), denominator != 0 {
                total += numerator / denominator; found = true; continue
            }
            var ordinary = ""
            for character in part {
                if let fraction = glyphs[character] { total += fraction; found = true }
                else { ordinary.append(character) }
            }
            if let value = Double(ordinary), !ordinary.isEmpty { total += value; found = true }
        }
        return found ? total : nil
    }
}
