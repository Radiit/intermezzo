import SwiftUI

struct SplashScreenView: View {
    @State private var glassProgressL: CGFloat = 0
    @State private var glassProgressR: CGFloat = 0
    @State private var glassOpacityL: CGFloat = 0
    @State private var glassOpacityR: CGFloat = 0
    @State private var eyeScale: CGFloat = 0
    @State private var eyeOpacity: CGFloat = 0
    @State private var pupilOpacity: CGFloat = 0
    @State private var bridgeOpacity: CGFloat = 0
    @State private var armsOpacity: CGFloat = 0
    @State private var mouthOpacity: CGFloat = 0
    @State private var mouthOffsetY: CGFloat = 20
    @State private var starOpacity: CGFloat = 0
    @State private var starScale: CGFloat = 0.5
    @State private var blinkScale: CGFloat = 1
    @State private var breathOffset: CGFloat = 0
    @State private var blinkTimer: Timer?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Background
                LinearGradient(
                    colors: [
                        Color(red: 109/255, green: 91/255, blue: 208/255),
                        Color(red: 91/255, green: 63/255, blue: 196/255),
                        Color(red: 63/255, green: 44/255, blue: 158/255)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [
                        Color(red: 155/255, green: 138/255, blue: 240/255).opacity(0.5),
                        Color(red: 155/255, green: 138/255, blue: 240/255).opacity(0)
                    ],
                    center: UnitPoint(x: 0.3, y: 0.25),
                    startRadius: 0,
                    endRadius: max(geo.size.width, geo.size.height) * 0.65
                )

                LinearGradient(
                    colors: [.black.opacity(0.45), .black.opacity(0.15), .black.opacity(0.55)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Character — scale to screen, origin at SVG center (512, 520)
                let s = min(geo.size.width, geo.size.height) / 1024
                let ox = geo.size.width / 2
                let oy = geo.size.height / 2

                Canvas { ctx, size in } // spacer
                
                characterView(s: s, ox: ox, oy: oy, geo: geo)
            }
        }
        .ignoresSafeArea()
        .onAppear(perform: startAnimations)
        .onDisappear { blinkTimer?.invalidate() }
    }

    // semua elemen diposisikan manual dari center layar
    private func characterView(s: CGFloat, ox: CGFloat, oy: CGFloat, geo: GeometryProxy) -> some View {
        // SVG origin: translate(512, 520) — jadi center karakter ada di (512,520) dari pojok kiri atas 1024x1024
        // Di layar: kita shift origin ke tengah layar
        let svgCX: CGFloat = 512
        let svgCY: CGFloat = 520
        let screenCX = geo.size.width / 2
        let screenCY = geo.size.height / 2

        // helper: convert SVG absolute coords to screen coords
        func x(_ svgX: CGFloat) -> CGFloat { screenCX + (svgX - svgCX) * s }
        func y(_ svgY: CGFloat) -> CGFloat { screenCY + (svgY - svgCY) * s + breathOffset * s }
        func sz(_ v: CGFloat) -> CGFloat { v * s }

        let purple = Color(red: 63/255, green: 44/255, blue: 158/255)

        return ZStack {
            // Left glasses
            RoundedRectangle(cornerRadius: sz(62))
                .trim(from: 0, to: glassProgressL)
                .stroke(Color.white, lineWidth: sz(40))
                .frame(width: sz(240), height: sz(240))
                .position(x: x(512 - 330 + 120), y: y(520 - 130 + 120))
                .opacity(glassOpacityL)

            // Right glasses
            RoundedRectangle(cornerRadius: sz(62))
                .trim(from: 0, to: glassProgressR)
                .stroke(Color.white, lineWidth: sz(40))
                .frame(width: sz(240), height: sz(240))
                .position(x: x(512 + 90 + 120), y: y(520 - 130 + 120))
                .opacity(glassOpacityR)

            // Bridge
            RoundedRectangle(cornerRadius: sz(18))
                .fill(Color.white)
                .frame(width: sz(180), height: sz(36))
                .position(x: x(512), y: y(520 - 30 + 18))
                .opacity(bridgeOpacity)

            // Left arm
            RoundedRectangle(cornerRadius: sz(17))
                .fill(Color.white)
                .frame(width: sz(90), height: sz(34))
                .rotationEffect(.degrees(-10))
                .position(x: x(512 - 410 + 45), y: y(520 - 30 + 17))
                .opacity(armsOpacity)

            // Right arm
            RoundedRectangle(cornerRadius: sz(17))
                .fill(Color.white)
                .frame(width: sz(90), height: sz(34))
                .rotationEffect(.degrees(10))
                .position(x: x(512 + 320 + 45), y: y(520 - 30 + 17))
                .opacity(armsOpacity)

            // Left eye white
            Circle()
                .fill(Color.white)
                .frame(width: sz(116), height: sz(116))
                .scaleEffect(eyeScale)
                .position(x: x(512 - 210), y: y(520 - 10))
                .opacity(eyeOpacity)

            // Left pupil
            Circle()
                .fill(purple)
                .frame(width: sz(52), height: sz(52))
                .scaleEffect(x: 1, y: blinkScale)
                .position(x: x(512 - 210), y: y(520 - 10))
                .opacity(pupilOpacity)

            // Right eye white
            Circle()
                .fill(Color.white)
                .frame(width: sz(116), height: sz(116))
                .scaleEffect(eyeScale)
                .position(x: x(512 + 210), y: y(520 - 10))
                .opacity(eyeOpacity)

            // Right pupil
            Circle()
                .fill(purple)
                .frame(width: sz(52), height: sz(52))
                .scaleEffect(x: 1, y: blinkScale)
                .position(x: x(512 + 210), y: y(520 - 10))
                .opacity(pupilOpacity)

            // Mouth
            Ellipse()
                .fill(Color.white)
                .frame(width: sz(140), height: sz(170))
                .position(x: x(512), y: y(520 + 195 + 85) + mouthOffsetY * s)
                .opacity(mouthOpacity)

            // Star
            StarShape()
                .fill(Color.white)
                .frame(width: sz(180), height: sz(180))
                .scaleEffect(starScale)
                .position(x: x(512 + 35), y: y(520 - 285))
                .opacity(starOpacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func startAnimations() {
        withAnimation(.linear(duration: 0.1).delay(0.1)) { glassOpacityL = 1 }
        withAnimation(.linear(duration: 0.6).delay(0.1)) { glassProgressL = 1 }

        withAnimation(.linear(duration: 0.1).delay(0.2)) { glassOpacityR = 1 }
        withAnimation(.linear(duration: 0.6).delay(0.2)) { glassProgressR = 1 }

        withAnimation(.interpolatingSpring(mass: 1, stiffness: 160, damping: 10).delay(0.45)) {
            eyeScale = 1; eyeOpacity = 1
        }

        withAnimation(.easeOut(duration: 0.3).delay(0.55)) { bridgeOpacity = 1; pupilOpacity = 1 }
        withAnimation(.easeOut(duration: 0.3).delay(0.6)) { armsOpacity = 1 }

        withAnimation(.easeOut(duration: 0.4).delay(0.7)) {
            mouthOpacity = 1; mouthOffsetY = 0
        }

        withAnimation(.easeOut(duration: 0.3).delay(0.85)) { starOpacity = 1 }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                starScale = 0.58
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            startBlinkCycle()
            withAnimation(.easeInOut(duration: 1.75).repeatForever(autoreverses: true)) {
                breathOffset = -8
            }
        }
    }

    private func startBlinkCycle() {
        blinkTimer?.invalidate()
        blinkTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.15)) { blinkScale = 0.05 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation(.easeInOut(duration: 0.15)) { blinkScale = 1 }
            }
        }
    }
}

// Star shape
struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX, cy = rect.midY
        let r: CGFloat = min(rect.width, rect.height) / 2
        var path = Path()
        path.move(to: CGPoint(x: cx, y: cy - r))
        path.addCurve(to: CGPoint(x: cx + r, y: cy),
                      control1: CGPoint(x: cx + r * 0.14, y: cy - r * 0.37),
                      control2: CGPoint(x: cx + r * 0.21, y: cy - r * 0.23))
        path.addCurve(to: CGPoint(x: cx, y: cy + r),
                      control1: CGPoint(x: cx + r * 0.21, y: cy + r * 0.23),
                      control2: CGPoint(x: cx + r * 0.14, y: cy + r * 0.37))
        path.addCurve(to: CGPoint(x: cx - r, y: cy),
                      control1: CGPoint(x: cx - r * 0.14, y: cy + r * 0.37),
                      control2: CGPoint(x: cx - r * 0.21, y: cy + r * 0.23))
        path.addCurve(to: CGPoint(x: cx, y: cy - r),
                      control1: CGPoint(x: cx - r * 0.21, y: cy - r * 0.23),
                      control2: CGPoint(x: cx - r * 0.14, y: cy - r * 0.37))
        path.closeSubpath()
        return path
    }
}

#Preview {
    SplashScreenView()
}
