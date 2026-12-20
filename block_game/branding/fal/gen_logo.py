"""Логотип студии: черновые варианты через fal.ai (одобрено Владимиром, лимит $2)."""
import json, os, sys, time, csv, urllib.request
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
LOG = os.path.join(os.path.dirname(__file__), "spend.csv")
PRICE = {"fal-ai/recraft/v3/text-to-image": 0.08, "fal-ai/nano-banana": 0.0398}
LIMIT = 2.0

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

BASE = ("minimal flat vector logo mark of an owl, {v}. Calm, intelligent, observant, slightly mysterious character; "
        "not cute, not cartoon, not childish, not scary. The eyes are the key detail and glow with warm amber light. "
        "Exactly two colors: {c}. Solid flat shapes, no gradients, no textures, no small feathers, bold simple silhouette "
        "that reads at 48 pixels. Centered, plenty of empty space around, plain {bg} background. No text, no letters.")
V = [
 ("front", "front view, symmetrical geometric head and body"),
 ("tq", "three-quarter view head, one bright eye visible, looking sideways"),
 ("eyes", "front view, the owl head silhouette defined mostly by two large glowing eye circles and ear tufts"),
 ("crescent", "front view, owl silhouette whose body subtly forms a crescent moon shape"),
 ("negative", "front view, owl shape cut as negative space inside a solid circle emblem"),
 ("perched", "front view, owl sitting upright, compact rounded rectangle silhouette like an app icon"),
 ("watch", "front view, half-closed attentive eyes, heavy brows forming a W shape"),
 ("line", "front view, single continuous thick line art owl face, monoline style"),
]
for key, v in V:
    for model in PRICE:
        name = f"{key}_{'recraft' if 'recraft' in model else 'nano'}"
        if os.path.exists(os.path.join(OUT, name + ".png")) or os.path.exists(os.path.join(OUT, name + ".svg")): continue
        dark = model.startswith("fal-ai/nano")
        p = BASE.format(v=v, c="deep violet #2A1A4F and warm amber #FFB547" if not dark else "off-white #F3EEFF and warm amber #FFB547",
                        bg="white" if not dark else "very dark violet #120B24")
        payload = {"prompt": p}
        if "recraft" in model:
            payload.update({"style": "vector_illustration", "image_size": "square_hd",
                            "colors": [{"r": 42, "g": 26, "b": 79}, {"r": 255, "g": 181, "b": 71}]})
        else:
            payload.update({"num_images": 1, "output_format": "png"})
        try:
            res = call(model, payload)
        except SystemExit: raise
        except Exception as e:
            print("ERR", name, e); continue
        url = res["images"][0]["url"]
        ext = ".svg" if url.endswith(".svg") or res["images"][0].get("content_type", "").endswith("svg+xml") else ".png"
        urllib.request.urlretrieve(url, os.path.join(OUT, name + ext))
        log(model, name + ext)
        print("ok", name + ext, "spent $%.2f" % spent())
