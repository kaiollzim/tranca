import AppKit
import SwiftUI

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16
    var fill: AnyShapeStyle = AnyShapeStyle(Theme.card)
    var border: Color = Theme.stroke
    var radius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(border, lineWidth: 1))
    }
}

extension View {
    func card(padding: CGFloat = 16, radius: CGFloat = 16, border: Color = Theme.stroke) -> some View {
        modifier(CardBackground(padding: padding, border: border, radius: radius))
    }

    func card<S: ShapeStyle>(padding: CGFloat = 16, radius: CGFloat = 16, fill: S, border: Color) -> some View {
        modifier(CardBackground(padding: padding, fill: AnyShapeStyle(fill), border: border, radius: radius))
    }
}

struct KindTag: View {
    let kind: BlockKind
    var text: String? = nil

    var body: some View {
        HStack(spacing: 5) {
            Icon(kind == .addiction ? .navBlock : .metricRecovered, size: 10)
            Text(text ?? (kind == .addiction ? L.t("kind.addiction") : L.t("kind.distraction")))
        }
        .font(.ui(11, .semibold))
        .foregroundStyle(Theme.textColor(for: kind))
        .lineLimit(1)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .frame(minHeight: 22)
        .background(Capsule().fill(Theme.color(for: kind).opacity(kind == .addiction ? 0.14 : 0.12)))
    }
}

struct Bar: View {
    var value: Double
    var color: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule().fill(color)
                    .frame(width: max(value > 0 ? height : 0, geo.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: height)
        .animation(Theme.spring, value: value)
    }
}

struct HealthBar: View {
    let level: Int
    var segment: CGFloat = 26
    var height: CGFloat = 8

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { i in
                Capsule()
                    .fill(i < level ? (level <= 2 ? Theme.coral : Theme.good) : Color.white.opacity(0.08))
                    .frame(width: segment, height: height)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(L.f("health.a11y", level))
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.ui(13, .semibold)).foregroundStyle(Theme.text1)
    }
}

/// Realce de hover pros botões próprios (no Mac tem ponteiro: sem isso o botão parece morto).
struct HoverHighlight: ViewModifier {
    /// Botão preenchido clareia; botão transparente ganha um fundo leve.
    var filled: Bool
    var radius: CGFloat = 12
    @State private var hover = false
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .brightness(filled && hover && isEnabled ? 0.06 : 0)
            .background {
                if !filled {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(Color.white.opacity(hover && isEnabled ? 0.05 : 0))
                }
            }
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hover = h } }
    }
}

extension View {
    func hoverHighlight(filled: Bool = false, radius: CGFloat = 12) -> some View {
        modifier(HoverHighlight(filled: filled, radius: radius))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.brand
    var height: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration, color: color, height: height)
    }

    private struct PrimaryButtonBody: View {
        let configuration: Configuration
        let color: Color
        let height: CGFloat
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.ui(14, .bold))
                .lineLimit(1)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, Space.l)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color))
                .hoverHighlight(filled: true)
                .opacity(isEnabled ? 1 : 0.45)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(Theme.press, value: configuration.isPressed)
                .contentShape(.focusEffect, RoundedRectangle(cornerRadius: 12, style: .continuous))
                .contentShape(Rectangle())
        }
    }
}

struct QuietButtonStyle: ButtonStyle {
    var color: Color = Theme.muted
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(13))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .hoverHighlight()
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(12, .semibold))
            .foregroundStyle(Theme.text2)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.strokeStrong))
            .hoverHighlight(radius: 10)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Pílula selecionável (durações, cotas, sites).
struct Chip: View {
    let label: String
    let selected: Bool
    var tint: Color = Theme.distraction
    var ink: Color = Theme.distractionInk
    var disabled = false
    var height: CGFloat = 34
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.ui(13, .semibold))
                .strikethrough(disabled)
                .foregroundStyle(selected ? ink : (disabled ? Color(hex: 0x5E5E68) : Theme.text1))
                .padding(.horizontal, 14)
                .frame(height: height)
                .background(Capsule().fill(selected ? tint : Theme.chip))
                .brightness(hover && !disabled ? 0.06 : 0)
                .contentShape(Capsule())
                .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hover = h } }
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .animation(Theme.spring, value: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Botão que só confirma segurando 2 segundos.
/// Enquanto segura: a cor enche o botão da esquerda pra direita, uma linha clara contorna a borda
/// e o brilho cresce. No fim, o cadeado fecha com um pulinho e o trackpad dá um toque.
/// O tamanho nunca muda (os três textos dividem o mesmo espaço) e mexer o ponteiro não cancela.
/// Funciona também pelo teclado: segurar Espaço ou Return com o botão em foco.
struct HoldButton: View {
    let title: String
    var color: Color = Theme.brand
    var duration: Double = 2
    /// Largura mínima. O botão cresce pra caber o título, mas não muda de largura enquanto segura.
    var minWidth: CGFloat = 0
    let action: () -> Void

    @State private var pressing = false
    @State private var progress: CGFloat = 0
    @State private var done = false
    @State private var hold: Task<Void, Never>?
    @State private var hover = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

    var body: some View {
        HStack(spacing: 8) {
            Icon(done ? .navBlock : .lockOpen, size: 14)
                .bounce(on: done)
                .frame(width: 18)
            // Os três textos ocupam o mesmo lugar: o botão tem sempre a largura do maior.
            ZStack {
                Text(title).opacity(!pressing && !done ? 1 : 0)
                Text(L.t("hold.keep")).opacity(pressing && !done ? 1 : 0)
                Text(L.t("hold.done")).opacity(done ? 1 : 0)
            }
            .lineLimit(1)
        }
        .font(.ui(14, .bold))
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 22)
        .frame(minWidth: minWidth)
        .frame(height: 44)
        .background {
            ZStack(alignment: .leading) {
                shape.fill(color.opacity(pressing || done ? 0.45 : 0.85))
                GeometryReader { g in
                    Rectangle().fill(color)
                        .frame(width: g.size.width * progress)
                        // Brilho na ponta da cor, andando junto.
                        .overlay(alignment: .trailing) {
                            LinearGradient(colors: [.white.opacity(0), .white.opacity(0.5)], startPoint: .leading, endPoint: .trailing)
                                .frame(width: 22)
                                .opacity(pressing && progress < 1 ? 1 : 0)
                        }
                }
            }
            .clipShape(shape)
        }
        // Linha clara contornando o botão conforme enche.
        .overlay {
            shape.trim(from: 0, to: progress)
                .stroke(.white.opacity(done ? 0 : 0.85), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .padding(1)
        }
        .brightness(hover && isEnabled && !pressing ? 0.05 : 0)
        .shadow(color: color.opacity(reduceMotion ? 0 : 0.55 * progress), radius: 4 + 14 * progress)
        .scaleEffect(done && !reduceMotion ? 1.04 : 1)
        .animation(.spring(duration: 0.35, bounce: 0.45), value: done)
        .opacity(isEnabled ? 1 : 0.45)
        .contentShape(shape)
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hover = h } }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in if !pressing && !done { start() } }
                .onEnded { _ in release() }
        )
        .focusable(isEnabled)
        .contentShape(.focusEffect, shape)
        .onKeyPress(keys: [.space, .return], phases: [.down, .up]) { press in
            guard isEnabled else { return .ignored }
            if press.phase == .down { if !pressing && !done { start() } } else { release() }
            return .handled
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(title)
        .accessibilityHint(L.t("hold.hint"))
        .accessibilityAction { if isEnabled { action() } }
        .onDisappear { hold?.cancel() }
    }

    private func start() {
        guard isEnabled else { return }
        pressing = true
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        let remaining = duration
        withAnimation(.linear(duration: remaining)) { progress = 1 }
        hold?.cancel()
        hold = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            guard !Task.isCancelled, pressing else { return }
            complete()
        }
    }

    private func release() {
        guard pressing, !done else { return }
        hold?.cancel()
        hold = nil
        pressing = false
        // Soltou antes: a cor escorre de volta.
        withAnimation(.spring(duration: 0.4, bounce: 0)) { progress = 0 }
    }

    private func complete() {
        pressing = false
        done = true
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { action() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            withAnimation(.easeOut(duration: 0.25)) { done = false; progress = 0 }
        }
    }
}

struct SpeechBubble: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.ui(12))
            .foregroundStyle(Theme.text1)
            .multilineTextAlignment(.center)
            .lineSpacing(2)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.bubble))
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.opacity)
    }
}

struct StepBar: View {
    let step: Int
    let total: Int
    let color: Color
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { i in
                Capsule().fill(i < step ? color : Color.white.opacity(0.10)).frame(height: 4)
            }
        }
        .animation(Theme.spring, value: step)
        .accessibilityElement()
        .accessibilityLabel(L.f("step.a11y", step, total))
    }
}

/// Anel de contagem regressiva.
struct CountdownRing: View {
    let progress: Double
    let color: Color
    var lineWidth: CGFloat = 8

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.07), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
        }
    }
}

struct FieldStyle: ViewModifier {
    var invalid = false
    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.ui(13))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.field))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(invalid ? Theme.coral : Color.white.opacity(0.12), lineWidth: invalid ? 1.5 : 1))
    }
}

extension View {
    func field(invalid: Bool = false) -> some View { modifier(FieldStyle(invalid: invalid)) }
}

/// Seletor segmentado no estilo do app (o do sistema vem azul e rouba o destaque do botão principal).
struct Segmented<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, label in
                let on = selection == value
                Button { selection = value } label: {
                    Text(label)
                        .font(.ui(12, .semibold))
                        .foregroundStyle(on ? Theme.text : Theme.secondary)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(on ? Color(hex: 0x3A3B45) : .clear))
                        .hoverHighlight(radius: 7)
                        .lineLimit(1)
                        .fixedSize()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.chip))
        .animation(Theme.spring, value: selection)
    }
}

/// Título de etapa numerada, com uma dica logo abaixo (perto do que ela explica).
struct StepTitle: View {
    let number: Int
    let title: String
    var hint: String? = nil
    var done = false

    var body: some View {
        HStack(alignment: .top, spacing: Space.s) {
            Text("\(number)")
                .font(.ui(11, .bold)).monospacedDigit()
                .foregroundStyle(done ? Theme.ink : Theme.secondary)
                .frame(width: 20, height: 20)
                .background(Circle().fill(done ? Theme.brand : Theme.chip))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.ui(14, .semibold))
                if let hint { Text(hint).font(.ui(12)).foregroundStyle(Theme.muted) }
            }
        }
        .animation(Theme.spring, value: done)
    }
}

/// Várias métricas num cartão só, separadas por divisórias (lei de Miller + proximidade).
struct MetricStrip: View {
    struct Item: Identifiable {
        let id = UUID()
        let icon: TrIcon
        let color: Color
        let title: String
        let value: String
        var foot: String? = nil
        var footColor: Color = Theme.muted
    }
    let items: [Item]
    /// O número que a tela existe pra mostrar: maior. Os outros ficam menores.
    var emphasis: Int? = nil
    var trailing: (title: String, action: () -> Void)? = nil

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                if i > 0 { Rectangle().fill(Color.white.opacity(0.06)).frame(width: 1).padding(.vertical, Space.xs) }
                VStack(alignment: .leading, spacing: Space.xs) {
                    let strong = emphasis == nil || emphasis == i
                    Text(item.title)
                        .font(.ui(12)).foregroundStyle(Theme.secondary)
                    Text(item.value)
                        .font(.ui(strong ? 30 : 20, strong ? .bold : .semibold))
                        .foregroundStyle(strong ? Theme.text : Theme.text2)
                        .monospacedDigit().contentTransition(.numericText())
                        .lineLimit(1).minimumScaleFactor(0.7)
                    if let f = item.foot { Text(f).font(.ui(11)).foregroundStyle(item.footColor) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Space.l)
            }
            if let t = trailing {
                Button(action: t.action) {
                    Text(t.title).font(.ui(12, .semibold)).foregroundStyle(Color(hex: 0xCFC5FF))
                        .padding(.horizontal, 12).frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.brand.opacity(0.10)))
                        .hoverHighlight(radius: 8)
                        .fixedSize()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, Space.m)
            }
        }
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke))
    }
}

/// Aviso curto no rodapé. Entra subindo um pouco e sai só sumindo; com "Reduzir movimento", só aparece e some.
struct Toast: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(text)
            .font(.ui(13, .medium))
            .foregroundStyle(Theme.text)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Capsule().fill(Theme.bubble))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.08)))
            .frame(maxWidth: 560)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .offset(y: 12).combined(with: .opacity), removal: .opacity))
    }
}

/// Botão pequeno de texto dentro de um cartão ("Editar", "Escrever"). Preenchido quando é o convite principal.
struct LinkChipStyle: ButtonStyle {
    var filled = false
    func makeBody(configuration: Configuration) -> some View {
        LinkChipBody(configuration: configuration, filled: filled)
    }
}

private struct LinkChipBody: View {
    let configuration: ButtonStyleConfiguration
    let filled: Bool
    @State private var hover = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: filled ? 10 : 8, style: .continuous)
        configuration.label
            .font(.ui(12, filled ? .bold : .semibold))
            .foregroundStyle(filled ? Color(hex: 0xE4DEFF) : Theme.brandSoft)
            .padding(.horizontal, filled ? 14 : 10)
            .frame(height: filled ? 32 : 28)
            .background(shape.fill(filled ? Theme.brand.opacity(hover ? 0.24 : 0.16) : Color.white.opacity(hover ? 0.06 : 0)))
            .contentShape(shape)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onHover { hover = $0 }
            .fixedSize()
    }
}
