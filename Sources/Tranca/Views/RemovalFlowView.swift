import AppKit
import SwiftUI

/// Vício: pedido → 72 horas → frase. Cancelar em qualquer ponto dá bônus pro Tico.
struct RemovalFlowView: View {
    enum Start: Equatable {
        case request(listID: UUID, domain: String)
        case pending(id: UUID)
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let start: Start

    @State private var reason = ""
    @State private var requestID: UUID?
    @State private var phraseStep = false
    @State private var typed = ""
    @State private var wrong = false
    /// Muda pra recriar o campo: o SwiftUI não redesenha o texto quando o valor volta pro mesmo "" de antes.
    @State private var fieldID = 0
    @State private var finished = false
    @State private var canceled = false

    private var request: RemovalRequest? {
        guard let id = requestID else { return nil }
        return model.state?.removals.first { $0.id == id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepBar(step: finished || canceled ? 3 : (phraseStep ? 3 : (requestID == nil ? 1 : 2)), total: 3, color: Theme.addiction)
            KindTag(kind: .addiction).frame(maxWidth: .infinity)
            if canceled { canceledView }
            else if finished { finishedView }
            else if phraseStep, let r = request { phrase(r) }
            else if let r = request { pending(r) }
            else if case let .request(listID, domain) = start { ask(listID: listID, domain: domain) }
            else { Spacer(); Button(L.t("common.close")) { dismiss() }.buttonStyle(PrimaryButtonStyle()) }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 26)
        .frame(width: 520, height: 660)
        .background(Theme.card)
        .foregroundStyle(Theme.text)
        .animation(Theme.spring, value: requestID)
        .animation(Theme.spring, value: phraseStep)
        .onAppear { if case let .pending(id) = start { requestID = id } }
    }

    // MARK: 1. Pedido

    @ViewBuilder private func ask(listID: UUID, domain: String) -> some View {
        let t = model.tico ?? TicoStatus(streakDays: 0, recordDays: 0, totalCleanDays: 0, health: 5, stage: 0, evolutionDays: 0, nextStageAt: nil)
        // O texto pode crescer (motivo longo, idiomas compridos): rola por dentro e os botões ficam fixos embaixo.
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
        HStack(spacing: 14) {
            TicoView(mood: .sad, stage: t.stage, size: 76)
            VStack(alignment: .leading, spacing: 4) {
                Text(L.f("removal.ask.title", domain)).font(.ui(20, .bold)).fixedSize(horizontal: false, vertical: true)
                Text(L.t("removal.ask.body")).font(.ui(13)).lineSpacing(3).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        VStack(alignment: .leading, spacing: 6) {
            Text(L.t("removal.reason.label")).font(.ui(12, .semibold)).foregroundStyle(Theme.text2)
            TextField(L.t("removal.reason.placeholder"), text: $reason, axis: .vertical)
                .lineLimit(3...4)
                .field()
                .accessibilityLabel(L.t("removal.reason.label"))
            Text(L.f("removal.reason.count", reason.trimmingCharacters(in: .whitespacesAndNewlines).count, Guardian.minimumRemovalReason))
                .font(.ui(11)).monospacedDigit()
                .foregroundStyle(reason.count >= Guardian.minimumRemovalReason ? Theme.muted : Theme.coralText)
        }
        VStack(alignment: .leading, spacing: 6) {
            Text(L.t("removal.ifyou")).font(.ui(12, .bold)).foregroundStyle(Theme.coralText)
            bullet(L.t("removal.c1"))
            bullet(L.f("removal.c2", L.days(t.streakDays)))
            bullet(L.f("removal.c3", L.days(t.recordDays), L.days(t.totalCleanDays)))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14, radius: 12, fill: Theme.coral.opacity(0.08), border: Theme.coral.opacity(0.2))
        Text(L.t("removal.safe"))
            .font(.ui(12)).lineSpacing(2).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
        }
        .scrollBounceBehavior(.basedOnSize)
        VStack(spacing: 6) {
            Button(L.t("removal.keep")) { dismiss() }.buttonStyle(PrimaryButtonStyle(color: Theme.good))
            Button(L.t("removal.start")) {
                Task {
                    if await model.send(.requestRemoval(listID: listID, domain: domain, reason: reason.trimmingCharacters(in: .whitespacesAndNewlines))) {
                        requestID = model.state?.removals.first { $0.domain == domain }?.id
                    }
                }
            }
            .buttonStyle(QuietButtonStyle())
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.ui(12)).lineSpacing(2).foregroundStyle(Color(hex: 0xE9CFCB))
    }

    // MARK: 2. Espera

    @ViewBuilder private func pending(_ r: RemovalRequest) -> some View {
        VStack(spacing: 6) {
            Text(r.isReady ? L.t("removal.passed") : L.t("removal.waiting")).font(.ui(20, .bold))
            Text(r.isReady ? L.f("removal.ready.sub", r.domain) : L.f("removal.wait.sub", r.domain))
                .font(.ui(13)).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let left = max(0, r.remainingSeconds - model.drift(ctx.date))
            ZStack {
                CountdownRing(progress: 1 - left / RemovalRequest.waitSeconds, color: Theme.addiction)
                VStack(spacing: 2) {
                    TicoView(mood: .sleep, stage: model.tico?.stage ?? 0, size: 80)
                    Text(Fmt.clock(left)).font(.system(size: 28, weight: .bold)).monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.default, value: Int(left))
                    Text(left > 0 ? L.f("removal.until", ctx.date.addingTimeInterval(left).formatted(.dateTime.weekday(.wide).hour().minute().locale(L.locale))) : L.t("removal.ready"))
                        .font(.ui(12)).foregroundStyle(Theme.muted)
                }
            }
            .frame(width: 210, height: 210)
            .frame(maxWidth: .infinity)
        }
        VStack(alignment: .leading, spacing: 4) {
            Text(L.f("removal.wrote", r.createdAt.formatted(.dateTime.weekday(.wide).hour().minute().locale(L.locale))))
                .font(.ui(11, .semibold)).foregroundStyle(Theme.muted)
            Text("“\(r.reason)”").font(.ui(12)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.field)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        Text(L.t("removal.cancel.hint"))
            .font(.ui(12)).foregroundStyle(Theme.text2).multilineTextAlignment(.center).frame(maxWidth: .infinity)
        Spacer(minLength: 0)
        VStack(spacing: 6) {
            Button(L.t("removal.cancel")) {
                Task {
                    if await model.send(.cancelRemoval(id: r.id)) {
                        canceled = true
                        model.celebrate += 1
                        model.lastCelebration = L.t("cheer.cancel")
                    }
                }
            }
            .buttonStyle(PrimaryButtonStyle(color: Theme.good))
            Button(r.isReady ? L.t("removal.toPhrase") : L.t("removal.phraseLater")) { phraseStep = true }
                .buttonStyle(QuietButtonStyle(color: Theme.muted))
                .disabled(!r.isReady)
        }
    }

    // MARK: 3. Frase

    @ViewBuilder private func phrase(_ r: RemovalRequest) -> some View {
        let expected = model.state?.removalPhrase(for: r.domain, at: Date(), language: L.lang.rawValue) ?? ""
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
        HStack(spacing: 14) {
            TicoView(mood: .watch, stage: model.tico?.stage ?? 0, size: 68)
            VStack(alignment: .leading, spacing: 4) {
                Text(L.t("removal.phrase.title")).font(.ui(20, .bold))
                Text(L.t("removal.phrase.sub")).font(.ui(13)).foregroundStyle(Theme.secondary)
            }
        }
        Text(expected)
            .font(.ui(14)).foregroundStyle(Theme.text1).lineSpacing(4)
            .textSelection(.disabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 14, radius: 12, fill: Theme.field, border: Color.white.opacity(0.08))
        VStack(alignment: .leading, spacing: 6) {
            Text(L.t("removal.phrase.yours")).font(.ui(12, .semibold)).foregroundStyle(Theme.text2)
            TextField("", text: Binding(get: { typed }, set: { new in type(new, expected: expected) }), axis: .vertical)
                .lineLimit(3...4)
                .autocorrectionDisabled()
                .field(invalid: wrong)
                .accessibilityLabel(L.t("removal.phrase.yours"))
                .id(fieldID)
            if wrong {
                Label { Text(L.t("removal.phrase.wrong")) } icon: { Icon(.exclamationCircle, size: 12) }
                    .font(.ui(12)).foregroundStyle(Theme.coralText)
            }
        }
        if let t = model.tico {
            // Sem ameaça: o que recomeça e o que fica.
            Label { Text(L.f("removal.phrase.root", L.days(t.streakDays), L.n("unit.protected", t.totalCleanDays))) } icon: { Icon(.leaf, size: 12) }
                .font(.ui(12)).foregroundStyle(Theme.text2)
                .labelStyle(TintedLabel(color: Color(hex: 0x9FE6BD)))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(padding: 12, radius: 12, fill: Color.white.opacity(0.04), border: .clear)
        }
        }
        .padding(.bottom, 4)
        }
        .scrollBounceBehavior(.basedOnSize)
        VStack(spacing: 6) {
            Button(L.t("removal.keep")) { dismiss() }.buttonStyle(PrimaryButtonStyle(color: Theme.good))
            Button(L.t("lists.remove.help")) {
                Task {
                    if await model.send(.confirmRemoval(id: r.id, phrase: typed, language: L.lang.rawValue)) { finished = true }
                }
            }
            .buttonStyle(QuietButtonStyle(color: typed == expected ? Theme.coralText : Theme.muted))
            .disabled(typed != expected)
        }
    }

    private func type(_ new: String, expected: String) {
        guard !wrong else { return }
        if new.count > typed.count + 1, isPaste(new) {
            typed = ""
            fieldID += 1
            model.show(L.t("removal.phrase.nopaste"))
            return
        }
        typed = new
        if !expected.hasPrefix(new) {
            wrong = true
            AccessibilityNotification.Announcement(L.t("removal.phrase.wrong")).post()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { typed = ""; wrong = false; fieldID += 1 }
        }
    }

    /// Vários caracteres de uma vez só contam como colar se vieram da área de transferência.
    /// Ditado e teclados de chinês/japonês também inserem vários de uma vez, e esses passam.
    private func isPaste(_ new: String) -> Bool {
        let inserted = new.hasPrefix(typed) ? String(new.dropFirst(typed.count)) : new
        guard let clip = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
              clip.count > 1 else { return false }
        let chunk = inserted.trimmingCharacters(in: .whitespacesAndNewlines)
        return !chunk.isEmpty && (clip.contains(chunk) || chunk.contains(clip))
    }

    // MARK: Fim

    @ViewBuilder private var canceledView: some View {
        Spacer()
        VStack(spacing: 12) {
            TicoView(mood: .proud, stage: model.tico?.stage ?? 0, size: 140, bounce: model.celebrate)
            Text(L.t("removal.canceled.title")).font(.ui(22, .bold))
            Text(L.t("removal.canceled.body")).font(.ui(13)).foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        Spacer()
        Button(L.t("common.back")) { dismiss() }.buttonStyle(PrimaryButtonStyle(color: Theme.good))
    }

    @ViewBuilder private var finishedView: some View {
        Spacer()
        VStack(spacing: 12) {
            TicoView(mood: .healing, stage: model.tico?.stage ?? 0, size: 140)
            Text(L.t("removal.done.title")).font(.ui(22, .bold))
            Text(L.t("removal.done.body"))
                .font(.ui(13)).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        Spacer()
        Button(L.t("common.close")) { dismiss() }.buttonStyle(PrimaryButtonStyle())
    }
}
