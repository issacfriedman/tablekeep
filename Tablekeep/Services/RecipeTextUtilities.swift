import Foundation

enum RecipeTextUtilities {
    static func duration(in text: String) -> Int? {
        let pattern = #"(?i)(\d+)\s*(hour|hours|hr|hrs|minute|minutes|min|mins)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let numberRange = Range(match.range(at: 1), in: text),
              let unitRange = Range(match.range(at: 2), in: text),
              let number = Int(text[numberRange]) else { return nil }
        return text[unitRange].lowercased().hasPrefix("h") ? number * 3600 : number * 60
    }
}
