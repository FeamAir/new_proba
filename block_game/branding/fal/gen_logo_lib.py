"""Логотип студии: черновые варианты через fal.ai (одобрено Владимиром, лимит $2)."""
import json, os, sys, time, csv, urllib.request
LOG = os.path.join(os.path.dirname(__file__), "spend.csv")
PRICE = {"fal-ai/recraft/v3/text-to-image": 0.08, "fal-ai/nano-banana": 0.0398}
LIMIT = 2.95  # +$1 одобрено Владимиром 20.12.2026

def spent():
    if not os.path.exists(LOG): return 0.0
    return sum(float(r["est_usd"]) for r in csv.DictReader(open(LOG)))

def log(model, name):
    new = not os.path.exists(LOG)
    with open(LOG, "a", newline="") as f:
        w = csv.writer(f)
        if new: w.writerow(["time", "model", "file", "est_usd"])
        w.writerow([time.strftime("%Y-%m-%d %H:%M:%S"), model, name, PRICE[model]])

def call(model, payload):
    if spent() + PRICE[model] > LIMIT: raise SystemExit("LIMIT")
    req = urllib.request.Request(f"https://queue.fal.run/{model}", data=json.dumps(payload).encode(),
                                 headers={"Content-Type": "application/json"}, method="POST")
    r = json.load(urllib.request.urlopen(req, timeout=120))
    for _ in range(300):
        s = json.load(urllib.request.urlopen(r["status_url"], timeout=60))
        if s["status"] == "COMPLETED": break
        time.sleep(2)
    return json.load(urllib.request.urlopen(r["response_url"], timeout=120))

