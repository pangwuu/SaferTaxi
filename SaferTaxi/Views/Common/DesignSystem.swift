import SwiftUI

extension Color {
    // Semantic System Colors (Supporting Light & Dark Mode)
    static let primaryLabel = Color(uiColor: .label)
    static let secondaryLabel = Color(uiColor: .secondaryLabel)
    static let tertiaryLabel = Color(uiColor: .tertiaryLabel)
    
    static let groupedBackground = Color(uiColor: .systemGroupedBackground)
    static let secondaryGroupedBackground = Color(uiColor: .secondarySystemGroupedBackground)
    static let tertiaryGroupedBackground = Color(uiColor: .tertiarySystemGroupedBackground)
    
    static let appleBorder = Color(uiColor: .separator)
}

struct AppleGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 20
    var strokeColor: Color = Color.appleBorder.opacity(0.3)
    
    func body(content: Content) -> some View {
        content
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(strokeColor, lineWidth: 1)
            )
    }
}

struct AppleUltraThinCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 20
    var strokeColor: Color = Color.white.opacity(0.12)
    
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(strokeColor, lineWidth: 1)
            )
    }
}

extension View {
    func appleGlassCard(cornerRadius: CGFloat = 20, strokeColor: Color = Color.appleBorder.opacity(0.3)) -> some View {
        self.modifier(AppleGlassCardModifier(cornerRadius: cornerRadius, strokeColor: strokeColor))
    }
    
    func appleUltraThinCard(cornerRadius: CGFloat = 20, strokeColor: Color = Color.white.opacity(0.12)) -> some View {
        self.modifier(AppleUltraThinCardModifier(cornerRadius: cornerRadius, strokeColor: strokeColor))
    }
}
