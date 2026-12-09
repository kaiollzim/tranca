import AppKit
import SwiftUI

/// Popover da barra de menu. Sites de vício nunca aparecem por nome aqui, só o número.
struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let now = Date()
        let t = model.tico
        let s = model.state
        let active = model.activeDistractionLists
        VStack(alignment: .leading, spacing: 14) {
            if model.connection != .connected {
                HStack(spacing: 12) {
                    TicoView(mood: .sleep, size: 56)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L.t("guardian.off")).font(.ui(15, .bold))
                        Text(L.t("menubar.off.detail")).font(.ui(12)).foregroundStyle(Theme.secondary)
                    }
                }
            } else {
                HStack(spacing: 14) {
                    TicoView(mood: model.ticoMood(default: .proud), stage: t?.stage ?? 0, size: 64, bounce: model.celebrate, blanket: model.wearsBlanket)
                    if model.hasAddiction, let t {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("\(t.totalCleanDays)").font(.system(size: 30, weight: .bold)).monospacedDigit()
                                Text(L.rootLabel(t.totalCleanDays)).font(.ui(13)).foregroundStyle(Theme.text2)
                            }
                            Text(L.f("menubar.sub", L.days(t.streakDays), L.days(t.recordDays)))
                                .font(.ui(12)).foregroundStyle(Theme.secondary)
                        }
                    } else {
                        Text(L.t("menubar.watch")).font(.ui(15, .semibold))
                    }
                }
                let resisted = s?.attempts(on: now, kind: .addiction).count ?? 0
                if model.hasAddiction {
                    Label { Text(L.f("menubar.resisted", L.n("unit.resisted", resisted))) } icon: { Icon(.metricResisted, size: 12) }
                        .font(.ui(12)).foregroundStyle(Color(hex: 0xCDEFD9)).labelStyle(TintedLabel(color: Theme.good))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.good.opacity(0.08)))
                }
                if !active.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        TimelineView(.periodic(from: .now, by: 1)) { ctx in
                            let until = active.compactMap { s?.activeUntil($0, at: ctx.date) }.max()
                            HStack(alignment: .firstTextBaseline) {
                                Text(L.f("menubar.focusUntil", until.map { $0.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(L.locale)) } ?? "—"))
                                    .font(.ui(12, .semibold)).foregroundStyle(Theme.muted)
                                Spacer()
                                Text(until.map { Fmt.clock($0.timeIntervalSince(ctx.date)) } ?? "")
                                    .font(.ui(15, .bold)).monospacedDigit()
                            }
                        }
                        Bar(value: s?.focusProgress(active[0], at: now) ?? 0, color: Theme.distraction)
                    }
                    let quota = active.filter { $0.dailyQuotaMinutes > 0 }.flatMap(\.domains)
                    if !quota.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L.t("menubar.quota")).font(.ui(12, .semibold)).foregroundStyle(Theme.muted).padding(.bottom, 4)
                            ForEach(quota.prefix(4), id: \.self) { d in
                                HStack {
                                    Text(d).font(.ui(13))
                                    Spacer()
                                    Text(L.f("quota.left", s?.quotaRemainingMinutes(domain: d, at: now) ?? 0))
                                        .font(.ui(12)).monospacedDigit().foregroundStyle(Theme.secondary)
                                }
                                .padding(.horizontal, 10).frame(height: 32)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.03)))
                            }
                        }
                    }
                }
            }

            Divider().overlay(Color.white.opacity(0.08))
            VStack(alignment: .leading, spacing: 2) {
                if !active.isEmpty { menuItem(L.t("home.use")) { open { model.flow = .unlock(domain: nil) } } }
                menuItem(L.t("menubar.open")) { open {} }
                menuItem(L.t("menubar.addSite")) { open { model.screen = .lists } }
                menuItem(L.t("menubar.quit")) { NSApp.terminate(nil) }
            }
        }
        .padding(18)
        .frame(width: 340)
        .background(Color(hex: 0x24252C))
        .foregroundStyle(Theme.text)
        .task { await model.refresh() }
    }

    private func open(_ then: @escaping () -> Void) {
        // O popover da barra de menu é a janela em foco quando o clique acontece:
        // fecha ele antes de trazer a janela principal, senão ele fica aberto por cima.
        let popover = NSApp.keyWindow
        openWindow(id: "main")
        popover?.close()
        NSApp.activate(ignoringOtherApps: true)
        then()
    }

    private func menuItem(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.ui(13)).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10).frame(height: 30).contentShape(Rectangle())
        }
        .buttonStyle(MenuRowStyle())
    }
}

struct MenuRowStyle: ButtonStyle {
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(RoundedRectangle(cornerRadius: 7).fill(hover || configuration.isPressed ? Theme.brand.opacity(0.18) : .clear))
            .onHover { hover = $0 }
    }
}
