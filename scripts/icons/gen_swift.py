#!/usr/bin/env python3
"""Gera Sources/Tranca/Views/Icons.swift a partir de Design/icons/icons.json.

Cada ícone vira duas camadas de Path no grid de 24: o corpo (tom de fundo) e o detalhe
(o traço que identifica o ícone). Arcos do SVG viram curvas cúbicas aqui, pra o Swift só
ter move/line/curve. Rodar depois de mexer no icons.json:

    python3 scripts/icons/gen_swift.py
"""
import json, math, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "Design/icons/icons.json")
OUT = os.path.join(ROOT, "Sources/Tranca/Views/Icons.swift")


def num(v):
    s = ("%.3f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def pt(x, y):
    return ".init(x: %s, y: %s)" % (num(x), num(y))


def tokens(d):
    for m in re.finditer(r"[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?", d):
        yield m.group(0)


def arc_to_cubics(x1, y1, rx, ry, phi, large, sweep, x2, y2):
    """Converte um arco SVG (forma de ponto final) em curvas cúbicas de até 90°."""
    if (x1, y1) == (x2, y2):
        return []
    if rx == 0 or ry == 0:
        return [("L", x2, y2)]
    rx, ry = abs(rx), abs(ry)
    cp, sp = math.cos(math.radians(phi)), math.sin(math.radians(phi))
    dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    x1p, y1p = cp * dx + sp * dy, -sp * dx + cp * dy
    lam = x1p ** 2 / rx ** 2 + y1p ** 2 / ry ** 2
    if lam > 1:
        rx, ry = rx * math.sqrt(lam), ry * math.sqrt(lam)
    num_ = rx ** 2 * ry ** 2 - rx ** 2 * y1p ** 2 - ry ** 2 * x1p ** 2
    den = rx ** 2 * y1p ** 2 + ry ** 2 * x1p ** 2
    co = math.sqrt(max(0, num_ / den))
    if large == sweep:
        co = -co
    cxp, cyp = co * rx * y1p / ry, -co * ry * x1p / rx
    cx = cp * cxp - sp * cyp + (x1 + x2) / 2
    cy = sp * cxp + cp * cyp + (y1 + y2) / 2

    def ang(ux, uy, vx, vy):
        a = math.atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        return a

    t1 = ang(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
    dt = ang((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
    if not sweep and dt > 0:
        dt -= 2 * math.pi
    elif sweep and dt < 0:
        dt += 2 * math.pi
    n = max(1, int(math.ceil(abs(dt) / (math.pi / 2) - 1e-9)))
    step = dt / n
    k = 4 / 3 * math.tan(step / 4)
    out = []

    def P(t):
        x, y = rx * math.cos(t), ry * math.sin(t)
        return cp * x - sp * y + cx, sp * x + cp * y + cy

    def D(t):
        x, y = -rx * math.sin(t), ry * math.cos(t)
        return cp * x - sp * y, sp * x + cp * y

    t = t1
    for _ in range(n):
        a, b = t, t + step
        (ax, ay), (bx, by) = P(a), P(b)
        (dax, day), (dbx, dby) = D(a), D(b)
        out.append(("C", ax + k * dax, ay + k * day, bx - k * dbx, by - k * dby, bx, by))
        t = b
    out[-1] = out[-1][:5] + (x2, y2)
    return out


def path_ops(d):
    """Transforma o atributo d em operações absolutas: M, L, C, Z."""
    toks = list(tokens(d))
    i, cmd = 0, None
    x = y = sx = sy = 0.0
    last_c2 = None
    ops = []

    def take(n):
        nonlocal i
        v = [float(t) for t in toks[i:i + n]]
        i += n
        return v

    while i < len(toks):
        if re.match(r"[A-Za-z]", toks[i]):
            cmd = toks[i]
            i += 1
            if cmd in "zZ":
                ops.append(("Z",))
                x, y = sx, sy
                last_c2 = None
                continue
        rel = cmd.islower()
        c = cmd.upper()
        if c == "M":
            nx, ny = take(2)
            if rel:
                nx, ny = x + nx, y + ny
            ops.append(("M", nx, ny))
            x, y, sx, sy = nx, ny, nx, ny
            cmd = "l" if rel else "L"
            last_c2 = None
        elif c == "L":
            nx, ny = take(2)
            if rel:
                nx, ny = x + nx, y + ny
            ops.append(("L", nx, ny))
            x, y = nx, ny
            last_c2 = None
        elif c == "H":
            (nx,) = take(1)
            x = x + nx if rel else nx
            ops.append(("L", x, y))
            last_c2 = None
        elif c == "V":
            (ny,) = take(1)
            y = y + ny if rel else ny
            ops.append(("L", x, y))
            last_c2 = None
        elif c == "C":
            a = take(6)
            if rel:
                a = [a[0] + x, a[1] + y, a[2] + x, a[3] + y, a[4] + x, a[5] + y]
            ops.append(("C", *a))
            last_c2 = (a[2], a[3])
            x, y = a[4], a[5]
        elif c == "S":
            a = take(4)
            if rel:
                a = [a[0] + x, a[1] + y, a[2] + x, a[3] + y]
            c1 = (2 * x - last_c2[0], 2 * y - last_c2[1]) if last_c2 else (x, y)
            ops.append(("C", c1[0], c1[1], *a))
            last_c2 = (a[0], a[1])
            x, y = a[2], a[3]
        elif c == "A":
            rx, ry, phi, large, sweep, nx, ny = take(7)
            if rel:
                nx, ny = x + nx, y + ny
            ops += arc_to_cubics(x, y, rx, ry, phi, int(large), int(sweep), nx, ny)
            x, y = nx, ny
            last_c2 = None
        else:
            sys.exit("comando de path não suportado: %s" % cmd)
    return ops


def swift_path(shape):
    t = shape["type"]
    if t == "circle":
        r = shape["r"]
        return "Path(ellipseIn: CGRect(x: %s, y: %s, width: %s, height: %s))" % (
            num(shape["cx"] - r), num(shape["cy"] - r), num(2 * r), num(2 * r))
    if t == "rect":
        return "Path(roundedRect: CGRect(x: %s, y: %s, width: %s, height: %s), cornerRadius: %s)" % (
            num(shape["x"]), num(shape["y"]), num(shape["width"]), num(shape["height"]), num(shape.get("rx", 0)))
    if t != "path":
        sys.exit("tipo de forma não suportado: %s" % t)
    lines = []
    for op in path_ops(shape["d"]):
        if op[0] == "M":
            lines.append("p.move(to: %s)" % pt(*op[1:]))
        elif op[0] == "L":
            lines.append("p.addLine(to: %s)" % pt(*op[1:]))
        elif op[0] == "C":
            lines.append("p.addCurve(to: %s, control1: %s, control2: %s)" % (pt(op[5], op[6]), pt(op[1], op[2]), pt(op[3], op[4])))
        else:
            lines.append("p.closeSubpath()")
    body = "Path { p in %s }" % "; ".join(lines)
    if "bar" in shape:
        body += ".strokedPath(.init(lineWidth: %s, lineCap: .round, lineJoin: .round))" % num(shape["bar"])
    return body


def camel(name):
    parts = name.split("-")
    return parts[0] + "".join(p.capitalize() for p in parts[1:])


def main():
    src = json.load(open(SRC))
    icons = [i for g in src["groups"].values() for i in g]
    out = [
        "// Gerado por scripts/icons/gen_swift.py a partir de Design/icons/icons.json. Não edite à mão.",
        "import SwiftUI",
        "",
        "/// Os ícones do Tranca, desenhados no grid de 24 em duas camadas.",
        "enum TrIcon: String, CaseIterable {",
    ]
    for i in icons:
        out.append("    /// %s" % i["label"])
        out.append("    case %s = \"%s\"" % (camel(i["name"]), i["name"]))
    out += ["}", "", "extension TrIcon {",
            "    /// Corpo (a massa, em tom fraco) e detalhe (o que identifica o ícone), no grid de 24.",
            "    var layers: (base: [Path], detail: [Path]) { Self.cache[self]! }", "",
            "    private static let cache = Dictionary(uniqueKeysWithValues: allCases.map { ($0, $0.build()) })", "",
            "    private func build() -> (base: [Path], detail: [Path]) {",
            "        switch self {"]
    for i in icons:
        base = [swift_path(s) for s in i["shapes"] if s.get("tone") == "body"]
        detail = [swift_path(s) for s in i["shapes"] if s.get("tone", "detail") == "detail"]
        out.append("        case .%s:" % camel(i["name"]))
        out.append("            return (")
        out.append("                base: [%s]," % (",\n                       ".join(base) if base else ""))
        out.append("                detail: [%s]" % ",\n                         ".join(detail))
        out.append("            )")
    out += ["        }", "    }", "}", ""]
    open(OUT, "w").write("\n".join(out))
    print("%d ícones → %s" % (len(icons), os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main()
