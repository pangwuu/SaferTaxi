import SwiftUI
import UIKit

// MARK: - Design System & Semantic Color Tokens

extension Color {
    // MARK: - Dynamic Adaptive Backgrounds
    
    /// Main app background color (Light: system background, Dark: deep dark slate #0D101A)
    static var appBackground: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(red: 0.05, green: 0.06, blue: 0.1, alpha: 1.0)
                : UIColor.systemBackground
        })
    }
    
    /// Panel and Card background color (Light: secondary grouped bg, Dark: deep navy blue #141726)
    static var panelBackground: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(red: 0.08, green: 0.09, blue: 0.15, alpha: 1.0)
                : UIColor.secondarySystemGroupedBackground
        })
    }
    
    /// Search bar and input field background color (Light: tertiary grouped bg, Dark: slate blue #1A1C2B)
    static var searchBarBackground: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(red: 0.1, green: 0.11, blue: 0.17, alpha: 1.0)
                : UIColor.tertiarySystemGroupedBackground
        })
    }
    
    /// Elevated element background color (e.g. extension toast containers, timer adjustment areas)
    static var elevatedBackground: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(red: 0.1, green: 0.12, blue: 0.2, alpha: 1.0)
                : UIColor.tertiarySystemBackground
        })
    }
    
    // MARK: - Dynamic Text & Labels
    
    /// Primary text/label color (adapts between white in dark mode and primary system text in light mode)
    static var primaryText: Color {
        Color.primary
    }
    
    /// Secondary text/label color (captions, subtitles, supplementary info)
    static var secondaryText: Color {
        Color.secondary
    }
    
    /// Semantic primary label alias
    static let primaryLabel = Color(uiColor: .label)
    
    /// Semantic secondary label alias
    static let secondaryLabel = Color(uiColor: .secondaryLabel)
    
    // MARK: - Adaptive Borders, Dividers & Shadows
    
    /// Adaptive subtle border color for cards and panels
    static var cardBorder: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.1)
                : UIColor.label.withAlphaComponent(0.1)
        })
    }
    
    /// System separator border alias
    static let appleBorder = Color(uiColor: .separator)
    
    /// Adaptive subtle divider color
    static var adaptiveDivider: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.05)
                : UIColor.label.withAlphaComponent(0.08)
        })
    }
    
    /// Adaptive panel shadow color
    static var panelShadow: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.black.withAlphaComponent(0.4)
                : UIColor.black.withAlphaComponent(0.08)
        })
    }
    
    // MARK: - Safety Palette Tokens
    
    static let safetyCyan = Color.cyan
    static let safetyOrange = Color.orange
    static let safetyRed = Color.red
    static let safetyGreen = Color.green
    static let safetyYellow = Color.yellow
}

// MARK: - Apple Glass & Material Card ViewModifiers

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
