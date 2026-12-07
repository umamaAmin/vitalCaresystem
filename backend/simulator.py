import json
import random
import time
import urllib.request

BASE = "http://127.0.0.1:8000"
CONTACT = "abcxyz@gmail.com"   # <-- apna registered elderly account
PASSWORD = "123456789"


def call(path, data=None, token=None):
    req = urllib.request.Request(
        BASE + path,
        data=json.dumps(data).encode() if data is not None else None,
        headers={"Content-Type": "application/json",
                 **({"Authorization": f"Bearer {token}"} if token else {})},
    )
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.loads(r.read())


token = call("/auth/login", {"contact": CONTACT, "password": PASSWORD})["access_token"]
print("Logged in. Sending vitals every 5s. Ctrl+C to stop.")

hr, spo2, temp = 72, 98, 36.7
while True:
    hr = max(55, min(100, hr + random.randint(-3, 3)))
    spo2 = max(95, min(100, spo2 + random.choice([-1, 0, 0, 1])))
    temp = round(max(36.2, min(37.2, temp + random.uniform(-0.1, 0.1))), 1)
    h, s, t = hr, spo2, temp
    if random.random() < 0.1:  # occasional abnormal reading
        h, s, t = random.choice([(135, 97, 36.9), (80, 88, 36.8), (75, 97, 38.6)])
    res = call("/vitals", {"heart_rate": h, "spo2": s, "temperature": t}, token)
    print(f"HR {h}  SpO2 {s}  Temp {t}  -> {res['status']}")
    time.sleep(5)