import SwiftUI

/// Depois de um lapso: 3 perguntas e um plano de uma linha. Termina com o cobertor do recomeço.
/// Nada aqui vira nota nem castigo; é só pra pessoa entender o próprio padrão.
struct LapseView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var before: Set<String> = []
    @State private var felt: Set<String> = []
    @State private var plan = ""
    @State private var sending = false
    @FocusState private var planFocused: Bool

    static let beforeKeys = ["bored", "stress", "alone", "tired", "fight", "drink", "other"]
    static let feltKeys = ["anxious", "sad", "bored", "angry", "empty", "restless"]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 16) {
                        TicoView(mood: .healing, stage: model.tico?.stage ?? 0, size: 68)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L.t("lapse.title")).font(.ui(20, .bold))
                            Text(L.t("lapse.sub")).font(.ui(13)).foregroundStyle(Theme.secondary)
                        }
                    }
                    question(L.t("lapse.q1")) {
                        FlowLayout(spacing: 6) {
                            ForEach(Self.beforeKeys, id: \.self) { k in
                                ToggleChip(label: L.t("lapse.b.\(k)"), on: before.contains(k)) { toggle(&before, k) }
                            }
                        }
                    }
                    question(L.t("lapse.q2")) { whenRow }
                    question(L.t("lapse.q3")) {
                        FlowLayout(spacing: 6) {
                            ForEach(Self.feltKeys, id: \.self) { k in
                                ToggleChip(label: L.t("lapse.f.\(k)"), on: felt.contains(k)) { toggle(&felt, k) }
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L.t("lapse.plan")).font(.ui(12, .semibold)).foregroundStyle(Theme.text2)
                        TextField(L.t("lapse.plan.ph"), text: $plan)
                            .focused($planFocused)
                            .field()
                            .accessibilityLabel(L.t("lapse.plan"))
                        Text(L.t("lapse.plan.hint")).font(.ui(12)).foregroundStyle(Theme.muted)
                    }
                }
                .padding(.horizontal, 32).padding(.top, 24).padding(.bottom, 8)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    TicoView(mood: .calm, stage: model.tico?.stage ?? 0, size: 36, blanket: true)
                    Text(L.t("lapse.blanket")).font(.ui(12)).foregroundStyle(Color(hex: 0xFFDDA8))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xFFC978).opacity(0.08)))
                Button(L.t("lapse.save")) { Task { await save() } }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(sending)
                Button(L.t("lapse.later")) { dismiss() }
                    .buttonStyle(QuietButtonStyle(color: Theme.secondary))
            }
            .padding(.horizontal, 32).padding(.top, 12).padding(.bottom, 24)
        }
        .frame(width: 520, height: 660)
        .background(Theme.card)
        .foregroundStyle(Theme.text)
    }

    private func question<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.ui(12, .semibold)).foregroundStyle(Theme.text2)
            content()
        }
    }

    /// O app já sabe quando foi: mostra o dia e a hora, e marca se foi de madrugada.
    @ViewBuilder private var whenRow: some View {
        if let r = model.state?.stats.lastRelapseAt {
            let hour = Calendar.current.component(.hour, from: r)
            HStack {
                Text(r.formatted(.dateTime.weekday(.wide).day().month().hour().minute().locale(L.locale)))
                    .font(.ui(13)).monospacedDigit()
                Spacer()
                if hour >= 22 || hour < 5 {
                    Text(L.t("lapse.risk")).font(.ui(12)).foregroundStyle(Theme.addictionText)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.field))
        }
    }

    private func toggle(_ set: inout Set<String>, _ k: String) {
        if set.contains(k) { set.remove(k) } else { set.insert(k) }
    }

    private func save() async {
        sending = true
        defer { sending = false }
        let ok = await model.send(.reviewLapse(before: Self.beforeKeys.filter(before.contains), felt: Self.feltKeys.filter(felt.contains), plan: plan))
        guard ok else { return }
        model.lastCelebration = L.t("lapse.saved")
        model.celebrate += 1
        AccessibilityNotification.Announcement(L.t("lapse.saved")).post()
        dismiss()
    }
}

/// Opção que liga e desliga (contorno roxo quando ligada). Usada nas perguntas do lapso e no onboarding.
struct ToggleChip: View {
    let label: String
    let on: Bool
    var dim = false
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.ui(12, .medium))
                .foregroundStyle(on ? Theme.brandSoft : Theme.text2)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? Theme.brand.opacity(0.18) : (hover ? Color.white.opacity(0.05) : Color.clear)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(on ? Theme.brand : Color.white.opacity(0.12), lineWidth: 1))
                .opacity(dim && !on ? 0.55 : 1)
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .focusEffectDisabled()
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.15), value: on)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
