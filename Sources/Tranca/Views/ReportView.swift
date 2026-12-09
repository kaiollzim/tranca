import SwiftUI

struct ReportView: View {
    @Environment(AppModel.self) private var model
    @State private var range = 7
    @State private var hovered: Int?

    var body: some View {
        let now = Date()
        let s = model.state ?? GuardianState()
        let days = s.days(endingAt: now, count: range)
        let perDay = days.map { s.distractionSeconds(on: $0) }
        let total = perDay.reduce(0, +)
        let resisted = days.map { s.attempts(on: $0, kind: .addiction).count }.reduce(0, +)
        let prevDays = s.days(endingAt: Calendar.current.date(byAdding: .day, value: -range, to: now) ?? now, count: range)
        let prevResisted = prevDays.map { s.attempts(on: $0, kind: .addiction).count }.reduce(0, +)

        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                HStack {
                    Text(L.t("nav.report")).font(.ui(22, .bold))
                    Spacer()
                    Segmented(selection: $range, options: [(7, L.t("report.7")), (30, L.t("report.30"))])
                }

                MetricStrip(items: [
                    .init(icon: .metricResisted, color: Theme.good, title: L.t("report.resisted"), value: "\(resisted)",
                          foot: L.f("report.vsPrev", resisted >= prevResisted ? "+\(resisted - prevResisted)" : "\(resisted - prevResisted)"),
                          footColor: resisted >= prevResisted ? Theme.good : Theme.muted),
                    .init(icon: .navReport, color: Theme.distraction, title: L.t("report.distraction"), value: L.duration(total),
                          foot: L.f("report.lastDays", range)),
                    .init(icon: .metricRecovered, color: Theme.brand, title: L.t("report.recovered"), value: s.recoveredLastWeek(now: now).map { L.duration($0) } ?? L.t("metric.measuring"),
                          foot: L.t("report.vsFirst")),
                ], emphasis: 2)

                HStack(alignment: .top, spacing: Space.m) {
                    VStack(spacing: Space.m) {
                        chart(days: days, values: perDay, quota: dailyQuota(s))
                        bySite(s, days: days)
                    }
                    .frame(maxWidth: .infinity)
                    VStack(spacing: Space.m) {
                        addictionGrid(s, now: now)
                        unlockLog(s)
                    }
                    .frame(minWidth: 240, idealWidth: 290, maxWidth: 290)
                }
            }
            .padding(.horizontal, Space.xxl)
            .padding(.top, Space.xl)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.never)
    }


    private func dailyQuota(_ s: GuardianState) -> Double {
        Double(s.lists.filter { $0.kind == .distraction }.reduce(0) { $0 + $1.dailyQuotaMinutes * $1.domains.count })
    }

    /// Uma série só: minutos em distração por dia, com a linha da cota somada.
    private func chart(days: [Date], values: [Double], quota: Double) -> some View {
        let minutes = values.map { $0 / 60 }
        // Topo do eixo arredondado pra múltiplos de 30 (0 · 30 · 60 · 90…), pra ler fácil.
        let top = max(30, ((max(minutes.max() ?? 0, quota) * 1.1) / 30).rounded(.up) * 30)
        let fmt = Date.FormatStyle().weekday(.abbreviated).locale(L.locale)
        let dayFmt = Date.FormatStyle().day().locale(L.locale)
        let maxIndex = minutes.indices.max { minutes[$0] < minutes[$1] }
        let average = minutes.reduce(0, +) / Double(max(1, minutes.count))
        return VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t("report.chart")).font(.ui(13, .semibold))
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(Int(average.rounded()))").font(.ui(28, .bold)).monospacedDigit()
                    Text(L.t("report.avg")).font(.ui(12)).foregroundStyle(Theme.secondary)
                }
            }
            GeometryReader { g in
                let h = g.size.height - 22
                let w = g.size.width - 30
                let band = w / CGFloat(max(1, minutes.count))
                let barW = min(22, band * 0.55)
                ZStack(alignment: .topLeading) {
                    ForEach([0, top / 2, top], id: \.self) { v in
                        let y = h - CGFloat(v / top) * h
                        Path { p in p.move(to: CGPoint(x: 30, y: y)); p.addLine(to: CGPoint(x: g.size.width, y: y)) }
                            .stroke(Color.white.opacity(v == 0 ? 0.14 : 0.06))
                        Text("\(Int(v))").font(.ui(11)).monospacedDigit().foregroundStyle(Theme.muted)
                            .frame(width: 24, alignment: .trailing).position(x: 12, y: y)
                    }
                    if quota > 0 {
                        let y = h - CGFloat(quota / top) * h
                        Path { p in p.move(to: CGPoint(x: 30, y: y)); p.addLine(to: CGPoint(x: g.size.width, y: y)) }
                            .stroke(Theme.text2, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        // Encostado na borda direita do gráfico: cresce pra dentro em qualquer idioma.
                        Text(L.f("report.quotaLine", Int(quota))).font(.ui(11)).foregroundStyle(Theme.text2)
                            .fixedSize()
                            .frame(width: max(0, g.size.width - 30), alignment: .trailing)
                            .position(x: 30 + max(0, g.size.width - 30) / 2, y: y - 9)
                    }
                    ForEach(minutes.indices, id: \.self) { i in
                        let x = 30 + band * CGFloat(i) + band / 2
                        let bh = max(minutes[i] > 0 ? 3 : 0, CGFloat(minutes[i] / top) * h)
                        UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)
                            .fill(Theme.distraction.opacity(hovered == nil || hovered == i ? 1 : 0.45))
                            .frame(width: barW, height: bh)
                            .position(x: x, y: h - bh / 2)
                        if i == maxIndex && minutes[i] > 0 || i == minutes.count - 1 || hovered == i {
                            Text("\(Int(minutes[i].rounded()))").font(.ui(11, .semibold)).foregroundStyle(Color(hex: 0xE6E6EA))
                                .position(x: x, y: h - bh - 9)
                        }
                        if range == 7 || i % 5 == 4 || i == minutes.count - 1 {
                            Text(range == 7 ? days[i].formatted(fmt).replacingOccurrences(of: ".", with: "") : days[i].formatted(dayFmt))
                                .font(.ui(11)).foregroundStyle(i == minutes.count - 1 ? Theme.text : Theme.muted)
                                .position(x: x, y: h + 13)
                        }
                        Rectangle().fill(Color.clear).contentShape(Rectangle())
                            .frame(width: band, height: h)
                            .position(x: x, y: h / 2)
                            .onHover { hovered = $0 ? i : (hovered == i ? nil : hovered) }
                            .help("\(days[i].formatted(.dateTime.weekday(.wide).day().locale(L.locale))): \(Int(minutes[i].rounded())) min")
                    }
                }
            }
            .frame(height: 170)
            .accessibilityElement()
            .accessibilityLabel(L.t("report.chart"))
            .accessibilityValue(minutes.enumerated().map { "\(days[$0.offset].formatted(fmt)) \(L.f("report.minutes.a11y", Int($0.element)))" }.joined(separator: ", "))
        }
        .card(padding: 16)
    }

    private func bySite(_ s: GuardianState, days: [Date]) -> some View {
        let keys = Set(days.map { DayKey.key($0) })
        let tracked = Set(s.distractionDomains)
        var totals: [String: Double] = [:]
        for (k, v) in s.stats.usage where keys.contains(k) {
            for (d, sec) in v where tracked.contains(d) { totals[d, default: 0] += sec }
        }
        let rows = totals.sorted { $0.value > $1.value }.prefix(6)
        let top = rows.first?.value ?? 1
        let since = days.first ?? Date()
        return VStack(alignment: .leading, spacing: 10) {
            Text(L.t("report.bysite")).font(.ui(13, .semibold))
            if rows.isEmpty {
                Text(L.t("report.bysite.empty"))
                    .font(.ui(12)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                ForEach(Array(rows), id: \.key) { d, sec in
                    let n = s.stats.unlocks.filter { $0.domain == d && $0.date >= since }.count
                    GridRow {
                        Text(d).font(.ui(12)).foregroundStyle(Theme.text1)
                            .lineLimit(1).truncationMode(.middle).help(d)
                            .frame(maxWidth: 150, alignment: .leading)
                        Bar(value: sec / top, color: Theme.distraction).frame(minWidth: 40)
                        Text(L.duration(sec)).font(.ui(12)).monospacedDigit().foregroundStyle(Theme.text2)
                            .lineLimit(1).gridColumnAlignment(.trailing)
                        Text(n == 0 ? "—" : L.n("unit.unlock", n)).font(.ui(12)).foregroundStyle(Theme.muted)
                            .lineLimit(1).gridColumnAlignment(.trailing)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16)
    }

    private func addictionGrid(_ s: GuardianState, now: Date) -> some View {
        let t = s.ticoStatus(at: now)
        let days = s.days(endingAt: now, count: 30)
        let relapseKeys = Set(s.stats.relapses.map { DayKey.key($0) })
        let installKey = DayKey.key(s.stats.installedAt)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L.t("report.addiction")).font(.ui(13, .semibold))
                Spacer()
                TicoView(mood: t.health < 5 ? .healing : .proud, stage: t.stage, size: 34)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(18), spacing: 5), count: 10), spacing: 5) {
                ForEach(days.indices, id: \.self) { i in
                    let key = DayKey.key(days[i])
                    let before = key < installKey
                    let relapse = relapseKeys.contains(key)
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(before ? Color.white.opacity(0.06) : (relapse ? Theme.coral : Theme.good))
                        .frame(width: 18, height: 18)
                        // Recaída também tem forma (um x), não só cor.
                        .overlay { if relapse && !before { Icon(.x, size: 9).foregroundStyle(Theme.ink) } }
                        .overlay(i == days.count - 1 ? RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.text, lineWidth: 2).padding(-2) : nil)
                        .help(before ? L.t("report.beforeTranca") : (relapse ? L.t("report.relapse") : L.t("home.clean.one")))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L.t("report.addiction"))
            .accessibilityValue(gridSummary(days: days, relapseKeys: relapseKeys, installKey: installKey))
            HStack(spacing: 14) {
                legend(Theme.good, L.t("home.clean.one"))
                legend(Theme.coral, L.t("report.relapse"), mark: true)
            }
            Text(L.f("report.streakLine", t.streakDays, t.recordDays, t.totalCleanDays))
                .font(.ui(12)).foregroundStyle(Theme.text2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16)
    }

    /// Resumo pro VoiceOver: dias limpos e as datas de recaída.
    private func gridSummary(days: [Date], relapseKeys: Set<String>, installKey: String) -> String {
        let tracked = days.filter { DayKey.key($0) >= installKey }
        let relapses = tracked.filter { relapseKeys.contains(DayKey.key($0)) }
        let clean = L.days(tracked.count - relapses.count)
        guard !relapses.isEmpty else { return clean }
        let dates = relapses.map { $0.formatted(.dateTime.day().month().locale(L.locale)) }.joined(separator: ", ")
        return "\(clean). \(L.t("report.relapse")): \(dates)"
    }

    private func legend(_ c: Color, _ t: String, mark: Bool = false) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(c).frame(width: 11, height: 11)
                .overlay { if mark { Icon(.x, size: 7).foregroundStyle(Theme.ink) } }
            Text(t)
        }
        .font(.ui(11)).foregroundStyle(Theme.secondary)
    }

    private func unlockLog(_ s: GuardianState) -> some View {
        let fmt = Date.FormatStyle().weekday(.abbreviated).hour().minute().locale(L.locale)
        return VStack(alignment: .leading, spacing: 8) {
            Text(L.t("report.unlocks")).font(.ui(13, .semibold))
            if s.stats.unlocks.isEmpty {
                Text(L.t("report.unlocks.empty"))
                    .font(.ui(12)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(s.stats.unlocks.prefix(6)) { u in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(u.domain).font(.ui(12, .medium)).foregroundStyle(Theme.text1).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Text(u.date.formatted(fmt)).font(.ui(12)).monospacedDigit().foregroundStyle(Theme.muted)
                    }
                    Text(L.f("report.unlock.line", u.reason, Fmt.clock(u.usedSeconds), u.minutes))
                        .font(.ui(11)).foregroundStyle(Theme.secondary).lineLimit(2)
                        .help(u.reason)
                }
                .padding(.vertical, 6)
                .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.05)).frame(height: 1) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16)
    }
}
