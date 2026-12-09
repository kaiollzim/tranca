import Foundation
import Testing


private var cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
    return c
}()

/// Quarta, 25/11/2026 às 14:00 (horário de Brasília).
private let wed14 = cal.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 14))!

private func baseState() throws -> GuardianState {
    var s = GuardianState(now: wed14.addingTimeInterval(-20 * 86400))
    try Rules.apply(.addList(name: "Apostas", kind: .addiction, domains: ["bet365.com", "https://www.Betano.com/sports"], schedule: nil, quotaMinutes: 30), to: &s, now: wed14, calendar: cal)
    try Rules.apply(.addList(name: "Redes", kind: .distraction, domains: ["instagram.com", "x.com"], schedule: .workdays, quotaMinutes: 20), to: &s, now: wed14, calendar: cal)
    return s
}

@Test func normalizesDomains() {
    #expect(Domains.normalize("https://www.Instagram.com/reels/?a=1") == "instagram.com")
    #expect(Domains.normalize("m.youtube.com:443") == "m.youtube.com")
    #expect(Domains.normalize("not a site") == nil)
    #expect(Domains.normalize("localhost") == nil)
}

@Test func addictionAlwaysBlockedDistractionOnSchedule() throws {
    let s = try baseState()
    #expect(s.lists[0].domains == ["bet365.com", "betano.com"])
    #expect(s.lists[0].dailyQuotaMinutes == 0)
    let wed = s.blockedDomains(at: wed14, calendar: cal)
    #expect(wed["bet365.com"] == .addiction)
    #expect(wed["instagram.com"] == .distraction)
    let sat = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 14))!
    let weekend = s.blockedDomains(at: sat, calendar: cal)
    #expect(weekend["bet365.com"] == .addiction)
    #expect(weekend["instagram.com"] == nil)
    let names = s.hostNames(at: wed14, calendar: cal)
    #expect(names.contains("www.instagram.com"))
    #expect(names.contains("twitter.com"))
    #expect(names.contains("mask.icloud.com"))
}

@Test func addictionCannotBeRemovedOrGranted() throws {
    var s = try baseState()
    let id = s.lists[0].id
    #expect(throws: RuleError.self) { try Rules.apply(.removeDomain(listID: id, domain: "bet365.com"), to: &s, now: wed14, calendar: cal) }
    #expect(throws: RuleError.self) { try Rules.apply(.requestGrant(domain: "bet365.com", minutes: 5, reason: "só cinco minutinhos"), to: &s, now: wed14, calendar: cal) }
    #expect(throws: RuleError.self) { try Rules.apply(.deleteList(id: id), to: &s, now: wed14, calendar: cal) }
}

@Test func distractionCannotShrinkWhileActive() throws {
    var s = try baseState()
    let id = s.lists[1].id
    #expect(throws: RuleError.self) { try Rules.apply(.removeDomain(listID: id, domain: "x.com"), to: &s, now: wed14, calendar: cal) }
    try Rules.apply(.addDomains(listID: id, domains: ["tiktok.com"]), to: &s, now: wed14, calendar: cal)
    #expect(s.lists[1].domains.contains("tiktok.com"))
    let night = cal.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 22))!
    try Rules.apply(.removeDomain(listID: id, domain: "x.com"), to: &s, now: night, calendar: cal)
    #expect(!s.lists[1].domains.contains("x.com"))
}

@Test func grantWaitsThenOpensAndConsumesQuota() throws {
    var s = try baseState()
    try Rules.apply(.requestGrant(domain: "instagram.com", minutes: 5, reason: "responder um cliente"), to: &s, now: wed14, calendar: cal)
    #expect(s.quotaRemainingMinutes(domain: "instagram.com", at: wed14, calendar: cal) == 15)
    #expect(s.blockedDomains(at: wed14, calendar: cal)["instagram.com"] != nil)
    // Espera de 2 min.
    var now = wed14.addingTimeInterval(121)
    Rules.tick(&s, elapsed: 121, now: now, calendar: cal)
    try Rules.apply(.heartbeat(usage: [:]), to: &s, now: now, calendar: cal)
    #expect(s.blockedDomains(at: now, calendar: cal)["instagram.com"] == nil)
    #expect(!s.hostNames(at: now, calendar: cal).contains("www.instagram.com"))
    // 5 minutos com o site na tela.
    for _ in 0..<150 {
        now = now.addingTimeInterval(2)
        Rules.tick(&s, elapsed: 2, now: now, calendar: cal)
        try Rules.apply(.heartbeat(usage: ["instagram.com": 2]), to: &s, now: now, calendar: cal)
    }
    #expect(s.grants[0].isFinished)
    #expect(s.blockedDomains(at: now, calendar: cal)["instagram.com"] == .distraction)
    #expect(s.stats.unlocks[0].usedSeconds == 300)
    #expect(s.usageSeconds(on: now, calendar: cal)["instagram.com"] == 300)
    #expect(s.quotaRemainingMinutes(domain: "instagram.com", at: now, calendar: cal) == 15)
    #expect(throws: RuleError.self) { try Rules.apply(.requestGrant(domain: "instagram.com", minutes: 20, reason: "mais um pouquinho"), to: &s, now: now, calendar: cal) }
}

@Test func grantClosesWithoutHeartbeat() throws {
    var s = try baseState()
    try Rules.apply(.requestGrant(domain: "x.com", minutes: 5, reason: "ver uma notícia"), to: &s, now: wed14, calendar: cal)
    var now = wed14.addingTimeInterval(121)
    Rules.tick(&s, elapsed: 121, now: now, calendar: cal)
    try Rules.apply(.heartbeat(usage: [:]), to: &s, now: now, calendar: cal)
    #expect(s.blockedDomains(at: now, calendar: cal)["x.com"] == nil)
    now = now.addingTimeInterval(30)
    #expect(s.blockedDomains(at: now, calendar: cal)["x.com"] == .distraction)
}

@Test func removalTakes72MonotonicHoursAndHurtsTico() throws {
    var s = try baseState()
    let id = s.lists[0].id
    let reason = String(repeating: "eu juro que consigo controlar e é só pro jogo de domingo. ", count: 2)
    try Rules.apply(.requestRemoval(listID: id, domain: "bet365.com", reason: reason), to: &s, now: wed14, calendar: cal)
    let rid = s.removals[0].id
    // Adiantar o relógio de parede não ajuda: só o tempo monotônico conta.
    let future = wed14.addingTimeInterval(80 * 3600)
    let phrase = s.removalPhrase(for: "bet365.com", at: future, calendar: cal)
    #expect(throws: RuleError.self) { try Rules.apply(.confirmRemoval(id: rid, phrase: phrase), to: &s, now: future, calendar: cal) }
    Rules.tick(&s, elapsed: 72 * 3600, now: future, calendar: cal)
    #expect(throws: RuleError.self) { try Rules.apply(.confirmRemoval(id: rid, phrase: phrase + "x"), to: &s, now: future, calendar: cal) }
    let before = s.ticoStatus(at: future, calendar: cal)
    #expect(before.health == 5)
    #expect(before.streakDays == 23)
    try Rules.apply(.confirmRemoval(id: rid, phrase: phrase), to: &s, now: future, calendar: cal)
    #expect(!s.lists[0].domains.contains("bet365.com"))
    let after = s.ticoStatus(at: future, calendar: cal)
    #expect(after.health == 1)
    #expect(after.streakDays == 0)
    #expect(after.recordDays == 23)
    // A Raiz não zera: o Tico continua no estágio que já tinha.
    #expect(after.stage == before.stage)
    #expect(after.stage >= 1)
    #expect(s.lapsePending)
    let threeDaysLater = s.ticoStatus(at: future.addingTimeInterval(3 * 86400), calendar: cal)
    #expect(threeDaysLater.health == 4)
}

@Test func cancelingRemovalGivesBonus() throws {
    var s = try baseState()
    let reason = String(repeating: "x", count: 90)
    try Rules.apply(.requestRemoval(listID: s.lists[0].id, domain: "betano.com", reason: reason), to: &s, now: wed14, calendar: cal)
    try Rules.apply(.cancelRemoval(id: s.removals[0].id), to: &s, now: wed14, calendar: cal)
    #expect(s.stats.bonusDays == 1)
    #expect(s.removals.isEmpty)
    #expect(s.attempts(on: wed14, kind: .addiction, calendar: cal).count == 1)
}

@Test func attemptsAreDeduplicated() throws {
    var s = try baseState()
    #expect(Rules.recordAttempt(&s, host: "www.bet365.com", now: wed14, calendar: cal)?.kind == .addiction)
    #expect(Rules.recordAttempt(&s, host: "bet365.com", now: wed14.addingTimeInterval(30), calendar: cal) == nil)
    #expect(Rules.recordAttempt(&s, host: "mobile.twitter.com", now: wed14, calendar: cal)?.domain == "x.com")
    #expect(Rules.recordAttempt(&s, host: "google.com", now: wed14, calendar: cal) == nil)
}

@Test func sessionUsesMonotonicTime() throws {
    var s = try baseState()
    let sat = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 14))!
    try Rules.apply(.startSession(listIDs: [s.lists[1].id], minutes: 60), to: &s, now: sat, calendar: cal)
    #expect(s.blockedDomains(at: sat.addingTimeInterval(10 * 3600), calendar: cal)["instagram.com"] == .distraction)
    Rules.tick(&s, elapsed: 3600, now: sat.addingTimeInterval(3600), calendar: cal)
    #expect(s.blockedDomains(at: sat.addingTimeInterval(3600), calendar: cal)["instagram.com"] == nil)
}

@Test func hostsMergeKeepsUserContent() {
    let original = "127.0.0.1 localhost\n255.255.255.255 broadcasthost\n"
    let merged = HostsFile.merged(original, names: ["instagram.com"])
    #expect(merged.contains("127.77.0.1 instagram.com"))
    #expect(merged.hasPrefix("127.0.0.1 localhost"))
    let cleaned = HostsFile.merged(merged, names: [])
    #expect(cleaned == original)
    let again = HostsFile.merged(merged, names: ["instagram.com"])
    #expect(again == merged)
}

@Test func removalPhraseFollowsLanguage() throws {
    var s = try baseState()
    let reason = String(repeating: "x", count: 90)
    try Rules.apply(.requestRemoval(listID: s.lists[0].id, domain: "betano.com", reason: reason), to: &s, now: wed14, calendar: cal)
    let rid = s.removals[0].id
    let later = wed14.addingTimeInterval(80 * 3600)
    Rules.tick(&s, elapsed: 72 * 3600, now: later, calendar: cal)
    let en = s.removalPhrase(for: "betano.com", at: later, language: "en", calendar: cal)
    #expect(en.hasPrefix("I choose to remove betano.com"))
    let pt = s.removalPhrase(for: "betano.com", at: later, calendar: cal)
    #expect(throws: RuleError.self) { try Rules.apply(.confirmRemoval(id: rid, phrase: pt, language: "en"), to: &s, now: later, calendar: cal) }
    try Rules.apply(.confirmRemoval(id: rid, phrase: en, language: "en"), to: &s, now: later, calendar: cal)
    #expect(!s.lists[0].domains.contains("betano.com"))
}

@Test func errorsCarryCodes() throws {
    var s = try baseState()
    do {
        try Rules.apply(.removeDomain(listID: s.lists[0].id, domain: "bet365.com"), to: &s, now: wed14, calendar: cal)
        Issue.record("deveria falhar")
    } catch let e as RuleError {
        #expect(e.code == "addiction_removal_only")
        #expect(CoreText.error(e.code, args: e.args, lang: "ja").contains("72"))
    }
    #expect(CoreText.days(3, lang: "ru") == "3 дня")
    #expect(CoreText.days(5, lang: "ru") == "5 дней")
}

@Test func languagePacksCoverEveryCountryOfTheLanguage() {
    func pack(_ id: PackID, _ lang: String, _ region: String?) -> [String] {
        Presets.packs(language: lang, region: region).first { $0.id == id }!.domains
    }
    // Português tranca as apostas do Brasil e de Portugal, mesmo num Mac do Brasil.
    let ptGambling = pack(.gambling, "pt", "BR")
    #expect(ptGambling.contains { $0.hasSuffix(".bet.br") })
    #expect(ptGambling.contains { $0.hasSuffix(".pt") })
    // Espanhol cobre Espanha, México, Argentina e Colômbia.
    #expect(Presets.addictionCountries(language: "es", region: nil) == ["ES", "MX", "AR", "CO"])
    // Quem mora fora ganha também as apostas do país do Mac.
    #expect(Presets.addictionCountries(language: "pt", region: "DE") == ["BR", "PT", "DE"])
    // Distração usa um país só: o do Mac se ele fala o idioma, senão o padrão.
    #expect(Presets.distractionCountry(language: "pt", region: "PT") == "PT")
    #expect(Presets.distractionCountry(language: "pt", region: "DE") == "BR")
    #expect(!pack(.news, "ja", "JP").contains("yahoo.co.jp"))
    #expect(pack(.social, "xx", nil).contains("instagram.com"))
    for p in Presets.packs(language: "en", region: nil) { #expect(!p.domains.isEmpty) }
    // Sem repetidos depois de juntar os países.
    let es = pack(.gambling, "es", nil)
    #expect(Set(es).count == es.count)
}


@Test func profileWhyGoesIntoRemovalPhraseAndLapseReviewClearsPending() throws {
    var s = try baseState()
    try Rules.apply(.setProfile(why: "  Quero dormir antes da 1h.  ", actions: ["Dar uma volta", "", "Beber água", "Ler", "Correr"], goal: Goal(name: "Viagem", perDay: 40, target: 3000)), to: &s, now: wed14, calendar: cal)
    #expect(s.stats.why == "Quero dormir antes da 1h.")
    #expect(s.stats.actions == ["Dar uma volta", "Beber água", "Ler"])
    let phrase = s.removalPhrase(for: "bet365.com", at: wed14, calendar: cal)
    #expect(phrase == "Eu escolho tirar bet365.com da minha proteção. Quando instalei o Tranca, eu disse: Quero dormir antes da 1h.")
    #expect((s.goalProgress(at: wed14, calendar: cal) ?? 0) > 0)

    #expect(throws: RuleError.self) { try Rules.apply(.reviewLapse(before: ["tired"], felt: ["anxious"], plan: "x"), to: &s, now: wed14, calendar: cal) }
    let reason = String(repeating: "x", count: 90)
    try Rules.apply(.requestRemoval(listID: s.lists[0].id, domain: "betano.com", reason: reason), to: &s, now: wed14, calendar: cal)
    let later = wed14.addingTimeInterval(80 * 3600)
    Rules.tick(&s, elapsed: 72 * 3600, now: later, calendar: cal)
    try Rules.apply(.confirmRemoval(id: s.removals[0].id, phrase: s.removalPhrase(for: "betano.com", at: later, calendar: cal)), to: &s, now: later, calendar: cal)
    #expect(s.lapsePending)
    try Rules.apply(.reviewLapse(before: ["tired", "alone"], felt: ["anxious"], plan: "notebook fora do quarto"), to: &s, now: later, calendar: cal)
    #expect(!s.lapsePending)
    #expect(s.stats.lapseReviews?.count == 1)
}

@Test func pendingRemovalKeepsThePhraseFromWhenItStarted() throws {
    var s = try baseState()
    try Rules.apply(.setProfile(why: "Quero dormir antes da 1h e juntar pra viagem.", actions: [], goal: nil), to: &s, now: wed14, calendar: cal)
    try Rules.apply(.requestRemoval(listID: s.lists[0].id, domain: "betano.com", reason: String(repeating: "x", count: 90)), to: &s, now: wed14, calendar: cal)
    let before = s.removalPhrase(for: "betano.com", at: wed14, calendar: cal)
    // Encurtar o porquê no meio da espera não encurta a frase.
    try Rules.apply(.setProfile(why: "a", actions: [], goal: nil), to: &s, now: wed14, calendar: cal)
    #expect(s.removalPhrase(for: "betano.com", at: wed14, calendar: cal) == before)
    // Sites sem remoção pendente já usam o porquê novo.
    #expect(s.removalPhrase(for: "bet365.com", at: wed14, calendar: cal).hasSuffix("eu disse: a"))
    // Quem não tinha porquê ao começar continua com a frase sem porquê.
    try Rules.apply(.setProfile(why: "", actions: [], goal: nil), to: &s, now: wed14, calendar: cal)
    try Rules.apply(.requestRemoval(listID: s.lists[0].id, domain: "bet365.com", reason: String(repeating: "x", count: 90)), to: &s, now: wed14, calendar: cal)
    try Rules.apply(.setProfile(why: "Outro motivo qualquer.", actions: [], goal: nil), to: &s, now: wed14, calendar: cal)
    #expect(!s.removalPhrase(for: "bet365.com", at: wed14, calendar: cal).contains("eu disse"))
}

@Test func inAppResistedAttemptsAreMarked() throws {
    var s = try baseState()
    let reason = String(repeating: "x", count: 90)
    try Rules.apply(.requestRemoval(listID: s.lists[0].id, domain: "betano.com", reason: reason), to: &s, now: wed14, calendar: cal)
    try Rules.apply(.cancelRemoval(id: s.removals[0].id), to: &s, now: wed14, calendar: cal)
    #expect(s.stats.attempts.last?.inApp == true)
}
