import AppKit
import SwiftUI

/// Novo bloqueio em forma de frase (variação C do canvas).
/// Duas frases, uma de vício e uma de distração, cada uma com um interruptor. As partes coloridas
/// abrem um popover pra mudar. Um segurar só cria as listas das frases ligadas.
/// Nunca abre com as duas ligadas: tirar um site de vício leva 72 h, então ligar a de vício é escolha
/// de quem veio pelo "Proteger agora" ou de quem liga o interruptor.
struct NewBlockView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    enum When { case schedule, now }
    enum Pop: Hashable { case vSites, dSites, when, quota }

    @State private var vOn = false
    @State private var dOn = true
    @State private var vSelected: Set<String> = []
    @State private var dSelected: Set<String> = []
    /// Sites de pacotes prontos que você desmarcou.
    @State private var excluded: Set<String> = []
    /// Sites que você digitou ("Seus sites"), e o texto ainda no campo.
    @State private var vOwn: [String] = []
    @State private var dOwn: [String] = []
    @State private var vText = ""
    @State private var dText = ""
    @State private var when: When = .schedule
    @State private var schedule = Schedule.workdays
    @State private var minutes = 240
    @State private var quota = 20
    @State private var pop: Pop?
    /// Pacote com os sites abertos no popover (um por vez).
    @State private var expanded: String?
    @State private var undo: Undo?
    @State private var fieldMsg: FieldHint?
    @State private var shake = 0
    @State private var pulse: Pulse?
    @FocusState private var fieldFocused: Bool
    /// "+N" aberto: a lista inteira dos seus sites, rolando por dentro.
    @State private var ownOpen = false
    @State private var ownAreaHeight: CGFloat = 0
    /// Onde cada parte clicável está na janela, pra saber quanto espaço sobra embaixo dela na tela.
    @State private var tokenFrame: [Pop: CGRect] = [:]
    /// Altura máxima do popover aberto. Calculada ao abrir e fixa enquanto ele está aberto:
    /// assim o macOS nunca precisa mudar o popover de lugar quando o conteúdo cresce.
    @State private var popRoom: CGFloat = 520
    /// Tamanho da parte clicável quando o popover abriu. O popover fica preso nesse retângulo
    /// (a partir do começo da parte), então não anda quando o texto cresce ou encolhe.
    @State private var popAnchor: [Pop: CGSize] = [:]
    /// Onde cada frase está (0 = vício, 1 = distração) e se a parte aberta começava uma linha.
    @State private var sentenceFrame: [Int: CGRect] = [:]
    @State private var popStartsLine = false
    /// Altura natural da lista de pacotes e do resto ("Seus sites" + Desfazer), por tipo.
    @State private var packsHeight: [BlockKind: CGFloat] = [:]
    @State private var bottomHeight: [BlockKind: CGFloat] = [:]
    /// O último acréscimo foi uma lista colada (entra junta, sem mola).
    @State private var batchEntrance = false
    /// Texto que o próprio app pôs no campo (o que sobrou depois de adicionar). Não conta como digitação.
    @State private var appText: String?
    @State private var working = false
    @State private var prepared = false

    static let ownKey = "own"

    struct Undo: Equatable {
        let domains: [String]
        /// ID do pacote de onde saiu, ou `ownKey`.
        let from: String
        let kind: BlockKind
        let index: Int
        let label: String
        var isBatch = false
        let id = UUID()
    }

    /// Seus sites: até 8 aparecem todos; com mais, os 6 mais novos + "+N". Busca a partir de 10.
    static let ownShow = 6, ownFit = 8, ownFilterAt = 10
    static let ownMaxHeight: CGFloat = 214

    struct FieldHint: Equatable {
        enum Tone { case neutral, info, error }
        let text: String
        let tone: Tone
    }

    /// Algo piscando: um site (chip) ou, no vício, a linha de um pacote.
    struct Pulse: Equatable {
        let key: String
        let n: Int
    }

    struct Option: Identifiable {
        let id: String
        let name: String
        let domains: [String]
        let isPreset: Bool
        let pack: PackID?
    }

    // MARK: Dados

    /// Vício: só pacotes que ainda não estão trancados (o que já está trancado não tem o que mudar).
    /// Distração: suas listas e os pacotes que você ainda não tem.
    private func options(_ kind: BlockKind) -> [Option] {
        let lists = model.state?.lists.filter { $0.kind == kind } ?? []
        var out: [Option] = []
        if kind == .distraction {
            out = lists.map { l in
                Option(id: "list:\(l.id)", name: l.name, domains: l.domains, isPreset: false,
                       pack: PackID.allCases.first { l.preset == $0.rawValue || L.isPresetName(l.name, $0) })
            }
        }
        for p in model.packs where p.kind == kind && !p.domains.isEmpty
            && !lists.contains(where: { $0.preset == p.id.rawValue || L.isPresetName($0.name, p.id) }) {
            out.append(Option(id: "preset:\(p.id.rawValue)", name: L.presetName(p.id), domains: p.domains, isPreset: true, pack: p.id))
        }
        return out
    }

    private func kept(_ o: Option) -> Int { o.isPreset ? o.domains.filter { !excluded.contains($0) }.count : o.domains.count }

    private func ownList(_ kind: BlockKind) -> [String] { kind == .addiction ? vOwn : dOwn }

    private func setOwn(_ kind: BlockKind, _ v: [String]) {
        if kind == .addiction { vOwn = v } else { dOwn = v }
    }

    private func anim(_ a: Animation) -> Animation? { reduceMotion ? nil : a }

    private func pulseN(_ key: String) -> Int { pulse?.key == key ? pulse?.n ?? 0 : 0 }

    private func count(_ kind: BlockKind) -> Int {
        let sel = kind == .addiction ? vSelected : dSelected
        let custom = ownList(kind).count
        return options(kind).filter { sel.contains($0.id) }.reduce(custom) { $0 + kept($1) }
    }

    private var total: Int { (vOn ? count(.addiction) : 0) + (dOn ? count(.distraction) : 0) }

    // MARK: Textos das partes

    private func sitesText(_ kind: BlockKind) -> String {
        let sel = kind == .addiction ? vSelected : dSelected
        var names = options(kind).filter { sel.contains($0.id) }.map(\.name)
        let custom = ownList(kind).count
        if custom > 0 { names.append(L.sites(custom)) }
        guard !names.isEmpty else { return L.t("nb.nothing") }
        let f = ListFormatter()
        f.locale = L.locale
        return f.string(from: names) ?? names.joined(separator: ", ")
    }

    private var whenText: String {
        if when == .now { return L.f("nb.when.now", Self.duration(minutes)) }
        let days = Self.days(schedule)
        if schedule.startMinute == schedule.endMinute { return L.f("nb.when.allday", days) }
        return L.f("nb.when.sched", days, Self.clock(schedule.startMinute), Self.clock(schedule.endMinute))
    }

    private var quotaText: String { quota == 0 ? L.t("nb.quota.none") : L.minutes(quota) }

    static func duration(_ m: Int) -> String { m < 60 ? L.minutes(m) : L.f("unit.h", m / 60) }

    static func days(_ s: Schedule) -> String {
        if s.weekdays == [2, 3, 4, 5, 6] { return L.t("nb.days.work") }
        if s.weekdays.count == 7 { return L.t("nb.days.all") }
        if s.weekdays == [1, 7] { return L.t("nb.days.weekend") }
        if s.weekdays.isEmpty { return L.t("nb.days.none") }
        var cal = Calendar(identifier: .gregorian)
        cal.locale = L.locale
        let short = cal.shortWeekdaySymbols
        let names = [2, 3, 4, 5, 6, 7, 1].filter { s.weekdays.contains($0) }.map { short[$0 - 1] }
        let f = ListFormatter()
        f.locale = L.locale
        return f.string(from: names) ?? names.joined(separator: ", ")
    }

    /// "9h" em português, e o formato de hora do idioma nos outros ("9:00 AM", "09:00").
    static func clock(_ minute: Int) -> String {
        let h = minute / 60, m = minute % 60
        if L.lang == .pt { return m == 0 ? "\(h)h" : "\(h)h\(String(format: "%02d", m))" }
        var c = DateComponents()
        c.hour = h
        c.minute = m
        let date = Calendar(identifier: .gregorian).date(from: c) ?? Date()
        return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(L.locale))
    }

    private var summary: String {
        if !vOn && !dOn { return L.t("nb.sum.none") }
        if total == 0 { return L.t("nb.sum.empty") }
        return "\(L.sites(total)) · \(startsText)"
    }

    private var startsText: String {
        let now = Date()
        if vOn || when == .now || schedule.isActive(at: now) { return L.t("nb.starts.now") }
        let cal = Calendar.current
        let c = cal.dateComponents([.weekday, .hour, .minute], from: now)
        let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        if let wd = c.weekday, schedule.weekdays.contains(wd), minute < schedule.startMinute {
            return L.f("nb.starts.at", Self.clock(schedule.startMinute))
        }
        return L.t("nb.starts.later")
    }

    // MARK: Tela

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                HStack(alignment: .top, spacing: Space.m) {
                    TicoView(mood: .calm, stage: model.tico?.stage ?? 0, size: 64)
                    Text(L.t("nb.bubble"))
                        .font(.ui(13)).lineSpacing(3).foregroundStyle(Theme.text1)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 4,
                                                           bottomTrailingRadius: 14, topTrailingRadius: 14, style: .continuous)
                            .fill(Theme.bubble))
                        .frame(maxWidth: 300, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: Space.xl) {
                    addictionRow
                    distractionRow
                }

                VStack(alignment: .leading, spacing: Space.l) {
                    Text(summary)
                        .font(.ui(14)).foregroundStyle(Theme.text2).monospacedDigit()
                        .contentTransition(reduceMotion ? .identity : .numericText())
                    HoldButton(title: total > 0 ? L.f("nb.hold", L.sites(total)) : L.t("onb.first.hold"),
                               color: vOn && !dOn ? Theme.addiction : Theme.brand, minWidth: 360) {
                        Task { await confirm() }
                    }
                    .fixedSize()
                    .disabled(working || total == 0)
                }
            }
            .padding(Space.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: vOn)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: dOn)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: summary)
        }
        .scrollIndicators(.never)
        .onAppear(perform: prepare)
        .onChange(of: pop) { _, _ in
            // Cada popover começa limpo: sem mensagem, sem Desfazer pendente, pacotes fechados.
            fieldMsg = nil
            undo = nil
            expanded = nil
            ownOpen = false
        }
    }

    private var addictionRow: some View {
        HStack(alignment: .top, spacing: Space.m) {
            Toggle(L.t("nb.sw.v"), isOn: $vOn.animation(reduceMotion ? nil : .easeOut(duration: 0.2)))
                .toggleStyle(SentenceSwitch(tint: Theme.addiction))
            VStack(alignment: .leading, spacing: Space.xs) {
                sentence(L.t("nb.v"), on: vOn, tokens: [.vSites])
                Text(L.t("nb.v.note")).font(.ui(13)).foregroundStyle(Theme.muted)
                    .opacity(vOn ? 1 : 0.4)
            }
        }
        .onChange(of: vOn) { _, on in if !on, pop == .vSites { pop = nil } }
    }

    private var distractionRow: some View {
        HStack(alignment: .top, spacing: Space.m) {
            Toggle(L.t("nb.sw.d"), isOn: $dOn.animation(reduceMotion ? nil : .easeOut(duration: 0.2)))
                .toggleStyle(SentenceSwitch(tint: Theme.distraction))
            // Sem a frase de vício ligada, essa começa sem o "E".
            sentence(L.t(vOn ? "nb.d.and" : "nb.d"), on: dOn, tokens: [.dSites, .when, .quota])
        }
        .onChange(of: dOn) { _, on in if !on, pop != .vSites { pop = nil } }
    }

    /// Monta a frase do idioma. {1}, {2}, {3} viram partes clicáveis, na ordem que o idioma pede.
    private func sentence(_ template: String, on: Bool, tokens: [Pop]) -> some View {
        let pieces = SentencePiece.parse(template, splitChars: L.lang == .zh || L.lang == .ja)
        let row = tokens.first == .vSites ? 0 : 1
        let stay: Bool? = pop.map { tokens.contains($0) } == true ? popStartsLine : nil
        return SentenceLayout(gap: 8, lineSpacing: 6, stayStartsLine: stay) {
            ForEach(pieces) { p in
                Group {
                    switch p.kind {
                    case let .word(w):
                        Text(w)
                    case let .slot(i):
                        if i >= 1, i <= tokens.count { token(tokens[i - 1], enabled: on) }
                    }
                }
                .layoutValue(key: PieceGap.self, value: p.gap)
                .layoutValue(key: PieceGlue.self, value: p.glue)
                .layoutValue(key: PieceBreak.self, value: p.lineBreak)
                .layoutValue(key: PieceStay.self, value: { if case let .slot(i) = p.kind, i >= 1, i <= tokens.count { tokens[i - 1] == pop } else { false } }())
            }
        }
        .font(.ui(30, .semibold))
        .tracking(-0.45)
        .foregroundStyle(Theme.text)
        .opacity(on ? 1 : 0.4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { sentenceFrame[row] = $0 }
        .accessibilityElement(children: .contain)
    }

    private func token(_ p: Pop, enabled: Bool) -> some View {
        let isV = p == .vSites
        let (text, name): (String, String) = switch p {
        case .vSites: (sitesText(.addiction), L.t("nb.tok.vsites"))
        case .dSites: (sitesText(.distraction), L.t("nb.tok.dsites"))
        case .when: (whenText, L.t("nb.tok.when"))
        case .quota: (quotaText, L.t("nb.tok.quota"))
        }
        return SentenceToken(text: text,
                             tint: isV ? Theme.addiction : Theme.distraction,
                             ink: isV ? Color(hex: 0xFFD699) : Color(hex: 0xBFE6FF),
                             open: pop == p) {
            if pop != p {
                popRoom = roomBelow(p)
                if let t = tokenFrame[p], let f = sentenceFrame[p == .vSites ? 0 : 1] {
                    popStartsLine = layoutDirection == .rightToLeft ? abs(t.maxX - f.maxX) < 2 : abs(t.minX - f.minX) < 2
                } else { popStartsLine = false }
            }
            pop = pop == p ? nil : p
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { f in
            tokenFrame[p] = f
            // Só acompanha o tamanho com o popover fechado; aberto, o retângulo fica parado.
            if pop != p { popAnchor[p] = f.size }
        }
        .disabled(!enabled)
        .saturation(enabled ? 1 : 0)
        .accessibilityLabel(L.f("nb.tok.a11y", name, text))
        .popover(isPresented: Binding(get: { pop == p }, set: { if !$0, pop == p { pop = nil } }),
                 attachmentAnchor: popAnchor[p].map { .rect(.rect(CGRect(origin: .zero, size: $0))) } ?? .rect(.bounds),
                 arrowEdge: .bottom) {
            popContent(p)
                .environment(model)
                .foregroundStyle(Theme.text)
                .trancaLocale(model.lang)
                .preferredColorScheme(.dark)
        }
    }

    // MARK: Popovers

    /// Espaço livre na tela embaixo da parte clicável (menos a setinha e uma folga).
    /// O popover nunca fica mais alto que isso, então o macOS não o joga pro lado.
    private func roomBelow(_ p: Pop) -> CGFloat {
        guard let f = tokenFrame[p],
              let w = NSApp.keyWindow ?? NSApp.mainWindow ?? NSApp.windows.first(where: { $0.isVisible && !($0 is NSPanel) }),
              let cv = w.contentView,
              let screen = w.screen else { return 520 }
        let bottom = w.frame.minY + cv.frame.height - f.maxY
        // 60 = distância até a setinha + moldura e sombra do popover + uma folga.
        return min(560, max(300, bottom - screen.visibleFrame.minY - 60))
    }

    @ViewBuilder private func popContent(_ p: Pop) -> some View {
        switch p {
        case .vSites: sitesPop(.addiction)
        case .dSites: sitesPop(.distraction)
        case .when: whenPop
        case .quota: quotaPop
        }
    }

    /// Popover dos sites (Sites A do canvas). Cada pacote abre os sites logo embaixo dele;
    /// clicar num site tira ele, com Desfazer por 5 s. "Seus sites" é um campo onde o que você
    /// digita vira chip (Enter, vírgula ou colar). No vício, os nomes dos pacotes nunca aparecem.
    private func sitesPop(_ kind: BlockKind) -> some View {
        let opts = options(kind)
        let isV = kind == .addiction
        // A altura do popover nunca passa de popRoom: quando os pacotes abertos não cabem,
        // a lista deles rola por dentro e "Seus sites" fica sempre à vista embaixo.
        let natural = packsHeight[kind] ?? (CGFloat(opts.count) * 40 + (isV ? 40 : 0))
        let box = min(natural, max(120, popRoom - (bottomHeight[kind] ?? 140) - Space.m * 2 - Space.s))
        let overflow = natural > box + 1
        return VStack(alignment: .leading, spacing: Space.s) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.s) {
                        if !opts.isEmpty {
                            VStack(spacing: 0) {
                                ForEach(opts) { o in packRow(o, kind).id(o.id) }
                            }
                        }
                        if isV {
                            Text(L.t(opts.isEmpty ? "nb.pop.vlocked" : "nb.pop.vnote"))
                                .font(.ui(12)).foregroundStyle(Theme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, Space.s)
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { packsHeight[kind] = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(overflow ? .automatic : .never)
                .frame(height: box)
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0),
                                           .init(color: .black, location: overflow ? 0.9 : 1),
                                           .init(color: .black.opacity(overflow ? 0 : 1), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .onChange(of: expanded) { _, id in
                    // O pacote que abriu fica à vista, mesmo quando a lista já está rolando.
                    guard let id else { return }
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(320))
                        withAnimation(anim(.snappy(duration: 0.28))) { proxy.scrollTo(id) }
                    }
                }
            }
            VStack(alignment: .leading, spacing: Space.s) {
                ownSection(kind)
                if let u = undo, u.kind == kind {
                    undoBar(u).transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bottomHeight[kind] = $0 }
        }
        .padding(Space.m)
        .frame(width: 420)
        .animation(anim(.snappy(duration: 0.28)), value: expanded)
        .animation(anim(.easeOut(duration: 0.2)), value: undo)
        .animation(anim(.snappy(duration: 0.28)), value: ownOpen)
    }

    private func packRow(_ o: Option, _ kind: BlockKind) -> some View {
        let isV = kind == .addiction
        let tint = Theme.color(for: kind)
        let sel = isV ? $vSelected : $dSelected
        let open = expanded == o.id
        let n = kept(o)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Space.xs) {
                Toggle(isOn: Binding(get: { sel.wrappedValue.contains(o.id) },
                                     set: { if $0 { sel.wrappedValue.insert(o.id) } else { sel.wrappedValue.remove(o.id) } })) {
                    Text(o.name).font(.ui(13, .semibold)).frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.checkbox)
                .tint(tint)
                .padding(.horizontal, Space.s)
                .frame(height: 40)
                .hoverHighlight(radius: 8)
                if isV {
                    // Vício: só a conta. Os nomes desses sites nunca aparecem.
                    HStack(spacing: 6) {
                        Icon(.eyeSlash, size: 11)
                        Text(L.sites(n)).monospacedDigit()
                    }
                    .font(.ui(12)).foregroundStyle(Theme.muted)
                    .padding(.horizontal, 10)
                    .accessibilityElement(children: .combine)
                } else {
                    Button {
                        withAnimation(anim(.snappy(duration: 0.28))) { expanded = open ? nil : o.id; if !open { ownOpen = false } }
                    } label: {
                        HStack(spacing: Space.xs) {
                            Text(L.sites(n)).monospacedDigit()
                                .contentTransition(reduceMotion ? .identity : .numericText())
                            Icon(.chevronDown, size: 10)
                                .rotationEffect(.degrees(open ? 0 : -90))
                        }
                        .font(.ui(12))
                        .foregroundStyle(open ? Theme.text1 : Theme.muted)
                        .padding(.leading, 10).padding(.trailing, 6)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(open ? Theme.bubble : .clear))
                        .hoverHighlight(radius: 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L.f(open ? "nb.pack.hide" : "nb.pack.show", o.name))
                    .accessibilityValue(L.sites(n))
                }
            }
            .background {
                // Vício: a linha do pacote pisca quando você digita um site que já está nele.
                if isV {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.clear)
                        .phaseAnimator([0.0, 1.0, 0.0, 1.0, 0.0], trigger: pulse?.key == o.id ? pulse?.n ?? 0 : 0) { v, p in
                            v.overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tint.opacity(0.16 * p)))
                        } animation: { _ in .easeOut(duration: 0.15) }
                }
            }
            if !isV && open {
                FlowLayout(spacing: 6) {
                    ForEach(o.domains.filter { !excluded.contains($0) }, id: \.self) { d in
                        SiteChip(domain: d, tint: tint, removable: o.isPreset, pulse: pulseN(d)) {
                            remove(d, from: o.id, kind)
                        }
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                    }
                }
                .padding(.leading, 34).padding(.trailing, Space.s).padding(.top, 6).padding(.bottom, Space.s)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    /// "Seus sites" (SitesAMuitos do canvas): o campo numa linha só dele, em cima; os chips embaixo,
    /// o mais novo primeiro. Até 8 aparecem todos; a partir de 9, os 6 mais novos e um "+N" que abre
    /// a lista inteira numa área que rola (máx. 214 pt). A partir de 10, o campo também busca.
    private func ownSection(_ kind: BlockKind) -> some View {
        let own = ownList(kind)
        let newest = Array(own.reversed())
        let tint = Theme.color(for: kind)
        let ink = kind == .addiction ? Color(hex: 0xFFD699) : Color(hex: 0xBFE6FF)
        let text = kind == .addiction ? $vText : $dText
        let q = filterQuery(kind)
        let shown: [String] = q.map { q in newest.filter { $0.contains(q) } }
            ?? (ownOpen || own.count <= Self.ownFit ? newest : Array(newest.prefix(Self.ownShow)))
        let hidden = q == nil && !ownOpen && own.count > Self.ownFit ? own.count - Self.ownShow : 0
        let h = hint(kind)
        let error = h?.tone == .error
        let searchable = own.count >= Self.ownFilterAt
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: Space.s) {
                Text(L.t("nb.own")).font(.ui(13, .semibold))
                Text(q != nil ? L.f("nb.own.of", "\(shown.count)", L.sites(own.count)) : L.sites(own.count))
                    .font(.ui(12)).foregroundStyle(Theme.muted).monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                Spacer()
                if ownOpen && q == nil && own.count > Self.ownFit {
                    Button(L.t("nb.own.less")) { withAnimation(anim(.snappy(duration: 0.28))) { ownOpen = false } }
                        .buttonStyle(.plain)
                        .font(.ui(12, .semibold)).foregroundStyle(ink)
                        .padding(.horizontal, Space.s).frame(height: 24)
                        .hoverHighlight(radius: 6)
                }
            }
            .padding(.leading, Space.s)
            .frame(minHeight: 24)

            HStack(spacing: Space.s) {
                ZStack {
                    Icon(searchable ? .search : .plus, size: 12)
                        .id(searchable)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
                .foregroundStyle(Theme.muted)
                .frame(width: 16)
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: searchable)
                TextField(L.t(searchable ? "nb.add.ph.search" : own.isEmpty ? "nb.add.ph.first" : "nb.add.ph"), text: text)
                    .textFieldStyle(.plain)
                    .font(.ui(13))
                    .focused($fieldFocused)
                    .accessibilityLabel(L.t("nb.own"))
                    .accessibilityHint(h?.text ?? "")
                    .onSubmit { add(kind, text.wrappedValue) }
                    .onKeyPress(.delete) {
                        // Backspace no campo vazio tira o seu site mais novo (com Desfazer).
                        guard text.wrappedValue.isEmpty, let last = ownList(kind).last else { return .ignored }
                        remove(last, from: Self.ownKey, kind)
                        return .handled
                    }
                    .onKeyPress(.escape) {
                        // Esc limpa a busca; com o campo vazio, deixa o popover fechar.
                        guard !text.wrappedValue.isEmpty else { return .ignored }
                        text.wrappedValue = ""
                        fieldMsg = nil
                        return .handled
                    }
                    .onChange(of: text.wrappedValue) { _, v in typed(kind, v) }
            }
            .padding(.horizontal, 10)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.field))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(error ? Theme.coral : fieldFocused ? tint.opacity(0.7) : Color.white.opacity(0.10)))
            .modifier(Shake(animatableData: CGFloat(shake)))
            .contentShape(Rectangle())
            .onTapGesture { fieldFocused = true }

            Text(h?.text ?? " ")
                .font(.ui(12))
                .foregroundStyle(h?.tone == .error ? Theme.coralText : h?.tone == .info ? ink : Theme.muted)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Space.s)
                .frame(minHeight: 18, alignment: .leading)
                .accessibilityHidden(true)

            if !shown.isEmpty || hidden > 0 {
                let chips = FlowLayout(spacing: 6) {
                    ForEach(shown, id: \.self) { d in
                        SiteChip(domain: d, tint: tint, removable: true, pulse: pulseN(d), match: q) {
                            remove(d, from: Self.ownKey, kind)
                        }
                        .transition(batchEntrance
                            ? .asymmetric(insertion: .offset(y: 6).combined(with: .opacity), removal: .scale(scale: 0.85).combined(with: .opacity))
                            : .asymmetric(insertion: .scale(scale: 0.6).combined(with: .opacity), removal: .scale(scale: 0.85).combined(with: .opacity)))
                    }
                    if hidden > 0 {
                        Button {
                            withAnimation(anim(.snappy(duration: 0.28))) { ownOpen = true; expanded = nil }
                        } label: {
                            Text("+\(hidden)")
                                .font(.ui(12, .semibold)).monospacedDigit()
                                .foregroundStyle(ink)
                                .contentTransition(reduceMotion ? .identity : .numericText())
                                .padding(.horizontal, 10).frame(height: 28)
                                .background(Capsule().fill(tint.opacity(0.10)))
                                .hoverHighlight(filled: true, radius: 14)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L.f("nb.own.more.a11y", L.sites(hidden)))
                    }
                }
                if (ownOpen && q == nil) || (q != nil && shown.count > Self.ownFit) {
                    // A lista inteira (ou uma busca com muitos resultados) rola por dentro;
                    // a altura segue o conteúdo até 214 pt.
                    ScrollView {
                        chips.padding(.bottom, 12)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { ownAreaHeight = $0 }
                    }
                    .scrollIndicators(.automatic)
                    .frame(height: min(max(ownAreaHeight, 28), Self.ownMaxHeight))
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0),
                                                 .init(color: .black, location: ownAreaHeight > Self.ownMaxHeight ? 0.92 : 1),
                                                 .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                    .transition(.opacity)
                } else {
                    chips
                }
            }
        }
        .padding(.top, Space.m)
        .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1) }
        .animation(anim(batchEntrance ? .easeOut(duration: 0.24) : .spring(response: 0.3, dampingFraction: 0.7)), value: own)
    }

    /// Texto da busca nos seus sites (só com 10 ou mais e sem mensagem na tela).
    private func filterQuery(_ kind: BlockKind) -> String? {
        guard ownList(kind).count >= Self.ownFilterAt, fieldMsg == nil else { return nil }
        let q = Self.normalize(kind == .addiction ? vText : dText)
        return q.isEmpty ? nil : q
    }

    private func undoBar(_ u: Undo) -> some View {
        let ink = u.kind == .addiction ? Color(hex: 0xFFD699) : Color(hex: 0xBFE6FF)
        return HStack(spacing: Space.s) {
            Text(u.label).lineLimit(1).truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(L.t("nb.undo")) { undoLast() }
                .buttonStyle(.plain)
                .font(.ui(12, .semibold)).foregroundStyle(ink)
                .padding(.horizontal, 10).frame(height: 28)
                .hoverHighlight(radius: 6)
                .contentShape(Rectangle())
        }
        .font(.ui(12)).foregroundStyle(Theme.text1)
        .padding(.leading, Space.m).padding(.trailing, Space.xs)
        .frame(height: 36)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.bubble))
        .overlay(alignment: .bottomLeading) { UndoCountdown(tint: ink).id(u.id) }
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var whenPop: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Segmented(selection: $when, options: [(When.schedule, L.t("new.when.schedule")), (When.now, L.t("new.when.now"))])
            if when == .schedule {
                ScheduleEditor(schedule: $schedule, stacked: true)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach([30, 60, 120, 240, 480, 1440], id: \.self) { m in
                        Chip(label: Self.duration(m), selected: minutes == m, height: 36) { minutes = m }
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            HStack {
                Spacer()
                Button(L.t("nb.pop.done")) { pop = nil }
                    .buttonStyle(SmallButtonStyle(fill: Color(hex: 0x3A3B45)))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Space.l)
        .frame(width: 400)
        .animation(reduceMotion ? nil : Theme.press, value: when)
    }

    private var quotaPop: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            QuotaPicker(minutes: $quota)
            Text(L.t("nb.pop.quota")).font(.ui(12)).foregroundStyle(Theme.muted)
        }
        // Do tamanho do conteúdo: largura fixa cortava os botões ("Nenhu…").
        .fixedSize()
        .padding(Space.l)
    }

    // MARK: Ações

    /// Limpa o que a pessoa colou: tira https://, www., caminho, porta e ponto final.
    /// "https://www.letterboxd.com/film/duna" vira "letterboxd.com".
    static func normalize(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let r = s.range(of: "^[a-z][a-z0-9+.-]*://", options: .regularExpression) { s.removeSubrange(r) }
        if let r = s.range(of: "^www[0-9]?\\.", options: .regularExpression) { s.removeSubrange(r) }
        if let cut = s.firstIndex(where: { "/?#".contains($0) }) { s = String(s[..<cut]) }
        if let r = s.range(of: ":[0-9]+$", options: .regularExpression) { s.removeSubrange(r) }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }

    static func isDomain(_ d: String) -> Bool {
        d.count >= 4 && d.count <= 253
            && d.range(of: "^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z]{2,24}$", options: .regularExpression) != nil
    }

    /// Onde esse site já está: num pacote marcado (com o ID, pra abrir ou piscar) ou, no vício,
    /// numa lista já trancada (só o nome).
    private func owner(of d: String, _ kind: BlockKind) -> (id: String?, name: String)? {
        let sel = kind == .addiction ? vSelected : dSelected
        if let o = options(kind).first(where: { sel.contains($0.id) && $0.domains.contains(d) }) { return (o.id, o.name) }
        if kind == .addiction, let l = model.state?.lists.first(where: { $0.kind == .addiction && $0.domains.contains(d) }) {
            return (nil, l.name)
        }
        return nil
    }

    /// A linha embaixo do campo: a mensagem da última ação ou, enquanto digita, o que o Enter vai fazer.
    private func hint(_ kind: BlockKind) -> FieldHint? {
        if let m = fieldMsg { return m }
        let t = (kind == .addiction ? vText : dText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let d = Self.normalize(t)
        let valid = Self.isDomain(d)
        if valid, let o = owner(of: d, kind) {
            if kind == .distraction, excluded.contains(d) { return FieldHint(text: L.f("nb.add.backHint", d, o.name), tone: .neutral) }
            return FieldHint(text: L.f("nb.add.inShort", o.name), tone: .info)
        }
        if valid, ownList(kind).contains(d) { return FieldHint(text: L.f("nb.add.inShort", L.t("nb.own")), tone: .info) }
        // Buscando nos seus sites: diz quantos achou (e, se é um site novo, que o Enter adiciona).
        if let q = filterQuery(kind) {
            let found = ownList(kind).filter { $0.contains(q) }.count
            if found == 0 {
                let none = L.f("nb.own.none", q)
                return FieldHint(text: valid ? none + ". " + L.f("nb.add.hint", d) : none, tone: .neutral)
            }
            if !valid { return FieldHint(text: L.f("nb.own.found", L.sites(found), q), tone: .neutral) }
        }
        guard valid else { return nil }
        return FieldHint(text: L.f("nb.add.hint", d), tone: .neutral)
    }

    /// Vírgula, ponto e vírgula ou quebra de linha (colar uma lista) transformam o texto em chips.
    private func typed(_ kind: BlockKind, _ v: String) {
        // Mudança feita pelo add(): a mensagem dele tem que continuar na tela.
        if let t = appText, t == v { appText = nil; return }
        appText = nil
        if let i = v.lastIndex(where: { ",;\n".contains($0) }) {
            add(kind, String(v[..<i]), keep: String(v[v.index(after: i)...]))
            return
        }
        if fieldMsg != nil { fieldMsg = nil }
    }

    private func add(_ kind: BlockKind, _ raw: String, keep: String = "") {
        let parts = raw.split(whereSeparator: { " ,;\n\t".contains($0) }).map(String.init)
        var own = ownList(kind)
        var bad: [String] = [], added: [String] = []
        var dups = 0
        var dupMsg: FieldHint?
        for part in parts {
            let d = Self.normalize(part)
            guard Self.isDomain(d) else { bad.append(part); continue }
            if let o = owner(of: d, kind) {
                dups += 1
                if kind == .distraction, let id = o.id, excluded.contains(d) {
                    // Tinha tirado: volta pro pacote.
                    withAnimation(anim(.spring(response: 0.3, dampingFraction: 0.7))) { _ = excluded.remove(d) }
                    expanded = id; ownOpen = false
                    dupMsg = FieldHint(text: L.f("nb.add.returned", d, o.name), tone: .info)
                } else {
                    if kind == .distraction, let id = o.id { expanded = id; ownOpen = false }
                    pulse = Pulse(key: kind == .distraction ? d : (o.id ?? ""), n: (pulse?.n ?? 0) + 1)
                    dupMsg = FieldHint(text: L.f("nb.add.in", d, o.name), tone: .info)
                }
                continue
            }
            if own.contains(d) {
                dups += 1
                // Se o repetido está escondido atrás do "+N", a lista abre pra ele piscar à vista.
                if let i = Array(own.reversed()).firstIndex(of: d), i >= Self.ownShow, own.count > Self.ownFit {
                    ownOpen = true; expanded = nil
                }
                pulse = Pulse(key: d, n: (pulse?.n ?? 0) + 1)
                dupMsg = FieldHint(text: L.f("nb.add.in", d, L.t("nb.own")), tone: .info)
                continue
            }
            own.append(d)
            added.append(d)
        }
        var msg: FieldHint?
        if added.count > 1 {
            // Lista colada: entra tudo de uma vez, com uma frase só e um Desfazer pro lote.
            batchEntrance = true
            withAnimation(anim(.easeOut(duration: 0.24))) { setOwn(kind, own) }
            var t = L.f("nb.add.many", L.sites(added.count))
            if !t.hasSuffix(".") && !t.hasSuffix("。") { t += "." }
            if dups > 0 { t += " " + L.f("nb.add.dups", "\(dups)") }
            if !bad.isEmpty { t += " " + L.f("nb.add.bads", "\(bad.count)") }
            msg = FieldHint(text: t, tone: .info)
            showUndo(Undo(domains: added, from: Self.ownKey, kind: kind, index: 0,
                          label: L.f("nb.batch.undo", L.sites(added.count)), isBatch: true))
            announce(t)
        } else if added.count == 1 {
            batchEntrance = false
            withAnimation(anim(.spring(response: 0.3, dampingFraction: 0.7))) { setOwn(kind, own) }
            announce(L.f("nb.add.added", added[0]))
            if !bad.isEmpty { msg = FieldHint(text: L.t("nb.add.bad"), tone: .error) }
        } else if !bad.isEmpty {
            msg = FieldHint(text: L.t("nb.add.bad"), tone: .error)
            announce(msg!.text)
        } else if let m = dupMsg {
            msg = m
            announce(m.text)
        }
        if msg?.tone == .error { withAnimation(anim(.linear(duration: 0.3))) { shake += 1 } }
        let rest = ([bad.joined(separator: " "), keep].filter { !$0.isEmpty }).joined(separator: " ")
        if rest != (kind == .addiction ? vText : dText) { appText = rest }
        if kind == .addiction { vText = rest } else { dText = rest }
        fieldMsg = msg
    }

    private func showUndo(_ u: Undo) {
        withAnimation(anim(.easeOut(duration: 0.2))) { undo = u }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if undo?.id == u.id { withAnimation(anim(.easeOut(duration: 0.2))) { undo = nil } }
        }
    }

    private func remove(_ d: String, from: String, _ kind: BlockKind) {
        var index = 0
        withAnimation(anim(.snappy(duration: 0.22))) {
            if from == Self.ownKey {
                var own = ownList(kind)
                index = own.firstIndex(of: d) ?? own.count
                own.removeAll { $0 == d }
                setOwn(kind, own)
                if own.count <= Self.ownFit { ownOpen = false }
            } else {
                excluded.insert(d)
            }
        }
        fieldMsg = nil
        showUndo(Undo(domains: [d], from: from, kind: kind, index: index, label: L.f("nb.removed", d)))
        let name = from == Self.ownKey ? L.t("nb.own") : options(kind).first { $0.id == from }?.name ?? ""
        announce(L.f("nb.removed.a11y", d, name))
    }

    private func undoLast() {
        guard let u = undo else { return }
        withAnimation(anim(.spring(response: 0.3, dampingFraction: 0.7))) {
            if u.isBatch {
                setOwn(u.kind, ownList(u.kind).filter { !u.domains.contains($0) })
                if ownList(u.kind).count <= Self.ownFit { ownOpen = false }
            } else if u.from == Self.ownKey, let d = u.domains.first {
                var own = ownList(u.kind)
                if !own.contains(d) { own.insert(d, at: min(u.index, own.count)) }
                setOwn(u.kind, own)
            } else if let d = u.domains.first {
                excluded.remove(d)
            }
            undo = nil
        }
        fieldMsg = nil
        if !u.isBatch, let d = u.domains.first {
            let name = u.from == Self.ownKey ? L.t("nb.own") : options(u.kind).first { $0.id == u.from }?.name ?? ""
            announce(L.f("nb.add.returned", d, name))
        }
    }

    private func announce(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }

    /// Escolhas iniciais: a frase ligada vem de onde a pessoa clicou; os pacotes já vêm marcados.
    private func prepare() {
        guard !prepared else { return }
        prepared = true
        vOn = model.newBlockStart == .addiction
        dOn = !vOn
        model.newBlockStart = .distraction
        vSelected = Set(options(.addiction).map(\.id))
        let d = options(.distraction)
        let main = d.filter { $0.pack == .social || $0.pack == .videos }
        dSelected = Set((main.isEmpty ? Array(d.prefix(1)) : main).map(\.id))
    }

    private func confirm() async {
        guard total > 0 else {
            model.show(L.t("nb.sum.empty"))
            return
        }
        working = true
        defer { working = false }
        if vOn, count(.addiction) > 0 {
            guard await commit(.addiction) != nil else { return }
        }
        if dOn, count(.distraction) > 0 {
            guard let ids = await commit(.distraction) else { return }
            if when == .now {
                guard await model.send(.startSession(listIDs: ids, minutes: minutes)) else { return }
            }
        }
        pop = nil
        model.celebrate += 1
        model.screen = .home
    }

    /// Cria as listas de um tipo (um pacote vira uma lista) e devolve os IDs. nil se o guardião recusou.
    private func commit(_ kind: BlockKind) async -> [UUID]? {
        let sel = kind == .addiction ? vSelected : dSelected
        let custom = ownList(kind)
        let sched: Schedule? = (kind == .distraction && when == .schedule) ? schedule : nil
        var ids: [UUID] = []
        var existing: [BlockList] = []

        for o in options(kind) where sel.contains(o.id) {
            if o.id.hasPrefix("list:"), let id = UUID(uuidString: String(o.id.dropFirst(5))), let l = model.state?.list(id) {
                ids.append(id); existing.append(l)
            } else if let pid = o.pack, o.isPreset {
                let domains = o.domains.filter { !excluded.contains($0) }
                guard !domains.isEmpty else { continue }
                guard await model.send(.addList(name: L.presetName(pid), kind: kind, domains: domains, schedule: sched,
                                                quotaMinutes: quota, preset: pid.rawValue)) else { return nil }
                if let l = model.state?.lists.last(where: { $0.preset == pid.rawValue }) { ids.append(l.id) }
            }
        }
        if !custom.isEmpty {
            if let mine = model.state?.lists.first(where: { $0.name == L.t("list.mine") && $0.kind == kind }) {
                guard await model.send(.addDomains(listID: mine.id, domains: custom)) else { return nil }
                ids.append(mine.id); existing.append(mine)
            } else {
                guard await model.send(.addList(name: L.t("list.mine"), kind: kind, domains: custom, schedule: sched, quotaMinutes: quota)) else { return nil }
                if let l = model.state?.lists.last(where: { $0.name == L.t("list.mine") && $0.kind == kind }) { ids.append(l.id) }
            }
        }
        if kind == .distraction {
            for l in existing {
                let newSchedule = when == .schedule ? schedule : l.schedule
                if newSchedule != l.schedule || quota != l.dailyQuotaMinutes {
                    await model.send(.updateList(id: l.id, name: l.name, schedule: newSchedule, quotaMinutes: quota), quiet: when == .now)
                }
            }
        }
        return ids
    }
}

// MARK: Peças da frase

/// Uma palavra ou uma parte clicável da frase, com o espaço e a quebra de linha antes dela.
struct SentencePiece: Identifiable {
    enum Kind { case word(String), slot(Int) }
    let id: String
    let kind: Kind
    /// Tem espaço antes (no idioma).
    let gap: Bool
    /// Fica colada na peça anterior, sem quebrar a linha entre as duas (pontuação, sufixos).
    let glue: Bool
    /// Começa uma linha nova (\n no texto).
    let lineBreak: Bool

    private static let punctuation = Set(",.;:!?。、,،؛…)」』")

    /// `splitChars`: chinês e japonês não usam espaço, então cada caractere pode quebrar a linha.
    static func parse(_ s: String, splitChars: Bool) -> [SentencePiece] {
        var out: [SentencePiece] = []
        var seen: [String: Int] = [:]
        var word = ""
        var space = false, brk = false

        func add(_ kind: Kind, key: String, punct: Bool = false) {
            let n = seen[key, default: 0]
            seen[key] = n + 1
            let afterPiece = !out.isEmpty && !space && !brk
            let glue = afterPiece && (punct || !splitChars)
            out.append(SentencePiece(id: "\(key)#\(n)", kind: kind, gap: space, glue: glue, lineBreak: brk))
            space = false
            brk = false
        }
        func flush() {
            guard !word.isEmpty else { return }
            add(.word(word), key: word, punct: word.allSatisfy { punctuation.contains($0) })
            word = ""
        }

        var chars = Array(s)[...]
        while let c = chars.first {
            chars = chars.dropFirst()
            if c == "{", let close = chars.firstIndex(of: "}"), let n = Int(String(chars[chars.startIndex..<close])) {
                flush()
                add(.slot(n), key: "{\(n)}")
                chars = chars[chars.index(after: close)...]
            } else if c == "\n" {
                flush(); brk = true; space = false
            } else if c == " " {
                flush(); if !brk { space = true }
            } else if splitChars {
                flush()
                word = String(c)
                flush()
            } else {
                word.append(c)
            }
        }
        flush()
        return out
    }
}

private struct PieceGap: LayoutValueKey { static let defaultValue = false }
private struct PieceGlue: LayoutValueKey { static let defaultValue = false }
private struct PieceBreak: LayoutValueKey { static let defaultValue = false }
/// Parte com o popover aberto: fica na linha onde estava quando ele abriu (se não couber, encurta
/// com "…" em vez de pular de linha), pra o popover preso nela não andar.
private struct PieceStay: LayoutValueKey { static let defaultValue = false }

/// Coloca as peças da frase em linhas, como texto corrido: quebra entre palavras, respeita \n
/// e não separa a pontuação da peça anterior. Cada linha centraliza as peças na vertical.
struct SentenceLayout: Layout {
    var gap: CGFloat = 8
    var lineSpacing: CGFloat = 6

    /// Se a parte com popover aberto começava uma linha quando ele abriu (nil = nenhuma aberta aqui).
    var stayStartsLine: Bool? = nil

    private struct Line { var items: [(index: Int, size: CGSize, x: CGFloat)] = []; var height: CGFloat = 0; var width: CGFloat = 0 }

    private func lines(_ width: CGFloat, _ subviews: Subviews) -> [Line] {
        var out: [Line] = [Line()]
        for (i, v) in subviews.enumerated() {
            var s = v.sizeThatFits(.unspecified)
            s.width = min(s.width, width)
            let spacing = v[PieceGap.self] ? gap : 0
            var line = out[out.count - 1]
            var fits = line.width + spacing + s.width <= width
            var breakHere = v[PieceBreak.self] || (!fits && !v[PieceGlue.self])
            if v[PieceStay.self], let starts = stayStartsLine {
                // Popover aberto: mantém a linha de quando abriu.
                breakHere = v[PieceBreak.self] || starts
                if !breakHere, !line.items.isEmpty, !fits {
                    s.width = max(0, width - line.width - spacing)
                    fits = true
                }
            }
            if !line.items.isEmpty && breakHere {
                out.append(Line())
                line = Line()
            }
            let x = line.items.isEmpty ? 0 : line.width + spacing
            line.items.append((i, s, x))
            line.width = x + s.width
            line.height = max(line.height, s.height)
            out[out.count - 1] = line
        }
        return out
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let ls = lines(width, subviews)
        let h = ls.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(0, ls.count - 1))
        let w = ls.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? w, height: h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(bounds.width, subviews) {
            for item in line.items {
                subviews[item.index].place(at: CGPoint(x: bounds.minX + item.x, y: y + (line.height - item.size.height) / 2),
                                           proposal: ProposedViewSize(item.size))
            }
            y += line.height + lineSpacing
        }
    }
}

/// Parte clicável da frase: fundo leve, sublinhado tracejado e uma setinha de abrir.
struct SentenceToken: View {
    let text: String
    let tint: Color
    let ink: Color
    let open: Bool
    let action: () -> Void
    @State private var hover = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(text).lineLimit(1).truncationMode(.tail)
                Icon(.chevronDown, size: 14)
                    .rotationEffect(.degrees(open ? 180 : 0))
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 8, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 8)
                    .fill(tint.opacity(open ? 0.22 : hover && isEnabled ? 0.18 : 0.10))
            )
            .overlay(alignment: .bottom) {
                HLine()
                    .stroke(tint.opacity(0.65), style: StrokeStyle(lineWidth: 2, dash: open ? [] : [5, 4]))
                    .frame(height: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(text)
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }
        .animation(.easeOut(duration: 0.15), value: open)
        .accessibilityAddTraits(open ? .isSelected : [])
    }
}

private struct HLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

/// Interruptor da frase: 44 × 26 com área de clique de 52 × 44.
struct SentenceSwitch: ToggleStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(configuration.isOn ? tint : Color(hex: 0x3A3B45))
                .frame(width: 44, height: 26)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(Theme.text).frame(width: 20, height: 20).padding(3)
                }
                .frame(width: 52, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 2)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// Um site em forma de chip. O chip inteiro é o botão de tirar (28 pt de altura, não só o ×).
struct SiteChip: View {
    let domain: String
    let tint: Color
    var removable = true
    /// Muda pra piscar o chip duas vezes ("já está aqui").
    var pulse = 0
    /// Trecho buscado, em destaque no nome.
    var match: String? = nil
    let action: () -> Void
    @State private var hover = false

    private var name: Text {
        guard let m = match, let r = domain.range(of: m) else { return Text(domain) }
        return Text(domain[..<r.lowerBound])
            + Text(domain[r]).fontWeight(.bold).foregroundColor(tint == Theme.addiction ? Color(hex: 0xFFD699) : Color(hex: 0xBFE6FF))
            + Text(domain[r.upperBound...])
    }

    var body: some View {
        let on = hover && removable
        let label = HStack(spacing: 6) {
            name.lineLimit(1).truncationMode(.middle)
            if removable {
                Icon(.x, size: 9)
                    .foregroundStyle(on ? Theme.text : Theme.muted)
                    .frame(width: 16, height: 16)
                    .background(Circle().fill(on ? Color(hex: 0x4A4B57) : .clear))
            }
        }
        .font(.ui(12))
        .foregroundStyle(Theme.text)
        .padding(.leading, 10).padding(.trailing, removable ? 6 : 10)
        .frame(height: 28)
        .frame(maxWidth: 190)
        .background(Capsule().fill(on ? Color(hex: 0x33343D) : Theme.bubble))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.06)))
        .phaseAnimator([0.0, 1.0, 0.0, 1.0, 0.0], trigger: pulse) { v, p in
            v.overlay(Capsule().strokeBorder(tint.opacity(p), lineWidth: 2))
                .shadow(color: tint.opacity(0.5 * p), radius: 6 * p)
                .scaleEffect(1 + 0.06 * p)
        } animation: { _ in .easeOut(duration: 0.15) }
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }

        if removable {
            Button(action: action) { label.contentShape(Capsule()) }
                .buttonStyle(.plain)
                .help(L.f("nb.chip.remove", domain))
                .accessibilityLabel(L.f("nb.chip.remove", domain))
        } else {
            label
        }
    }
}

/// Tremida curta do campo quando o texto não é um site (±6 pt, 2 vaivéns).
struct Shake: GeometryEffect {
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 6 * sin(animatableData * .pi * 4), y: 0))
    }
}

/// Traço fino no pé do Desfazer que encolhe em 5 s, mostrando quanto tempo falta.
struct UndoCountdown: View {
    let tint: Color
    @State private var left: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Rectangle().fill(tint.opacity(0.45))
            .frame(height: 2)
            .scaleEffect(x: left, anchor: .leading)
            .onAppear { if !reduceMotion { withAnimation(.linear(duration: 5)) { left = 0 } } }
            .accessibilityHidden(true)
    }
}

/// Botão pequeno dos popovers ("Pronto", "Ver e tirar algum site").
struct SmallButtonStyle: ButtonStyle {
    var fill: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(12, .semibold))
            .foregroundStyle(Theme.text1)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(fill))
            .hoverHighlight(filled: true, radius: 8)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(Theme.press, value: configuration.isPressed)
            .fixedSize()
    }
}

/// Quebra linha automaticamente (pílulas de listas).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 600
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > width, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += s.width + spacing
            row = max(row, s.height)
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            row = max(row, s.height)
        }
    }
}
