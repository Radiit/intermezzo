import SwiftUI

/// Today's fact arrives face down, like a card from a fresh pack. It floats with a
/// sheen running over its back until it is tapped. Then it shakes harder and harder
/// (with the phone ticking along), flashes, flips over in 3D and lands as a shiny card:
/// rays turn behind it, sparks fly out and a foil shimmer moves across its face. One
/// tap more adds it to the collection and it drops away. Plays once a day.
/// With Reduce Motion: no shaking, flipping or rays, the face fades in.
/// A gold pack (the fifth stamp on the stamp card) has gold foil, gold rays and a
/// GOLD ribbon, and says that a rewind was earned. A rewind pack opens a missed day.
struct PackReveal: View {
    enum Kind: Equatable {
        case today
        /// Completes a stamp card: the fact comes out gold and a rewind is earned.
        case gold
        /// A missed day, opened with a rewind.
        case rewind(Day)
    }

    let fact: Fact
    /// This fact's place in the collection, from 1.
    let number: Int
    let inCategory: Int
    let categoryTotal: Int
    var kind: Kind = .today
    /// Screenshots only: open by itself after this many seconds, then add it after as many again.
    var autoTap: Double?
    var onDone: () -> Void

    enum Phase { case idle, charging, revealed, leaving }

    @State private var phase = Phase.idle
    @State private var shown = false
    @State private var angle = 0.0
    @State private var shake = 0.0
    @State private var flash = 0.0
    @State private var burst = false
    @State private var tick = 0
    @State private var landed = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let cardSize = CGSize(width: 290, height: 420)

    var body: some View {
        ZStack {
            Color.black.opacity(shown && phase != .leaving ? 0.78 : 0)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.4), value: shown)
                .animation(.easeInOut(duration: 0.4), value: phase)

            if phase == .revealed && !reduceMotion { rays.transition(.opacity) }

            VStack(spacing: 28) {
                Text(caption)
                    .font(.system(.title3, design: .serif, weight: .bold).italic())
                    .foregroundStyle(.white)
                    .contentTransition(.opacity)
                    .opacity(phase == .leaving ? 0 : 1)

                card
                    .onTapGesture { advance() }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(phase == .idle ? "Today's fact, face down" : "#\(number), \(TodayFactStage.leadSentence(of: fact))")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(phase == .idle ? "Opens today's fact" : "Adds it to your collection")

                Button(action: advance) {
                    Text(phase == .idle || phase == .charging ? "Tap to open" : "Add to collection")
                        .font(.headline)
                        .foregroundStyle(phase == .revealed ? Color.black : Color.white)
                        .padding(.horizontal, 28)
                        .frame(height: 50)
                        .background(phase == .revealed ? Color.white : Color.white.opacity(0.14), in: Capsule())
                }
                .opacity(phase == .charging || phase == .leaving ? 0 : 1)
                .disabled(phase == .charging || phase == .leaving)
                .animation(.easeInOut(duration: 0.25), value: phase)

                if isGold {
                    Label("You earned a rewind. Use it on a missed day in Past facts.",
                          systemImage: "clock.arrow.circlepath")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(DSColors.Gold.foil[0])
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .opacity(phase == .revealed ? 1 : 0)
                        .animation(.easeOut(duration: 0.4).delay(0.6), value: phase)
                }
            }

            if !reduceMotion { sparks }

            Color.white.opacity(flash).ignoresSafeArea().allowsHitTesting(false)
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: tick)
        .sensoryFeedback(.success, trigger: landed)
        // A gold card lands twice as hard.
        .sensoryFeedback(.impact(weight: .heavy), trigger: isGold ? landed : 0)
        .onAppear {
            withAnimation(.spring(duration: 0.6, bounce: 0.3)) { shown = true }
            guard let autoTap else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + autoTap) { advance() }
        }
    }

    private var isGold: Bool { kind == .gold }

    private var caption: String {
        switch (phase, kind) {
        case (.idle, .gold), (.charging, .gold): "Five stamps! A gold card"
        case (.idle, .rewind(let day)), (.charging, .rewind(let day)): "Rewind to \(Self.dayText(day))"
        case (.idle, _), (.charging, _): "Today's fact is here"
        case (_, .gold): "Gold card #\(number)"
        case (_, .rewind): "#\(number), back from a missed day"
        default: number == 1 ? "Your first fact!" : "#\(number) for your collection"
        }
    }

    static func dayText(_ day: Day) -> String {
        day.date()?.formatted(.dateTime.month(.abbreviated).day()) ?? day.iso
    }

    /// The card's main color: gold foil for a gold card, the category color otherwise.
    private var tone: Color { isGold ? DSColors.Gold.foil[1] : fact.color }

    // MARK: The card

    private var card: some View {
        let showFront = angle >= 90
        return TimelineView(.animation(paused: phase == .leaving || reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            // Floats and sways gently while it waits.
            let float = phase == .idle && !reduceMotion ? sin(t * 2) * 6 : 0
            let sway = phase == .idle && !reduceMotion ? sin(t * 1.3) * 4 : 0
            ZStack {
                back(t: t).opacity(showFront ? 0 : 1)
                front(t: t)
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                    .opacity(showFront ? 1 : 0)
            }
            .frame(width: cardSize.width, height: cardSize.height)
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .rotation3DEffect(.degrees(sway), axis: (x: 1, y: 0.3, z: 0))
            .rotationEffect(.degrees(shake))
            .offset(y: float)
        }
        .shadow(color: (angle >= 90 ? tone : .black).opacity(0.55), radius: angle >= 90 ? 40 : 18, y: 10)
        .scaleEffect(shown ? (phase == .leaving ? 0.15 : 1) : 0.6)
        .offset(y: phase == .leaving ? 520 : (shown ? 0 : 120))
        .opacity(shown && phase != .leaving ? 1 : 0)
    }

    private func back(t: Double) -> some View {
        ZStack {
            LinearGradient(colors: [tone.mix(with: .black, by: 0.25), tone.mix(with: .black, by: 0.7)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            // A diamond lattice, like the back of a playing card.
            Canvas { context, size in
                let step: CGFloat = 26
                var path = Path()
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                    path.move(to: CGPoint(x: x + size.height, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                context.stroke(path, with: .color(.white.opacity(0.08)), lineWidth: 1)
            }
            VStack(spacing: 14) {
                MezzoBadge(color: fact.color, size: 96)
                    .overlay(Circle().strokeBorder(.white.opacity(0.7), lineWidth: 3))
                Text("INTERMEZZOS")
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .tracking(3)
                    .foregroundStyle(.white.opacity(0.9))
                Text(backLine)
                    .font(.caption.weight(.heavy))
                    .tracking(1.5)
                    .foregroundStyle(.white.opacity(0.6))
            }
            sheen(t: t, strength: isGold ? 0.6 : 0.35)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
            .strokeBorder(isGold ? DSColors.Gold.foil[0] : .white.opacity(0.85), lineWidth: 6)
            .padding(6))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
            .strokeBorder(tone.mix(with: .black, by: 0.5), lineWidth: 6))
    }

    private var backLine: String {
        switch kind {
        case .today: "No. \(Edition.number(for: Day.today()))"
        case .gold: "GOLD · No. \(Edition.number(for: Day.today()))"
        case .rewind(let day): "No. \(Edition.number(for: day)) · \(Self.dayText(day).uppercased())"
        }
    }

    private func front(t: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(fact.categoryName)
                    .font(.caption.weight(.heavy))
                    .tracking(0.6)
                    .textCase(.uppercase)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Text("#\(number)")
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .foregroundStyle(.white)
            }
            FactPhoto(fact: fact, height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(TodayFactStage.leadSentence(of: fact))
                .font(.system(.body, design: .serif, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(6)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack {
                Image(systemName: "square.stack.fill")
                Text("\(inCategory) of \(categoryTotal) in \(fact.categoryName)")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.85))
        }
        .padding(18)
        .frame(width: cardSize.width, height: cardSize.height)
        .background(LinearGradient(colors: [fact.color.mix(with: .black, by: 0.15), fact.color.mix(with: .black, by: 0.6)],
                                   startPoint: .top, endPoint: .bottom))
        .overlay { isGold ? AnyView(goldFoil(t: t)) : AnyView(holo(t: t)) }
        .overlay { sheen(t: t, strength: isGold ? 0.7 : 0.5) }
        .overlay(alignment: .topLeading) { if isGold { goldRibbon } }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
            .strokeBorder(LinearGradient(colors: isGold ? DSColors.Gold.foil + [DSColors.Gold.foil[0]]
                                                       : [.white, fact.color.mix(with: .white, by: 0.5), .white],
                                         startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: isGold ? 8 : 5))
    }

    /// Gold leaf that drifts across the face in place of the rainbow foil.
    private func goldFoil(t: Double) -> some View {
        LinearGradient(colors: DSColors.Gold.foil + DSColors.Gold.foil.reversed(),
                       startPoint: UnitPoint(x: sin(t * 0.7) * 0.5, y: 0),
                       endPoint: UnitPoint(x: 1 + cos(t * 0.5) * 0.5, y: 1))
            .blendMode(.overlay)
            .opacity(reduceMotion ? 0.35 : 0.6)
            .allowsHitTesting(false)
    }

    private var goldRibbon: some View {
        Text("GOLD")
            .font(.caption2.weight(.black))
            .tracking(2)
            .foregroundStyle(DSColors.Gold.foil[3])
            .padding(.horizontal, 40)
            .padding(.vertical, 4)
            .background(LinearGradient(colors: DSColors.Gold.foil, startPoint: .leading, endPoint: .trailing))
            .rotationEffect(.degrees(-45))
            .offset(x: -34, y: 22)
            .allowsHitTesting(false)
    }

    /// Rainbow foil that drifts across the face, like a holo card under a lamp.
    private func holo(t: Double) -> some View {
        AngularGradient(colors: [.red, .orange, .yellow, .green, .cyan, .blue, .purple, .red],
                        center: UnitPoint(x: 0.5 + sin(t * 0.8) * 0.4, y: 0.5 + cos(t * 0.6) * 0.4))
            .blendMode(.overlay)
            .opacity(reduceMotion ? 0.12 : 0.28)
            .allowsHitTesting(false)
    }

    /// A band of light that runs across the card every few seconds.
    private func sheen(t: Double, strength: Double) -> some View {
        GeometryReader { geo in
            let cycle = (t.truncatingRemainder(dividingBy: 3.2)) / 3.2
            let x = (cycle * 2.4 - 0.7) * geo.size.width
            LinearGradient(colors: [.clear, .white.opacity(strength), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: geo.size.width * 0.45)
                .rotationEffect(.degrees(20))
                .offset(x: x)
                .frame(maxHeight: .infinity)
        }
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .opacity(reduceMotion ? 0 : 1)
    }

    // MARK: Around the card

    private var rays: some View {
        TimelineView(.animation) { context in
            let turn = context.date.timeIntervalSinceReferenceDate * 12
            AngularGradient(colors: Array(repeating: [tone.opacity(0.0), tone.mix(with: .white, by: 0.3).opacity(isGold ? 0.75 : 0.55)],
                                          count: isGold ? 12 : 9).flatMap { $0 } + [tone.opacity(0.0)],
                            center: .center)
                .frame(width: 900, height: 900)
                .rotationEffect(.degrees(turn))
                .mask(RadialGradient(colors: [.white, .clear], center: .center, startRadius: 40, endRadius: 380))
        }
        .allowsHitTesting(false)
    }

    private var sparks: some View {
        ZStack {
            let count = isGold ? 30 : 18
            ForEach(0..<count, id: \.self) { i in
                let a = Double(i) / Double(count) * 2 * .pi
                let reach = 190 + Double((i * 37) % 90)
                Image(systemName: i % 3 == 0 ? "sparkle" : "circle.fill")
                    .font(.system(size: i % 3 == 0 ? 22 : 7))
                    .foregroundStyle(i % 2 == 0 ? (isGold ? DSColors.Gold.foil[0] : Color.white) : tone.mix(with: .white, by: 0.4))
                    .offset(x: burst ? cos(a) * reach : 0, y: burst ? sin(a) * reach : 0)
                    .scaleEffect(burst ? 0.4 : 1.2)
                    .opacity(burst ? 0 : (phase == .revealed ? 1 : 0))
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: Steps

    private func advance() {
        switch phase {
        case .idle: open()
        case .revealed: collect()
        case .charging, .leaving: break
        }
    }

    private func open() {
        phase = .charging
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.35)) { angle = 180; phase = .revealed }
            landed += 1
            scheduleAutoCollect()
            return
        }
        // Shakes harder and harder for 0.8 s, one tick of the phone per shake.
        let steps = 8
        for i in 0..<steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.1) {
                let size = 2.0 + Double(i) * 0.9
                withAnimation(.easeInOut(duration: 0.05)) { shake = i % 2 == 0 ? size : -size }
                tick += 1
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(steps) * 0.1) {
            withAnimation(.easeOut(duration: 0.05)) { shake = 0; flash = 0.9 }
            withAnimation(.spring(duration: 0.7, bounce: 0.25)) { angle = 180 }
            withAnimation(.easeOut(duration: 0.6).delay(0.05)) { flash = 0 }
            phase = .revealed
            landed += 1
            withAnimation(.easeOut(duration: 0.9).delay(0.15)) { burst = true }
            scheduleAutoCollect()
        }
    }

    private func scheduleAutoCollect() {
        guard let autoTap else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + autoTap) { advance() }
    }

    private func collect() {
        withAnimation(.easeIn(duration: 0.45)) { phase = .leaving }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { onDone() }
    }
}

/// The one pack on screen, drawn above the tabs by the app (a cover from inside a tab
/// could be held back by other presentations). Today asks for it; the app shows it.
@MainActor
@Observable
final class RevealStage {
    static let shared = RevealStage()

    struct Request: Identifiable {
        let id = UUID()
        let fact: Fact
        let number: Int
        let inCategory: Int
        let categoryTotal: Int
        var kind: PackReveal.Kind = .today
        var autoTap: Double?
        var onDone: () -> Void
    }

    var request: Request?

    private init() {}

    func finish() {
        let done = request?.onDone
        request = nil
        done?()
    }
}

#Preview {
    PackReveal(fact: Fact.mock, number: 15, inCategory: 3, categoryTotal: 14, onDone: {})
}

#Preview("Gold") {
    PackReveal(fact: Fact.mock, number: 20, inCategory: 4, categoryTotal: 14, kind: .gold, onDone: {})
}
