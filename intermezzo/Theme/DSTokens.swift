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
    /// Screen titles ("Intermezzos", "Bookmarks").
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
    static let heroFact     = Font.system(.title3, design: .serif, weight: .semibold)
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
            .clipShape(shape) // full-bleed children (dither band) follow the card corners
            .background(DSColors.Surface.primary, in: shape)
            .overlay(shape.strokeBorder(DSColors.border, lineWidth: 1))
            .shadow(color: DSColors.shadow, radius: 16, x: 0, y: 6)
    }

    /// Floating chrome surface using iOS 26 Liquid Glass.
    /// Falls back to a solid surface when Reduce Transparency is on.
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
        } else {
            content.glassEffect(
                interactive ? Glass.regular.tint(tint).interactive() : Glass.regular.tint(tint),
                in: shape
            )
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
    var body: some View {
        ZStack {
            DSColors.Background.primary
            // Theme texture: only the color fields are dithered (1-bit alpha),
            // so they dissolve into dots while flat areas stay perfectly clean.
            GeometryReader { geo in
                Circle()
                    .fill(DSColors.Accent.primary.opacity(0.16))
                    .frame(width: geo.size.width * 1.1)
                    .blur(radius: 90)
                    .offset(x: -geo.size.width * 0.35, y: -geo.size.width * 0.55)
                Circle()
                    .fill(DSColors.Accent2.primary.opacity(0.10))
                    .frame(width: geo.size.width * 0.9)
                    .blur(radius: 90)
                    .offset(x: geo.size.width * 0.45, y: -geo.size.width * 0.25)
            }
            // Flatten first: heavy blur is otherwise rendered at reduced
            // resolution, and the shader would dither those coarse texels.
            .drawingGroup()
            .ditherAlpha(dot: 2)
            .opacity(0.35) // dots are full-strength after 1-bit; soften them back
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Status bar scroll fade

/// Fades content scrolling under the status bar on screens without a navigation bar
/// (iOS only adds its scroll-edge effect when a bar is present).
struct TopScrollFade: View {
    var body: some View {
        GeometryReader { geo in
            LinearGradient(
                stops: [
                    .init(color: DSColors.Background.primary, location: 0),
                    .init(color: DSColors.Background.primary.opacity(0.85), location: 0.6),
                    .init(color: DSColors.Background.primary.opacity(0), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: geo.safeAreaInsets.top + DSSpacing.md)
            .ignoresSafeArea(edges: .top)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Dither
//
// Ordered Bayer dithering (Theme/Dither.metal) is the app's texture language:
// it replaces the category label as the carrier of category color.
// Dots are sized in points; 1.5pt reads as texture at arm's length without
// competing with text.

enum DSDither {
    static let dot: CGFloat = 1.5
}

extension View {
    /// Posterize + dither (gradients → fine dot texture).
    func ditherQuantize(levels: Float = 5, dot: CGFloat = DSDither.dot) -> some View {
        colorEffect(ShaderLibrary.ditherQuantize(.float(levels), .float(dot)))
    }

    /// 1-bit alpha dither (fades → dissolving dot field).
    func ditherAlpha(dot: CGFloat = DSDither.dot) -> some View {
        colorEffect(ShaderLibrary.ditherAlpha(.float(dot)))
    }

    /// 1-bit duotone dither for photography.
    func ditherDuotone(dark: Color, light: Color, dot: CGFloat = DSDither.dot) -> some View {
        colorEffect(ShaderLibrary.ditherDuotone(.color(dark), .color(light), .float(dot)))
    }
}

/// Dithered mesh gradient built from one color, pushed toward black so white
/// text on it stays ≥ 4.5:1 even for light hues (e.g. #B8830F).
/// Used by the hero card and the splash screen.
struct DitherMesh: View {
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
            .ditherQuantize(levels: 6)
            if scrim {
                LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .center, endPoint: .bottom)
            }
        }
    }
}

/// Solid dithered fill in a category color (selected chips, small surfaces).
/// Darkened toward black so white text on it stays ≥ 4.5:1 for every category hue.
struct DitherFill: View {
    let color: Color

    var body: some View {
        LinearGradient(
            colors: [color.mix(with: .black, by: 0.25), color.mix(with: .black, by: 0.6)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ditherQuantize(levels: 6)
    }
}

/// Category-colored band that dissolves downward. Sits full-bleed at the top
/// of a card where the category label used to be.
struct DitherBand: View {
    let color: Color
    var height: CGFloat = 28

    var body: some View {
        // Reaches zero before the bottom edge so the sparsest Bayer row
        // dissolves instead of reading as a ruled dotted line.
        LinearGradient(
            stops: [
                .init(color: color, location: 0),
                .init(color: color.opacity(0.5), location: 0.4),
                .init(color: color.opacity(0), location: 0.85)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ditherAlpha()
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
