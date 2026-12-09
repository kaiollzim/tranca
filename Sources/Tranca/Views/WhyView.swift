import SwiftUI

/// O que a pessoa está escrevendo sobre o seu porquê: a frase, até 3 ações e a meta opcional.
/// Usado no passo do onboarding e na folha "O seu porquê".
struct WhyForm: Equatable {
    static let actKeys = ["walk", "water", "text", "breathe", "shower", "read"]

    var why = ""
    var acts: [String] = []
    var goalName = ""
    var goalPerDay: Double?
    var goalTarget: Double?
    /// Ação que a pessoa está digitando e ainda não confirmou.
    var customAct = ""
    var writingAct = false

    init() {}

    init(why: String?, actions: [String]?, goal: Goal?) {
        self.why = why ?? ""
        self.acts = actions ?? []
        self.goalName = goal?.name ?? ""
        self.goalPerDay = goal?.perDay
        self.goalTarget = goal?.target
    }

    /// Ações que a pessoa escreveu (as que não são das sugestões).
    var customActs: [String] {
        let suggested = Set(Self.actKeys.map { L.t("act.\($0)") })
        return acts.filter { !suggested.contains($0) }
    }

    var goal: Goal? {
        let name = goalName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let d = goalPerDay, let t = goalTarget, d > 0, t > 0 else { return nil }
        return Goal(name: name, perDay: d, target: t)
    }

    var trimmedWhy: String { why.trimmingCharacters(in: .whitespacesAndNewlines) }

    var isEmpty: Bool { trimmedWhy.isEmpty && acts.isEmpty && goal == nil }

    /// O que vai pro guardião. Só o que conta: espaços, a ação a meio caminho e a meta incompleta ficam de fora.
    var saved: ProfileDraft { ProfileDraft(why: trimmedWhy, actions: acts, goal: goal) }

    mutating func toggleAct(_ a: String) {
        if let i = acts.firstIndex(of: a) { acts.remove(at: i) } else if acts.count < 3 { acts.append(a) }
    }

    mutating func commitCustomAct() {
        let a = customAct.trimmingCharacters(in: .whitespacesAndNewlines)
        if !a.isEmpty, acts.count < 3, !acts.contains(a) { acts.append(String(a.prefix(Guardian.maximumAction))) }
        customAct = ""
        writingAct = false
    }
}

/// Os campos do porquê: frase, ações (até 3) e meta.
struct WhyFields: View {
    @Binding var form: WhyForm
    var showWhyCount = false
    @FocusState private var customFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(L.t("onb.why.field")).font(.ui(12, .semibold)).foregroundStyle(Theme.text2)
                    Spacer()
                    if showWhyCount {
                        Text(L.f("onb.count", form.why.count, Guardian.maximumWhy)).font(.ui(11)).monospacedDigit().foregroundStyle(Theme.muted)
                    }
                }
                TextField(L.t("onb.why.ph"), text: $form.why)
                    .field()
                    .accessibilityLabel(L.t("onb.why.title"))
                    .onChange(of: form.why) { _, v in if v.count > Guardian.maximumWhy { form.why = String(v.prefix(Guardian.maximumWhy)) } }
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(L.t("onb.why.acts")).font(.ui(12, .semibold)).foregroundStyle(Theme.text2)
                    Spacer()
                    Text(L.f("onb.count", form.acts.count, 3)).font(.ui(11)).monospacedDigit().foregroundStyle(Theme.muted)
                }
                FlowLayout(spacing: 6) {
                    ForEach(WhyForm.actKeys, id: \.self) { k in
                        let label = L.t("act.\(k)")
                        ToggleChip(label: label, on: form.acts.contains(label), dim: form.acts.count >= 3) { form.toggleAct(label) }
                    }
                    ForEach(form.customActs, id: \.self) { a in
                        ToggleChip(label: a, on: true) { form.toggleAct(a) }
                    }
                    if form.writingAct {
                        TextField(L.t("onb.why.custom.ph"), text: $form.customAct)
                            .textFieldStyle(.plain).font(.ui(12))
                            .focused($customFocused)
                            .frame(width: 150, height: 30)
                            .padding(.horizontal, 12)
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.brand))
                            .onSubmit { form.commitCustomAct() }
                            .onChange(of: customFocused) { _, f in if !f { form.commitCustomAct() } }
                    } else if form.acts.count < 3 {
                        ToggleChip(label: "+ " + L.t("onb.why.custom"), on: false) {
                            form.writingAct = true
                            DispatchQueue.main.async { customFocused = true }
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                (Text(L.t("onb.why.goal")).font(.ui(12, .semibold)).foregroundColor(Theme.text2)
                 + Text(" " + L.t("onb.why.optional")).font(.ui(12)).foregroundColor(Theme.muted))
                HStack(spacing: 8) {
                    TextField(L.t("onb.why.goal.ph"), text: $form.goalName)
                        .field()
                        .accessibilityLabel(L.t("onb.why.goal"))
                    moneyField(L.t("onb.why.goal.perday"), $form.goalPerDay).frame(width: 112)
                    moneyField(L.t("onb.why.goal.target"), $form.goalTarget).frame(width: 112)
                }
                Text(goalHint).font(.ui(11)).foregroundStyle(Theme.muted)
            }
        }
    }

    /// Com os dois valores preenchidos, a dica lê os números de volta ("R$ 40 por dia protegido, até R$ 3.000").
    private var goalHint: String {
        guard let d = form.goalPerDay, let t = form.goalTarget, d > 0, t > 0 else { return L.t("onb.why.goal.hint") }
        return L.f("why.goal.hint", Self.money(d), Self.money(t))
    }

    static func money(_ v: Double) -> String {
        v.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0...2)).locale(L.locale))
    }

    /// Campo de valor com o símbolo da moeda do Mac na frente e o rótulo ("por dia", "meta") como dica.
    private func moneyField(_ label: String, _ value: Binding<Double?>) -> some View {
        HStack(spacing: 4) {
            Text(Locale.current.currencySymbol ?? "$").font(.ui(12)).foregroundStyle(Theme.muted)
            TextField(label, value: value, format: .number.precision(.fractionLength(0...2)))
                .textFieldStyle(.plain).font(.ui(13))
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.field))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.white.opacity(0.10)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
    }
}

/// Folha pra escrever ou mudar o porquê depois do onboarding.
struct WhyView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var form = WhyForm()
    @State private var original = WhyForm()
    @State private var sending = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 16) {
                        TicoView(mood: .watch, stage: model.tico?.stage ?? 0, size: 60)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L.t("why.title")).font(.ui(20, .bold))
                            Text(L.t("onb.why.sub")).font(.ui(13)).foregroundStyle(Theme.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    WhyFields(form: $form, showWhyCount: true)
                    whereItShows
                }
                .padding(.horizontal, 32).padding(.top, 24).padding(.bottom, 8)
            }
            .scrollBounceBehavior(.basedOnSize)

            Divider().overlay(Color.white.opacity(0.06))
            HStack(spacing: 12) {
                Spacer()
                Button(L.t("common.cancel")) { dismiss() }
                    .buttonStyle(QuietButtonStyle(color: Theme.secondary))
                    .fixedSize()
                    .keyboardShortcut(.cancelAction)
                Button(L.t("common.save")) { Task { await save() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(width: 160)
                    .keyboardShortcut(.defaultAction)
                    .disabled(sending || !changed)
            }
            .padding(.horizontal, 32).padding(.top, 16).padding(.bottom, 24)
        }
        .frame(width: 560, height: 620)
        .background(Theme.card)
        .foregroundStyle(Theme.text)
        .onAppear {
            let s = model.state?.stats
            let d = model.profileDraft
            form = d.map { WhyForm(why: $0.why, actions: $0.actions, goal: $0.goal) }
                ?? WhyForm(why: s?.why, actions: s?.actions, goal: s?.goal)
            original = form
        }
    }

    private var changed: Bool {
        var f = form
        if f.writingAct { f.commitCustomAct() }
        return f.saved != original.saved
    }

    /// Mostra antes de salvar onde essas palavras vão aparecer.
    private var whereItShows: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("why.where").uppercased(with: L.locale)).font(.ui(11, .semibold)).tracking(0.3).foregroundStyle(Theme.muted)
            HStack(alignment: .top, spacing: 10) {
                Icon(.cardText, size: 12).foregroundStyle(Theme.brand)
                    .frame(width: 16).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.t("why.where.card")).font(.ui(12)).foregroundStyle(Theme.text2)
                    if !form.trimmedWhy.isEmpty {
                        Text("“\(L.t("block.said")): \(form.trimmedWhy)”").font(.ui(12)).foregroundStyle(Theme.text)
                            .lineLimit(2)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .top, spacing: 10) {
                Icon(.navBlock, size: 12).foregroundStyle(Theme.addictionText)
                    .frame(width: 16).accessibilityHidden(true)
                Text(L.t("why.where.phrase")).font(.ui(12)).foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.field))
    }

    private func save() async {
        if form.writingAct { form.commitCustomAct() }
        let d = form.saved
        sending = true
        defer { sending = false }
        if model.state == nil {
            // Sem guardião ainda: fica guardado e vai quando ele conectar, como no onboarding.
            model.profileDraft = d
        } else {
            guard await model.send(.setProfile(why: d.why, actions: d.actions, goal: d.goal)) else { return }
            model.profileDraft = nil
        }
        model.lastCelebration = L.t("why.saved")
        model.celebrate += 1
        AccessibilityNotification.Announcement(L.t("why.saved")).post()
        dismiss()
    }
}
