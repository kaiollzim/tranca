import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var look: CGSize = .zero
    @State private var ticoCenter: CGPoint = .zero

    var body: some View {
        let now = Date()
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l + 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L.t("nav.home")).font(.ui(22, .bold))
                    Spacer()
                    Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(L.locale)))
                        .font(.ui(12)).foregroundStyle(Theme.muted)
                }
                if model.hasAddiction { addictionHero(now) } else { addictionEmpty }
                VStack(alignment: .leading, spacing: Space.m) {
                    Text(L.t("kind.distraction")).font(.ui(13, .semibold)).foregroundStyle(Theme.secondary)
                    HStack(alignment: .top, spacing: Space.m) {
                        focusCard(now).frame(maxWidth: .infinity)
                        quotaCard(now).frame(maxWidth: .infinity)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                statsRow(now)
            }
            .padding(.horizontal, Space.xxl)
            .padding(.top, Space.xl)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.never)
        .coordinateSpace(name: "home")
        .onContinuousHover(coordinateSpace: .named("home")) { phase in
            switch phase {
            case let .active(p):
                let dx = (p.x - ticoCenter.x) / 320, dy = (p.y - ticoCenter.y) / 320
                look = CGSize(width: max(-1, min(1, dx)), height: max(-1, min(1, dy)))
            case .ended:
                look = .zero
            }
        }
    }

    // MARK: Vício

    private func addictionHero(_ now: Date) -> some View {
        let t = model.tico ?? TicoStatus(streakDays: 0, recordDays: 0, totalCleanDays: 0, health: 5, stage: 0, evolutionDays: 0, nextStageAt: 7)
        let pending = model.state?.lapsePending == true
        let healing = t.health < 5 || pending
        let resisted = model.state?.attempts(on: now, kind: .addiction).count ?? 0
        let mood: TicoMood = healing ? .healing : (resisted > 0 ? .proud : .watch)
        // Depois de um lapso a borda fica roxa (cuidado), nunca vermelha.
        let tint = healing ? Theme.brand : Theme.good

        return HStack(spacing: Space.xl) {
            VStack(spacing: 8) {
                SpeechBubble(text: bubble(t, resisted: resisted, pending: pending))
                    .animation(Theme.spring, value: model.celebrate)
                TicoView(mood: mood, stage: t.stage, size: 116, look: look, bounce: model.celebrate, blanket: model.wearsBlanket)
                    .background(GeometryReader { g in
                        Color.clear
                            .onAppear { ticoCenter = CGPoint(x: g.frame(in: .named("home")).midX, y: g.frame(in: .named("home")).midY) }
                            .onChange(of: g.frame(in: .named("home"))) { _, f in ticoCenter = CGPoint(x: f.midX, y: f.midY) }
                    })
            }
            .frame(width: 180)

            VStack(alignment: .leading, spacing: Space.m + 2) {
                KindTag(kind: .addiction)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(t.totalCleanDays)")
                            .font(.system(size: 64, weight: .bold)).monospacedDigit()
                            .contentTransition(.numericText())
                        Text(L.rootLabel(t.totalCleanDays))
                            .font(.ui(18, .semibold)).foregroundStyle(Theme.text2)
                    }
                    Label { Text(L.t("home.root.note")) } icon: { Icon(.leaf, size: 12) }
                        .font(.ui(12)).foregroundStyle(Color(hex: 0x9FE6BD))
                        .labelStyle(TintedLabel(color: Color(hex: 0x9FE6BD)))
                }
                .accessibilityElement(children: .combine)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { statBoxes(t) }
                    VStack(alignment: .leading, spacing: 8) { statBoxes(t) }
                }
                whyRow
                if pending {
                    Button { model.flow = .lapse } label: {
                        HStack(spacing: 8) {
                            Text(L.t("home.lapse.cta"))
                            Text("· " + L.t("home.lapse.detail")).fontWeight(.medium).opacity(0.75)
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(color: Theme.brand, height: 36)).fixedSize()
                }
            }
            Spacer(minLength: 0)
        }
        .card(padding: Space.xl, radius: 18, fill: Theme.card, border: tint.opacity(healing ? 0.28 : 0.2))
    }

    /// O porquê da pessoa, à vista todo dia. Sem porquê, vira um convite pra escrever.
    @ViewBuilder private var whyRow: some View {
        let why = (model.profileDraft?.why).flatMap { $0.isEmpty ? nil : $0 } ?? model.state?.stats.why
        if let why, !why.isEmpty {
            HStack(spacing: 12) {
                Icon(.quote, size: 13)
                    .foregroundStyle(Theme.brand.opacity(0.8)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.t("block.said")).font(.ui(11)).foregroundStyle(Theme.muted)
                    Text(why).font(.ui(13)).foregroundStyle(Theme.text1).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                Button(L.t("home.why.edit")) { model.flow = .why }
                    .buttonStyle(LinkChipStyle())
                    .accessibilityLabel(L.t("why.edit.a11y"))
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.bg))
        } else {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.t("onb.why.title")).font(.ui(13, .semibold)).foregroundStyle(Theme.text1)
                    Text(L.t("home.why.ask")).font(.ui(12)).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                Button(L.t("home.why.write")) { model.flow = .why }
                    .buttonStyle(LinkChipStyle(filled: true))
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.brand.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
        }
    }

    @ViewBuilder private func statBoxes(_ t: TicoStatus) -> some View {
        statBox(L.t("home.streak.now"), t.streakDays == 0 ? L.t("home.streak.restart") : L.days(t.streakDays))
        statBox(L.t("home.record.short"), L.days(t.recordDays))
        VStack(alignment: .leading, spacing: 8) {
            Text(nextLabel(t)).font(.ui(11)).foregroundStyle(Theme.muted).lineLimit(1)
            Bar(value: nextProgress(t), color: Theme.good, height: 8)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(minWidth: 160, maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.bg))
    }

    private func statBox(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.ui(11)).foregroundStyle(Theme.muted).lineLimit(1)
            Text(value).font(.ui(16, .semibold)).monospacedDigit().foregroundStyle(Theme.text1).lineLimit(1)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(minWidth: 110, maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.bg))
        .accessibilityElement(children: .combine)
    }

    private var addictionEmpty: some View {
        HStack(spacing: Space.xl) {
            TicoView(mood: .calm, size: 96, look: look)
                .background(GeometryReader { g in
                    Color.clear.onAppear { ticoCenter = CGPoint(x: g.frame(in: .named("home")).midX, y: g.frame(in: .named("home")).midY) }
                })
            VStack(alignment: .leading, spacing: 8) {
                KindTag(kind: .addiction)
                Text(L.t("home.empty.title")).font(.ui(20, .bold))
                Text(L.t("home.empty.body"))
                    .font(.ui(13)).lineSpacing(4).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                Button(L.t("home.empty.cta")) { model.newBlockStart = .addiction; model.screen = .newBlock }
                    .buttonStyle(PrimaryButtonStyle(color: Theme.addiction, height: 36)).fixedSize().padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .card(padding: Space.xl, radius: 18)
    }

    private func bubble(_ t: TicoStatus, resisted: Int, pending: Bool) -> String {
        if let c = model.lastCelebration { return c }
        if pending { return L.f("bubble.lapse", L.days(t.totalCleanDays)) }
        if t.health < 5 && t.streakDays == 0 { return L.t("bubble.restarted") }
        if resisted > 0 { return L.f("bubble.resisted", L.days(t.streakDays), L.n("unit.urge", resisted)) }
        return t.streakDays == 0 ? L.t("bubble.first") : L.f("bubble.watch", L.days(t.streakDays))
    }

    private func nextLabel(_ t: TicoStatus) -> String {
        guard let n = t.nextStageAt else { return L.t("home.next.done") }
        let name = L.t("stage.\(TicoStatus.stageThresholds.firstIndex(of: n)! + 1)")
        let text = L.f("home.next", name, n, L.days(n - t.evolutionDays))
        return text.prefix(1).capitalized(with: L.locale) + text.dropFirst()
    }

    private func nextProgress(_ t: TicoStatus) -> Double {
        guard let n = t.nextStageAt else { return 1 }
        let prev = TicoStatus.stageThresholds.last { $0 <= t.evolutionDays } ?? 0
        return Double(t.evolutionDays - prev) / Double(max(1, n - prev))
    }

    // MARK: Distração

    private func focusCard(_ now: Date) -> some View {
        let active = model.activeDistractionLists
        return VStack(alignment: .leading, spacing: Space.s) {
            HStack {
                KindTag(kind: .distraction)
                Spacer()
                if let sch = active.compactMap(\.schedule).first {
                    Text(L.schedule(sch)).font(.ui(11)).foregroundStyle(Theme.muted)
                }
            }
            if active.isEmpty {
                Text(L.t("home.focus.none")).font(.ui(15, .semibold)).padding(.top, 8)
                Text(L.t("home.focus.none.detail")).font(.ui(12)).foregroundStyle(Theme.secondary)
                Button(L.t("home.focus.cta")) { model.newBlockStart = .distraction; model.screen = .newBlock }.buttonStyle(OutlineButtonStyle()).padding(.top, 6)
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    let until = active.compactMap { model.state?.activeUntil($0, at: ctx.date) }.max()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(until == nil ? L.t("home.locked") : L.t("home.until")).font(.ui(12)).foregroundStyle(Theme.secondary)
                        Text(until.map { Fmt.clock($0.timeIntervalSince(ctx.date)) } ?? L.t("sched.allday"))
                            .font(.system(size: 30, weight: .bold)).monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                            .animation(.default, value: Int(ctx.date.timeIntervalSince1970))
                    }
                    .padding(.top, Space.xs)
                }
                Text(active.map(\.name).joined(separator: " + "))
                    .font(.ui(12)).foregroundStyle(Theme.secondary).lineLimit(1).truncationMode(.middle)
                Bar(value: active.first.map { model.state?.focusProgress($0, at: now) ?? 0 } ?? 0, color: Theme.distraction).padding(.top, Space.xs)
            }
            Spacer(minLength: 0)
        }
        .card(padding: Space.l)
    }

    private func quotaCard(_ now: Date) -> some View {
        let s = model.state
        let rows: [(String, Double, Int)] = model.activeDistractionLists.filter { $0.dailyQuotaMinutes > 0 }.flatMap { l in
            l.domains.map { d in (d, s?.quotaUsedSeconds(domain: d, at: now) ?? 0, l.dailyQuotaMinutes) }
        }
        return VStack(alignment: .leading, spacing: 10) {
            Text(L.t("home.quota")).font(.ui(13, .semibold))
            if rows.isEmpty {
                Text(L.t("home.quota.empty"))
                    .font(.ui(12)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(rows.prefix(4), id: \.0) { row in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(row.0).font(.ui(12)).foregroundStyle(Theme.text1).lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Text(L.f("quota.used", Int(row.1 / 60), row.2)).font(.ui(12)).monospacedDigit().foregroundStyle(Theme.secondary)
                        }
                        Bar(value: row.1 / Double(row.2 * 60), color: Theme.distraction)
                    }
                }
                Button { model.flow = .unlock(domain: nil) } label: {
                    Text(L.t("home.use")).frame(maxWidth: .infinity)
                }
                .buttonStyle(OutlineButtonStyle())
                .padding(.top, Space.xs)
            }
            Spacer(minLength: 0)
        }
        .card(padding: Space.l)
    }

    private func statsRow(_ now: Date) -> some View {
        let s = model.state
        let resisted = s?.attempts(on: now, kind: .addiction).count ?? 0
        let recovered = s?.recoveredLastWeek(now: now)
        let today = s?.distractionSeconds(on: now) ?? 0
        return MetricStrip(items: [
            .init(icon: .metricResisted, color: Theme.good, title: L.t("metric.resisted.today"), value: "\(resisted)"),
            .init(icon: .metricRecovered, color: Theme.distraction, title: L.t("metric.recovered.week"), value: recovered.map { L.duration($0) } ?? L.t("metric.measuring")),
            .init(icon: .navReport, color: Theme.brand, title: L.t("metric.distraction.today"), value: L.duration(today)),
        ], emphasis: 0, trailing: (L.t("metric.report"), { withAnimation(.easeOut(duration: 0.15)) { model.screen = .report } }))
    }

}

struct TintedLabel: LabelStyle {
    let color: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.foregroundStyle(color).font(.system(size: 12, weight: .semibold))
            configuration.title
        }
    }
}
