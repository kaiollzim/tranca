import Foundation

public enum DayKey {
    public static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Dias de calendário entre duas datas (0 se for o mesmo dia).
    public static func daysBetween(_ a: Date, _ b: Date, calendar: Calendar = .current) -> Int {
        let s = calendar.startOfDay(for: a)
        let e = calendar.startOfDay(for: b)
        return max(0, calendar.dateComponents([.day], from: s, to: e).day ?? 0)
    }
}

/// Como está o Tico, calculado só a partir do que aconteceu nos sites de vício.
public struct TicoStatus: Equatable, Sendable {
    public var streakDays: Int
    public var recordDays: Int
    public var totalCleanDays: Int
    /// 1…5. Cai pra 1 numa recaída e sobe 1 por dia limpo. A tela não mostra mais: só decide se o Tico está se curando.
    public var health: Int
    /// 0 nada, 1 broto (7 d), 2 laço (30 d), 3 coroa (90 d). Vem da Raiz, então nunca volta.
    public var stage: Int
    public var evolutionDays: Int
    public var nextStageAt: Int?

    public static let stageThresholds = [7, 30, 90]
    public static let stageNames = ["nada", "broto", "laço", "coroa"]
}

public extension GuardianState {
    // MARK: Listas e bloqueio

    func list(_ id: UUID) -> BlockList? { lists.first { $0.id == id } }

    func activeSession(for listID: UUID) -> FocusSession? {
        sessions.filter { $0.listIDs.contains(listID) && $0.remainingSeconds > 0 }
            .max { $0.remainingSeconds < $1.remainingSeconds }
    }

    func isActive(_ list: BlockList, at now: Date, calendar: Calendar = .current) -> Bool {
        switch list.kind {
        case .addiction:
            return !list.domains.isEmpty
        case .distraction:
            if activeSession(for: list.id) != nil { return true }
            if let s = list.schedule, s.isActive(at: now, calendar: calendar) { return true }
            return false
        }
    }

    /// Quando a lista libera (fim do horário ou da sessão, o que vier por último).
    func activeUntil(_ list: BlockList, at now: Date, calendar: Calendar = .current) -> Date? {
        guard list.kind == .distraction else { return nil }
        var ends: [Date] = []
        if let s = activeSession(for: list.id) { ends.append(now.addingTimeInterval(s.remainingSeconds)) }
        if let end = list.schedule?.currentEnd(after: now, calendar: calendar) { ends.append(end) }
        return ends.max()
    }

    func openGrants(at now: Date) -> [Grant] { grants.filter { $0.isOpen(at: now) } }

    /// Domínio base → tipo, de tudo que deve estar fechado agora.
    func blockedDomains(at now: Date, calendar: Calendar = .current) -> [String: BlockKind] {
        let open = Set(openGrants(at: now).map(\.domain))
        var out: [String: BlockKind] = [:]
        for list in lists where isActive(list, at: now, calendar: calendar) {
            for d in list.domains {
                if list.kind == .distraction && open.contains(d) { continue }
                if out[d] == .addiction { continue }
                out[d] = list.kind
            }
        }
        return out
    }

    /// Nomes que vão pro /etc/hosts.
    func hostNames(at now: Date, calendar: Calendar = .current) -> [String] {
        let blocked = blockedDomains(at: now, calendar: calendar)
        guard !blocked.isEmpty else { return [] }
        var names = Set<String>()
        for d in blocked.keys { Domains.hostNames(for: d).forEach { names.insert($0) } }
        // Um site liberado não pode continuar fechado por ser “extra” de outro (ex.: x.com ↔ twitter.com).
        let openNames = Set(openGrants(at: now).flatMap { Domains.hostNames(for: $0.domain) })
        names.subtract(openNames)
        Domains.privateRelayCanaries.forEach { names.insert($0) }
        Domains.dohHosts.forEach { names.insert($0) }
        return names.sorted()
    }

    func kind(of domain: String) -> BlockKind? {
        var found: BlockKind?
        for l in lists where l.domains.contains(domain) {
            if l.kind == .addiction { return .addiction }
            found = .distraction
        }
        return found
    }

    func distractionList(containing domain: String) -> BlockList? {
        lists.first { $0.kind == .distraction && $0.domains.contains(domain) }
    }

    // MARK: Cota

    /// Segundos da cota de hoje já gastos ou reservados (liberação em espera/aberta reserva o tempo inteiro).
    func quotaUsedSeconds(domain: String, at now: Date, calendar: Calendar = .current) -> Double {
        let today = DayKey.key(now, calendar: calendar)
        return grants
            .filter { $0.domain == domain && DayKey.key($0.createdAt, calendar: calendar) == today }
            .reduce(0) { acc, g in acc + (g.isFinished ? min(g.consumedSeconds, g.allowedSeconds) : g.allowedSeconds) }
    }

    func quotaRemainingMinutes(domain: String, at now: Date, calendar: Calendar = .current) -> Int {
        guard let list = distractionList(containing: domain), list.dailyQuotaMinutes > 0 else { return 0 }
        let left = Double(list.dailyQuotaMinutes * 60) - quotaUsedSeconds(domain: domain, at: now, calendar: calendar)
        return max(0, Int(left / 60))
    }

    // MARK: Estatística

    func usageSeconds(on day: Date, calendar: Calendar = .current) -> [String: Double] {
        stats.usage[DayKey.key(day, calendar: calendar)] ?? [:]
    }

    func attempts(on day: Date, kind: BlockKind? = nil, calendar: Calendar = .current) -> [AttemptEvent] {
        let key = DayKey.key(day, calendar: calendar)
        return stats.attempts.filter { DayKey.key($0.date, calendar: calendar) == key && (kind == nil || $0.kind == kind) }
    }

    func ticoStatus(at now: Date, calendar: Calendar = .current) -> TicoStatus {
        let start = stats.lastRelapseAt ?? stats.installedAt
        let streak = DayKey.daysBetween(start, now, calendar: calendar)
        let record = max(stats.recordDays, streak)
        let relapseDays = Set(stats.relapses.map { DayKey.key($0, calendar: calendar) }).count
        let total = max(0, DayKey.daysBetween(stats.installedAt, now, calendar: calendar) + 1 - relapseDays)
        let health: Int
        if let r = stats.lastRelapseAt {
            health = min(5, 1 + DayKey.daysBetween(r, now, calendar: calendar))
        } else {
            health = 5
        }
        // A Raiz: todos os dias protegidos somados (mais os bônus). Não zera numa recaída.
        let evo = total + stats.bonusDays
        let stage = TicoStatus.stageThresholds.filter { evo >= $0 }.count
        let next = TicoStatus.stageThresholds.first { evo < $0 }
        return TicoStatus(streakDays: streak, recordDays: record, totalCleanDays: total, health: health,
                          stage: stage, evolutionDays: evo, nextStageAt: next)
    }

    /// Frase que precisa ser digitada pra concluir a saída de um site de vício.
    /// Usa o porquê guardado quando a remoção começou; sem remoção pendente, o porquê de agora.
    func removalPhrase(for domain: String, at now: Date, language: String = "pt", calendar: Calendar = .current) -> String {
        let why = removals.first(where: { $0.domain == domain })?.why ?? stats.why
        return CoreText.removalPhrase(domain: domain, why: why?.isEmpty == true ? nil : why, lang: language)
    }

    /// Houve uma recaída e a pessoa ainda não respondeu as 3 perguntas sobre ela.
    var lapsePending: Bool {
        guard let r = stats.lastRelapseAt else { return false }
        return !(stats.lapseReviews ?? []).contains { $0.relapseAt == r }
    }

    /// Quanto da meta do eu futuro já foi guardado (0…1), pelos dias protegidos.
    func goalProgress(at now: Date, calendar: Calendar = .current) -> Double? {
        guard let g = stats.goal, g.target > 0 else { return nil }
        let days = ticoStatus(at: now, calendar: calendar).totalCleanDays
        return min(1, Double(days) * g.perDay / g.target)
    }
}

/// Formatação curta em português usada no app inteiro.
public enum Fmt {
    public static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded(.down)))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%02d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    public static func duration(_ seconds: Double) -> String {
        let m = Int((seconds / 60).rounded())
        if m < 60 { return "\(m) min" }
        let h = m / 60, r = m % 60
        return r == 0 ? "\(h) h" : "\(h) h \(String(format: "%02d", r))"
    }

    public static func days(_ n: Int) -> String { n == 1 ? "1 dia" : "\(n) dias" }

    public static func sites(_ n: Int) -> String { n == 1 ? "1 site" : "\(n) sites" }
}
