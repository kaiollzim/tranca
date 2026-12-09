import Foundation
import Darwin

/// Atende o app pelo socket Unix. Uma thread aceita; cada conexão é tratada numa fila concorrente.
final class ControlServer {
    let daemon: Daemon
    let fd: Int32
    let workers = DispatchQueue(label: "tranca.control", attributes: .concurrent)

    init(daemon: Daemon) throws {
        self.daemon = daemon
        self.fd = try LineSocket.listen(at: daemon.paths.socket)
    }

    func start() {
        Thread.detachNewThread { [self] in
            while true {
                let client = accept(fd, nil, nil)
                if client < 0 { continue }
                workers.async { [self] in serve(client) }
            }
        }
    }

    func serve(_ client: Int32) {
        defer { close(client) }
        LineSocket.setTimeout(client, seconds: 5)
        var one: Int32 = 1
        setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
        guard let line = LineSocket.readLine(client, limit: 1 << 20) else { return }
        let response: Response
        if let req = try? Wire.decoder().decode(Request.self, from: line) {
            response = daemon.handle(req)
        } else {
            response = Response(ok: false, error: "pedido inválido", state: nil)
        }
        if let data = try? Wire.encoder().encode(response) { _ = LineSocket.writeAll(client, data) }
    }
}

/// Os sites bloqueados apontam pra 127.77.0.1. Aqui a gente só olha pra qual site era e fecha a conexão.
final class SinkServer {
    let daemon: Daemon
    let port: UInt16

    init(daemon: Daemon, port: UInt16) {
        self.daemon = daemon
        self.port = port
    }

    func start() {
        Thread.detachNewThread { [self] in
            var fd: Int32 = -1
            while fd < 0 {
                fd = bindListener()
                if fd < 0 { sleep(5) }
            }
            log("contador de tentativas ouvindo em \(Guardian.sinkAddress):\(port)")
            let workers = DispatchQueue(label: "tranca.sink.\(port)", attributes: .concurrent)
            while true {
                let c = accept(fd, nil, nil)
                if c < 0 { continue }
                workers.async { [self] in serve(c) }
            }
        }
    }

    func bindListener() -> Int32 {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return -1 }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        inet_pton(AF_INET, Guardian.sinkAddress, &addr.sin_addr)
        let rc = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard rc == 0, listen(fd, 64) == 0 else { close(fd); return -1 }
        return fd
    }

    func serve(_ c: Int32) {
        defer { close(c) }
        LineSocket.setTimeout(c, seconds: 2)
        var one: Int32 = 1
        setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
        var buf = [UInt8](repeating: 0, count: 8192)
        let n = read(c, &buf, buf.count)
        guard n > 0 else { return }
        let bytes = Array(buf[0..<n])
        if port == 443 {
            if let host = SNI.serverName(fromClientHello: bytes) { daemon.recordAttempt(host: host) }
        } else {
            if let host = SNI.httpHost(bytes) { daemon.recordAttempt(host: host) }
            let body = BlockedPage.html
            let head = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nCache-Control: no-store\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n"
            _ = (head + body).withCString { write(c, $0, strlen($0)) }
        }
    }
}

enum SNI {
    /// Lê o nome do servidor (SNI) de um ClientHello TLS. O nome vai em texto aberto antes da criptografia.
    static func serverName(fromClientHello b: [UInt8]) -> String? {
        var i = 0
        func u8() -> Int? { guard i < b.count else { return nil }; defer { i += 1 }; return Int(b[i]) }
        func u16() -> Int? { guard let h = u8(), let l = u8() else { return nil }; return h << 8 | l }
        func skip(_ n: Int) -> Bool { i += n; return i <= b.count }
        guard u8() == 0x16, skip(2), u16() != nil else { return nil }       // registro TLS
        guard u8() == 0x01, skip(3) else { return nil }                       // ClientHello
        guard skip(2 + 32) else { return nil }                                 // versão + random
        guard let sid = u8(), skip(sid) else { return nil }
        guard let cs = u16(), skip(cs) else { return nil }
        guard let comp = u8(), skip(comp) else { return nil }
        guard let extLen = u16() else { return nil }
        let end = min(b.count, i + extLen)
        while i + 4 <= end {
            guard let type = u16(), let len = u16() else { return nil }
            if type == 0 {
                guard u16() != nil, u8() == 0, let nameLen = u16(), i + nameLen <= b.count else { return nil }
                return String(bytes: b[i..<(i + nameLen)], encoding: .ascii)
            }
            guard skip(len) else { return nil }
        }
        return nil
    }

    static func httpHost(_ b: [UInt8]) -> String? {
        guard let text = String(bytes: b, encoding: .utf8) else { return nil }
        for line in text.split(separator: "\r\n") where line.lowercased().hasPrefix("host:") {
            var h = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if let colon = h.firstIndex(of: ":") { h = String(h[..<colon]) }
            return h
        }
        return nil
    }
}

enum BlockedPage {
    static let html = """
    <!doctype html><html lang="pt-BR"><meta charset="utf-8"><title>Trancado</title>
    <style>body{margin:0;height:100vh;display:grid;place-items:center;background:#15161A;color:#F2F2F5;font:15px -apple-system,system-ui,sans-serif;text-align:center}p{color:#A1A1AA}</style>
    <div><svg width="120" height="120" viewBox="0 0 200 200"><path d="M66 64 C66 14 134 14 134 64" fill="none" stroke="#8E7CF0" stroke-width="14" stroke-linecap="round"/><path d="M100 44 C150 44 172 80 172 118 C172 160 140 182 100 182 C60 182 28 160 28 118 C28 80 50 44 100 44 Z" fill="#B4A5FF"/><path d="M66 84 L88 89 M134 84 L112 89" stroke="#1A1530" stroke-width="4" stroke-linecap="round"/><ellipse cx="80" cy="102" rx="8.5" ry="9.5" fill="#1A1530"/><ellipse cx="124" cy="102" rx="8.5" ry="9.5" fill="#1A1530"/><path d="M93 121 L107 121" stroke="#1A1530" stroke-width="3.5" stroke-linecap="round"/></svg>
    <h1>Esse aqui tá trancado.</h1><p>O Tico anotou a tentativa. Respira, a vontade passa.</p></div></html>
    """
}
