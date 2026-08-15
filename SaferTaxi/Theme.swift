import SwiftUI
import UIKit

extension Color {
    /// Main app background color (Light: system background, Dark: dark blue-black)
    static var appBackground: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(red: 0.05, green: 0.06, blue: 0.1, alpha: 1.0)
                : UIColor.systemBackground
        })
    }
    
    /// Panel/Card background color (Light: secondary grouped bg, Dark: deep navy blue)
    static var panelBackground: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor(red: 0.08, green: 0.09, blue: 0.15, alpha: 1.0)
                : UIColor.secondarySystemGroupedBackground
        })
    }
    
    /// Search bar background color (Light: tertiary grouped bg, Dark: dark slate blue)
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
    
    /// Primary text color (adapts between white in dark mode and primary system text in light mode)
    static var primaryText: Color {
        Color.primary
    }
    
    /// Secondary text color (captions, subtitles)
    static var secondaryText: Color {
        Color.secondary
    }
    
    /// Adaptive subtle border color for cards and panels
    static var cardBorder: Color {
        Color(UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.1)
                : UIColor.label.withAlphaComponent(0.1)
        })
    }
    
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
}
