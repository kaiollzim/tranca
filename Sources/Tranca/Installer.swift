import AppKit

/// Instala (ou atualiza) o guardião com a senha de administrador. Só precisa uma vez.
enum Installer {
    static var resources: URL? { Bundle.main.resourceURL }

    static var bundledHelper: URL? {
        guard let r = resources else { return nil }
        let u = r.appendingPathComponent("trancad")
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    @MainActor
    static func install() async -> String? {
        guard let res = resources, bundledHelper != nil else {
            return L.t("install.nobundle")
        }
        let script = res.appendingPathComponent("install.sh").path
        let source = "do shell script \"/bin/zsh \" & quoted form of \"\(script)\" & \" \" & quoted form of \"\(res.path)\" with administrator privileges with prompt \"\(L.t("install.prompt").replacingOccurrences(of: "\"", with: "'"))\""
        // NSAppleScript só é seguro na thread principal. A janela de senha é do sistema, então tudo bem esperar aqui.
        await Task.yield()
        var error: NSDictionary?
        _ = NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            let code = error[NSAppleScript.errorNumber] as? Int ?? 0
            if code == -128 { return L.t("install.cancelled") }
            return (error[NSAppleScript.errorMessage] as? String) ?? L.t("install.failed")
        }
        return nil
    }
}
