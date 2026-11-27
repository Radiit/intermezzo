import SwiftUI
import UIKit

/// Splash: Blender-rendered mascot animation (scripts/blender/splash_mascot.py)
/// played as an RGBA frame sequence and dithered at runtime, over the same
/// dithered mesh as the hero card. Blender's motion blur becomes dot trails.
///
/// Timing: 30 fps, clocked from the first *rendered* tick, not from onAppear.
/// The first frame waits on Metal shader compilation; a clock started at onAppear
/// would skip the opening (the 3D lens turn). (Counting ticks instead runs at the
/// display rate — TimelineView re-evaluates on every state change.)
/// `onFinished` fires after the last frame holds briefly; the app dismisses then.
struct SplashScreenView: View {
    var onFinished: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var firstTick: Date?
    @State private var finished = false
    @State private var wordmarkOpacity: CGFloat = 0
    @State private var wordmarkOffsetY: CGFloat = 12

    private static let frameCount = 78
    private static let fps = 30.0
    /// The render's orthographic frame spans 1040 SVG units of the 1024-unit icon,
    /// centered 20 units above the mascot origin (see the Blender camera).
    private static let frameSVGUnits: CGFloat = 1040
    private static let frameCenterOffsetSVG: CGFloat = -20

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height) / 1024
            let side = Self.frameSVGUnits * s
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)

            ZStack {
                DitherMesh(color: DSColors.Brand.violet, scrim: false)

                TimelineView(.periodic(from: .now, by: 1 / Self.fps)) { context in
                    SplashFrame(index: frameIndex(at: context.date))
                        .frame(width: side, height: side)
                        .ditherAlpha()
                        .onChange(of: context.date) { _, date in tick(date) }
                }
                .frame(width: side, height: side)
                .position(x: center.x, y: center.y + Self.frameCenterOffsetSVG * s)
                .accessibilityHidden(true)

                // Wordmark lands with the mascot's "Oh!" (frames 25–33).
                Text("Intermezzos")
                    .font(DSType.display)
                    .tracking(DSType.displayTracking)
                    .foregroundStyle(.white)
                    .position(x: center.x, y: center.y + 330 * s + 84)
                    .offset(y: wordmarkOffsetY)
                    .opacity(wordmarkOpacity)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .ignoresSafeArea()

    }

    /// Hold on the last pose this long before handing off.
    private static let hold: TimeInterval = 0.3
    /// Wordmark lands with the mascot's "Oh!".
    private static let wordmarkFrame = 28

    private var duration: TimeInterval {
        reduceMotion ? 0.6 : Double(Self.frameCount) / Self.fps + Self.hold
    }

    private func frameIndex(at date: Date) -> Int {
        // Reduce Motion: settled final pose only.
        guard !reduceMotion, let t0 = firstTick else { return reduceMotion ? Self.frameCount : 1 }
        return min(Self.frameCount, Int(date.timeIntervalSince(t0) * Self.fps) + 1)
    }

    private func tick(_ date: Date) {
        if firstTick == nil { firstTick = date }
        if wordmarkOpacity == 0, reduceMotion || frameIndex(at: date) >= Self.wordmarkFrame {
            withAnimation(reduceMotion ? .easeOut(duration: 0.3) : .smooth(duration: 0.5)) {
                wordmarkOpacity = 1
                wordmarkOffsetY = 0
            }
        }
        if !finished, let t0 = firstTick, date.timeIntervalSince(t0) >= duration {
            finished = true
            onFinished()
        }
    }
}

/// One PNG frame from the bundle. Decoded on demand (≈0.9 MB each once decoded),
/// so the sequence never sits in memory all at once.
private struct SplashFrame: View {
    let index: Int

    var body: some View {
        if let image = Self.load(index) {
            Image(uiImage: image)
                .resizable()
                .interpolation(.medium)
                .scaledToFit()
        } else {
            Color.clear
        }
    }

    private static func load(_ index: Int) -> UIImage? {
        let name = String(format: "splash_%04d", index)
        guard let url = Bundle.main.url(forResource: name, withExtension: "png") else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

#Preview {
    SplashScreenView()
}
