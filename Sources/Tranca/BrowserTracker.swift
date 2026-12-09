import AppKit
import CoreGraphics

/// Mede quanto tempo cada site fica na tela. Só olha a aba ativa do navegador que está na frente,
/// e só enquanto você está mexendo no computador.
@MainActor
final class BrowserTracker {
    struct Browser {
        let bundleID: String
        let script: String
    }

    static let browsers: [Browser] = [
        Browser(bundleID: "com.apple.Safari", script: "tell application id \"com.apple.Safari\" to return URL of front document"),
        Browser(bundleID: "com.apple.SafariTechnologyPreview", script: "tell application id \"com.apple.SafariTechnologyPreview\" to return URL of front document"),
    ] + [
        // Todos baseados no Chromium: aceitam o mesmo "URL da aba ativa da janela da frente".
        "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.dev", "com.google.Chrome.canary",
        "com.brave.Browser", "com.brave.Browser.beta", "com.brave.Browser.nightly",
        "com.microsoft.edgemac", "com.microsoft.edgemac.Beta", "com.microsoft.edgemac.Dev", "com.microsoft.edgemac.Canary",
        "company.thebrowser.Browser", "company.thebrowser.dia",
        "org.chromium.Chromium", "com.vivaldi.Vivaldi", "com.operasoftware.Opera", "com.operasoftware.OperaGX",
    ].map {
        Browser(bundleID: $0, script: "tell application id \"\($0)\" to return URL of active tab of front window")
    }

    static let idleLimit: Double = 60

    private var last = Date()
    private var scripts: [String: NSAppleScript] = [:]
    private(set) var lastHost: String?
    private(set) var permissionProblem: String?

    /// Segundos desde a última amostra, atribuídos ao site rastreado que está na tela agora.
    func sample(trackedDomains: [String]) -> [String: Double] {
        let now = Date()
        let dt = min(5, now.timeIntervalSince(last))
        last = now
        guard !trackedDomains.isEmpty,
              let app = NSWorkspace.shared.frontmostApplication,
              let id = app.bundleIdentifier,
              let browser = Self.browsers.first(where: { $0.bundleID == id }) else {
            lastHost = nil
            return [:]
        }
        let anyInput = CGEventType(rawValue: ~0) ?? .null
        if CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput) > Self.idleLimit { return [:] }
        guard let host = currentHost(browser) else { return [:] }
        lastHost = host
        guard let domain = Domains.match(host: host, in: trackedDomains) else { return [:] }
        return [domain: dt]
    }

    private func currentHost(_ browser: Browser) -> String? {
        let script = scripts[browser.bundleID] ?? NSAppleScript(source: browser.script)
        scripts[browser.bundleID] = script
        var error: NSDictionary?
        let result = script?.executeAndReturnError(&error)
        if let error {
            let code = error[NSAppleScript.errorNumber] as? Int ?? 0
            if code == -1743 { permissionProblem = L.t("browser.permission") }
            return nil
        }
        permissionProblem = nil
        guard let s = result?.stringValue, let url = URL(string: s), let host = url.host else { return nil }
        return host
    }
}
