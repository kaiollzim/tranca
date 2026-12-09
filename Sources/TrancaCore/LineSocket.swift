import Foundation
#if canImport(Darwin)
import Darwin
#endif

/// Socket Unix com uma linha de JSON por mensagem. Simples de propósito: um pedido, uma resposta.
public enum LineSocket {
    public enum SocketError: Error, LocalizedError {
        case system(String)
        public var errorDescription: String? {
            switch self { case let .system(m): return m }
        }
    }

    static func makeAddress(_ path: String) throws -> sockaddr_un {
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        let cap = MemoryLayout.size(ofValue: addr.sun_path)
        guard bytes.count < cap else { throw SocketError.system("caminho do socket muito longo") }
        withUnsafeMutableBytes(of: &addr.sun_path) { buf in
            for (i, b) in bytes.enumerated() { buf[i] = b }
            buf[bytes.count] = 0
        }
        return addr
    }

    static func setTimeout(_ fd: Int32, seconds: Int) {
        var tv = Darwin.timeval()
        tv.tv_sec = seconds
        tv.tv_usec = 0
        let size = socklen_t(MemoryLayout.size(ofValue: tv))
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, size)
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, size)
    }

    public static func readLine(_ fd: Int32, limit: Int = 32 * 1024 * 1024) -> Data? {
        var data = Data()
        var chunk = [UInt8](repeating: 0, count: 65536)
        while data.count < limit {
            let n = read(fd, &chunk, chunk.count)
            if n <= 0 { return data.isEmpty ? nil : data }
            if let nl = chunk[0..<n].firstIndex(of: 10) {
                data.append(contentsOf: chunk[0..<nl])
                return data
            }
            data.append(contentsOf: chunk[0..<n])
        }
        return nil
    }

    public static func writeAll(_ fd: Int32, _ data: Data) -> Bool {
        var payload = data
        payload.append(10)
        return payload.withUnsafeBytes { raw -> Bool in
            guard var p = raw.baseAddress else { return false }
            var left = raw.count
            while left > 0 {
                let n = write(fd, p, left)
                if n <= 0 { return false }
                left -= n
                p = p.advanced(by: n)
            }
            return true
        }
    }

    /// Cliente: manda um pedido e espera a resposta.
    public static func send(_ request: Request, to path: String = Guardian.socketPath, timeout: Int = 5) throws -> Response {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw SocketError.system("socket() falhou") }
        defer { close(fd) }
        setTimeout(fd, seconds: timeout)
        var one: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
        var addr = try makeAddress(path)
        let rc = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard rc == 0 else { throw SocketError.system("guardião não está respondendo") }
        let body = try Wire.encoder().encode(request)
        guard writeAll(fd, body) else { throw SocketError.system("falha ao falar com o guardião") }
        guard let line = readLine(fd) else { throw SocketError.system("guardião não respondeu") }
        return try Wire.decoder().decode(Response.self, from: line)
    }

    /// Servidor: cria o socket em `path` (apaga um antigo), com permissão pra qualquer usuário local falar.
    public static func listen(at path: String) throws -> Int32 {
        unlink(path)
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw SocketError.system("socket() falhou") }
        var addr = try makeAddress(path)
        let rc = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard rc == 0 else { close(fd); throw SocketError.system("bind() falhou em \(path): \(String(cString: strerror(errno)))") }
        chmod(path, 0o666)
        guard Darwin.listen(fd, 16) == 0 else { close(fd); throw SocketError.system("listen() falhou") }
        return fd
    }
}
