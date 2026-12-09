import SwiftUI

enum TicoMood: String {
    case calm, watch, sad, proud, sleep, hurt, healing
}

/// O Tico, desenhado em vetor num quadro de 200×200 (mesmas medidas do design).
/// Respira, pisca, olha pro cursor e dá pulinhos quando `bounce` muda.
struct TicoView: View {
    var mood: TicoMood = .calm
    var stage: Int = 0
    var size: CGFloat = 120
    /// Deslocamento do olhar, de -1 a 1 em cada eixo.
    var look: CGSize = .zero
    var bounce: Int = 0
    /// O cobertor do recomeço (ganho depois das 3 perguntas de um lapso).
    var blanket: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var blink = false
    @State private var jump: CGFloat = 0

    var body: some View {
        ZStack {
            Canvas { ctx, sz in
                let s = sz.width / 200
                ctx.fill(Path(ellipseIn: CGRect(x: 50 * s, y: 179 * s, width: 100 * s, height: 14 * s)), with: .color(.black.opacity(0.28)))
            }
            breathing {
                ZStack {
                    Canvas { ctx, sz in TicoArt.drawBody(ctx, scale: sz.width / 200, mood: mood, stage: stage, blanket: blanket) }
                    Canvas { ctx, sz in TicoArt.drawEyes(ctx, scale: sz.width / 200, mood: mood) }
                        .scaleEffect(x: 1, y: blink ? 0.12 : 1, anchor: UnitPoint(x: 0.5, y: 0.51))
                        .animation(.easeInOut(duration: 0.08), value: blink)
                        .offset(x: look.width * size * 0.025, y: look.height * size * 0.02)
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: look)
                }
            }
            .offset(y: jump)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(TicoArt.label(mood))
        .task(id: mood) {
            guard !reduceMotion, mood != .sleep, mood != .proud else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(Double.random(in: 3.5...6.5) * 1_000_000_000))
                blink = true
                try? await Task.sleep(nanoseconds: 120_000_000)
                blink = false
            }
        }
        .onChange(of: bounce) { _, _ in
            guard !reduceMotion else { return }
            var t = Transaction(animation: .spring(response: 0.22, dampingFraction: 0.55))
            t.disablesAnimations = false
            withTransaction(t) { jump = -size * 0.12 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withTransaction(Transaction(animation: .spring(response: 0.35, dampingFraction: 0.5))) { jump = 0 }
            }
        }
    }

    /// Respiração contínua presa só ao próprio Tico (não vaza pra animação de layout de quem estiver em volta).
    @ViewBuilder
    private func breathing<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        if reduceMotion {
            content()
        } else {
            content().phaseAnimator([false, true]) { view, inhale in
                view.scaleEffect(x: inhale ? 1.025 : 1, y: inhale ? 0.975 : 1, anchor: .bottom)
            } animation: { _ in .easeInOut(duration: 2.1) }
        }
    }
}

enum TicoArt {
    static let lineDark = Color(hex: 0x1A1530)

    static func label(_ mood: TicoMood) -> String {
        switch mood {
        case .calm: return L.t("tico.calm")
        case .watch: return L.t("tico.watch")
        case .sad: return L.t("tico.sad")
        case .proud: return L.t("tico.proud")
        case .sleep: return L.t("tico.sleep")
        case .hurt: return L.t("tico.hurt")
        case .healing: return L.t("tico.healing")
        }
    }

    struct Tone { let body: Color; let belly: Color; let arc: Color; let cheek: Double }

    static func tone(_ mood: TicoMood) -> Tone {
        switch mood {
        case .hurt: return Tone(body: Color(hex: 0x9D96C4), belly: Color(hex: 0xB9B3D9), arc: Color(hex: 0x7A73A6), cheek: 0.2)
        case .healing: return Tone(body: Color(hex: 0xAA9DEB), belly: Color(hex: 0xC6BCF5), arc: Color(hex: 0x8577DB), cheek: 0.4)
        default: return Tone(body: Color(hex: 0xB4A5FF), belly: Color(hex: 0xCDC3FF), arc: Color(hex: 0x8E7CF0), cheek: 0.6)
        }
    }

    // Construtor de caminhos no espaço 200×200.
    final class P {
        var path = Path()
        let s: CGFloat
        init(_ s: CGFloat) { self.s = s }
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        @discardableResult func m(_ x: CGFloat, _ y: CGFloat) -> P { path.move(to: pt(x, y)); return self }
        @discardableResult func l(_ x: CGFloat, _ y: CGFloat) -> P { path.addLine(to: pt(x, y)); return self }
        @discardableResult func q(_ cx: CGFloat, _ cy: CGFloat, _ x: CGFloat, _ y: CGFloat) -> P {
            path.addQuadCurve(to: pt(x, y), control: pt(cx, cy)); return self
        }
        @discardableResult func c(_ c1x: CGFloat, _ c1y: CGFloat, _ c2x: CGFloat, _ c2y: CGFloat, _ x: CGFloat, _ y: CGFloat) -> P {
            path.addCurve(to: pt(x, y), control1: pt(c1x, c1y), control2: pt(c2x, c2y)); return self
        }
        @discardableResult func z() -> P { path.closeSubpath(); return self }
    }

    static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ s: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: (cx - rx) * s, y: (cy - ry) * s, width: rx * 2 * s, height: ry * 2 * s))
    }

    static func rotated(_ p: Path, deg: CGFloat, cx: CGFloat, cy: CGFloat, _ s: CGFloat) -> Path {
        let t = CGAffineTransform(translationX: cx * s, y: cy * s).rotated(by: deg * .pi / 180).translatedBy(x: -cx * s, y: -cy * s)
        return p.applying(t)
    }

    static func stroke(_ ctx: GraphicsContext, _ p: Path, _ color: Color, _ w: CGFloat, _ s: CGFloat) {
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: w * s, lineCap: .round, lineJoin: .round))
    }

    static func drawBody(_ ctx: GraphicsContext, scale s: CGFloat, mood: TicoMood, stage: Int, blanket: Bool = false) {
        let t = tone(mood)
        stroke(ctx, P(s).m(66, 64).c(66, 14, 134, 14, 134, 64).path, t.arc, 14, s)
        ctx.fill(P(s).m(100, 44).c(150, 44, 172, 80, 172, 118).c(172, 160, 140, 182, 100, 182)
            .c(60, 182, 28, 160, 28, 118).c(28, 80, 50, 44, 100, 44).z().path, with: .color(t.body))
        ctx.fill(ellipse(100, 140, 42, 30, s), with: .color(t.belly))
        ctx.fill(ellipse(100, 134, 6.5, 6.5, s), with: .color(t.arc))
        ctx.fill(P(s).m(96, 137).l(104, 137).l(106, 152).l(94, 152).z().path, with: .color(t.arc))
        ctx.fill(ellipse(60, 118, 10, 6, s), with: .color(Color(hex: 0xFF9EB5).opacity(t.cheek)))
        ctx.fill(ellipse(140, 118, 10, 6, s), with: .color(Color(hex: 0xFF9EB5).opacity(t.cheek)))

        let dark = lineDark
        switch mood {
        case .calm:
            stroke(ctx, P(s).m(91, 118).q(100, 126, 109, 118).path, dark, 3.5, s)
        case .watch:
            stroke(ctx, P(s).m(66, 84).l(88, 89).path, dark, 4, s)
            stroke(ctx, P(s).m(134, 84).l(112, 89).path, dark, 4, s)
            stroke(ctx, P(s).m(93, 121).l(107, 121).path, dark, 3.5, s)
        case .sad:
            stroke(ctx, P(s).m(68, 90).l(86, 85).path, dark, 4, s)
            stroke(ctx, P(s).m(132, 90).l(114, 85).path, dark, 4, s)
            stroke(ctx, P(s).m(91, 125).q(100, 117, 109, 125).path, dark, 3.5, s)
            ctx.fill(ellipse(128, 119, 3.5, 5.5, s), with: .color(Color(hex: 0x8FD3FF)))
        case .proud:
            ctx.fill(P(s).m(88, 115).q(100, 134, 112, 115).z().path, with: .color(dark))
            let amber = Color(hex: 0xFFB54D)
            ctx.fill(P(s).m(160, 52).l(163, 61).l(172, 64).l(163, 67).l(160, 76).l(157, 67).l(148, 64).l(157, 61).z().path, with: .color(amber))
            ctx.fill(P(s).m(40, 64).l(42, 69).l(47, 71).l(42, 73).l(40, 78).l(38, 73).l(33, 71).l(38, 69).z().path, with: .color(amber))
        case .sleep:
            ctx.fill(ellipse(100, 121, 3.5, 2.5, s), with: .color(dark))
            let z1 = ctx.resolve(Text("z").font(.system(size: 20 * s, weight: .bold)).foregroundColor(Color(hex: 0xCDC3FF)))
            ctx.draw(z1, at: CGPoint(x: 156 * s, y: 52 * s))
            let z2 = ctx.resolve(Text("z").font(.system(size: 14 * s, weight: .bold)).foregroundColor(Color(hex: 0xCDC3FF).opacity(0.7)))
            ctx.draw(z2, at: CGPoint(x: 170 * s, y: 36 * s))
        case .hurt:
            stroke(ctx, P(s).m(70, 92).l(86, 88).path, dark, 3.5, s)
            stroke(ctx, P(s).m(130, 92).l(114, 88).path, dark, 3.5, s)
            stroke(ctx, P(s).m(89, 125).q(94.5, 120, 100, 125).q(105.5, 130, 111, 125).path, dark, 3.5, s)
            bandage(ctx, x: 118, y: 66, w: 40, h: 15, padX: 131, padW: 14, deg: -28, cx: 138, cy: 74, dots: true, s)
            bandage(ctx, x: 48, y: 144, w: 32, h: 12, padX: 58, padW: 12, deg: 28, cx: 64, cy: 150, dots: false, s)
        case .healing:
            stroke(ctx, P(s).m(93, 120).q(100, 124, 107, 120).path, dark, 3.5, s)
            bandage(ctx, x: 126, y: 68, w: 28, h: 11, padX: 135, padW: 10, deg: -28, cx: 140, cy: 74, dots: false, s)
        }

        if stage >= 1 {
            stroke(ctx, P(s).m(100, 21).l(100, 6).path, Color(hex: 0x5FBF86), 3.5, s)
            let leaf = Color(hex: 0x7EE0A8)
            ctx.fill(P(s).m(100, 10).c(92, 2, 82, 4, 80, 9).c(86, 14, 95, 14, 100, 10).z().path, with: .color(leaf))
            ctx.fill(P(s).m(100, 8).c(107, -1, 118, 0, 121, 5).c(115, 11, 105, 12, 100, 8).z().path, with: .color(leaf))
        }
        if stage >= 2 {
            let pink = Color(hex: 0xFF9EB5)
            ctx.fill(P(s).m(58, 66).l(44, 56).l(46, 78).z().path, with: .color(pink))
            ctx.fill(P(s).m(58, 66).l(72, 54).l(74, 76).z().path, with: .color(pink))
            ctx.fill(ellipse(59, 66, 5.5, 5.5, s), with: .color(Color(hex: 0xFF7A9C)))
        }
        if stage >= 3 {
            let crown = P(s).m(118, 32).l(120, 12).l(129, 22).l(136, 8).l(143, 22).l(152, 12).l(154, 32).z().path
            ctx.fill(rotated(crown, deg: 18, cx: 136, cy: 22, s), with: .color(Color(hex: 0xFFB54D)))
            let band = Path(roundedRect: CGRect(x: 118 * s, y: 30 * s, width: 36 * s, height: 6 * s), cornerRadius: 2 * s)
            ctx.fill(rotated(band, deg: 18, cx: 136, cy: 22, s), with: .color(Color(hex: 0xE89A2E)))
            ctx.fill(rotated(ellipse(136, 24, 2.6, 2.6, s), deg: 18, cx: 136, cy: 22, s), with: .color(Color(hex: 0xFF8A7A)))
        }
        if blanket {
            ctx.fill(P(s).m(28, 140).q(50, 126, 72, 134).q(100, 124, 128, 134).q(150, 126, 172, 140)
                .l(172, 166).q(140, 186, 100, 184).q(60, 186, 28, 166).z().path, with: .color(Color(hex: 0xFFC978)))
            let stripe = Color(hex: 0xFF9EB5).opacity(0.85)
            stroke(ctx, P(s).m(30, 152).q(64, 142, 100, 150).q(136, 142, 170, 152).path, stripe, 5, s)
            stroke(ctx, P(s).m(32, 166).q(66, 158, 100, 164).q(134, 158, 168, 166).path, stripe, 5, s)
        }
    }

    static func bandage(_ ctx: GraphicsContext, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, padX: CGFloat, padW: CGFloat,
                        deg: CGFloat, cx: CGFloat, cy: CGFloat, dots: Bool, _ s: CGFloat) {
        let strip = Path(roundedRect: CGRect(x: x * s, y: y * s, width: w * s, height: h * s), cornerRadius: h / 2 * s)
        ctx.fill(rotated(strip, deg: deg, cx: cx, cy: cy, s), with: .color(Color(hex: 0xF3E3C3)))
        let pad = Path(CGRect(x: padX * s, y: y * s, width: padW * s, height: h * s))
        ctx.fill(rotated(pad, deg: deg, cx: cx, cy: cy, s), with: .color(Color(hex: 0xE6D1A8)))
        if dots {
            for (dx, dy) in [(135.0, 71.0), (141.0, 71.0), (135.0, 76.0), (141.0, 76.0)] {
                ctx.fill(rotated(ellipse(dx, dy, 1.2, 1.2, s), deg: deg, cx: cx, cy: cy, s), with: .color(Color(hex: 0xC9B289)))
            }
        }
    }

    /// Só os olhos (pra piscar e olhar sem mexer no resto).
    static func drawEyes(_ ctx: GraphicsContext, scale s: CGFloat, mood: TicoMood) {
        let dark = lineDark
        let white = Color.white
        switch mood {
        case .calm:
            ctx.fill(ellipse(78, 100, 7, 9, s), with: .color(dark)); ctx.fill(ellipse(122, 100, 7, 9, s), with: .color(dark))
            ctx.fill(ellipse(80.5, 96.5, 2.6, 2.6, s), with: .color(white)); ctx.fill(ellipse(124.5, 96.5, 2.6, 2.6, s), with: .color(white))
        case .watch:
            ctx.fill(ellipse(80, 102, 8.5, 9.5, s), with: .color(dark)); ctx.fill(ellipse(124, 102, 8.5, 9.5, s), with: .color(dark))
            ctx.fill(ellipse(84, 99, 2.8, 2.8, s), with: .color(white)); ctx.fill(ellipse(128, 99, 2.8, 2.8, s), with: .color(white))
        case .sad:
            ctx.fill(ellipse(78, 104, 7, 7.5, s), with: .color(dark)); ctx.fill(ellipse(122, 104, 7, 7.5, s), with: .color(dark))
            ctx.fill(ellipse(79.5, 101.5, 2.2, 2.2, s), with: .color(white)); ctx.fill(ellipse(123.5, 101.5, 2.2, 2.2, s), with: .color(white))
        case .proud:
            stroke(ctx, P(s).m(69, 102).q(78, 91, 87, 102).path, dark, 4, s)
            stroke(ctx, P(s).m(113, 102).q(122, 91, 131, 102).path, dark, 4, s)
        case .sleep:
            stroke(ctx, P(s).m(70, 103).q(78, 109, 86, 103).path, dark, 3.5, s)
            stroke(ctx, P(s).m(114, 103).q(122, 109, 130, 103).path, dark, 3.5, s)
        case .hurt:
            ctx.fill(ellipse(78, 105, 6.5, 5, s), with: .color(dark)); ctx.fill(ellipse(122, 105, 6.5, 5, s), with: .color(dark))
        case .healing:
            ctx.fill(ellipse(78, 102, 6.5, 7.5, s), with: .color(dark)); ctx.fill(ellipse(122, 102, 6.5, 7.5, s), with: .color(dark))
            ctx.fill(ellipse(80, 99, 2.2, 2.2, s), with: .color(white)); ctx.fill(ellipse(124, 99, 2.2, 2.2, s), with: .color(white))
        }
    }
}
