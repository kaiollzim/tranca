#!/usr/bin/env python3
"""Gera Sources/TrancaCore/PackData.swift a partir de Data/packs/*.json (pesquisa de sites por país)."""
import json, os, re
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
P = os.path.join(ROOT, "Data/packs")

# Sites que quebrariam o uso do dia a dia (mensagens, e-mail, portais inteiros). Ficam fora dos pacotes.
NEVER = {"discord.com", "web.telegram.org", "telegram.org", "line.me", "yahoo.co.jp", "qq.com", "google.com", "gmail.com",
         "whatsapp.com", "web.whatsapp.com", "wechat.com", "baidu.com", "yandex.ru", "mail.ru", "naver.com", "yahoo.com"}

def norm(d):
    d = d.strip().lower()
    d = re.sub(r"^https?://", "", d).split("/")[0].split(":")[0].rstrip(".")
    if d.startswith("www."): d = d[4:]
    return d if re.fullmatch(r"[a-z0-9.-]+\.[a-z0-9-]+", d) else None

def clean(lst):
    out, seen = [], set()
    for x in lst:
        n = norm(x)
        if n and n not in seen and n not in NEVER:
            seen.add(n); out.append(n)
    return out

g = json.load(open(f"{P}/gambling.json")); a = json.load(open(f"{P}/adult.json")); d = json.load(open(f"{P}/distraction.json"))
def swift_list(xs): return "[" + ", ".join(json.dumps(x) for x in xs) + "]"
lines = ["// Gerado por scripts/packs/gen.py a partir de Data/packs/*.json. Não edite à mão.", "", "enum PackData {"]
lines.append("    static let gambling: [String: [String]] = [")
for k, v in g.items():
    if k != "_notes": lines.append(f"        {json.dumps(k)}: {swift_list(clean(v))},")
lines.append("    ]")
lines.append("    static let adult: [String: [String]] = [")
for k, v in a.items():
    if k != "_notes": lines.append(f"        {json.dumps(k)}: {swift_list(clean(v))},")
lines.append("    ]")
lines.append("    static let distraction: [String: [String: [String]]] = [")
for c, cats in d.items():
    if c == "_notes": continue
    inner = ", ".join(f"{json.dumps(cat)}: {swift_list(clean(v))}" for cat, v in cats.items())
    lines.append(f"        {json.dumps(c)}: [{inner}],")
lines.append("    ]")
lines.append("}")
open(os.path.join(ROOT, "Sources/TrancaCore/PackData.swift"), "w").write("\n".join(lines) + "\n")
print("PackData.swift ok")
