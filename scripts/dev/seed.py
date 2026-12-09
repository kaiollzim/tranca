#!/usr/bin/env python3
"""Sobe um guardião de teste em /tmp/trd com dados de exemplo (24 dias de histórico)."""
import json, os, random, socket, subprocess, time, datetime, shutil

D = "/tmp/trd"
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BIN = os.path.join(ROOT, "build", "trancad")
random.seed(7)

def req(o):
    s = socket.socket(socket.AF_UNIX); s.connect(D + "/tranca.sock"); s.sendall((json.dumps(o) + "\n").encode())
    data = b""
    while not data.endswith(b"\n"):
        c = s.recv(1 << 20)
        if not c: break
        data += c
    return json.loads(data)

def start():
    subprocess.Popen([BIN, "--dev", D], stdout=open(D + ".log", "a"), stderr=subprocess.STDOUT)
    for _ in range(50):
        if os.path.exists(D + "/tranca.sock"): return
        time.sleep(0.1)

subprocess.run(["pkill", "-f", "trancad --dev"])
time.sleep(0.3)
shutil.rmtree(D, ignore_errors=True)
start()
req({"addList": {"name": "Apostas", "kind": "addiction", "domains": ["bet365.com", "betano.com", "blaze.com"], "quotaMinutes": 0}})
req({"addList": {"name": "Redes sociais", "kind": "distraction", "domains": ["instagram.com", "x.com", "tiktok.com"],
                 "schedule": {"weekdays": [1, 2, 3, 4, 5, 6, 7], "startMinute": 0, "endMinute": 0}, "quotaMinutes": 20}})
req({"addList": {"name": "Vídeos", "kind": "distraction", "domains": ["youtube.com"],
                 "schedule": {"weekdays": [2, 3, 4, 5, 6], "startMinute": 540, "endMinute": 1080}, "quotaMinutes": 30}})
subprocess.run(["pkill", "-f", "trancad --dev"]); time.sleep(0.4)

p = D + "/state.json"; s = json.load(open(p))
now = time.time(); day = 86400
s["stats"]["installedAt"] = now - 24 * day
att = []
for i in range(18):
    for _ in range(random.randint(0, 3)):
        att.append({"date": now - i * day - random.randint(0, 40000), "domain": random.choice(["bet365.com", "betano.com"]), "kind": "addiction"})
att.sort(key=lambda a: a["date"]); s["stats"]["attempts"] = att
u = {}
for i in range(24):
    d = datetime.date.fromtimestamp(now - i * day).isoformat()
    scale = 1.6 if i >= 17 else 1.0
    u[d] = {"instagram.com": int(random.randint(600, 2000) * scale), "youtube.com": int(random.randint(0, 1500) * scale), "x.com": random.randint(0, 500)}
s["stats"]["usage"] = u
s["stats"]["unlocks"] = [
    {"id": "6F1D2C1E-0000-4000-8000-000000000001", "date": now - 3 * 3600, "domain": "instagram.com", "reason": "Responder o direct de um cliente", "minutes": 5, "usedSeconds": 300},
    {"id": "6F1D2C1E-0000-4000-8000-000000000002", "date": now - day - 5 * 3600, "domain": "youtube.com", "reason": "Ver a aula de inglês", "minutes": 15, "usedSeconds": 900},
    {"id": "6F1D2C1E-0000-4000-8000-000000000003", "date": now - 2 * day - 2 * 3600, "domain": "x.com", "reason": "Só ver as notícias", "minutes": 10, "usedSeconds": 410}]
json.dump(s, open(p, "w"))
start()
print("guardião de teste pronto em", D)
