import Foundation
import Darwin

let args = CommandLine.arguments
if args.contains("--print-plist") {
    print(Guardian.launchdPlist, terminator: "")
    exit(0)
}
if args.contains("--version") {
    print(Guardian.version)
    exit(0)
}

let paths = DaemonPaths.make(arguments: args)
if !paths.dev && getuid() != 0 {
    log("o guardião precisa rodar como root (use --dev <pasta> pra testar)")
    exit(1)
}
signal(SIGPIPE, SIG_IGN)
try? FileManager.default.createDirectory(atPath: paths.stateDir, withIntermediateDirectories: true)

let daemon = Daemon(paths: paths)
if !paths.dev { daemon.selfHeal() }
daemon.tick()

do {
    try ControlServer(daemon: daemon).start()
} catch {
    log("não consegui abrir o socket: \(error)")
    exit(1)
}
if !paths.dev {
    SinkServer(daemon: daemon, port: 443).start()
    SinkServer(daemon: daemon, port: 80).start()
}
log("guardião \(Guardian.version) no ar\(paths.dev ? " (dev: \(paths.stateDir))" : "")")

let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .utility))
timer.schedule(deadline: .now() + 2, repeating: 2, leeway: .milliseconds(200))
timer.setEventHandler { daemon.tick() }
timer.resume()

var signalSources: [DispatchSourceSignal] = []
for sig in [SIGTERM, SIGINT] {
    signal(sig, SIG_IGN)
    let src = DispatchSource.makeSignalSource(signal: sig, queue: .main)
    src.setEventHandler {
        // Salva e sai, mas NÃO limpa o hosts: parar o guardião não libera nada.
        daemon.queue.sync { daemon.save() }
        log("guardião parando (sinal \(sig)); bloqueios continuam no hosts")
        exit(0)
    }
    src.resume()
    signalSources.append(src)
}
dispatchMain()
