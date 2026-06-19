//
//  DSColors.swift
//  intermezzo
//
//  Created by Raditya Aydin on 15/06/26.
//

import SwiftUI

// MARK: - Design System Colors
//
// All color values are sourced from the Intermezzos design system.
// Adaptive colors automatically switch between light and dark appearances.
// Use semantic names (e.g. Colors.Background.primary) rather than raw hex
// so that future theme changes only need to happen here.

enum DSColors {

    // MARK: Background
    enum Background {
        /// Main app background. Light: #F7F7F5 · Dark: #111113
        static let primary   = adaptive(light: "F7F7F5", dark: "000000")
        /// Subtle secondary background for grouped sections.
        /// Light: #EFEEEB · Dark: #1A1A1E
        static let secondary = adaptive(light: "EFEEEB", dark: "1A1A1E")
    }

    // MARK: Surface
    enum Surface {
        /// Card / sheet background. Light: #FFFFFF · Dark: #1E1E24
        static let primary   = adaptive(light: "FFFFFF", dark: "1E1E24")
        /// Inset or secondary surface (chips, tags, icon buttons).
        /// Light: #F2F1EE · Dark: #26262E
        static let secondary = adaptive(light: "F2F1EE", dark: "26262E")
    }

    // MARK: Text
    enum Text {
        /// High-emphasis body and headlines. Light: #1A1A1A · Dark: #F0EFED
        static let primary   = adaptive(light: "1A1A1A", dark: "F0EFED")
        /// Supporting labels, metadata. Light: #6E6E73 · Dark: #98989D
        static let secondary = adaptive(light: "6E6E73", dark: "98989D")
        /// Placeholder and decorative text. Light: #AEAEB2 · Dark: #636366
        static let tertiary  = adaptive(light: "AEAEB2", dark: "636366")
        /// Text on top of accent colors (usually white).
        static let onAccent  = Color.white
    }

    // MARK: Border
    /// Separator and card stroke.
    /// Light: rgba(0,0,0,0.07) · Dark: rgba(255,255,255,0.07)
    static let border = adaptive(light: "12121212", dark: "FFFFFF12")
    //                                   ↑ 0x12 ≈ 7% opacity (AARRGGBB)

    // MARK: Accent — Violet (primary)
    enum Accent {
        /// Interactive elements, active tab, FOTD hero. Light: #6B5CE7 · Dark: #9B8EF5
        static let primary = adaptive(light: "6B5CE7", dark: "9B8EF5")
        /// Tinted background behind accent elements. Light: #EAE7FD · Dark: #1E1A3A
        static let tint    = adaptive(light: "EAE7FD", dark: "1E1A3A")
    }

    // MARK: Accent2 — Orange (secondary)
    enum Accent2 {
        /// Used on stripe cards and secondary highlights. Light: #E8834A · Dark: #F4A06A
        static let primary = adaptive(light: "E8834A", dark: "F4A06A")
        /// Light: #FDF0E7 · Dark: #2A1E12
        static let tint    = adaptive(light: "FDF0E7", dark: "2A1E12")
    }

    // MARK: Accent3 — Green (tertiary)
    enum Accent3 {
        /// Used on nature / science category cards. Light: #3DA87B · Dark: #52C99A
        static let primary = adaptive(light: "3DA87B", dark: "52C99A")
        /// Light: #E4F5EE · Dark: #0F2820
        static let tint    = adaptive(light: "E4F5EE", dark: "0F2820")
    }
}

// MARK: - Private helper

private func adaptive(light lightHex: String, dark darkHex: String) -> Color {
    Color(
        UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(hex: darkHex)
                : UIColor(hex: lightHex)
        }
    )
}

// MARK: - Color(hex:) initialiser

extension Color {
    init(hex: String) {
        self.init(UIColor(hex: hex))
    }
}

// MARK: - UIColor(hex:) initialiser

extension UIColor {
    convenience init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)

        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RRGGBB
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // AARRGGBB
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }

        self.init(
            red:   Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            alpha: Double(a) / 255
        )
    }
}
