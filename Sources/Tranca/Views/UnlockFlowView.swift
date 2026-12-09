import AppKit
import SwiftUI

/// Distração: escolher site, dizer pra quê, quanto tempo (dentro da cota) e esperar 2 minutos.
struct UnlockFlowView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let initialDomain: String?

    @State private var domain: String?
    @State private var reason = ""
    @State private var minutes = 5
    @State private var grantID: UUID?
    @State private var sending = false

    private var eligible: [String] {
        guard let s = model.state else { return [] }
        let now = Date()
        return model.activeDistractionLists.filter { $0.dailyQuotaMinutes > 0 }.flatMap(\.domains)
            .filter { s.quotaRemainingMinutes(domain: $0, at: now) > 0 }
    }

    var body: some View {
        // Conteúdo rola; os botões ficam presos embaixo e nunca somem, mesmo com muitos sites ou texto longo.
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                StepBar(step: grantID == nil ? 1 : 2, total: 2, color: Theme.distraction)
                KindTag(kind: .distraction).frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 32).padding(.top, 24).padding(.bottom, 16)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let gid = grantID { wait(gid) } else { ask }
                }
                .padding(.horizontal, 32).padding(.bottom, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            Group {
                if let gid = grantID { waitFooter(gid) } else { askFooter }
            }
            .padding(.horizontal, 32).padding(.top, 12).padding(.bottom, 24)
        }
        .frame(width: 520, height: 640)
        .background(Theme.card)
        .foregroundStyle(Theme.text)
        .onAppear {
            if domain == nil { domain = initialDomain.flatMap { eligible.contains($0) ? $0 : nil } ?? eligible.first }
            if let g = model.state?.grants.first(where: { !$0.isFinished && $0.isWaiting }) { grantID = g.id; domain = g.domain }
        }
        .animation(Theme.spring, value: grantID)
    }

    @ViewBuilder private var ask: some View {
        let left = domain.map { model.state?.quotaRemainingMinutes(domain: $0, at: Date()) ?? 0 } ?? 0
        VStack(spacing: 6) {
            TicoView(mood: .sad, stage: model.tico?.stage ?? 0, size: 92)
            Text(L.t("unlock.title")).font(.ui(20, .bold))
        }
        .frame(maxWidth: .infinity)

        if eligible.isEmpty {
            Text(L.t("unlock.none"))
                .font(.ui(13)).lineSpacing(4).foregroundStyle(Theme.secondary).multilineTextAlignment(.center).frame(maxWidth: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t("unlock.site")).font(.ui(12, .semibold)).foregroundStyle(Theme.text2)
                FlowLayout(spacing: 6) {
                    ForEach(eligible, id: \.self) { d in
                        Chip(label: d, selected: domain == d, height: 32) { domain = d; minutes = 5 }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(L.t("unlock.why")).font(.ui(12, .semibold)).foregroundStyle(Theme.text2)
                TextField(L.t("unlock.why.placeholder"), text: $reason, axis: .vertical)
                    .lineLimit(2...3)
                    .field()
                    .accessibilityLabel(L.t("unlock.why"))
                Text(L.t("unlock.why.hint"))
                    .font(.ui(11)).foregroundStyle(Theme.muted)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L.t("unlock.howlong")).font(.ui(12, .semibold)).foregroundStyle(Theme.text2)
                    Spacer()
                    Text(L.f("unlock.left", left)).font(.ui(12)).foregroundStyle(Theme.secondary)
                }
                HStack(spacing: 6) {
                    ForEach([5, 10, 15, 20], id: \.self) { m in
                        Chip(label: L.minutes(m), selected: minutes == m && m <= left, disabled: m > left, height: 36) { minutes = m }
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    @ViewBuilder private var askFooter: some View {
        if eligible.isEmpty {
            Button(L.t("unlock.ok")) { dismiss() }.buttonStyle(PrimaryButtonStyle())
        } else {
            let left = domain.map { model.state?.quotaRemainingMinutes(domain: $0, at: Date()) ?? 0 } ?? 0
            VStack(spacing: 6) {
                Button(L.t("unlock.never")) { dismiss() }.buttonStyle(PrimaryButtonStyle())
                Button(sending ? L.t("unlock.sending") : L.t("unlock.continue")) { Task { await request(left: left) } }
                    .buttonStyle(QuietButtonStyle())
                    .disabled(sending)
            }
        }
    }

    private func request(left: Int) async {
        guard let d = domain else { return }
        sending = true
        defer { sending = false }
        let m = min(minutes, left)
        if await model.send(.requestGrant(domain: d, minutes: m, reason: reason.trimmingCharacters(in: .whitespacesAndNewlines))) {
            grantID = model.state?.grants.last(where: { $0.domain == d && !$0.isFinished })?.id
        }
    }

    @ViewBuilder private func wait(_ gid: UUID) -> some View {
        let g = model.state?.grants.first { $0.id == gid }
        VStack(spacing: 6) {
            Text(L.t("unlock.breathe")).font(.ui(20, .bold))
            Text(L.f("unlock.after", g?.domain ?? "—", g?.minutes ?? 0))
                .font(.ui(13)).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let left = max(0, (g?.waitRemaining ?? 0) - model.drift(ctx.date))
            ZStack {
                CountdownRing(progress: 1 - left / Grant.waitSeconds, color: Theme.distraction)
                VStack(spacing: 2) {
                    TicoView(mood: left > 0 ? .calm : .watch, stage: model.tico?.stage ?? 0, size: 88)
                    Text(Fmt.clock(left)).font(.system(size: 32, weight: .bold)).monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.default, value: Int(left))
                    Text(left > 0 ? L.t("unlock.remaining") : L.t("unlock.canopen")).font(.ui(12)).foregroundStyle(Theme.muted)
                }
            }
            .frame(width: 230, height: 230)
            .frame(maxWidth: .infinity)
        }
        VStack(alignment: .leading, spacing: 6) {
            Text(L.t("unlock.r1"))
            Text(L.t("unlock.r2"))
        }
        .font(.ui(12)).lineSpacing(3).foregroundStyle(Theme.text2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 12, radius: 12, fill: Color.white.opacity(0.04), border: .clear)
        .task(id: gid) {
            // Avisa o VoiceOver quando a espera acaba (o botão só fica ativo, sem outro sinal).
            let wait = max(0, g?.waitRemaining ?? 0)
            guard wait > 0 else { return }
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard !Task.isCancelled else { return }
            AccessibilityNotification.Announcement(L.t("unlock.ready.a11y")).post()
        }
    }

    @ViewBuilder private func waitFooter(_ gid: UUID) -> some View {
        let g = model.state?.grants.first { $0.id == gid }
        VStack(spacing: 6) {
            Button(L.t("unlock.giveup")) {
                Task {
                    await model.send(.cancelGrant(id: gid))
                    model.lastCelebration = L.t("cheer.giveup")
                    model.celebrate += 1
                    dismiss()
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let left = max(0, (g?.waitRemaining ?? 0) - model.drift(ctx.date))
                Button(left > 0 ? L.f("unlock.openIn", g?.domain ?? "", g?.minutes ?? 0, Fmt.clock(left)) : L.f("unlock.open", g?.domain ?? "", g?.minutes ?? 0)) {
                    if let d = g?.domain, let url = URL(string: "https://\(d)") { NSWorkspace.shared.open(url) }
                    dismiss()
                }
                .buttonStyle(QuietButtonStyle(color: left > 0 ? Theme.muted : Theme.distractionText))
                .disabled(left > 0)
            }
        }
    }
}
