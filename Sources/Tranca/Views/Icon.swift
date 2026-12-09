import SwiftUI

/// Um ícone do Tranca (ver Design/icons). `size` é o tamanho de fonte que o SF Symbol equivalente
/// usaria, então `Image(systemName:).font(.system(size: 14))` vira `Icon(.x, size: 14)` sem mexer no layout.
/// A cor vem do `foregroundStyle` em volta: o detalhe usa a cor cheia e o corpo, a mesma cor a 30%.
struct Icon: View {
    let icon: TrIcon
    var size: CGFloat
    /// Cor própria pro corpo (o círculo do check numa cor e o traço noutra). Sem ela, é a cor do traço a 30%.
    var base: Color?

    init(_ icon: TrIcon, size: CGFloat = 14, base: Color? = nil) {
        self.icon = icon
        self.size = size
        self.base = base
    }

    var body: some View {
        Canvas { ctx, sz in
            let layers = icon.layers
            ctx.scaleBy(x: sz.width / 24, y: sz.height / 24)
            // O corpo vai numa camada só, pra partes que se cruzam não ficarem mais escuras.
            var under = ctx
            if base == nil { under.opacity = 0.3 }
            under.drawLayer { c in
                for p in layers.base { c.fill(p, with: base.map { .color($0) } ?? .foreground) }
            }
            for p in layers.detail { ctx.fill(p, with: .foreground) }
        }
        .frame(width: size * 1.2, height: size * 1.2)
        .accessibilityHidden(true)
    }
}

extension TrIcon {
    /// O ícone já pintado, como imagem. Pra lugares que o AppKit desenha e só aceitam Image,
    /// como o rótulo de um Menu (lá um Canvas não aparece).
    @MainActor func image(size: CGFloat, color: Color) -> Image {
        let r = ImageRenderer(content: Icon(self, size: size).foregroundStyle(color))
        r.scale = NSScreen.main?.backingScaleFactor ?? 2
        return Image(nsImage: r.nsImage ?? NSImage())
    }
}

extension View {
    /// Um pulinho quando `value` muda, no lugar do `.symbolEffect(.bounce)` que só funciona em SF Symbols.
    func bounce<V: Equatable>(on value: V) -> some View { modifier(Bounce(value: value)) }
}

private struct Bounce<V: Equatable>: ViewModifier {
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let still = reduceMotion
        return content.keyframeAnimator(initialValue: 1.0, trigger: value) { view, scale in
            view.scaleEffect(still ? 1 : scale)
        } keyframes: { _ in
            CubicKeyframe(1.18, duration: 0.14)
            SpringKeyframe(1, duration: 0.4, spring: .bouncy)
        }
    }
}
