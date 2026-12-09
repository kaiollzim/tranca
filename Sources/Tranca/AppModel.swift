import AppKit
import Observation
import SwiftUI

enum Connection: Equatable {
    case connecting
    case connected
    case missing(String)
}

enum Screen: Hashable {
    case home, lists, newBlock, report
}

enum Flow: Identifiable, Equatable {
    case unlock(domain: String?)
    case removal(listID: UUID, domain: String)
    case pendingRemoval(id: UUID)
    /// As 3 perguntas depois de um lapso.
    case lapse
    /// Escrever ou mudar o seu porquê.
    case why

    var id: String {
        switch self {
        case .lapse: return "lapse"
        case .why: return "why"
        case let .unlock(d): return "unlock-\(d ?? "")"
        case let .removal(l, d): return "removal-\(l)-\(d)"
        case let .pendingRemoval(id): return "pending-\(id)"
        }
    }
}

/// Fonte de verdade do app: o último estado que o guardião mandou, e o canal pra pedir coisas.
@MainActor
@Observable
final class AppModel {
    var state: GuardianState?
    /// Momento (relógio local) em que `state` chegou. Usado pra contar os segundos entre uma sincronização e outra.
    var syncedAt = Date()
    var guardianVersion: String?
    var connection: Connection = .connecting
    var screen: Screen = .home
    /// Qual frase o Novo bloqueio abre ligada. "Proteger agora" (vício) muda pra .addiction; o resto abre distração.
    var newBlockStart: BlockKind = .distraction
    var flow: Flow?
    var toast: String?
    /// Muda quando o Tico deve dar um pulinho (impulso resistido, pedido cancelado…).
    var celebrate = 0
    var lastCelebration: String?

    /// Idioma do app, salvo entre aberturas. Ele também escolhe os sites dos pacotes prontos.
    var lang: Lang {
        didSet { L.lang = lang; UserDefaults.standard.set(lang.rawValue, forKey: "lang") }
    }
    /// Região do Mac. Não aparece na tela: só ajusta os pacotes (ver Presets.packs).
    let region = Locale.current.region?.identifier
    var packs: [Preset] { Presets.packs(language: lang.rawValue, region: region) }
    /// Já passou pelo onboarding?
    var onboarded: Bool {
        didSet { UserDefaults.standard.set(onboarded, forKey: "onboarded") }
    }

    let socketPath: String
    let tracker = BrowserTracker()
    private var timer: Timer?
    private var knownAttempts = -1
    private var failures = 0
    private var hud: HUDController?
    private var blockCard: BlockCardController?
    /// Último site barrado no navegador (pro ícone da barra de menu ficar "atento" por um minuto).
    var lastBlockedAt: Date?
    /// O porquê escrito no onboarding, guardado até o guardião estar instalado pra receber.
    var profileDraft: ProfileDraft? {
        didSet {
            if let d = profileDraft, let data = try? JSONEncoder().encode(d) { UserDefaults.standard.set(data, forKey: "profileDraft") }
            else { UserDefaults.standard.removeObject(forKey: "profileDraft") }
        }
    }
    private var sendingProfile = false

    init() {
        socketPath = ProcessInfo.processInfo.environment["TRANCA_SOCKET"] ?? Guardian.socketPath
        let d = UserDefaults.standard
        onboarded = d.bool(forKey: "onboarded")
        let l = d.string(forKey: "lang").flatMap(Lang.init(rawValue:)) ?? Lang.fromSystem()
        lang = l
        L.lang = l
        d.removeObject(forKey: "country") // versões antigas guardavam um país escolhido à mão
        profileDraft = d.data(forKey: "profileDraft").flatMap { try? JSONDecoder().decode(ProfileDraft.self, from: $0) }
    }

    func start() {
        guard timer == nil else { return }
        hud = HUDController(model: self)
        blockCard = BlockCardController(model: self)
        Task { await refresh() }
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.beat() }
        }
    }

    // MARK: Conversa com o guardião

    @discardableResult
    func send(_ request: Request, quiet: Bool = false) async -> Bool {
        let path = socketPath
        let result: Result<Response, Error> = await Task.detached(priority: .userInitiated) {
            Result { try LineSocket.send(request, to: path) }
        }.value
        switch result {
        case let .success(r):
            if let s = r.state { apply(s) }
            guardianVersion = r.guardianVersion
            failures = 0
            connection = .connected
            if !r.ok, !quiet { show(L.error(code: r.errorCode, args: r.errorArgs, fallback: r.error)) }
            return r.ok
        case let .failure(e):
            failures += 1
            if connection != .connected || failures >= 3 { connection = .missing(e.localizedDescription) }
            if !quiet { show(L.t("err.noresponse")) }
            return false
        }
    }

    func refresh() async { await send(.getState, quiet: true) }

    private func beat() async {
        let domains = state?.lists.filter { $0.kind == .distraction }.flatMap(\.domains) ?? []
        let usage = tracker.sample(trackedDomains: domains)
        await send(.heartbeat(usage: usage), quiet: true)
        hud?.update()
    }

    private func apply(_ s: GuardianState) {
        let count = s.stats.attempts.count
        if knownAttempts >= 0, count > knownAttempts, let last = s.stats.attempts.last {
            if last.inApp != true {
                // Tentativa de verdade no navegador: o cartão aparece no canto com o porquê da pessoa.
                lastBlockedAt = Date()
                if onboarded { blockCard?.show(last, state: s) }
            }
            celebrate += 1
            let msg = last.kind == .addiction ? L.t("cheer.addiction") : L.f("cheer.distraction", last.domain)
            lastCelebration = msg
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
                if self?.lastCelebration == msg { self?.lastCelebration = nil }
            }
        }
        knownAttempts = count
        state = s
        syncedAt = Date()
        if let d = profileDraft, !sendingProfile {
            // O porquê do onboarding só chega no guardião depois que ele está instalado.
            sendingProfile = true
            Task {
                if await send(.setProfile(why: d.why, actions: d.actions, goal: d.goal), quiet: true) { profileDraft = nil }
                sendingProfile = false
            }
        }
    }

    func show(_ message: String) {
        withAnimation(.easeOut(duration: 0.2)) { toast = message }
        // O VoiceOver lê o aviso: sem isso, quem não enxerga a tela não sabe que algo deu errado.
        AccessibilityNotification.Announcement(message).post()
        let current = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            if self?.toast == current { withAnimation(Theme.spring) { self?.toast = nil } }
        }
    }

    /// Quanto já passou desde a última sincronização (pra contagens locais suaves).
    func drift(_ now: Date = Date()) -> Double { max(0, now.timeIntervalSince(syncedAt)) }

    // MARK: Atalhos de leitura

    var tico: TicoStatus? { state?.ticoStatus(at: Date()) }

    var hasAddiction: Bool { state?.lists.contains { $0.kind == .addiction && !$0.domains.isEmpty } ?? false }

    var activeDistractionLists: [BlockList] {
        guard let s = state else { return [] }
        return s.lists.filter { $0.kind == .distraction && s.isActive($0, at: Date()) }
    }

    /// Depois de um lapso o Tico fica "se curando" (nunca machucado) até a saúde voltar.
    func ticoMood(default fallback: TicoMood = .watch) -> TicoMood {
        guard let t = tico else { return .calm }
        if t.health < 5 || state?.lapsePending == true { return .healing }
        return fallback
    }

    /// Ganhou o cobertor do recomeço e ainda está se curando: o Tico usa.
    var wearsBlanket: Bool {
        guard let s = state, !(s.stats.lapseReviews ?? []).isEmpty, let t = tico else { return false }
        return t.health < 5
    }

    /// Humor do ícone da barra de menu.
    var menuMood: MenuMood {
        if let b = lastBlockedAt, Date().timeIntervalSince(b) < 60 { return .watch }
        if connection == .connected, let t = tico, hasAddiction, t.health < 5 || state?.lapsePending == true { return .healing }
        if connection != .connected || (!hasAddiction && activeDistractionLists.isEmpty) { return .sleep }
        return .calm
    }

    func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let w = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" || $0.title == "Tranca" }) {
            w.makeKeyAndOrderFront(nil)
        }
    }
}

/// O que a pessoa escreveu no passo "o seu porquê" do onboarding.
struct ProfileDraft: Codable, Equatable {
    var why: String
    var actions: [String]
    var goal: Goal?
}

enum MenuMood: Equatable { case calm, watch, sleep, healing }
