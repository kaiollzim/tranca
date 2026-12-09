import SwiftUI

struct ListsView: View {
    @Environment(AppModel.self) private var model
    @State private var selectedID: UUID?
    @State private var newSite = ""
    @State private var editing = false
    @State private var draftSchedule = Schedule.workdays
    @State private var draftQuota = 20
    @State private var useSchedule = true
    @State private var confirmDelete = false

    var body: some View {
        let lists = model.state?.lists ?? []
        if lists.isEmpty {
            VStack(spacing: 14) {
                TicoView(mood: .calm, size: 110)
                Text(L.t("lists.empty.title")).font(.ui(20, .bold))
                Text(L.t("lists.empty.body")).font(.ui(13)).foregroundStyle(Theme.secondary)
                Button(L.t("nav.new")) { model.screen = .newBlock }.buttonStyle(PrimaryButtonStyle()).fixedSize()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: 0) {
                listColumn(lists)
                if let list = lists.first(where: { $0.id == selectedID }) ?? lists.first {
                    detail(list).id(list.id)
                }
            }
            .onAppear { if selectedID == nil { selectedID = lists.first(where: { $0.kind == .distraction })?.id ?? lists.first?.id } }
        }
    }

    // MARK: Coluna

    private func listColumn(_ lists: [BlockList]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 3) {
                group(L.t("kind.addiction"), kind: .addiction, lists.filter { $0.kind == .addiction })
                group(L.t("kind.distraction"), kind: .distraction, lists.filter { $0.kind == .distraction }).padding(.top, 12)
                Button { model.screen = .newBlock } label: {
                    Label { Text(L.t("lists.new")) } icon: { Icon(.plus, size: 13) }.font(.ui(13)).foregroundStyle(Theme.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10).frame(height: 34)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(Color.white.opacity(0.14)))
                        .hoverHighlight(radius: 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 26)
        }
        .frame(width: 210)
        .overlay(alignment: .trailing) { Rectangle().fill(Color.white.opacity(0.06)).frame(width: 1) }
    }

    @ViewBuilder
    private func group(_ title: String, kind: BlockKind, _ items: [BlockList]) -> some View {
        Label { Text(title) } icon: { Icon(kind == .addiction ? .navBlock : .metricRecovered, size: 12) }
            .font(.ui(12, .semibold))
            .foregroundStyle(Theme.textColor(for: kind))
            .padding(.horizontal, 10).padding(.bottom, 6)
        if items.isEmpty {
            Text(L.t("common.none")).font(.ui(12)).foregroundStyle(Theme.muted).padding(.horizontal, 10)
        }
        ForEach(items) { l in
            let on = (selectedID ?? model.state?.lists.first?.id) == l.id
            Button { selectedID = l.id; editing = false } label: {
                HStack {
                    Text(l.name).font(.ui(13, on ? .semibold : .regular))
                    Spacer()
                    Text("\(l.domains.count)").font(.ui(12)).foregroundStyle(Theme.muted)
                }
                .foregroundStyle(on ? Theme.text : Theme.text2)
                .padding(.horizontal, 10).frame(height: 34)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? Theme.color(for: kind).opacity(0.14) : .clear))
                .hoverHighlight(radius: 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }

    // MARK: Detalhe

    private func detail(_ list: BlockList) -> some View {
        let now = Date()
        let s = model.state
        let active = s?.isActive(list, at: now) ?? false
        let vicio = list.kind == .addiction
        return ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(list.name).font(.ui(22, .bold))
                    note(vicio ? L.t("lists.note.addiction")
                         : (active ? L.t("lists.note.active")
                            : L.t("lists.note.free")),
                         kind: list.kind, locked: vicio || active)
                    Text(verbatim: L.t("lists.subdomains")).font(.ui(12)).foregroundStyle(Theme.muted)
                }

                VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.s) {
                    TextField(L.t("lists.add.placeholder"), text: $newSite).field().onSubmit { add(list) }
                        .accessibilityLabel(L.t("lists.add.placeholder"))
                    Button(L.t("lists.add")) { add(list) }.buttonStyle(PrimaryButtonStyle(height: 40)).fixedSize()
                }
                .padding(.bottom, Space.s)

                // Grade: as colunas de números e ações têm a largura do conteúdo (cabe em qualquer idioma)
                // e a do site fica com o resto.
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 0) {
                    GridRow {
                        Color.clear.frame(width: 26, height: 1)
                        Text(L.t("col.site"))
                        Text(vicio ? L.t("col.urges") : L.t("col.quota")).gridColumnAlignment(.trailing)
                        Text(vicio ? L.t("col.last") : L.t("col.attempts")).gridColumnAlignment(.trailing)
                        Color.clear.frame(width: 1, height: 1).gridColumnAlignment(.trailing)
                    }
                    .font(.ui(11, .semibold)).foregroundStyle(Theme.muted).lineLimit(1)
                    .frame(minHeight: 34)
                    ForEach(Array(list.domains.enumerated()), id: \.element) { i, d in
                        Divider().overlay(Color.white.opacity(0.05))
                        row(list, domain: d, index: i, active: active)
                    }
                }
                .padding(.horizontal, 14)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.stroke))
                }

                if vicio { presetAdd(list) } else { distractionFooter(list, active: active) }
            }
            .padding(.horizontal, Space.xxl)
            .padding(.top, Space.xl)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.never)
    }

    /// Legenda curta logo abaixo do título (perto do que explica, sem competir com ele).
    private func note(_ text: String, kind: BlockKind, locked: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Icon(locked ? .navBlock : .lockOpen, size: 11).foregroundStyle(Theme.textColor(for: kind))
            Text(text).font(.ui(13)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(_ list: BlockList, domain d: String, index: Int, active: Bool) -> some View {
        let s = model.state
        let now = Date()
        // Cores sem significado: âmbar (vício) e verde (bom) ficam de fora pra não confundir.
        let tints: [Color] = [Theme.distraction, Theme.brand, Color(hex: 0xFF9EB5), Color(hex: 0xCDC3FF)]
        let attempts = s?.stats.attempts.filter { $0.domain == d } ?? []
        let colA: String
        let colB: String
        if list.kind == .addiction {
            // O cabeçalho já diz o que é ("IMPULSOS"): a célula mostra só o número.
            colA = attempts.isEmpty ? "—" : "\(attempts.count)"
            colB = attempts.last.map { relative($0.date) } ?? "—"
        } else {
            let used = Int((s?.quotaUsedSeconds(domain: d, at: now) ?? 0) / 60)
            colA = list.dailyQuotaMinutes > 0 ? L.f("quota.used", used, list.dailyQuotaMinutes) : L.t("quota.none")
            let today = s?.attempts(on: now).filter { $0.domain == d }.count ?? 0
            colB = today == 0 ? "—" : L.f("attempts.today", today)
        }
        let pending = s?.removals.first { $0.domain == d }
        return GridRow {
            Text(String(d.prefix(1)).uppercased())
                .font(.ui(12, .bold)).foregroundStyle(Theme.ink)
                .frame(width: 26, height: 26)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(list.kind == .addiction ? Theme.addiction : tints[index % tints.count]))
                .frame(minHeight: 46)
                .accessibilityHidden(true)
            Text(d).font(.ui(13, .medium)).foregroundStyle(Theme.text).frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(1).truncationMode(.middle).help(d)
            Text(colA).lineLimit(1).fixedSize()
            Text(colB).lineLimit(1).fixedSize()
            Group {
                if list.kind == .addiction {
                    if let p = pending {
                        Button(p.isReady ? L.t("lists.removal.last") : L.t("lists.removal.waiting")) { model.flow = .pendingRemoval(id: p.id) }
                            .buttonStyle(RowActionStyle())
                    } else {
                        Button(L.t("lists.removal.ask")) { model.flow = .removal(listID: list.id, domain: d) }
                            .buttonStyle(RowActionStyle())
                    }
                } else if active {
                    Icon(.navBlock, size: 13).foregroundStyle(Theme.faint).help(L.t("lists.locked.help"))
                } else {
                    Button { Task { await model.send(.removeDomain(listID: list.id, domain: d)) } } label: { Icon(.trash, size: 13) }
                        .buttonStyle(RowActionStyle())
                        .help(L.t("lists.remove.help"))
                        .accessibilityLabel(L.f("lists.remove.a11y", d))
                }
            }
            .buttonStyle(.plain)
            .font(.ui(12))
            .foregroundStyle(Theme.muted)
            .lineLimit(1)
            .fixedSize()
        }
        .font(.ui(12)).foregroundStyle(Theme.secondary).monospacedDigit()
    }

    private func presetAdd(_ list: BlockList) -> some View {
        HStack(spacing: 8) {
            Text(L.t("lists.packs")).font(.ui(12)).foregroundStyle(Theme.muted).fixedSize()
            ForEach(model.packs.filter { $0.kind == .addiction && !$0.domains.isEmpty }) { p in
                Button("+ \(L.presetName(p.id))") { Task { await model.send(.addDomains(listID: list.id, domains: p.domains)) } }
                    .buttonStyle(OutlineButtonStyle()).fixedSize()
                    .help(p.domains.joined(separator: ", "))
            }
        }
    }

    @ViewBuilder
    private func distractionFooter(_ list: BlockList, active: Bool) -> some View {
        FlowLayout(spacing: Space.s) {
            Text(L.t("lists.packs")).font(.ui(12)).foregroundStyle(Theme.muted).frame(height: 32)
            ForEach(model.packs.filter { $0.kind == .distraction && !$0.domains.isEmpty }) { p in
                Button("+ \(L.presetName(p.id))") { Task { await model.send(.addDomains(listID: list.id, domains: p.domains)) } }
                    .buttonStyle(OutlineButtonStyle()).fixedSize()
                    .help(p.domains.joined(separator: ", "))
            }
        }
        if !active {
            if editing {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(L.t("lists.schedule.toggle"), isOn: $useSchedule).toggleStyle(.switch).font(.ui(13))
                    if useSchedule { ScheduleEditor(schedule: $draftSchedule) }
                    HStack { Text(L.t("lists.quota.label")).font(.ui(13)); Spacer(); QuotaPicker(minutes: $draftQuota) }
                    HStack {
                        Button(L.t("common.cancel")) { editing = false }.buttonStyle(OutlineButtonStyle())
                        Spacer()
                        Button(L.t("common.save")) {
                            Task {
                                if await model.send(.updateList(id: list.id, name: list.name, schedule: useSchedule ? draftSchedule : nil, quotaMinutes: draftQuota)) {
                                    editing = false
                                }
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(height: 34)).fixedSize()
                    }
                }
                .card(padding: 16, radius: 14)
            } else {
                HStack {
                    Button(L.t("lists.edit")) {
                        draftSchedule = list.schedule ?? .workdays
                        useSchedule = list.schedule != nil
                        draftQuota = list.dailyQuotaMinutes
                        editing = true
                    }
                    .buttonStyle(OutlineButtonStyle())
                    Spacer()
                    Button(L.t("lists.delete")) { confirmDelete = true }
                        .buttonStyle(.plain).font(.ui(12)).foregroundStyle(Theme.coralText)
                        .padding(.horizontal, 10).frame(height: 32).hoverHighlight(radius: 8)
                        .confirmationDialog(L.f("lists.delete.title", list.name), isPresented: $confirmDelete) {
                            Button(L.t("lists.delete"), role: .destructive) {
                                Task { await model.send(.deleteList(id: list.id)); selectedID = nil }
                            }
                            Button(L.t("common.cancel"), role: .cancel) {}
                        } message: {
                            Text(L.t("lists.delete.body"))
                        }
                }
            }
        }
    }

    private func add(_ list: BlockList) {
        let parts = newSite.split(whereSeparator: { ",; \n".contains($0) }).map(String.init)
        guard !parts.isEmpty else { return }
        Task {
            if await model.send(.addDomains(listID: list.id, domains: parts)) { newSite = "" }
        }
    }

    private func relative(_ date: Date) -> String {
        let days = DayKey.daysBetween(date, Date())
        switch days {
        case 0: return L.t("rel.today")
        case 1: return L.t("rel.yesterday")
        default: return L.f("rel.days", days)
        }
    }
}

/// Ação de linha com alvo de clique confortável (lei de Fitts), discreta até passar o mouse.
struct RowActionStyle: ButtonStyle {
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(12, .medium))
            .foregroundStyle(hover ? Theme.text : Theme.muted)
            .padding(.horizontal, 10)
            .frame(minWidth: 32, minHeight: 30)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(hover || configuration.isPressed ? Color.white.opacity(0.07) : .clear))
            .contentShape(Rectangle())
            .onHover { h in withAnimation(.easeOut(duration: 0.12)) { hover = h } }
    }
}
