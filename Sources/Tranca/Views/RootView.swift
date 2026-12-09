import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            if model.onboarded {
                mainUI.transition(.opacity.combined(with: .scale(scale: 0.985)))
            } else {
                OnboardingView().transition(.opacity)
            }
        }
    }

    private var mainUI: some View {
        @Bindable var model = model
        return ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                Sidebar()
                Group {
                    switch model.connection {
                    case .connected:
                        content
                    case .connecting:
                        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    case let .missing(reason):
                        InstallView(reason: reason)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if let t = model.toast {
                Toast(text: t).padding(.bottom, 20)
            }
        }
        .background(Theme.bg)
        .foregroundStyle(Theme.text)
        .sheet(item: $model.flow) { flow in
            Group {
                switch flow {
                case let .unlock(domain): UnlockFlowView(initialDomain: domain)
                case let .removal(listID, domain): RemovalFlowView(start: .request(listID: listID, domain: domain))
                case let .pendingRemoval(id): RemovalFlowView(start: .pending(id: id))
                case .lapse: LapseView()
                case .why: WhyView()
                }
            }
            .environment(model)
            .preferredColorScheme(.dark)
        }
    }

    @ViewBuilder private var content: some View {
        ZStack {
            switch model.screen {
            case .home: HomeView()
            case .lists: ListsView()
            case .newBlock: NewBlockView()
            case .report: ReportView()
            }
        }
        .background(Theme.bg)
        .id(model.screen)
        .transition(.opacity.animation(.easeOut(duration: 0.15)))
    }
}

struct Sidebar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                TicoView(mood: .calm, stage: model.tico?.stage ?? 0, size: 30)
                Text("Tranca").font(.ui(16, .bold))
            }
            .padding(.horizontal, 8)
            .padding(.top, 44)
            .padding(.bottom, 18)

            item(.home, L.t("nav.home"), .navHome)
            item(.lists, L.t("nav.lists"), .navLists)
            item(.newBlock, L.t("nav.new"), .navBlock)
            item(.report, L.t("nav.report"), .navReport)

            Spacer()

            // Só aparece quando pede ação: atualização do guardião ou guardião desligado.
            if case .missing = model.connection {
                GuardianNotice(kind: .off)
                    .padding(.bottom, Space.s)
                    .transition(.opacity.combined(with: .offset(y: 6)))
            } else if model.connection == .connected, let v = model.guardianVersion, v != Guardian.version {
                GuardianNotice(kind: .update)
                    .padding(.bottom, Space.s)
                    .transition(.opacity.combined(with: .offset(y: 6)))
            }

            LanguageMenu()
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 16)
        .frame(width: 220)
        .frame(maxHeight: .infinity)
        .background(Theme.sidebar)
        .overlay(alignment: .trailing) { Rectangle().fill(Color.white.opacity(0.06)).frame(width: 1) }
    }

    private func item(_ screen: Screen, _ title: String, _ icon: TrIcon) -> some View {
        let on = model.screen == screen
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { model.screen = screen }
        } label: {
            HStack(spacing: 10) {
                Icon(icon, size: 14).frame(width: 18)
                Text(title).font(.ui(13, .medium))
                Spacer()
            }
            .foregroundStyle(on ? Theme.brandSoft : Theme.secondary)
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? Theme.brand.opacity(0.16) : .clear))
            .hoverHighlight(radius: 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.connection != .connected)
        .opacity(model.connection == .connected ? 1 : 0.5)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Caixa no rodapé da barra lateral, acima do idioma, ocupando a largura toda.
struct GuardianNotice: View {
    enum Kind { case update, off }
    let kind: Kind
    @Environment(AppModel.self) private var model
    @State private var working = false

    var body: some View {
        let c = kind == .update ? Theme.brand : Theme.coral
        VStack(alignment: .leading, spacing: 4) {
            Text(L.t(kind == .update ? "sidebar.update.title" : "sidebar.off.title"))
                .font(.ui(12, .semibold)).foregroundStyle(Theme.text)
            Text(L.t(kind == .update ? "sidebar.update.body" : "sidebar.off.body"))
                .font(.ui(11)).lineSpacing(2).foregroundStyle(Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                working = true
                Task {
                    if let e = await Installer.install() { model.show(e) }
                    await model.refresh()
                    working = false
                }
            } label: {
                Text(working ? L.t("install.working") : L.t(kind == .update ? "sidebar.update.cta" : "sidebar.off.cta"))
            }
            .buttonStyle(PrimaryButtonStyle(color: c, height: 30))
            .font(.ui(12, .bold))
            .disabled(working)
            .padding(.top, 6)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(c.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(c.opacity(0.26)))
    }
}

struct InstallView: View {
    @Environment(AppModel.self) private var model
    let reason: String
    @State private var working = false

    var body: some View {
        VStack(spacing: 18) {
            TicoView(mood: .sleep, size: 140)
            Text(L.t("install.title")).font(.ui(24, .bold))
            Text(L.t("install.body"))
                .font(.ui(13)).lineSpacing(4).foregroundStyle(Theme.secondary).multilineTextAlignment(.center).frame(maxWidth: 460)
            Button {
                working = true
                Task {
                    if let e = await Installer.install() { model.show(e) }
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    await model.refresh()
                    working = false
                }
            } label: {
                Text(working ? L.t("install.working") : L.t("install.button")).frame(minWidth: 188)
            }
            .buttonStyle(PrimaryButtonStyle())
            .fixedSize()
            .disabled(working)
            Text(L.t("install.hint")).font(.ui(12)).foregroundStyle(Theme.muted)
            Text(reason).font(.ui(11)).foregroundStyle(Theme.muted)
        }
        .padding(40)
    }
}

/// Idioma do app. O idioma também escolhe os sites dos pacotes prontos.
struct LanguageMenu: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let _ = model.lang
        @Bindable var model = model
        Menu {
            Picker(selection: $model.lang) {
                ForEach(Lang.allCases) { l in Text("\(l.flag(region: model.region)) \(l.native)").tag(l) }
            } label: { EmptyView() }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 8) {
                TrIcon.globe.image(size: 13, color: Theme.secondary)
                Text(model.lang.native).font(.ui(12, .medium))
                Spacer()
                TrIcon.chevronUpDown.image(size: 10, color: Theme.secondary)
            }
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 10)
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
    }
}
