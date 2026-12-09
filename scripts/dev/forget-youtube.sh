#!/bin/bash
# Tira o YouTube de todas as listas e apaga as tentativas nele, como se nunca tivesse sido bloqueado. Rodar com sudo.
set -e
P="/Library/Application Support/Tranca/state.json"
launchctl bootout system/com.tranca.guardian
cp "$P" "$P.bak"
/usr/bin/python3 - "$P" <<'EOF'
import json, sys
p = sys.argv[1]; s = json.load(open(p))
yt = lambda d: d == "youtube.com" or d.endswith(".youtube.com")
for l in s["lists"]:
    if any(yt(d) for d in l["domains"]):
        l["domains"] = [d for d in l["domains"] if not yt(d)]
        print(f"tirei o YouTube da lista {l['name']}")
before = len(s["stats"]["attempts"])
s["stats"]["attempts"] = [a for a in s["stats"]["attempts"] if not yt(a["domain"])]
s["grants"] = [g for g in s.get("grants", []) if not yt(g.get("domain", ""))]
s["removals"] = [r for r in s.get("removals", []) if not yt(r.get("domain", ""))]
json.dump(s, open(p, "w"))
print(f"tentativas apagadas: {before - len(s['stats']['attempts'])}")
EOF
launchctl bootstrap system /Library/LaunchDaemons/com.tranca.guardian.plist
sleep 2
dscacheutil -flushcache; killall -HUP mDNSResponder
if grep -q "youtube" /etc/hosts; then echo "ainda tem youtube no /etc/hosts"; else echo "YouTube liberado"; fi
