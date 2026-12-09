import Foundation

/// Pedidos do app pro guardião. O guardião valida tudo: o app nunca decide sozinho o que libera.
public enum Request: Codable, Sendable {
    case getState
    case addList(name: String, kind: BlockKind, domains: [String], schedule: Schedule?, quotaMinutes: Int, preset: String? = nil)
    case updateList(id: UUID, name: String, schedule: Schedule?, quotaMinutes: Int)
    case deleteList(id: UUID)
    case addDomains(listID: UUID, domains: [String])
    case removeDomain(listID: UUID, domain: String)
    case startSession(listIDs: [UUID], minutes: Int)
    case requestGrant(domain: String, minutes: Int, reason: String)
    case cancelGrant(id: UUID)
    /// Enviado pelo app a cada ~2 s: segundos com cada site na tela desde o último envio.
    case heartbeat(usage: [String: Double])
    case requestRemoval(listID: UUID, domain: String, reason: String)
    case cancelRemoval(id: UUID)
    case confirmRemoval(id: UUID, phrase: String, language: String? = nil)
    /// O porquê, as ações no lugar e a meta (onboarding ou ajustes).
    case setProfile(why: String, actions: [String], goal: Goal?)
    /// As 3 perguntas depois de um lapso.
    case reviewLapse(before: [String], felt: [String], plan: String)
}

public struct Response: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    /// Código do erro (ver CoreText) pra o app traduzir.
    public var errorCode: String?
    public var errorArgs: [String]?
    public var state: GuardianState?
    public var serverTime: Date
    public var guardianVersion: String

    public init(ok: Bool, error: String? = nil, errorCode: String? = nil, errorArgs: [String]? = nil, state: GuardianState?, serverTime: Date = Date(), guardianVersion: String = Guardian.version) {
        self.ok = ok
        self.error = error
        self.errorCode = errorCode
        self.errorArgs = errorArgs
        self.state = state
        self.serverTime = serverTime
        self.guardianVersion = guardianVersion
    }
}

public enum Guardian {
    public static let version = "1.3.0"
    public static let label = "com.tranca.guardian"
    public static let socketPath = "/var/run/tranca.sock"
    public static let stateDirectory = "/Library/Application Support/Tranca"
    public static let helperPath = "/Library/PrivilegedHelperTools/com.tranca.guardian"
    public static let plistPath = "/Library/LaunchDaemons/com.tranca.guardian.plist"
    public static let hostsPath = "/etc/hosts"
    /// Endereço de loopback só nosso: os sites bloqueados apontam pra cá e o guardião conta as tentativas.
    public static let sinkAddress = "127.77.0.1"
    public static let pfAnchor = "com.apple/250.Tranca"
    public static let minimumRemovalReason = 80
    public static let minimumGrantReason = 10
    public static let maximumWhy = 140
    public static let maximumAction = 40
    public static let logPath = "/Library/Logs/Tranca/guardian.log"

    public static let launchdPlist = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
        <key>Label</key>
        <string>com.tranca.guardian</string>
        <key>ProgramArguments</key>
        <array>
            <string>/Library/PrivilegedHelperTools/com.tranca.guardian</string>
        </array>
        <key>RunAtLoad</key>
        <true/>
        <key>KeepAlive</key>
        <true/>
        <key>StandardErrorPath</key>
        <string>/Library/Logs/Tranca/guardian.log</string>
        <key>StandardOutPath</key>
        <string>/Library/Logs/Tranca/guardian.log</string>
    </dict>
    </plist>

    """

    /// Regras do firewall: DoH por IP direto (sem nome pra fechar no hosts).
    public static let pfRules = """
    table <tranca_doh> persist { 1.1.1.1, 1.0.0.1, 8.8.8.8, 8.8.4.4, 9.9.9.9, 149.112.112.112, 208.67.222.222, 208.67.220.220, 94.140.14.14, 94.140.15.15, 185.228.168.168, 185.228.169.168, 76.76.2.0, 76.76.10.0, 2606:4700:4700::1111, 2606:4700:4700::1001, 2001:4860:4860::8888, 2001:4860:4860::8844, 2620:fe::fe, 2620:fe::9 }
    block return out quick proto { tcp, udp } from any to <tranca_doh> port { 443, 853 }

    """
}

public enum Wire {
    public static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        return e
    }

    public static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }
}
