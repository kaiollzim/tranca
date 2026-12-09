import AppKit
import CoreServices
import SwiftUI

/// Primeiro uso: idioma, como funciona, como dar certo, permissões, primeiro bloqueio e comemoração.
/// O Tico é um só e viaja entre as etapas (cada etapa só marca onde ele deve ficar).
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction

    @State private var step = 1
    @State private var forward = true
    @State private var bounce = 0
    @State private var installing = false
    @State private var asking = false
    @State private var browserResults: [(name: String, status: BrowserPermission.Status)] = []
    @State private var picked: Set<PackID> = [.gambling, .social]
    @State private var locked = false
    @State private var browserSkipped = false
    @State private var burst = 0
    // Passo "o seu porquê"
    @State private var whyForm = WhyForm()

    private let total = 8
    private let spring = Animation.spring(response: 0.55, dampingFraction: 0.86)

    var body: some View {
        // Ler o idioma aqui faz a tela inteira se redesenhar quando ele muda.
        let _ = model.lang
        ZStack {
            AuroraBackground()
            card
            if let t = model.toast {
                VStack {
                    Spacer()
                    Toast(text: t).padding(.bottom, 24)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg)
        .foregroundStyle(Theme.text)
    }

    // MARK: Cartão

    private var card: some View {
        VStack(spacing: Space.l + 4) {
            header
            ZStack(alignment: .top) {
                stepContent
                    .id(step)
                    .transition(stepTransition)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            footer
        }
        .padding(.horizontal, 40)
        .padding(.top, 24)
        .padding(.bottom, 28)
        .frame(width: 720, height: 560)
        .overlayPreferenceValue(TicoSlot.self) { slots in
            GeometryReader { geo in
                if let slot = slots[step] {
                    let r = geo[slot.anchor]
                    TicoView(mood: slot.mood, stage: slot.stage, size: slot.size, bounce: bounce)
                        .frame(width: slot.size, height: slot.size)
                        .position(x: r.midX, y: r.midY)
                        .animation(reduceMotion ? nil : .spring(response: 0.62, dampingFraction: 0.8), value: step)
                        .allowsHitTesting(false)
                }
            }
        }
        .overlay { if step == 8 && !leftUndone { SparkleBurst(trigger: burst).allowsHitTesting(false) } }
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Theme.card.opacity(0.96))
                .shadow(color: .black.opacity(0.45), radius: 40, y: 18)
        )
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.08)))
    }

    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let sign: CGFloat = (forward ? 1 : -1) * (direction == .rightToLeft ? -1 : 1)
        return .asymmetric(
            insertion: .offset(x: 48 * sign).combined(with: .opacity),
            removal: .offset(x: -48 * sign).combined(with: .opacity)
        )
    }

    private var header: some View {
        HStack(spacing: Space.l) {
            Group {
                if step > 1 && step < total {
                    Button { go(-1) } label: {
                        Label { Text(L.t("common.back")) } icon: { Icon(direction == .rightToLeft ? .chevronRight : .chevronLeft, size: 12) }
                            .font(.ui(12)).foregroundStyle(Theme.secondary)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .transition(.opacity)
                }
            }
            .frame(width: 72, alignment: .leading)
            HStack(spacing: 6) {
                ForEach(1...total, id: \.self) { i in
                    if i == 7 && leftUndone {
                        PendingSegment()
                    } else {
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.10))
                                Capsule().fill(Theme.brand).frame(width: i <= step ? g.size.width : 0)
                            }
                        }
                        .frame(height: 4)
                    }
                }
            }
            .animation(spring, value: step)
            .accessibilityElement()
            .accessibilityLabel(L.f("step.a11y", step, total))
            Text(leftUndone ? L.t("onb.left.count") : L.f("onb.count", step, total))
                .font(.ui(12)).monospacedDigit().foregroundStyle(leftUndone ? Theme.addictionText : Theme.muted)
                .frame(width: 72, alignment: .trailing)
                .contentTransition(.numericText())
        }
        .frame(height: 20)
    }

    // MARK: Etapas

    @ViewBuilder private var stepContent: some View {
        switch step {
        case 1: language
        case 2: howItWorks
        case 3: tips
        case 4: whyStep
        case 5: guardianPermission
        case 6: browserPermission
        case 7: firstBlock
        default: done
        }
    }

    private var language: some View {
        VStack(alignment: .leading, spacing: Space.l + 2) {
            HStack(alignment: .center, spacing: Space.l) {
                ticoSlot(84, .calm)
                VStack(alignment: .leading, spacing: 4) {
                    TypeText(text: L.t("onb.hi"), font: .ui(15))
                    TypeText(text: L.t("onb.lang.ask"), font: .ui(15), color: Theme.text2, delay: 0.9)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.bubble))
                .stagger(0)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                ForEach(Array(Lang.allCases.enumerated()), id: \.element) { i, l in
                    languageCell(l).stagger(i + 1, step: 0.03)
                }
            }
        }
    }

    private func languageCell(_ l: Lang) -> some View {
        let on = model.lang == l
        return Button {
            guard model.lang != l else { return }
            withAnimation(.easeInOut(duration: 0.25)) { model.lang = l }
            bounce += 1
        } label: {
            // Bandeira em cima e nome embaixo, centralizados: o respiro fica igual
            // dos dois lados e o nome ganha a largura toda do cartão.
            VStack(spacing: 6) {
                Text(l.flag(region: model.region)).font(.system(size: 24))
                    .scaleEffect(on ? 1.12 : 1)
                    .accessibilityHidden(true)
                Text(l.native).font(.ui(14, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    .foregroundStyle(on ? Theme.text : Theme.text2)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background(RoundedRectangle(cornerRadius: 12).fill(on ? Theme.brand.opacity(0.12) : Theme.field))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? Theme.brand : Color.white.opacity(0.06), lineWidth: 1.5))
            // O check fica num selo no canto pra não roubar espaço do nome.
            .overlay(alignment: .topTrailing) {
                if on {
                    Icon(.checkCircle, size: 16, base: Theme.brand)
                        .foregroundStyle(Theme.bg)
                        .background(Circle().fill(Theme.bg).padding(1))
                        .offset(x: 6, y: -6)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: on)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            HStack(spacing: Space.l) {
                ticoSlot(72, .watch)
                Text(L.t("onb.how.title")).font(.ui(24, .bold))
                    .stagger(0)
            }
            VStack(spacing: 10) {
                howRow(Theme.addiction, .navBlock, L.t("kind.addiction"), L.t("onb.how.addiction")).stagger(1)
                howRow(Theme.distraction, .metricRecovered, L.t("kind.distraction"), L.t("onb.how.distraction")).stagger(2)
                howRow(Theme.good, .metricResisted, L.t("onb.how.guardian.title"), L.t("onb.how.guardian")).stagger(3)
            }
        }
    }

    private func howRow(_ c: Color, _ icon: TrIcon, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Icon(icon, size: 16).foregroundStyle(c)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10).fill(c.opacity(0.12)))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.ui(15, .bold))
                Text(text).font(.ui(13)).lineSpacing(3).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.field))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.06)))
    }

    private var tips: some View {
        HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: Space.l) {
                Text(L.t("onb.tips.title")).font(.ui(24, .bold))
                    .stagger(0)
                // As dicas se espalham pela altura que sobra (com limite), em vez de ficarem
                // amontoadas no topo com um vazio embaixo. Em idiomas mais longos o espaço encolhe sozinho.
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(1...5, id: \.self) { i in
                        if i > 1 { Spacer(minLength: 14).frame(maxHeight: 36) }
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(i)").font(.ui(12, .bold)).foregroundStyle(Color(hex: 0xCFC5FF))
                                .frame(width: 24, height: 24).background(Circle().fill(Theme.chip))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L.t("onb.tip\(i).t")).font(.ui(14, .semibold))
                                Text(L.t("onb.tip\(i).d")).font(.ui(12)).lineSpacing(3).foregroundStyle(Theme.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .stagger(i)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
            VStack(spacing: 12) {
                ticoSlot(110, .proud, stage: 3)
                Text(L.t("onb.tips.tico")).font(.ui(12)).foregroundStyle(Theme.text2)
                    .multilineTextAlignment(.center).padding(.horizontal, 14)
            }
            .frame(width: 190)
            .frame(maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.field))
            .stagger(2)
        }
    }

    private var guardianPermission: some View {
        let active = model.connection == .connected
        return HStack(alignment: .center, spacing: 32) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ticoSlot(40, active ? .proud : .calm)
                    pill(L.t("onb.perm1.tag"), Theme.good)
                }
                .stagger(0)
                Text(L.t("onb.guardian.title")).font(.ui(24, .bold)).stagger(1)
                Text(L.t("onb.guardian.body")).font(.ui(14)).lineSpacing(4).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true).stagger(2)
                VStack(alignment: .leading, spacing: 6) {
                    bullet(L.t("onb.guardian.b1"))
                    bullet(L.t("onb.guardian.b2"))
                    bullet(L.t("onb.guardian.b3"))
                }
                .stagger(3)
            }
            ZStack {
                if active {
                    VStack(spacing: 10) {
                        Icon(.checkCircle, size: 56).foregroundStyle(Theme.good)
                            .bounce(on: active)
                        Text(L.t("onb.guardian.done")).font(.ui(15, .semibold))
                    }
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else {
                    MockDialog(icon: "lock.fill", title: L.t("onb.guardian.mock.title"), message: L.t("onb.guardian.mock.body"), password: true)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .frame(width: 250)
            .animation(.spring(response: 0.5, dampingFraction: 0.7), value: active)
            .stagger(2)
        }
        .frame(maxHeight: .infinity)
    }

    private var browserPermission: some View {
        HStack(alignment: .center, spacing: 32) {
            VStack(alignment: .leading, spacing: 14) {
                ticoSlot(40, .watch)
                    .stagger(0)
                Text(L.t("onb.browser.title")).font(.ui(24, .bold)).stagger(1)
                Text(L.t("onb.browser.body")).font(.ui(14)).lineSpacing(4).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true).stagger(2)
                HStack(spacing: 6) {
                    ForEach(["Safari", "Chrome", "Arc", "Brave", "Edge"], id: \.self) { b in
                        let st = browserResults.first { $0.name.localizedCaseInsensitiveContains(b) }?.status
                        HStack(spacing: 4) {
                            if st == .granted { Icon(.check, size: 9).foregroundStyle(Theme.good) }
                            Text(b)
                        }
                        .font(.ui(12))
                        .padding(.horizontal, 10).frame(height: 28)
                        .background(Capsule().fill(st == .granted ? Theme.good.opacity(0.14) : Theme.chip))
                        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: st == .granted)
                    }
                }
                .stagger(3)
                Text(browserResults.isEmpty && !asking ? L.t("onb.browser.note") : (browserResults.allSatisfy { $0.status == .notRunning } ? L.t("onb.browser.none") : L.t("onb.browser.note")))
                    .font(.ui(12)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true).stagger(4)
            }
            MockDialog(icon: nil, title: L.t("onb.browser.mock.title"), message: L.t("onb.browser.mock.body"), password: false)
                .frame(width: 250)
                .stagger(2)
        }
        .frame(maxHeight: .infinity)
    }

    private var firstBlock: some View {
        let packs = model.packs
        let addiction = packs.filter { $0.kind == .addiction && !$0.domains.isEmpty }
        let distraction = packs.filter { [.social, .videos, .shopping].contains($0.id) && !$0.domains.isEmpty }
        return VStack(alignment: .leading, spacing: Space.l) {
            HStack(spacing: 14) {
                ticoSlot(64, .calm)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("onb.first.title")).font(.ui(22, .bold))
                    Text(L.t("onb.first.sub")).font(.ui(13)).foregroundStyle(Theme.secondary)
                }
                .stagger(0)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(L.t("kind.addiction")).font(.ui(12, .semibold)).foregroundStyle(Theme.addictionText)
                HStack(spacing: 10) { ForEach(addiction) { packCard($0) } }
            }
            .stagger(1)
            VStack(alignment: .leading, spacing: 8) {
                Text(L.f("onb.first.distraction", L.schedule(.workdays))).font(.ui(12, .semibold)).foregroundStyle(Theme.distractionText)
                HStack(spacing: 10) { ForEach(distraction) { packCard($0) } }
            }
            .stagger(2)
            if model.connection != .connected {
                Label { Text(L.t("onb.first.needGuardian")) } icon: { Icon(.exclamationTriangle, size: 12) }
                    .font(.ui(12)).foregroundStyle(Theme.addictionText).stagger(3)
            }
        }
    }

    private func packCard(_ p: Preset) -> some View {
        let on = picked.contains(p.id)
        let c = Theme.color(for: p.kind)
        return Button {
            if on { picked.remove(p.id) } else { picked.insert(p.id) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L.presetName(p.id)).font(.ui(14, .bold))
                    Spacer()
                    ZStack {
                        Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1.5).opacity(on ? 0 : 1)
                        Icon(.checkCircle, size: 18).foregroundStyle(c)
                            .scaleEffect(on ? 1 : 0.2).opacity(on ? 1 : 0)
                    }
                    .frame(width: 18, height: 18)
                }
                Text(L.sites(p.domains.count)).font(.ui(12)).foregroundStyle(Theme.secondary)
                Text(p.domains.prefix(4).joined(separator: ", ") + "…").font(.ui(11)).foregroundStyle(Theme.muted).lineLimit(2)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(on ? c.opacity(0.08) : Theme.field))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(on ? c : Color.white.opacity(0.06), lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: on)
        .help(p.domains.joined(separator: ", "))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Chegou ao fim sem trancar nada e sem nenhuma lista de antes: o app ainda não protege nada.
    private var leftUndone: Bool {
        step == total && !locked && (model.state?.lists.isEmpty ?? true)
    }

    @ViewBuilder private var done: some View {
        if leftUndone { doneLater } else { doneLocked }
    }

    /// Final de quem escolheu depois: sem festa, mostra o que falta e leva de volta pra escolher.
    private var doneLater: some View {
        VStack(alignment: .leading, spacing: Space.l + 4) {
            HStack(alignment: .center, spacing: 18) {
                ticoSlot(96, .watch)
                VStack(alignment: .leading, spacing: 6) {
                    Text(L.t("onb.left.title")).font(.ui(24, .bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L.t("onb.left.body")).font(.ui(14)).lineSpacing(4).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .stagger(0)
            }
            VStack(spacing: 0) {
                checkRow(done: true, title: L.t("onb.left.lang"), value: "\(model.lang.flag(region: model.region)) \(model.lang.native)")
                    .stagger(1)
                Divider().overlay(Color.white.opacity(0.05))
                checkRow(done: model.connection == .connected, title: L.t("onb.left.guardian"),
                         value: model.connection == .connected ? L.t("onb.left.on") : L.t("onb.left.off"))
                    .stagger(2)
                Divider().overlay(Color.white.opacity(0.05))
                checkRow(done: !browserSkipped, title: L.t("onb.left.time"),
                         value: browserSkipped ? L.t("onb.left.time.skipped") : L.t("onb.left.on"))
                    .stagger(3)
                Divider().overlay(Color.white.opacity(0.05))
                Button { go(-1) } label: {
                    HStack(spacing: 12) {
                        Circle().strokeBorder(Theme.addiction, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                            .frame(width: 20, height: 20)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("onb.left.first")).font(.ui(14, .bold))
                            Text(L.t("onb.left.first.sub")).font(.ui(12)).foregroundStyle(Theme.addictionText)
                        }
                        Spacer(minLength: 8)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 60)
                    .background(Theme.addiction.opacity(0.08))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .stagger(4)
            }
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.field))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.06)))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { bounce += 1 }
    }

    private func checkRow(done: Bool, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            if done {
                Icon(.checkCircle, size: 20, base: Theme.good)
                    .foregroundStyle(Theme.ink)
            } else {
                Icon(.minusCircle, size: 20)
                    .foregroundStyle(Theme.faint)
            }
            Text(title).font(.ui(14, .semibold)).foregroundStyle(done ? Theme.text : Theme.text2)
            Spacer(minLength: 8)
            Text(value).font(.ui(13)).foregroundStyle(done ? Theme.secondary : Theme.muted).lineLimit(1)
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .accessibilityElement(children: .combine)
    }

    private var doneLocked: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            ticoSlot(150, .proud)
            Text(L.t("onb.done.title")).font(.ui(28, .bold)).stagger(1)
            Text(locked ? L.t("onb.done.some") : L.t("onb.done.none"))
                .font(.ui(14)).lineSpacing(4).foregroundStyle(Theme.text2).multilineTextAlignment(.center).frame(maxWidth: 440).stagger(2)
            HStack(spacing: 10) {
                pill(L.t("onb.done.goal"), Theme.good)
                if model.connection == .connected { pill(L.t("guardian.on"), Theme.muted) }
            }
            .stagger(3)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .onAppear { burst += 1; bounce += 1 }
    }

    // MARK: O seu porquê

    private var whyStep: some View {
        HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("onb.why.title")).font(.ui(24, .bold))
                    Text(L.t("onb.why.sub")).font(.ui(13)).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .stagger(0)
                WhyFields(form: $whyForm)
                    .stagger(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 12) {
                ticoSlot(96, .watch)
                Text(L.t("onb.why.tico")).font(.ui(12)).foregroundStyle(Theme.text2)
                    .multilineTextAlignment(.center).padding(.horizontal, 12)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 160)
            .frame(maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.field))
            .stagger(2)
        }
    }

    private func saveWhy() {
        if whyForm.writingAct { whyForm.commitCustomAct() }
        guard !whyForm.isEmpty else { return }
        model.profileDraft = whyForm.saved
    }

    // MARK: Rodapé

    private var footer: some View {
        HStack(spacing: 12) {
            switch step {
            case 4:
                secondary(L.t("onb.why.skip")) { go(1) }
            case 5 where model.connection != .connected:
                secondary(L.t("onb.later")) { go(1) }
            case 6:
                secondary(L.t("onb.skip")) { browserSkipped = true; go(1) }
            case 7:
                secondary(L.t("onb.first.later")) { locked = false; go(1) }
            case 8 where leftUndone:
                secondary(L.t("onb.left.enter")) { finish() }
            default:
                EmptyView()
            }
            Spacer()
            primaryAction
        }
        .animation(spring, value: step)
    }

    @ViewBuilder private var primaryAction: some View {
        switch step {
        case 1: primary(L.t("common.continue")) { go(1) }
        case 2: primary(L.t("onb.how.cta")) { go(1) }
        case 3: primary(L.t("onb.tips.cta")) { go(1) }
        case 4: primary(L.t("common.continue")) { saveWhy(); go(1) }
        case 5:
            if model.connection == .connected {
                primary(L.t("common.continue")) { go(1) }
            } else {
                primary(installing ? L.t("install.working") : L.t("onb.guardian.title"), busy: installing) { Task { await install() } }
            }
        case 6: primary(asking ? "…" : L.t("onb.browser.allow"), busy: asking) { Task { await askBrowsers() } }
        case 7:
            HoldButton(title: L.t("onb.first.hold"), color: Theme.brand) { Task { await lockFirst() } }
                .disabled(model.connection != .connected || picked.isEmpty)
                .opacity(model.connection != .connected || picked.isEmpty ? 0.5 : 1)
        default:
            if leftUndone {
                primary(L.t("onb.left.cta")) { go(-1) }
            } else {
                primary(L.t("onb.done.cta")) { finish() }
            }
        }
    }

    private func primary(_ title: String, busy: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy { ProgressView().controlSize(.small).tint(Theme.ink) }
                Text(title)
            }
            .frame(minWidth: 168)
        }
        .buttonStyle(PrimaryButtonStyle(height: 44))
        .fixedSize()
        .keyboardShortcut(.defaultAction)
        .disabled(busy)
        .contentTransition(.opacity)
    }

    private func secondary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.plain)
            .font(.ui(13)).foregroundStyle(Theme.muted)
            .padding(.horizontal, 16).frame(height: 44)
            .contentShape(Rectangle())
    }

    // MARK: Ações

    private func go(_ delta: Int) {
        forward = delta > 0
        let next = min(total, max(1, step + delta))
        guard next != step else { return }
        if reduceMotion { step = next } else { withAnimation(spring) { step = next } }
        bounce += 1
    }

    private func install() async {
        installing = true
        if let e = await Installer.install() { model.show(e) }
        try? await Task.sleep(nanoseconds: 700_000_000)
        await model.refresh()
        installing = false
        if model.connection == .connected {
            bounce += 1
            try? await Task.sleep(nanoseconds: 900_000_000)
            if step == 5 { go(1) }
        }
    }

    private func askBrowsers() async {
        asking = true
        browserResults = await BrowserPermission.requestForRunningBrowsers()
        // Só conta como feito se algum navegador deixou; negado ou nenhum aberto vale como pulado.
        browserSkipped = !browserResults.contains { $0.status == .granted }
        asking = false
        bounce += 1
        try? await Task.sleep(nanoseconds: 700_000_000)
        if step == 6 { go(1) }
    }

    /// Cria uma lista por pacote escolhido. Se já existe uma lista daquele pacote, só junta os sites nela.
    private func lockFirst() async {
        var any = false
        for p in model.packs where picked.contains(p.id) && !p.domains.isEmpty {
            let lists = model.state?.lists ?? []
            if let same = lists.first(where: { $0.kind == p.kind && ($0.preset == p.id.rawValue || L.isPresetName($0.name, p.id)) }) {
                let missing = p.domains.filter { !same.domains.contains($0) }
                if missing.isEmpty {
                    any = true
                } else if await model.send(.addDomains(listID: same.id, domains: missing)) {
                    any = true
                }
            } else if await model.send(.addList(name: L.presetName(p.id), kind: p.kind, domains: p.domains,
                                                schedule: p.kind == .distraction ? .workdays : nil, quotaMinutes: 20, preset: p.id.rawValue)) {
                any = true
            }
        }
        locked = any
        go(1)
    }

    private func finish() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.9)) { model.onboarded = true }
    }

    // MARK: Peças

    private func ticoSlot(_ size: CGFloat, _ mood: TicoMood, stage: Int = 0) -> some View {
        Color.clear
            .frame(width: size, height: size)
            .anchorPreference(key: TicoSlot.self, value: .bounds) { [step: TicoSlot.Slot(anchor: $0, size: size, mood: mood, stage: stage)] }
    }

    private func pill(_ text: String, _ c: Color) -> some View {
        Text(text).font(.ui(11, .semibold)).foregroundStyle(c == Theme.muted ? Theme.text2 : c)
            .padding(.horizontal, 10).frame(height: 24)
            .background(Capsule().fill(c.opacity(0.14)))
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Icon(.check, size: 10).foregroundStyle(Theme.good).padding(.top, 3)
            Text(text).font(.ui(13)).lineSpacing(3).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - O Tico viajante

struct TicoSlot: PreferenceKey {
    struct Slot {
        let anchor: Anchor<CGRect>
        let size: CGFloat
        let mood: TicoMood
        let stage: Int
    }
    static var defaultValue: [Int: Slot] = [:]
    static func reduce(value: inout [Int: Slot], nextValue: () -> [Int: Slot]) {
        value.merge(nextValue()) { $1 }
    }
}

// MARK: - Peças animadas

/// Entrada em cascata: cada item aparece um pouquinho depois do anterior.
struct Stagger: ViewModifier {
    let index: Int
    var step: Double = 0.06
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .onAppear {
                guard !reduceMotion else { shown = true; return }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.85).delay(0.12 + Double(index) * step)) { shown = true }
            }
    }
}

extension View {
    func stagger(_ index: Int, step: Double = 0.06) -> some View { modifier(Stagger(index: index, step: step)) }
}

/// Texto que o Tico "digita". O espaço final já fica reservado, então nada pula.
struct TypeText: View {
    let text: String
    var font: Font = .ui(15)
    var color: Color = Theme.text
    var delay: Double = 0.25
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var count = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(text).font(font).opacity(0)
            Text(String(text.prefix(count))).font(font).foregroundStyle(color)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement()
        .accessibilityLabel(text)
        .task(id: text) {
            if reduceMotion { count = text.count; return }
            count = 0
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            while count < text.count && !Task.isCancelled {
                count += 1
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
        }
    }
}

/// Botão que afunda um pouco ao clicar.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Imitação da janela do macOS, flutuando devagar, com um dedinho apontando pro botão.
struct MockDialog: View {
    let icon: String?
    let title: String
    let message: String
    let password: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 8) {
            VStack(alignment: password ? .center : .leading, spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 30)).foregroundStyle(Theme.text2) }
                Text(title).font(.ui(13, .bold)).multilineTextAlignment(password ? .center : .leading)
                Text(message).font(.ui(11)).foregroundStyle(Theme.secondary).multilineTextAlignment(password ? .center : .leading)
                if password {
                    RoundedRectangle(cornerRadius: 6).fill(Theme.card).frame(height: 26)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.white.opacity(0.12)))
                }
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0x3A3B45)).frame(height: 26)
                        .overlay(Text(password ? "" : L.t("onb.mock.deny")).font(.ui(11)).foregroundStyle(Theme.text2))
                    RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0x4F7DFF)).frame(height: 26)
                        .overlay(Text(password ? "" : L.t("onb.mock.allow")).font(.ui(11, .semibold)).foregroundStyle(.white))
                }
                .padding(.top, 4)
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x2B2C33)))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.10)))
            .shadow(color: .black.opacity(0.45), radius: 24, y: 14)
            .modifier(Float(active: !reduceMotion))
            Text(L.t("onb.mock.caption")).font(.ui(11)).foregroundStyle(Theme.muted).padding(.top, 18)
        }
    }

    struct Float: ViewModifier {
        let active: Bool
        func body(content: Content) -> some View {
            if active {
                content.phaseAnimator([false, true]) { v, up in v.offset(y: up ? -5 : 3) } animation: { _ in .easeInOut(duration: 2.4) }
            } else { content }
        }
    }

}

/// Fundo com manchas de luz que andam devagar (cores do app, bem fracas).
struct AuroraBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { g in
            ZStack {
                blob(Theme.brand, 420, phase: 0).position(x: g.size.width * 0.25, y: g.size.height * 0.3)
                blob(Theme.distraction, 360, phase: 1).position(x: g.size.width * 0.78, y: g.size.height * 0.35)
                blob(Theme.addiction, 300, phase: 2).position(x: g.size.width * 0.55, y: g.size.height * 0.85)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func blob(_ c: Color, _ size: CGFloat, phase: Int) -> some View {
        let circle = Circle().fill(c.opacity(0.16)).frame(width: size, height: size).blur(radius: 90)
        if reduceMotion {
            circle
        } else {
            circle.phaseAnimator([0, 1, 2, 3]) { v, p in
                let a = Double((p + phase) % 4) * .pi / 2
                return v.offset(x: cos(a) * 60, y: sin(a) * 40).scaleEffect(p % 2 == 0 ? 1 : 1.12)
            } animation: { _ in .easeInOut(duration: 7) }
        }
    }
}

/// Explosão de brilhos na comemoração. Dura 1,8 s e para (não gasta CPU depois).
struct SparkleBurst: View {
    let trigger: Int
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct P { let angle: Double; let speed: Double; let color: Color; let size: Double; let spin: Double }
    @State private var particles: [P] = (0..<34).map { _ in
        P(angle: .random(in: 0...(2 * .pi)), speed: .random(in: 160...360),
          color: [Theme.addiction, Theme.brand, Theme.good, Theme.distraction, Color(hex: 0xFF9EB5)].randomElement()!,
          size: .random(in: 5...10), spin: .random(in: -6...6))
    }

    var body: some View {
        if reduceMotion { Color.clear } else {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: Date().timeIntervalSince(start) > 1.9)) { ctx in
                Canvas { g, size in
                    let t = ctx.date.timeIntervalSince(start)
                    guard t < 1.8 else { return }
                    let origin = CGPoint(x: size.width / 2, y: size.height * 0.36)
                    for p in particles {
                        let d = p.speed * t * (1 - t / 3.2)
                        let x = origin.x + cos(p.angle) * d
                        let y = origin.y + sin(p.angle) * d + 140 * t * t
                        let alpha = max(0, 1 - t / 1.8)
                        var ctx2 = g
                        ctx2.translateBy(x: x, y: y)
                        ctx2.rotate(by: .radians(p.spin * t))
                        let star = Path { s in
                            let r = p.size, ri = p.size * 0.4
                            for i in 0..<8 {
                                let rr = i % 2 == 0 ? r : ri
                                let a = Double(i) * .pi / 4
                                let pt = CGPoint(x: cos(a) * rr, y: sin(a) * rr)
                                if i == 0 { s.move(to: pt) } else { s.addLine(to: pt) }
                            }
                            s.closeSubpath()
                        }
                        ctx2.fill(star, with: .color(p.color.opacity(alpha)))
                    }
                }
            }
            .onChange(of: trigger) { _, _ in start = Date() }
            .onAppear { start = Date() }
        }
    }
}

// MARK: - Etapa pulada na barra de progresso

/// Segmento vazio com contorno âmbar que pulsa: mostra que essa etapa ficou aberta.
struct PendingSegment: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    var body: some View {
        Capsule().strokeBorder(Theme.addiction, lineWidth: 1)
            .frame(height: 4)
            .opacity(dim ? 0.45 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { dim = true }
            }
    }
}

// MARK: - Permissão de Automação

enum BrowserPermission {
    enum Status { case granted, denied, notRunning, unknown }

    /// Pede ao macOS permissão pra ler a aba de cada navegador aberto. A janela do sistema aparece uma vez por navegador.
    @MainActor static func requestForRunningBrowsers() async -> [(name: String, status: Status)] {
        let ids = Set(BrowserTracker.browsers.map(\.bundleID))
        let running = NSWorkspace.shared.runningApplications.filter { ids.contains($0.bundleIdentifier ?? "") }
        if running.isEmpty { return [("", .notRunning)] }
        var out: [(String, Status)] = []
        for app in running {
            guard let id = app.bundleIdentifier else { continue }
            let st = await Task.detached { ask(id) }.value
            out.append((app.localizedName ?? id, st))
        }
        return out
    }

    private static func ask(_ bundleID: String) -> Status {
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        guard let desc = target.aeDesc else { return .unknown }
        let wild = AEEventClass(typeWildCard)
        let st = AEDeterminePermissionToAutomateTarget(desc, wild, AEEventID(typeWildCard), true)
        switch st {
        case noErr: return .granted
        case -1743: return .denied
        case -600: return .notRunning
        default: return .unknown
        }
    }
}
