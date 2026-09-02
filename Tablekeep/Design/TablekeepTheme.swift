import SwiftUI

enum TablekeepTheme {
    static let paprika = Color(red: 0.72, green: 0.17, blue: 0.10)
    static let paprikaDark = Color(red: 0.52, green: 0.10, blue: 0.06)
    static let sage = Color(red: 0.31, green: 0.39, blue: 0.25)
    static let cream = Color(red: 0.98, green: 0.96, blue: 0.91)
    static let paper = Color(red: 0.96, green: 0.92, blue: 0.84)
    static let warning = Color(red: 0.83, green: 0.51, blue: 0.08)
}

struct WarmBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(TablekeepTheme.cream.opacity(0.35).ignoresSafeArea())
            .tint(TablekeepTheme.paprika)
    }
}

extension View {
    func tablekeepStyle() -> some View { modifier(WarmBackground()) }
}

struct ConfidenceBadge: View {
    let confidence: Double
    let origin: FieldOrigin

    var body: some View {
        if origin == .inferred || confidence < 0.75 {
            Label(origin == .inferred ? "AI inferred" : "Check this", systemImage: "exclamationmark.triangle.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(TablekeepTheme.warning)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(TablekeepTheme.warning.opacity(0.12), in: Capsule())
                .accessibilityLabel(origin == .inferred ? "AI inferred field" : "Low confidence field, please check")
        }
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(message)
        } actions: {
            if let actionTitle, let action {
                Button(actionTitle, action: action).buttonStyle(.borderedProminent)
            }
        }
    }
}

