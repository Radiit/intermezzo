import SwiftUI

// MARK: - Design System Tokens (non-color)
//
// Companion to DSColors. Every view should pull spacing, radius and type from
// here instead of literal numbers, so the whole app moves together.
//
// Direction: "editorial almanac". Facts are set in a serif (New York) like a
// magazine pull-quote; UI chrome stays in SF Pro. Glass is reserved for chrome
// that floats over content (search, chips, hero metadata), never for body text.

enum DSSpacing {
    static let xxs: CGFloat = 4
    static let xs:  CGFloat = 8
    static let sm:  CGFloat = 12
    static let md:  CGFloat = 16
    static let lg:  CGFloat = 20
    static let xl:  CGFloat = 28
    static let xxl: CGFloat = 40

    /// Horizontal screen margin used by every screen.
    static let gutter: CGFloat = 20
    /// Vertical gap between top-level sections on a screen.
    static let section: CGFloat = 28
}

enum DSRadius {
    /// Favicons, small thumbnails.
    static let xs: CGFloat = 8
    /// Inputs, inner thumbnails.
    static let sm: CGFloat = 14
    /// Standard cards and sheets rows.
    static let md: CGFloat = 20
    /// Hero card.
    static let lg: CGFloat = 28
}

enum DSType {
    /// Screen titles ("Intermezzo", "Bookmarks").
    static let display      = Font.system(.largeTitle, design: .serif, weight: .bold)
    /// Large type reads loose — tighten it. Body stays at 0.
    static let displayTracking: CGFloat = -0.6
    static let heroTracking: CGFloat = -0.2
    /// Small uppercase kicker above titles and on cards. Pair with `.tracking(DSType.eyebrowTracking)`.
    static let eyebrow      = Font.system(.caption, design: .default, weight: .semibold)
    static let eyebrowTracking: CGFloat = 0.8
    /// Section headings ("Latest", "Sources").
    static let sectionTitle = Font.system(.title3, design: .default, weight: .semibold)
    /// Fact text on the hero card.
    static let heroFact     = Font.system(.title3, design: .serif, weight: .regular)
    /// Fact text on standard cards.
    static let cardFact     = Font.system(.body, design: .serif, weight: .regular)
    /// Body copy in sheets.
    static let body         = Font.system(.body, design: .serif)
    /// Pills, metadata, chip labels.
    static let meta         = Font.system(.footnote, design: .default, weight: .semibold)
    /// Link-style actions ("See all").
    static let action       = Font.system(.subheadline, design: .default, weight: .semibold)
}

// MARK: - Surface modifiers

extension View {
    /// Solid content card: Surface fill, hairline stroke, soft elevation.
    /// Solid (not glass) on purpose: fact text needs a stable backdrop for contrast.
    func dsCard(radius: CGFloat = DSRadius.md) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .clipShape(shape) // full-bleed children follow the card corners
            .background(DSColors.Surface.primary, in: shape)
            .overlay(shape.strokeBorder(DSColors.border, lineWidth: 1))
            .shadow(color: DSColors.shadow, radius: 16, x: 0, y: 6)
    }

    /// Floating chrome surface using iOS 26 Liquid Glass.
    /// On iOS 18 it uses a frosted material instead, and a solid surface when
    /// Reduce Transparency is on.
    func dsGlass<S: Shape>(in shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(DSGlassModifier(shape: shape, tint: tint, interactive: interactive))
    }
}

private struct DSGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color?
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(tint ?? DSColors.Surface.primary, in: shape)
                .overlay(shape.stroke(DSColors.borderStrong, lineWidth: 1))
        } else if #available(iOS 26, *) {
            content.glassEffect(
                interactive ? Glass.regular.tint(tint).interactive() : Glass.regular.tint(tint),
                in: shape
            )
        } else {
            // iOS 18: frosted material with the tint washed over it.
            content
                .background {
                    shape.fill(.regularMaterial)
                        .overlay { if let tint { shape.fill(tint.opacity(0.35)) } }
                }
                .overlay(shape.stroke(DSColors.border.opacity(0.6), lineWidth: 0.5))
        }
    }
}

// MARK: - Motion
//
// Springs everywhere (interruptible, start from the presentation value).
// Critically damped by default; bounce only where a gesture carried momentum.

enum DSMotion {
    /// Press feedback — fast, no overshoot.
    static let press    = Animation.spring(response: 0.25, dampingFraction: 1)
    /// Default state change (selection, filter, list insert/remove).
    static let standard = Animation.smooth(duration: 0.35)
    /// Content swapping in place (timed rotation) — slightly slower, it's unprompted.
    static let swap     = Animation.smooth(duration: 0.45)

    /// In-place content replacement. Blur bridges the two states so they read as one object.
    static func replace(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : AnyTransition(.blurReplace)
    }

    /// Item entering/leaving a list. Never from scale 0.
    static func listItem(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.95))
    }
}

/// Pressable surfaces: scale to 0.97 on touch-down, spring back on release.
struct PressableButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .brightness(configuration.isPressed && reduceMotion ? -0.04 : 0)
            .animation(DSMotion.press, value: configuration.isPressed)
    }
}

// MARK: - Ambient background

/// App background with two soft color fields so glass chrome has something to refract.
/// Kept low-opacity so it never competes with text.
struct DSBackground: View {
    /// Grain strength (0–1) at the top edge, where it is strongest.
    var grain: Double = 0.3

    var body: some View {
        ZStack {
            DSColors.Background.primary
            // Film grain instead of the dot field: texture without a pattern.
            // It fades out downward so the content area stays clean: uniform
            // noise behind cards and body text reads as messy.
            Rectangle()
                .colorEffect(ShaderLibrary.grain(.float(grain)))
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0),
                            .init(color: .black.opacity(0.55), location: 0.15),
                            .init(color: .black.opacity(0.18), location: 0.32),
                            .init(color: .clear, location: 0.5),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Category gradient
//
// Category color is carried by smooth gradients built from the category hue.

/// Mesh gradient built from one color, pushed toward black so white text on it
/// stays ≥ 4.5:1 even for light hues (e.g. #B8830F).
/// Used by Explore tiles, the fact header, the share card and the splash screen.
struct CategoryMesh: View {
    let color: Color
    var scrim: Bool = true

    var body: some View {
        let deep = color.mix(with: .black, by: 0.55)
        let deeper = color.mix(with: .black, by: 0.72)
        let lit = color.mix(with: .black, by: 0.25)
        ZStack {
            MeshGradient(
                width: 3, height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.62, 0.42], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1]
                ],
                colors: [
                    deep, lit, deep,
                    deeper, deep, lit,
                    deeper, deeper, deep
                ]
            )
            if scrim {
                LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .center, endPoint: .bottom)
            }
        }
    }
}

/// Solid category fill for small surfaces (list and search swatches).
/// Darkened toward black so white text on it stays ≥ 4.5:1 for every category hue.
struct CategoryFill: View {
    let color: Color

    var body: some View {
        LinearGradient(
            colors: [color.mix(with: .black, by: 0.25), color.mix(with: .black, by: 0.6)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
