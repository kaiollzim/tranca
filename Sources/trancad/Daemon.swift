import Foundation
import Darwin

/// Onde o guardião guarda e mexe nas coisas. Em `--dev` tudo vai pra uma pasta qualquer e nada exige root.
struct DaemonPaths {
    let dev: Bool
    let stateDir: String
    let socket: String
    let hosts: String

    var stateFile: String { stateDir + "/state.json" }
    var pfFile: String { stateDir + "/pf.conf" }

    static func make(arguments: [String]) -> DaemonPaths {
        if let i = arguments.firstIndex(of: "--dev"), i + 1 < arguments.count {
            let dir = arguments[i + 1]
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: dir + "/hosts") {
                try? "127.0.0.1 localhost\n255.255.255.255 broadcasthost\n::1 localhost\n".write(toFile: dir + "/hosts", atomically: true, encoding: .utf8)
            }
            return DaemonPaths(dev: true, stateDir: dir, socket: dir + "/tranca.sock", hosts: dir + "/hosts")
        }
        return DaemonPaths(dev: false, stateDir: Guardian.stateDirectory, socket: Guardian.socketPath, hosts: Guardian.hostsPath)
    }
}

func log(_ message: String) {
    let f = ISO8601DateFormatter()
    FileHandle.standardError.write(("\(f.string(from: Date())) \(message)\n").data(using: .utf8)!)
}

@discardableResult
func run(_ path: String, _ args: [String]) -> (status: Int32, output: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch { return (-1, "\(error)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(data: data, encoding: .utf8) ?? "")
}

/// Relógio que não volta e não pula quando alguém muda a hora do Mac. Conta o tempo dormindo.
func continuousSeconds() -> Double {
    Double(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / 1_000_000_000
}

final class Daemon {
    let paths: DaemonPaths
    let queue = DispatchQueue(label: "tranca.state")
    var state: GuardianState
    var lastTick = continuousSeconds()
    var lastSave = Date.distantPast
    var dirty = false
    var lastHostsNames: [String]? = nil
    var tickCount = 0

    init(paths: DaemonPaths) {
        self.paths = paths
        if let data = FileManager.default.contents(atPath: paths.stateFile),
           let s = try? Wire.decoder().decode(GuardianState.self, from: data) {
            state = s
            log("estado carregado: \(s.lists.count) listas")
        } else {
            state = GuardianState(now: Date())
            log("estado novo")
            dirty = true
        }
    }

    // MARK: Estado

    func save() {
        guard let data = try? Wire.encoder().encode(state) else { return }
        let tmp = paths.stateFile + ".tmp"
        if FileManager.default.createFile(atPath: tmp, contents: data, attributes: [.posixPermissions: 0o644]) {
            rename(tmp, paths.stateFile)
        }
        lastSave = Date()
        dirty = false
    }

    func handle(_ request: Request) -> Response {
        queue.sync {
            let now = Date()
            do {
                if case .getState = request {} else {
                    try Rules.apply(request, to: &state, now: now)
                    if case .heartbeat = request { dirty = true } else { save() }
                    enforce(now: now)
                }
                return Response(ok: true, state: state, serverTime: now)
            } catch let e as RuleError {
                return Response(ok: false, error: e.message, errorCode: e.code, errorArgs: e.args, state: state, serverTime: now)
            } catch {
                return Response(ok: false, error: "\(error)", state: state, serverTime: now)
            }
        }
    }

    func tick() {
        queue.sync {
            let nowC = continuousSeconds()
            let elapsed = nowC - lastTick
            lastTick = nowC
            let now = Date()
            let before = state
            Rules.tick(&state, elapsed: elapsed, now: now)
            if state != before { dirty = true }
            enforce(now: now)
            tickCount += 1
            if dirty && Date().timeIntervalSince(lastSave) > 10 { save() }
            if !paths.dev && tickCount % 30 == 1 { selfHeal() }
        }
    }

    // MARK: Bloqueio

    func enforce(now: Date) {
        let names = state.hostNames(at: now)
        let current = (try? String(contentsOfFile: paths.hosts, encoding: .utf8)) ?? ""
        let desired = HostsFile.merged(current, names: names)
        guard desired != current else {
            lastHostsNames = names
            return
        }
        let wasTampered = lastHostsNames == names
        let tmp = paths.hosts + ".tranca.tmp"
        do {
            try desired.write(toFile: tmp, atomically: false, encoding: .utf8)
            chmod(tmp, 0o644)
            if rename(tmp, paths.hosts) != 0 { throw NSError(domain: "rename", code: Int(errno)) }
        } catch {
            log("falha ao escrever hosts: \(error)")
            return
        }
        log(wasTampered ? "hosts foi mexido por fora; restaurado (\(names.count) nomes)" : "hosts atualizado (\(names.count) nomes)")
        lastHostsNames = names
        if !paths.dev { flushDNS() }
    }

    func flushDNS() {
        run("/usr/bin/dscacheutil", ["-flushcache"])
        run("/usr/bin/killall", ["-HUP", "mDNSResponder"])
    }

    /// A cada minuto: loopback do sumidouro, regras do firewall e o próprio plist do launchd.
    func selfHeal() {
        let ifc = run("/sbin/ifconfig", ["lo0"])
        if !ifc.output.contains(Guardian.sinkAddress) {
            run("/sbin/ifconfig", ["lo0", "alias", Guardian.sinkAddress, "up"])
            log("alias \(Guardian.sinkAddress) criado em lo0")
        }
        let rules = run("/sbin/pfctl", ["-a", Guardian.pfAnchor, "-sr"])
        if !rules.output.contains("tranca_doh") {
            try? Guardian.pfRules.write(toFile: paths.pfFile, atomically: true, encoding: .utf8)
            let load = run("/sbin/pfctl", ["-a", Guardian.pfAnchor, "-f", paths.pfFile])
            run("/sbin/pfctl", ["-E"])
            log("regras do firewall carregadas (status \(load.status))")
        }
        let plist = (try? String(contentsOfFile: Guardian.plistPath, encoding: .utf8)) ?? ""
        if plist != Guardian.launchdPlist {
            if FileManager.default.createFile(atPath: Guardian.plistPath, contents: Guardian.launchdPlist.data(using: .utf8), attributes: [.posixPermissions: 0o644]) {
                chown(Guardian.plistPath, 0, 0)
                log("plist do launchd restaurado")
            }
        }
    }

    func recordAttempt(host: String) {
        queue.async {
            if let e = Rules.recordAttempt(&self.state, host: host, now: Date()) {
                self.dirty = true
                log("tentativa barrada (\(e.kind.rawValue))")
            }
        }
    }
}
