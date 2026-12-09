import AppKit
import SwiftUI

/// Cartão que aparece no canto da tela quando o navegador tenta abrir um site trancado.
/// Mostra o porquê da pessoa, as ações que ela escolheu e, quando faz sentido, "Respirar 1 minuto".
@MainActor
final class BlockCardController {
    private weak var model: AppModel?
    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?
    /// Respirando ou com o mouse em cima: o cartão não some sozinho.
    var busy = false { didSet { if !busy { scheduleHide() } } }

    init(model: AppModel) { self.model = model }

    func show(_ attempt: AttemptEvent, state: GuardianState) {
        guard let model else { return }
        let view = BlockCardView(attempt: attempt, controller: self)
            .trancaLocale(model.lang)
            .environment(model)
            .preferredColorScheme(.dark)
        let host = NSHostingView(rootView: view)
        let size = host.fittingSize
        if panel == nil {
            let p = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.nonactivatingPanel, .borderless],
                            backing: .buffered, defer: false)
            p.isFloatingPanel = true
            p.level = .floating
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true
            p.isMovableByWindowBackground = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel = p
        }
        guard let panel else { return }
        panel.contentView = host
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            // Abaixo da pílula da folga (quando ela existe), no canto de cima à direita.
            let top = f.maxY - 16 - (state.openGrants(at: Date()).isEmpty ? 0 : 108)
            panel.setFrame(NSRect(x: f.maxX - size.width - 16, y: top - size.height, width: size.width, height: size.height), display: true)
        }
        busy = false
        if !panel.isVisible {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.22
                panel.animator().alphaValue = 1
            }
        }
        scheduleHide()
    }

    func hide() {
        hideTask?.cancel()
        guard let panel, panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            panel.animator().alphaValue = 0
        }, completionHandler: { if panel.alphaValue < 0.01 { panel.orderOut(nil) } })
    }

    private func scheduleHide(after seconds: Double = 25) {
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled, let self, !self.busy else { return }
            self.hide()
        }
    }

    func hideSoon() { scheduleHide(after: 2.5) }

    func openUnlock(_ domain: String) {
        hide()
        model?.openMainWindow()
        model?.flow = .unlock(domain: domain)
    }
}

struct BlockCardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let attempt: AttemptEvent
    let controller: BlockCardController

    enum Phase: Equatable { case ask, breathing(Date), breathed, did }
    @State private var phase: Phase = .ask

    private var isV: Bool { attempt.kind == .addiction }

    var body: some View {
        let s = model.state
        let now = Date()
        let tries = s?.stats.attempts.filter { $0.domain == attempt.domain && $0.inApp != true && Calendar.current.isDate($0.date, inSameDayAs: now) }.count ?? 1
        VStack(alignment: .leading, spacing: 14) {
            header(s, tries: tries, now: now)
            if let why = s?.stats.why, !why.isEmpty { saidBox(why, s) }
            if let plan = recentPlan(s, now: now) {
                Label { Text(plan) } icon: { Icon(.lightbulb, size: 12) }
                    .font(.ui(12)).foregroundStyle(Theme.text2)
                    .labelStyle(TintedLabel(color: Theme.brand))
                    .accessibilityLabel(L.t("block.plan") + ": " + plan)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t("block.instead")).font(.ui(12)).foregroundStyle(Theme.secondary)
                ForEach(Array(actions(s).enumerated()), id: \.offset) { i, a in
                    Button { did() } label: {
                        HStack(spacing: 10) {
                            Icon([.actWalk, .actWater, .actMessage, .actBreathe, .actShower, .actRead][i % 6], size: 13)
                                .foregroundStyle([Color(hex: 0x9FE6BD), Color(hex: 0x8FD3FF), Color(hex: 0xCFC5FF)][i % 3])
                                .frame(width: 18)
                            Text(a).font(.ui(13)).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.white.opacity(0.10)))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hoverHighlight(radius: 10)
                }
            }
            if isV || tries >= 3 {
                Button(L.t("block.breathe")) { breathe() }.buttonStyle(PrimaryButtonStyle(height: 40))
            }
            if !isV, let left = quotaLeft(s, now: now), left > 0 {
                Button(L.f("block.quota", L.minutes(left))) { controller.openUnlock(attempt.domain) }
                    .buttonStyle(.plain)
                    .font(.ui(12)).foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .frame(width: 344)
        .overlay { overlay }
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(hex: 0x1E1F26, opacity: 0.97)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.12)))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .foregroundStyle(Theme.text)
        .onHover { h in if phase == .ask { controller.busy = h } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tranca")
    }

    private func header(_ s: GuardianState?, tries: Int, now: Date) -> some View {
        HStack(alignment: .top, spacing: 12) {
            TicoView(mood: .watch, stage: model.tico?.stage ?? 0, size: 48, blanket: model.wearsBlanket)
            VStack(alignment: .leading, spacing: 2) {
                Text(isV ? L.t("block.title.v") : L.f("block.title.d", attempt.domain))
                    .font(.ui(15, .bold)).lineLimit(1).truncationMode(.middle)
                Text(subtitle(s, tries: tries, now: now)).font(.ui(12)).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 4)
            Spacer(minLength: 0)
            Button { controller.hide() } label: {
                Icon(.x, size: 11).foregroundStyle(Theme.secondary)
                    .frame(width: 28, height: 28).background(Circle().fill(Color.white.opacity(0.06)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L.t("common.close"))
        }
    }

    private func subtitle(_ s: GuardianState?, tries: Int, now: Date) -> String {
        // No vício não aparece o nome do site nem quantas vezes: o número soaria como fracasso.
        if isV { return L.t("block.sub.v") }
        let lists = s?.lists.filter { $0.kind == .distraction && $0.domains.contains(attempt.domain) && s?.isActive($0, at: now) == true } ?? []
        let until = lists.compactMap { s?.activeUntil($0, at: now) }.max()
        let when = until.map { L.f("block.until", $0.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(L.locale))) } ?? L.t("block.today")
        return when + " · " + L.f("block.tries", L.n("unit.try", tries))
    }

    private func saidBox(_ why: String, _ s: GuardianState?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("block.said")).font(.ui(11, .semibold)).foregroundStyle(Color(hex: 0xC9B48F))
            Text(why).font(.ui(14)).lineSpacing(2).foregroundStyle(Color(hex: 0xFFE7C2))
                .fixedSize(horizontal: false, vertical: true)
            // A meta aparece só como barra: valor em dinheiro na hora do impulso pode virar "tenho sobrando".
            if isV, let g = s?.stats.goal, let p = s?.goalProgress(at: Date()) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(g.name)
                        Spacer()
                        Text("\(Int((p * 100).rounded()))%").monospacedDigit()
                    }
                    .font(.ui(11)).foregroundStyle(Color(hex: 0xC9B48F))
                    Bar(value: p, color: Theme.addiction, height: 6)
                }
                .padding(.top, 2)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xFFC978).opacity(0.08)))
    }

    @ViewBuilder private var overlay: some View {
        switch phase {
        case .ask:
            EmptyView()
        case let .breathing(start):
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { ctx in
                let t = ctx.date.timeIntervalSince(start)
                let cycle = t.truncatingRemainder(dividingBy: 8)
                let inhale = cycle < 4
                let k = inhale ? cycle / 4 : 1 - (cycle - 4) / 4
                VStack(spacing: 18) {
                    Spacer()
                    Circle()
                        .fill(Theme.brand.opacity(0.22))
                        .overlay(Circle().strokeBorder(Theme.brand, lineWidth: 2))
                        .frame(width: 70 + (reduceMotion ? 40 : 80 * k), height: 70 + (reduceMotion ? 40 : 80 * k))
                        .frame(height: 160)
                    Text(inhale ? L.t("block.in") : L.t("block.out")).font(.ui(17, .semibold))
                    Text(Fmt.clock(max(0, 60 - t))).font(.ui(13)).monospacedDigit().foregroundStyle(Theme.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(hex: 0x1E1F26))
                .onChange(of: t >= 60) { _, done in if done { finishBreathing() } }
            }
        case .breathed, .did:
            VStack(spacing: 12) {
                Spacer()
                TicoView(mood: .proud, stage: model.tico?.stage ?? 0, size: 96, bounce: model.celebrate)
                Text(phase == .did ? L.t("block.did") : L.t("block.breathed"))
                    .font(.ui(15, .semibold)).multilineTextAlignment(.center)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(hex: 0x1E1F26))
            .transition(.opacity)
        }
    }

    private func actions(_ s: GuardianState?) -> [String] {
        if let a = s?.stats.actions, !a.isEmpty { return a }
        return [L.t("act.walk"), L.t("act.water"), L.t("act.text")]
    }

    /// O plano das 3 perguntas aparece na semana seguinte ao lapso.
    private func recentPlan(_ s: GuardianState?, now: Date) -> String? {
        guard let r = s?.stats.lapseReviews?.last, !r.plan.isEmpty, now.timeIntervalSince(r.date) < 7 * 86400 else { return nil }
        return r.plan
    }

    private func quotaLeft(_ s: GuardianState?, now: Date) -> Int? {
        guard let s, s.lists.contains(where: { $0.kind == .distraction && $0.dailyQuotaMinutes > 0 && $0.domains.contains(attempt.domain) }) else { return nil }
        return s.quotaRemainingMinutes(domain: attempt.domain, at: now)
    }

    private func did() {
        withAnimation(.easeOut(duration: 0.2)) { phase = .did }
        model.celebrate += 1
        AccessibilityNotification.Announcement(L.t("block.did")).post()
        controller.busy = false
        controller.hideSoon()
    }

    private func breathe() {
        controller.busy = true
        withAnimation(.easeOut(duration: 0.2)) { phase = .breathing(Date()) }
    }

    private func finishBreathing() {
        withAnimation(.easeOut(duration: 0.2)) { phase = .breathed }
        model.celebrate += 1
        AccessibilityNotification.Announcement(L.t("block.breathed")).post()
        controller.busy = false
        controller.hideSoon()
    }
}

/// Ícone da barra de menu: o Tico em cadeado, monocromático (template), com 4 humores.
enum MenuIcon {
    private static var cache: [MenuMood: NSImage] = [:]

    static func labelKey(_ mood: MenuMood) -> String {
        switch mood {
        case .calm: return "tico.calm"
        case .watch: return "tico.watch"
        case .sleep: return "tico.sleep"
        case .healing: return "tico.healing"
        }
    }

    static func image(_ mood: MenuMood) -> NSImage {
        if let i = cache[mood] { return i }
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.scaleBy(x: 0.9, y: 0.9) // desenho no quadro 20×20 do design
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineCap(.round)
            // Alça
            let shackle = CGMutablePath()
            shackle.move(to: CGPoint(x: 6, y: 8.5))
            shackle.addLine(to: CGPoint(x: 6, y: 6.5))
            shackle.addArc(center: CGPoint(x: 10, y: 6.5), radius: 4, startAngle: .pi, endAngle: 0, clockwise: false)
            shackle.addLine(to: CGPoint(x: 14, y: 8.5))
            ctx.setLineWidth(2)
            ctx.addPath(shackle); ctx.strokePath()
            // Corpo
            ctx.addPath(CGPath(roundedRect: CGRect(x: 3, y: 8, width: 14, height: 10.5), cornerWidth: 4.5, cornerHeight: 4.5, transform: nil))
            ctx.fillPath()
            // O rosto é recortado do corpo.
            ctx.setBlendMode(.clear)
            ctx.setLineWidth(1.1)
            if mood == .sleep {
                ctx.move(to: CGPoint(x: 6.4, y: 12.8)); ctx.addLine(to: CGPoint(x: 8.8, y: 12.8))
                ctx.move(to: CGPoint(x: 11.2, y: 12.8)); ctx.addLine(to: CGPoint(x: 13.6, y: 12.8))
                ctx.strokePath()
            } else {
                ctx.fillEllipse(in: CGRect(x: 6.35, y: 11.35, width: 2.5, height: 2.5))
                ctx.fillEllipse(in: CGRect(x: 11.15, y: 11.35, width: 2.5, height: 2.5))
            }
            if mood == .calm || mood == .healing {
                ctx.move(to: CGPoint(x: 8.4, y: 15.2))
                ctx.addQuadCurve(to: CGPoint(x: 11.6, y: 15.2), control: CGPoint(x: 10, y: 16.6))
                ctx.strokePath()
            }
            if mood == .watch {
                ctx.fillEllipse(in: CGRect(x: 13.4, y: 0, width: 6.8, height: 6.8))
                ctx.setBlendMode(.normal)
                ctx.fillEllipse(in: CGRect(x: 14.4, y: 1, width: 4.8, height: 4.8))
            }
            if mood == .sleep {
                ctx.setBlendMode(.normal)
                ctx.setLineWidth(1)
                ctx.move(to: CGPoint(x: 15.8, y: 0.8)); ctx.addLine(to: CGPoint(x: 18.6, y: 0.8))
                ctx.addLine(to: CGPoint(x: 15.8, y: 3.8)); ctx.addLine(to: CGPoint(x: 18.6, y: 3.8))
                ctx.strokePath()
            }
            if mood == .healing {
                // Curativo na alça.
                ctx.saveGState()
                ctx.translateBy(x: 14.4, y: 4.6)
                ctx.rotate(by: -32 * .pi / 180)
                let r = CGRect(x: -3.6, y: -1.9, width: 7.2, height: 3.8)
                ctx.setBlendMode(.clear)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: 1.9, cornerHeight: 1.9, transform: nil)); ctx.fillPath()
                ctx.setBlendMode(.normal)
                ctx.addPath(CGPath(roundedRect: r.insetBy(dx: 0.6, dy: 0.6), cornerWidth: 1.3, cornerHeight: 1.3, transform: nil)); ctx.fillPath()
                ctx.restoreGState()
            }
            return true
        }
        img.isTemplate = true
        cache[mood] = img
        return img
    }
}
