import Foundation

public enum Domains {
    /// "https://www.Instagram.com/reels/" → "instagram.com". Devolve nil se não parecer um domínio.
    public static func normalize(_ raw: String) -> String? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let r = s.range(of: "://") { s = String(s[r.upperBound...]) }
        if let i = s.firstIndex(where: { $0 == "/" || $0 == "?" || $0 == "#" }) { s = String(s[..<i]) }
        if let at = s.lastIndex(of: "@") { s = String(s[s.index(after: at)...]) }
        if let colon = s.firstIndex(of: ":") { s = String(s[..<colon]) }
        while s.hasSuffix(".") { s.removeLast() }
        if s.hasPrefix("*.") { s.removeFirst(2) }
        if s.hasPrefix("www.") { s.removeFirst(4) }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789.-")
        guard !s.isEmpty, s.count <= 253, s.contains("."),
              s.unicodeScalars.allSatisfy({ allowed.contains($0) }),
              !s.hasPrefix("."), !s.hasPrefix("-"), !s.contains("..") else { return nil }
        return s
    }

    /// Subdomínios que entram junto. O /etc/hosts não aceita curinga, então listamos os comuns.
    public static let extras: [String: [String]] = [
        "instagram.com": ["i.instagram.com", "l.instagram.com", "help.instagram.com"],
        "x.com": ["twitter.com", "www.twitter.com", "mobile.twitter.com", "mobile.x.com"],
        "twitter.com": ["x.com", "www.x.com", "mobile.twitter.com", "mobile.x.com"],
        "youtube.com": ["youtu.be", "www.youtu.be", "youtube-nocookie.com", "www.youtube-nocookie.com"],
        "facebook.com": ["web.facebook.com", "fb.com", "www.fb.com", "touch.facebook.com"],
        "reddit.com": ["old.reddit.com", "new.reddit.com", "np.reddit.com", "redd.it", "sh.reddit.com"],
        "tiktok.com": ["vm.tiktok.com", "vt.tiktok.com"],
        "threads.net": ["threads.com", "www.threads.com"],
        "twitch.tv": ["clips.twitch.tv", "m.twitch.tv"],
        "kwai.com": ["m.kwai.com"],
    ]

    public static func hostNames(for domain: String) -> [String] {
        var names = [domain, "www." + domain, "m." + domain, "mobile." + domain]
        names += extras[domain] ?? []
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    /// Fechar esses nomes desliga o Retransmissão Privada do iCloud, que ignora o /etc/hosts no Safari.
    public static let privateRelayCanaries = ["mask.icloud.com", "mask-h2.icloud.com"]

    /// Servidores de DNS criptografado (DoH). Fechar o nome faz Firefox e Chrome voltarem pro DNS do sistema,
    /// que respeita o /etc/hosts.
    public static let dohHosts = [
        "mozilla.cloudflare-dns.com", "cloudflare-dns.com", "chrome.cloudflare-dns.com", "1dot1dot1dot1.cloudflare-dns.com",
        "dns.google", "dns.google.com", "dns.quad9.net", "dns9.quad9.net", "dns11.quad9.net", "doh.opendns.com",
        "dns.nextdns.io", "firefox.dns.nextdns.io", "doh.cleanbrowsing.org", "dns.adguard.com", "dns.adguard-dns.com",
        "doh.dns.sb", "dns.controld.com", "freedns.controld.com", "doh.mullvad.net", "dns.mullvad.net",
    ]

    /// Achar a qual domínio bloqueado um host pertence (ex.: "scontent.cdninstagram" não; "www.instagram.com" sim).
    public static func match(host: String, in domains: [String]) -> String? {
        let h = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        for d in domains {
            if h == d || h.hasSuffix("." + d) { return d }
            if let ex = extras[d], ex.contains(h) || ex.contains(where: { h.hasSuffix("." + $0) }) { return d }
        }
        return nil
    }
}

public enum PackID: String, CaseIterable, Sendable {
    case gambling, adult, social, videos, news, shopping, games

    public var kind: BlockKind { self == .gambling || self == .adult ? .addiction : .distraction }
}

public struct Preset: Sendable, Identifiable {
    public let id: PackID
    public let domains: [String]
    public var kind: BlockKind { id.kind }
}

/// Pacotes prontos, montados a partir do idioma do app (dados em PackData, gerados da pesquisa em Data/packs).
/// O usuário só escolhe o idioma; o país fica por conta do app.
public enum Presets {
    /// Países com pacotes próprios.
    public static let countries = ["BR", "PT", "US", "GB", "IN", "ES", "MX", "AR", "CO", "FR", "DE", "RU", "JP", "CN", "SA", "EG"]

    /// Países de cada idioma. O primeiro é o padrão quando a região do Mac não fala o idioma.
    public static let languageCountries: [String: [String]] = [
        "pt": ["BR", "PT"], "en": ["US", "GB"], "es": ["ES", "MX", "AR", "CO"],
        "zh": ["CN"], "hi": ["IN"], "ar": ["SA", "EG"], "fr": ["FR"],
        "ru": ["RU"], "ja": ["JP"], "de": ["DE"],
    ]

    static let adultRegion: [String: String] = [
        "JP": "JP", "CN": "CN", "RU": "RU", "IN": "IN", "BR": "BR", "PT": "BR",
        "ES": "LATAM_ES", "MX": "LATAM_ES", "AR": "LATAM_ES", "CO": "LATAM_ES",
        "DE": "DE", "FR": "FR", "SA": "ARABIC", "EG": "ARABIC",
    ]

    /// Países usados nos pacotes de vício: todos os do idioma + a região do Mac.
    /// Bloquear a mais aqui não custa nada e cobre quem viaja ou mora fora.
    public static func addictionCountries(language: String, region: String?) -> [String] {
        var out = languageCountries[language] ?? ["US"]
        if let r = region?.uppercased(), countries.contains(r), !out.contains(r) { out.append(r) }
        return out
    }

    /// País usado nos pacotes de distração: a região do Mac se ela fala o idioma, senão o padrão do idioma.
    /// Um país só, pra lista não encher de jornais e lojas que a pessoa nunca abre.
    public static func distractionCountry(language: String, region: String?) -> String {
        let group = languageCountries[language] ?? ["US"]
        if let r = region?.uppercased(), group.contains(r) { return r }
        return group[0]
    }

    public static func packs(language: String, region: String?) -> [Preset] {
        func merge(_ lists: [[String]?]) -> [String] {
            var seen = Set<String>(), out: [String] = []
            for l in lists { for d in l ?? [] where seen.insert(d).inserted { out.append(d) } }
            return out
        }
        let vice = addictionCountries(language: language, region: region)
        var out = [
            Preset(id: .gambling, domains: merge(vice.map { PackData.gambling[$0] } + [PackData.gambling["GLOBAL"]])),
            Preset(id: .adult, domains: merge(vice.map { PackData.adult[adultRegion[$0] ?? ""] } + [PackData.adult["GLOBAL"]])),
        ]
        let country = distractionCountry(language: language, region: region)
        let local = PackData.distraction[country] ?? PackData.distraction["US"] ?? [:]
        for id in [PackID.social, .videos, .news, .shopping, .games] {
            out.append(Preset(id: id, domains: local[id.rawValue] ?? []))
        }
        return out
    }
}

