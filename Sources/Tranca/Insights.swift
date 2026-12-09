import Foundation

/// Contas que só a interface usa (relatório, início).
extension GuardianState {
    var distractionDomains: [String] { lists.filter { $0.kind == .distraction }.flatMap(\.domains) }

    func distractionSeconds(on day: Date) -> Double {
        let tracked = Set(distractionDomains)
        return usageSeconds(on: day).filter { tracked.contains($0.key) }.values.reduce(0, +)
    }

    func days(endingAt now: Date, count: Int) -> [Date] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        return (0..<count).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: today) }
    }

    /// Tempo recuperado nos últimos 7 dias, comparado à média diária da primeira semana com o Tranca.
    /// nil enquanto a primeira semana não terminou.
    func recoveredLastWeek(now: Date) -> Double? {
        let cal = Calendar.current
        let start = cal.startOfDay(for: stats.installedAt)
        guard let firstWeekEnd = cal.date(byAdding: .day, value: 7, to: start), now >= firstWeekEnd.addingTimeInterval(86400) else { return nil }
        let firstWeek = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }.map(distractionSeconds(on:)).reduce(0, +)
        let lastWeek = days(endingAt: now, count: 7).map(distractionSeconds(on:)).reduce(0, +)
        return max(0, firstWeek - lastWeek)
    }

    /// Fração do bloqueio de distração já cumprida (pra barra de progresso).
    func focusProgress(_ list: BlockList, at now: Date) -> Double {
        if let s = activeSession(for: list.id), s.totalSeconds > 0 {
            return 1 - s.remainingSeconds / s.totalSeconds
        }
        guard let sch = list.schedule else { return 0 }
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: now)
        let minute = Double((c.hour ?? 0) * 60 + (c.minute ?? 0)) + Double(c.second ?? 0) / 60
        var len = Double(sch.endMinute - sch.startMinute)
        var into = minute - Double(sch.startMinute)
        if len <= 0 { len += 1440 }
        if into < 0 { into += 1440 }
        return min(1, max(0, into / len))
    }
}
