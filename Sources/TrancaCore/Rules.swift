import Foundation

/// As regras de fricção. Rodam dentro do guardião (root); o app só pede.
public enum Rules {
    public static func apply(_ request: Request, to state: inout GuardianState, now: Date, calendar: Calendar = .current) throws {
        switch request {
        case .getState:
            return

        case let .addList(name, kind, domains, schedule, quota, preset):
            let clean = try cleanDomains(domains)
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { throw RuleError("name_required") }
            if kind == .distraction, schedule == nil, clean.isEmpty {
                throw RuleError("sites_required")
            }
            if let s = schedule, s.weekdays.isEmpty { throw RuleError("day_required") }
            state.lists.append(BlockList(name: trimmed, kind: kind, domains: clean, schedule: kind == .distraction ? schedule : nil,
                                         dailyQuotaMinutes: kind == .distraction ? max(0, min(quota, 120)) : 0, createdAt: now, preset: preset))

        case let .updateList(id, name, schedule, quota):
            guard let i = state.lists.firstIndex(where: { $0.id == id }) else { throw RuleError("list_not_found") }
            var list = state.lists[i]
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { list.name = trimmed }
            if list.kind == .distraction {
                let changingRules = list.schedule != schedule || list.dailyQuotaMinutes != quota
                if changingRules && state.isActive(state.lists[i], at: now, calendar: calendar) {
                    throw RuleError("list_locked_rules")
                }
                if let s = schedule, s.weekdays.isEmpty { throw RuleError("day_required") }
                list.schedule = schedule
                list.dailyQuotaMinutes = max(0, min(quota, 120))
            }
            state.lists[i] = list

        case let .deleteList(id):
            guard let list = state.list(id) else { throw RuleError("list_not_found") }
            if list.kind == .addiction && !list.domains.isEmpty {
                throw RuleError("addiction_list_not_empty")
            }
            if list.kind == .distraction && state.isActive(list, at: now, calendar: calendar) {
                throw RuleError("list_locked")
            }
            state.lists.removeAll { $0.id == id }

        case let .addDomains(listID, domains):
            guard let i = state.lists.firstIndex(where: { $0.id == listID }) else { throw RuleError("list_not_found") }
            let clean = try cleanDomains(domains)
            guard !clean.isEmpty else { throw RuleError("not_a_site") }
            for d in clean where !state.lists[i].domains.contains(d) { state.lists[i].domains.append(d) }

        case let .removeDomain(listID, domain):
            guard let i = state.lists.firstIndex(where: { $0.id == listID }) else { throw RuleError("list_not_found") }
            let list = state.lists[i]
            if list.kind == .addiction {
                throw RuleError("addiction_removal_only")
            }
            if state.isActive(list, at: now, calendar: calendar) {
                throw RuleError("list_locked_add_only")
            }
            state.lists[i].domains.removeAll { $0 == domain }

        case let .startSession(listIDs, minutes):
            let ids = listIDs.filter { id in state.list(id)?.kind == .distraction }
            guard !ids.isEmpty else { throw RuleError("pick_distraction_list") }
            guard (5...(24 * 60 * 7)).contains(minutes) else { throw RuleError("invalid_duration") }
            state.sessions.append(FocusSession(listIDs: ids, totalSeconds: Double(minutes) * 60, startedAt: now))

        case let .requestGrant(domain, minutes, reason):
            guard let list = state.distractionList(containing: domain) else { throw RuleError("not_distraction_site") }
            guard state.kind(of: domain) == .distraction else { throw RuleError("addiction_no_grant") }
            guard state.isActive(list, at: now, calendar: calendar) else { throw RuleError("already_free") }
            guard list.dailyQuotaMinutes > 0 else { throw RuleError("no_quota") }
            guard reason.trimmingCharacters(in: .whitespacesAndNewlines).count >= Guardian.minimumGrantReason else {
                throw RuleError("reason_short", ["\(Guardian.minimumGrantReason)"])
            }
            guard state.grants.first(where: { $0.domain == domain && !$0.isFinished }) == nil else {
                throw RuleError("grant_in_progress")
            }
            let left = state.quotaRemainingMinutes(domain: domain, at: now, calendar: calendar)
            guard minutes >= 1, minutes <= left else { throw RuleError("quota_left", ["\(left)"]) }
            let g = Grant(listID: list.id, domain: domain, minutes: minutes, reason: reason, createdAt: now)
            state.grants.append(g)
            state.stats.unlocks.insert(UnlockLogEntry(id: g.id, date: now, domain: domain, reason: reason, minutes: minutes, usedSeconds: 0), at: 0)
            if state.stats.unlocks.count > 500 { state.stats.unlocks.removeLast(state.stats.unlocks.count - 500) }

        case let .cancelGrant(id):
            guard let i = state.grants.firstIndex(where: { $0.id == id }) else { return }
            if state.grants[i].isWaiting {
                // Desistiu na espera: não gasta cota e conta como vontade resistida.
                let g = state.grants.remove(at: i)
                state.stats.unlocks.removeAll { $0.id == g.id }
                state.stats.attempts.append(AttemptEvent(date: now, domain: g.domain, kind: .distraction, inApp: true))
            } else {
                state.grants[i].wallRemaining = 0
            }

        case let .heartbeat(usage):
            let key = DayKey.key(now, calendar: calendar)
            var day = state.stats.usage[key] ?? [:]
            for (rawDomain, seconds) in usage {
                guard let d = Domains.normalize(rawDomain), seconds > 0 else { continue }
                let s = min(seconds, 10) // ninguém usa mais que o intervalo entre batimentos
                day[d, default: 0] += s
                if let gi = state.grants.firstIndex(where: { $0.domain == d && $0.isOpen(at: now) }) {
                    state.grants[gi].consumedSeconds += s
                    let gid = state.grants[gi].id
                    if let li = state.stats.unlocks.firstIndex(where: { $0.id == gid }) {
                        state.stats.unlocks[li].usedSeconds = min(state.grants[gi].consumedSeconds, state.grants[gi].allowedSeconds)
                    }
                }
            }
            state.stats.usage[key] = day
            for i in state.grants.indices where !state.grants[i].isFinished { state.grants[i].lastHeartbeat = now }

        case let .requestRemoval(listID, domain, reason):
            guard let list = state.list(listID), list.kind == .addiction, list.domains.contains(domain) else {
                throw RuleError("not_addiction_site")
            }
            guard reason.trimmingCharacters(in: .whitespacesAndNewlines).count >= Guardian.minimumRemovalReason else {
                throw RuleError("removal_reason_short", ["\(Guardian.minimumRemovalReason)"])
            }
            guard !state.removals.contains(where: { $0.domain == domain }) else { throw RuleError("removal_exists") }
            state.removals.append(RemovalRequest(listID: listID, domain: domain, reason: reason, createdAt: now, why: state.stats.why ?? ""))

        case let .cancelRemoval(id):
            guard let r = state.removals.first(where: { $0.id == id }) else { return }
            state.removals.removeAll { $0.id == id }
            state.stats.bonusDays += 1
            state.stats.attempts.append(AttemptEvent(date: now, domain: r.domain, kind: .addiction, inApp: true))

        case let .confirmRemoval(id, phrase, language):
            guard let r = state.removals.first(where: { $0.id == id }) else { throw RuleError("removal_not_found") }
            guard r.isReady else { throw RuleError("removal_wait", [Fmt.clock(r.remainingSeconds)]) }
            let expected = state.removalPhrase(for: r.domain, at: now, language: language ?? "pt", calendar: calendar)
            guard phrase == expected else { throw RuleError("phrase_mismatch") }
            let status = state.ticoStatus(at: now, calendar: calendar)
            state.stats.recordDays = max(state.stats.recordDays, status.streakDays)
            state.stats.lastRelapseAt = now
            state.stats.relapses.append(now)
            if let i = state.lists.firstIndex(where: { $0.id == r.listID }) {
                state.lists[i].domains.removeAll { $0 == r.domain }
            }
            state.removals.removeAll { $0.id == id }

        case let .setProfile(why, actions, goal):
            let w = why.trimmingCharacters(in: .whitespacesAndNewlines)
            state.stats.why = w.isEmpty ? nil : String(w.prefix(Guardian.maximumWhy))
            let acts = actions.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            state.stats.actions = Array(acts.prefix(3)).map { String($0.prefix(Guardian.maximumAction)) }
            if let g = goal, g.perDay > 0, g.target > 0, !g.name.trimmingCharacters(in: .whitespaces).isEmpty {
                state.stats.goal = Goal(name: String(g.name.trimmingCharacters(in: .whitespaces).prefix(60)), perDay: g.perDay, target: g.target)
            } else {
                state.stats.goal = nil
            }

        case let .reviewLapse(before, felt, plan):
            guard let r = state.stats.lastRelapseAt else { throw RuleError("lapse_none") }
            var reviews = state.stats.lapseReviews ?? []
            reviews.removeAll { $0.relapseAt == r }
            reviews.append(LapseReview(relapseAt: r, date: now, before: Array(before.prefix(8)), felt: Array(felt.prefix(8)),
                                       plan: String(plan.trimmingCharacters(in: .whitespacesAndNewlines).prefix(160))))
            state.stats.lapseReviews = Array(reviews.suffix(50))
        }
    }

    /// Avança os relógios monotônicos e faz a limpeza. `elapsed` vem do relógio contínuo do guardião,
    /// não do relógio de parede: mudar a hora do Mac não adianta espera nenhuma.
    public static func tick(_ state: inout GuardianState, elapsed: Double, now: Date, calendar: Calendar = .current) {
        let dt = max(0, elapsed)
        for i in state.sessions.indices { state.sessions[i].remainingSeconds -= dt }
        state.sessions.removeAll { $0.remainingSeconds <= 0 }
        for i in state.removals.indices { state.removals[i].remainingSeconds = max(0, state.removals[i].remainingSeconds - dt) }
        for i in state.grants.indices {
            if state.grants[i].waitRemaining > 0 {
                state.grants[i].waitRemaining = max(0, state.grants[i].waitRemaining - dt)
            } else {
                state.grants[i].wallRemaining -= dt
            }
        }
        // Mantém só as liberações de ontem e hoje (a cota é diária).
        let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)) ?? now
        state.grants.removeAll { $0.isFinished && $0.createdAt < yesterday }
        if state.stats.attempts.count > 5000 { state.stats.attempts.removeFirst(state.stats.attempts.count - 5000) }
        if state.stats.usage.count > 120 {
            let keep = Set(state.stats.usage.keys.sorted().suffix(120))
            state.stats.usage = state.stats.usage.filter { keep.contains($0.key) }
        }
    }

    public static func recordAttempt(_ state: inout GuardianState, host: String, now: Date, calendar: Calendar = .current) -> AttemptEvent? {
        let blocked = state.blockedDomains(at: now, calendar: calendar)
        guard let domain = Domains.match(host: host, in: Array(blocked.keys)), let kind = blocked[domain] else { return nil }
        // Navegador tenta várias conexões seguidas: conta uma por site a cada 2 minutos.
        if let last = state.stats.attempts.last(where: { $0.domain == domain }), now.timeIntervalSince(last.date) < 120 { return nil }
        let e = AttemptEvent(date: now, domain: domain, kind: kind)
        state.stats.attempts.append(e)
        return e
    }

    static func cleanDomains(_ raw: [String]) throws -> [String] {
        var out: [String] = []
        for r in raw {
            guard let d = Domains.normalize(r) else {
                if r.trimmingCharacters(in: .whitespaces).isEmpty { continue }
                throw RuleError("invalid_site", [r])
            }
            if !out.contains(d) { out.append(d) }
        }
        return out
    }
}
