#!/usr/bin/env python3
"""Gera Sources/Tranca/L10n/Strings.swift a partir de scripts/l10n/strings.py."""
import os, sys, json
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import strings
ROOT = os.path.dirname(os.path.dirname(HERE))

def lit(s):
    return json.dumps(s, ensure_ascii=False)

out = ["// Gerado por scripts/l10n/gen.py. Edite scripts/l10n/strings.py e rode de novo.", "",
       "enum Strings {", f"    /// Ordem: {', '.join(strings.LANGS)}", "    static let table: [String: [String]] = ["]
for k, v in strings.S.items():
    out.append(f"        {lit(k)}: [{', '.join(lit(x) for x in v)}],")
out += ["    ]", "}", ""]
open(os.path.join(ROOT, "Sources/Tranca/L10n/Strings.swift"), "w").write("\n".join(out))
print("Strings.swift:", len(strings.S), "chaves")
