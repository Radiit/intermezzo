import SwiftUI

// MARK: - Design System Colors
//
// All color values are sourced from the Intermezzo design system.
// Adaptive colors automatically switch between light and dark appearances.
// WCAG AA compliant: all text contrast ratios ≥ 4.5 (normal) / 3.0 (large/UI)

enum DSColors {

    // MARK: Background
    enum Background {
        /// Main app background. Light: #F7F7F5 · Dark: #111113
        static let primary   = adaptive(light: "F7F7F5", dark: "111113")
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
        /// High-emphasis body and headlines.
        /// Light: #111111 · Dark: #F0EFED
        /// Contrast: 16.9:1 on Background.primary light, 15.2:1 on dark
        static let primary   = adaptive(light: "111111", dark: "F0EFED")

        /// Supporting labels, metadata.
        /// Light: #4C4C51 · Dark: #A0A0A8
        /// Contrast: 7.2:1 on Surface.primary light, 5.1:1 on dark
        static let secondary = adaptive(light: "4C4C51", dark: "A0A0A8")

        /// Placeholder and decorative text — large text / UI only (≥ 18pt or bold ≥ 14pt).
        /// Light: #7C7C82 · Dark: #6E6E76
        /// Contrast: 3.9:1 on Background.primary light (large text passes AA)
        static let tertiary  = adaptive(light: "7C7C82", dark: "6E6E76")

        /// Text on top of any accent-colored background (always white).
        static let onAccent  = Color.white

        /// Text on top of accent tint backgrounds.
        /// Light: #3D3099 · Dark: #C4BBFF
        /// Contrast: 5.8:1 on Accent.tint light, 7.1:1 on dark
        static let onTint    = adaptive(light: "3D3099", dark: "C4BBFF")

        /// Text on top of Accent2 (orange) tint backgrounds.
        /// Light: #7A3D18 · Dark: #F4C4A0
        static let onTint2   = adaptive(light: "7A3D18", dark: "F4C4A0")

        /// Text on top of Accent3 (green) tint backgrounds.
        /// Light: #1A5C3F · Dark: #90DDB8
        static let onTint3   = adaptive(light: "1A5C3F", dark: "90DDB8")
    }

    // MARK: Border
    /// Separator and card stroke.
    /// Light: rgba(0,0,0,0.08) · Dark: rgba(255,255,255,0.08)
    static let border        = adaptive(light: "14000000", dark: "14FFFFFF")
    /// Stronger border for interactive elements (input fields, focused states).
    /// Light: rgba(0,0,0,0.18) · Dark: rgba(255,255,255,0.18)
    static let borderStrong  = adaptive(light: "2E000000", dark: "2EFFFFFF")

    // MARK: Elevation
    /// Card drop shadow. Light: rgba(0,0,0,0.06) · Dark: none (dark relies on `border`).
    static let shadow        = adaptive(light: "0F000000", dark: "00000000")

    // MARK: Inverse (selected chips)
    /// Fill for selected chips — inverts the scheme for maximum contrast.
    /// Light: #111111 · Dark: #F0EFED
    static let inverseFill   = adaptive(light: "111111", dark: "F0EFED")
    /// Text on `inverseFill`. Light: #FFFFFF · Dark: #111113 (≥ 15:1 both modes)
    static let onInverse     = adaptive(light: "FFFFFF", dark: "111113")

    // MARK: Brand (fixed, not adaptive)
    /// Splash and other always-dark brand moments look the same in light and dark mode.
    enum Brand {
        /// Splash base violet. #6D5BD0
        static let violet = Color(UIColor(hex: "6D5BD0"))
        /// Splash pupils. #3F2C9E
        static let violetDeep = Color(UIColor(hex: "3F2C9E"))
    }

    // MARK: Accent — Violet (primary)
    enum Accent {
        /// Interactive elements, active tab, FOTD hero.
        /// Light: #5B4ED4 · Dark: #8B7CF0
        /// Contrast on white: 6.0:1 · on dark Background.primary: 5.6:1 (AA for body text)
        /// Dark value brightened from #6B5CCC (3.2:1) so accent text passes AA on dark.
        static let primary   = adaptive(light: "5B4ED4", dark: "8B7CF0")
        /// Hover / pressed state — slightly darker.
        /// Light: #4A3EAA · Dark: #B3A9F8
        static let emphasis  = adaptive(light: "4A3EAA", dark: "B3A9F8")
        /// Tinted background behind accent elements.
        /// Light: #EAE7FD · Dark: #1E1A3A
        static let tint      = adaptive(light: "EAE7FD", dark: "1E1A3A")
        /// Text and icons on a filled `primary` (buttons).
        /// Light: white on #5B4ED4 = 6.0:1 · Dark: #111113 on #8B7CF0 = 5.6:1.
        /// White on the brighter dark accent would only be 3.4:1 (fails AA).
        static let onPrimary = adaptive(light: "FFFFFF", dark: "111113")
    }

    // MARK: Accent2 — Orange (secondary)
    enum Accent2 {
        /// Used on stripe cards and secondary highlights.
        /// Light: #C4622A · Dark: #F4A06A
        /// Contrast on white: 4.1:1 (large text passes AA)
        static let primary   = adaptive(light: "C4622A", dark: "F4A06A")
        /// Light: #FDF0E7 · Dark: #2A1E12
        static let tint      = adaptive(light: "FDF0E7", dark: "2A1E12")
    }

    // MARK: Accent3 — Green (tertiary)
    enum Accent3 {
        /// Used on nature / science category cards.
        /// Light: #2A8560 · Dark: #52C99A
        /// Contrast on white: 4.5:1
        static let primary   = adaptive(light: "2A8560", dark: "52C99A")
        /// Light: #E4F5EE · Dark: #0F2820
        static let tint      = adaptive(light: "E4F5EE", dark: "0F2820")
    }

    // MARK: Semantic / Status
    /// Gold cards (a completed stamp card). Fixed, not adaptive: gold foil reads
    /// as gold on light and dark, and the pack reveal draws it on a dark scrim.
    enum Gold {
        /// Edge and stamp fill. Light: #B8860B · Dark: #E5B84B
        static let primary   = adaptive(light: "B8860B", dark: "E5B84B")
        /// Background behind gold text. Light: #FBF3DC · Dark: #2B2210
        static let tint      = adaptive(light: "FBF3DC", dark: "2B2210")
        /// Text on the tint. Light: #6B4E00 · Dark: #F3D58A
        static let onTint    = adaptive(light: "6B4E00", dark: "F3D58A")
        /// Foil stops, light to deep, for the gold card face and rays.
        static let foil: [Color] = [Color(UIColor(hex: "FFF3C4")), Color(UIColor(hex: "F5C451")),
                                    Color(UIColor(hex: "C8902A")), Color(UIColor(hex: "8A5A12"))]
    }

    enum Status {
        /// Destructive actions, errors.
        /// Light: #C0392B · Dark: #FF6B6B
        static let error     = adaptive(light: "C0392B", dark: "FF6B6B")
        static let errorTint = adaptive(light: "FDECEB", dark: "2A1010")

        /// Success / confirmed states.
        /// Light: #1E7E4E · Dark: #4CD97B
        static let success     = adaptive(light: "1E7E4E", dark: "4CD97B")
        static let successTint = adaptive(light: "E3F5EB", dark: "0A2018")

        /// Warnings.
        /// Light: #A05C00 · Dark: #FFBE5C
        static let warning     = adaptive(light: "A05C00", dark: "FFBE5C")
        static let warningTint = adaptive(light: "FFF3DC", dark: "251A00")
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
        case 8: // AARRGGBB — format: AA RR GG BB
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
