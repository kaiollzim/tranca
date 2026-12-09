import Foundation

/// Mantém uma seção marcada dentro do /etc/hosts sem tocar no resto do arquivo.
public enum HostsFile {
    public static let begin = "# >>> Tranca (não edite: o guardião reescreve esta parte) >>>"
    public static let end = "# <<< Tranca <<<"

    public static func section(for names: [String], sink: String = Guardian.sinkAddress) -> String {
        var lines = [begin]
        for n in names {
            lines.append("\(sink) \(n)")
            lines.append("::1 \(n)")
        }
        lines.append(end)
        return lines.joined(separator: "\n")
    }

    /// Conteúdo do hosts sem a nossa seção.
    public static func stripped(_ content: String) -> String {
        var out: [Substring] = []
        var inside = false
        for line in content.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("# >>> Tranca") { inside = true; continue }
            if inside {
                if line.hasPrefix(end) { inside = false }
                continue
            }
            out.append(line)
        }
        var s = out.joined(separator: "\n")
        while s.hasSuffix("\n\n") { s.removeLast() }
        return s
    }

    public static func merged(_ content: String, names: [String]) -> String {
        var base = stripped(content)
        if names.isEmpty { return base.hasSuffix("\n") || base.isEmpty ? base : base + "\n" }
        if !base.isEmpty && !base.hasSuffix("\n") { base += "\n" }
        return base + "\n" + section(for: names) + "\n"
    }
}
