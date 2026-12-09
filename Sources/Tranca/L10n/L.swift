import Foundation
import SwiftUI

/// Os 10 idiomas mais falados. A ordem é a mesma das colunas de Strings.table.
enum Lang: String, CaseIterable, Identifiable {
    case pt, en, es, zh, hi, ar, fr, ru, ja, de

    var id: String { rawValue }
    var index: Int { Lang.allCases.firstIndex(of: self) ?? 0 }

    var native: String {
        switch self {
        case .pt: return "Português"
        case .en: return "English"
        case .es: return "Español"
        case .zh: return "中文"
        case .hi: return "हिन्दी"
        case .ar: return "العربية"
        case .fr: return "Français"
        case .ru: return "Русский"
        case .ja: return "日本語"
        case .de: return "Deutsch"
        }
    }

    var localeID: String {
        switch self {
        case .pt: return "pt_BR"
        case .en: return "en_US"
        case .es: return "es_ES"
        case .zh: return "zh_Hans_CN"
        case .hi: return "hi_IN"
        case .ar: return "ar"
        case .fr: return "fr_FR"
        case .ru: return "ru_RU"
        case .ja: return "ja_JP"
        case .de: return "de_DE"
        }
    }

    var isRTL: Bool { self == .ar }

    /// Bandeira do idioma: a do país dos pacotes de distração
    /// (Português num Mac de Portugal mostra 🇵🇹; noutro lugar, 🇧🇷).
    func flag(region: String?) -> String {
        L.flag(Presets.distractionCountry(language: rawValue, region: region))
    }

    static func fromSystem() -> Lang {
        for id in Locale.preferredLanguages {
            let code = String(id.prefix(2))
            if let l = Lang(rawValue: code) { return l }
        }
        return .en
    }
}

/// Tradução em tempo de execução, sem reiniciar o app.
enum L {
    static var lang: Lang = .pt
    static var locale: Locale { Locale(identifier: lang.localeID) }

    static func t(_ key: String) -> String {
        guard let row = Strings.table[key] else { return key }
        let s = row[lang.index]
        return s.isEmpty ? row[1] : s
    }

    static func f(_ key: String, _ args: Any...) -> String {
        CoreText.format(t(key), args.map { "\($0)" })
    }

    /// Plural simples (um/outros) e as três formas do russo.
    static func n(_ base: String, _ count: Int) -> String {
        if lang == .ru, let few = ruFew[base] {
            let m10 = count % 10, m100 = count % 100
            if m10 == 1 && m100 != 11 { return f(base + ".one", count) }
            if (2...4).contains(m10) && !(12...14).contains(m100) { return CoreText.format(few, ["\(count)"]) }
            return f(base + ".other", count)
        }
        return f(count == 1 ? base + ".one" : base + ".other", count)
    }

    static let ruFew: [String: String] = [
        "unit.day": "%@ дня", "unit.site": "%@ сайта", "unit.list": "%@ списка", "unit.urge": "%@ порыва",
        "unit.resisted": "%@ порыва сдержано", "unit.unlock": "%@ открытия",
        "unit.protected": "%@ защищённых дня", "unit.try": "%@ попытки",
    ]

    /// Rótulo depois do número grande da Raiz ("59 dias protegidos"), com o plural certo do russo.
    static func rootLabel(_ n: Int) -> String {
        if lang == .ru {
            let m10 = n % 10, m100 = n % 100
            if m10 == 1 && m100 != 11 { return t("home.root.one") }
            if (2...4).contains(m10) && !(12...14).contains(m100) { return "защищённых дня" }
            return t("home.root.other")
        }
        return n == 1 ? t("home.root.one") : t("home.root.other")
    }

    static func days(_ n: Int) -> String { L.n("unit.day", n) }

    /// Rótulo depois do número grande de dias limpo ("24 dias limpo"), com o plural certo do russo.
    static func cleanLabel(_ n: Int) -> String {
        if lang == .ru {
            let m10 = n % 10, m100 = n % 100
            if m10 == 1 && m100 != 11 { return t("home.clean.one") }
            if (2...4).contains(m10) && !(12...14).contains(m100) { return "дня чисто" }
            return t("home.clean.other")
        }
        return n == 1 ? t("home.clean.one") : t("home.clean.other")
    }
    static func sites(_ n: Int) -> String { L.n("unit.site", n) }

    static func duration(_ seconds: Double) -> String {
        let m = Int((seconds / 60).rounded())
        if m < 60 { return f("unit.min", m) }
        let h = m / 60, r = m % 60
        return r == 0 ? f("unit.h", h) : f("unit.hmin", h, String(format: "%02d", r))
    }

    static func minutes(_ m: Int) -> String { f("unit.min", m) }

    static func error(code: String?, args: [String]?, fallback: String?) -> String {
        if let code { return CoreText.error(code, args: args ?? [], lang: lang.rawValue) }
        return fallback ?? t("err.noresponse")
    }

    // MARK: Agenda

    static func weekdaysLabel(_ s: Schedule) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = locale
        let short = cal.shortWeekdaySymbols // índice 0 = domingo
        if s.weekdays == [2, 3, 4, 5, 6] { return "\(short[1])–\(short[5])" }
        if s.weekdays.count == 7 { return t("sched.everyday") }
        if s.weekdays == [1, 7] { return t("sched.weekend") }
        return [2, 3, 4, 5, 6, 7, 1].filter { s.weekdays.contains($0) }.map { short[$0 - 1] }.joined(separator: ", ")
    }

    static func timeLabel(_ s: Schedule) -> String {
        if s.startMinute == s.endMinute { return t("sched.allday") }
        func fmt(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
        return "\(fmt(s.startMinute))–\(fmt(s.endMinute))"
    }

    static func schedule(_ s: Schedule) -> String {
        if s.startMinute == s.endMinute && s.weekdays.count == 7 { return t("sched.always") }
        return "\(weekdaysLabel(s)), \(timeLabel(s))"
    }

    /// Letras dos dias pra os botões redondos (seg primeiro).
    static func weekdayLetters() -> [(Int, String)] {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = locale
        let v = cal.veryShortWeekdaySymbols
        return [2, 3, 4, 5, 6, 7, 1].map { ($0, v[$0 - 1]) }
    }

    static func weekdayName(_ day: Int) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = locale
        return cal.weekdaySymbols[day - 1]
    }

    static func presetName(_ id: PackID) -> String { t("preset.\(id.rawValue)") }

    /// Listas antigas não guardam de qual pacote vieram: reconhece pelo nome em qualquer idioma.
    static func isPresetName(_ name: String, _ id: PackID) -> Bool {
        Strings.table["preset.\(id.rawValue)"]?.contains(name) ?? false
    }

    static func flag(_ code: String) -> String {
        code.uppercased().unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value) }.map(String.init).joined()
    }
}

extension View {
    /// Idioma, direção (árabe da direita pra esquerda) e formato de datas do app.
    func trancaLocale(_ lang: Lang) -> some View {
        self.environment(\.locale, Locale(identifier: lang.localeID))
            .environment(\.layoutDirection, lang.isRTL ? .rightToLeft : .leftToRight)
    }
}
