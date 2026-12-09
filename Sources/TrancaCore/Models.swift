import Foundation

/// Vício fica trancado sempre. Distração tranca em horários ou sessões e tem cota.
public enum BlockKind: String, Codable, Sendable, CaseIterable {
    case addiction
    case distraction
}

/// Janela semanal em que uma lista de distração fica trancada.
public struct Schedule: Codable, Equatable, Sendable {
    /// Dias no padrão do `Calendar`: 1 = domingo … 7 = sábado.
    public var weekdays: Set<Int>
    /// Minutos desde a meia-noite.
    public var startMinute: Int
    public var endMinute: Int

    public init(weekdays: Set<Int>, startMinute: Int, endMinute: Int) {
        self.weekdays = weekdays
        self.startMinute = startMinute
        self.endMinute = endMinute
    }

    public static let workdays = Schedule(weekdays: [2, 3, 4, 5, 6], startMinute: 9 * 60, endMinute: 18 * 60)

    public func isActive(at date: Date, calendar: Calendar = .current) -> Bool {
        let c = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let wd = c.weekday, let h = c.hour, let m = c.minute else { return false }
        let minute = h * 60 + m
        if startMinute == endMinute { return weekdays.contains(wd) }
        if startMinute < endMinute {
            return weekdays.contains(wd) && minute >= startMinute && minute < endMinute
        }
        // Atravessa a meia-noite (ex.: 22h–2h).
        let yesterday = wd == 1 ? 7 : wd - 1
        return (weekdays.contains(wd) && minute >= startMinute) || (weekdays.contains(yesterday) && minute < endMinute)
    }

    /// Próximo instante em que o horário termina, se estiver ativo agora.
    public func currentEnd(after date: Date, calendar: Calendar = .current) -> Date? {
        guard isActive(at: date, calendar: calendar) else { return nil }
        var probe = calendar.date(bySetting: .second, value: 0, of: date) ?? date
        for _ in 0..<(60 * 24 * 2) {
            probe = probe.addingTimeInterval(60)
            if !isActive(at: probe, calendar: calendar) {
                return calendar.date(bySetting: .second, value: 0, of: probe) ?? probe
            }
        }
        return nil
    }

    public var timeLabel: String {
        if startMinute == endMinute { return "o dia todo" }
        func fmt(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
        return "\(fmt(startMinute))–\(fmt(endMinute))"
    }

    /// "seg–sex, 09:00–18:00", ou "o tempo todo".
    public var summary: String {
        if startMinute == endMinute && weekdays.count == 7 { return "o tempo todo" }
        return "\(daysLabel), \(timeLabel)"
    }

    public var daysLabel: String {
        let names = [1: "dom", 2: "seg", 3: "ter", 4: "qua", 5: "qui", 6: "sex", 7: "sáb"]
        if weekdays == [2, 3, 4, 5, 6] { return "seg–sex" }
        if weekdays.count == 7 { return "todo dia" }
        if weekdays == [1, 7] { return "fim de semana" }
        return [2, 3, 4, 5, 6, 7, 1].filter { weekdays.contains($0) }.compactMap { names[$0] }.joined(separator: ", ")
    }
}

public struct BlockList: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var kind: BlockKind
    public var domains: [String]
    public var schedule: Schedule?
    /// Minutos por site por dia que podem ser liberados enquanto a lista está trancada. 0 = sem cota.
    public var dailyQuotaMinutes: Int
    public var createdAt: Date
    /// De qual pacote pronto a lista veio (gambling, adult, social…), se veio de um.
    public var preset: String?

    public init(id: UUID = UUID(), name: String, kind: BlockKind, domains: [String], schedule: Schedule? = nil, dailyQuotaMinutes: Int = 0, createdAt: Date = Date(), preset: String? = nil) {
        self.id = id
        self.name = name
        self.kind = kind
        self.domains = domains
        self.schedule = schedule
        self.dailyQuotaMinutes = kind == .addiction ? 0 : dailyQuotaMinutes
        self.createdAt = createdAt
        self.preset = preset
    }
}

/// “Agora, por um tempo”. O tempo restante é descontado pelo relógio monotônico do guardião,
/// então adiantar o relógio do Mac não encurta a sessão.
public struct FocusSession: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var listIDs: [UUID]
    public var totalSeconds: Double
    public var remainingSeconds: Double
    public var startedAt: Date

    public init(id: UUID = UUID(), listIDs: [UUID], totalSeconds: Double, startedAt: Date = Date()) {
        self.id = id
        self.listIDs = listIDs
        self.totalSeconds = totalSeconds
        self.remainingSeconds = totalSeconds
        self.startedAt = startedAt
    }
}

/// Liberação curta de um site de distração, descontada da cota.
public struct Grant: Codable, Identifiable, Equatable, Sendable {
    public static let waitSeconds: Double = 120
    /// Quanto tempo de relógio uma liberação pode durar no máximo (o uso real costuma ser menor).
    public static let wallCapMultiplier: Double = 3
    /// Sem batimento do app por esse tempo, a liberação pausa e o site volta a trancar.
    public static let heartbeatTimeout: Double = 20

    public var id: UUID
    public var listID: UUID
    public var domain: String
    public var minutes: Int
    public var reason: String
    public var createdAt: Date
    public var waitRemaining: Double
    public var consumedSeconds: Double
    public var wallRemaining: Double
    public var lastHeartbeat: Date?

    public init(id: UUID = UUID(), listID: UUID, domain: String, minutes: Int, reason: String, createdAt: Date = Date()) {
        self.id = id
        self.listID = listID
        self.domain = domain
        self.minutes = minutes
        self.reason = reason
        self.createdAt = createdAt
        self.waitRemaining = Grant.waitSeconds
        self.consumedSeconds = 0
        self.wallRemaining = Double(minutes) * 60 * Grant.wallCapMultiplier
        self.lastHeartbeat = nil
    }

    public var allowedSeconds: Double { Double(minutes) * 60 }
    public var isWaiting: Bool { waitRemaining > 0 && !isFinished }
    public var isFinished: Bool { consumedSeconds >= allowedSeconds || wallRemaining <= 0 }
    public var remainingSeconds: Double { max(0, allowedSeconds - consumedSeconds) }

    /// Aberta (o site está liberado) só depois da espera e com o app vivo.
    public func isOpen(at now: Date) -> Bool {
        guard !isWaiting, !isFinished, let hb = lastHeartbeat else { return false }
        return now.timeIntervalSince(hb) < Grant.heartbeatTimeout
    }
}

/// Pedido pra tirar um site da lista de vício. Leva 72 horas de relógio monotônico.
public struct RemovalRequest: Codable, Identifiable, Equatable, Sendable {
    public static let waitSeconds: Double = 72 * 3600

    public var id: UUID
    public var listID: UUID
    public var domain: String
    public var reason: String
    public var createdAt: Date
    public var remainingSeconds: Double
    /// O porquê do momento em que a remoção começou ("" quando não havia). Trocar o porquê
    /// durante a espera não muda a frase. nil só em remoções criadas antes da 1.3.0.
    public var why: String?

    public init(id: UUID = UUID(), listID: UUID, domain: String, reason: String, createdAt: Date = Date(), why: String? = nil) {
        self.id = id
        self.listID = listID
        self.domain = domain
        self.reason = reason
        self.createdAt = createdAt
        self.why = why
        self.remainingSeconds = RemovalRequest.waitSeconds
    }

    public var isReady: Bool { remainingSeconds <= 0 }
}

public struct AttemptEvent: Codable, Equatable, Sendable {
    public var date: Date
    public var domain: String
    public var kind: BlockKind
    /// Vontade vencida dentro do app (desistiu da folga, cancelou uma remoção), não uma tentativa no navegador.
    public var inApp: Bool?

    public init(date: Date, domain: String, kind: BlockKind, inApp: Bool? = nil) {
        self.date = date
        self.domain = domain
        self.kind = kind
        self.inApp = inApp
    }
}

/// Meta do "eu futuro": quanto guardar por dia protegido até chegar no total.
public struct Goal: Codable, Equatable, Sendable {
    public var name: String
    public var perDay: Double
    public var target: Double

    public init(name: String, perDay: Double, target: Double) {
        self.name = name
        self.perDay = perDay
        self.target = target
    }
}

/// O que a pessoa respondeu depois de um lapso (as 3 perguntas e o plano de uma linha).
public struct LapseReview: Codable, Equatable, Sendable {
    public var relapseAt: Date
    public var date: Date
    public var before: [String]
    public var felt: [String]
    public var plan: String

    public init(relapseAt: Date, date: Date, before: [String], felt: [String], plan: String) {
        self.relapseAt = relapseAt
        self.date = date
        self.before = before
        self.felt = felt
        self.plan = plan
    }
}

public struct UnlockLogEntry: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var date: Date
    public var domain: String
    public var reason: String
    public var minutes: Int
    public var usedSeconds: Double

    public init(id: UUID, date: Date, domain: String, reason: String, minutes: Int, usedSeconds: Double) {
        self.id = id
        self.date = date
        self.domain = domain
        self.reason = reason
        self.minutes = minutes
        self.usedSeconds = usedSeconds
    }
}

public struct Stats: Codable, Equatable, Sendable {
    public var installedAt: Date
    public var lastRelapseAt: Date?
    public var relapses: [Date]
    /// Maior sequência já fechada (a atual é comparada na hora).
    public var recordDays: Int
    /// Dias de bônus na evolução (pedido de 72 h cancelado). Não zera: a Raiz só cresce.
    public var bonusDays: Int
    public var attempts: [AttemptEvent]
    /// "aaaa-MM-dd" → domínio → segundos com o site na tela.
    public var usage: [String: [String: Double]]
    public var unlocks: [UnlockLogEntry]
    /// O porquê da pessoa, em uma frase. Aparece no bloqueio e entra na frase de remoção.
    public var why: String?
    /// Até 3 coisas pra fazer no lugar quando a vontade vier.
    public var actions: [String]?
    public var goal: Goal?
    public var lapseReviews: [LapseReview]?

    public init(installedAt: Date = Date()) {
        self.installedAt = installedAt
        self.lastRelapseAt = nil
        self.relapses = []
        self.recordDays = 0
        self.bonusDays = 0
        self.attempts = []
        self.usage = [:]
        self.unlocks = []
    }
}

public struct GuardianState: Codable, Equatable, Sendable {
    public var version: Int
    public var lists: [BlockList]
    public var sessions: [FocusSession]
    public var grants: [Grant]
    public var removals: [RemovalRequest]
    public var stats: Stats

    public init(now: Date = Date()) {
        self.version = 1
        self.lists = []
        self.sessions = []
        self.grants = []
        self.removals = []
        self.stats = Stats(installedAt: now)
    }
}
