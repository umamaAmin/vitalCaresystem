import json
import random
import time
import urllib.request

BASE = "http://127.0.0.1:8000"


def call(path, data=None):
    req = urllib.request.Request(
        BASE + path,
        data=json.dumps(data).encode() if data is not None else None,
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.loads(r.read())


state = {}  # user_id -> (hr, spo2, temp)
print("Simulator running. New elderly users are picked up automatically.")

while True:
    try:
        elders = call("/vitals/dev/elders")
    except Exception as e:
        print("Backend not reachable:", e)
        time.sleep(5)
        continue

    for e in elders:
        uid = e["id"]
        hr, spo2, temp = state.get(uid, (random.randint(62, 85), 98, 36.7))
        hr = max(55, min(100, hr + random.randint(-3, 3)))
        spo2 = max(95, min(100, spo2 + random.choice([-1, 0, 0, 1])))
        temp = round(max(36.2, min(37.2, temp + random.uniform(-0.1, 0.1))), 1)
        state[uid] = (hr, spo2, temp)
        h, s, t = hr, spo2, temp
        if random.random() < 0.05:
            h, s, t = random.choice([(135, 97, 36.9), (80, 88, 36.8), (75, 97, 38.6)])
        try:
            res = call(f"/vitals/dev/{uid}",
                       {"heart_rate": h, "spo2": s, "temperature": t})
            print(f"{e['name']:<15} HR {h}  SpO2 {s}  Temp {t}  -> {res['status']}")
        except Exception as ex:
            print(e["name"], "failed:", ex)
    time.sleep(5)