"""Логотип студии, круг 4: по образцу бронзовой совы Владимира (одобрено ещё $1)."""
import os, sys, base64, urllib.request
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_logo_lib as L
L.PRICE["fal-ai/nano-banana/edit"] = 0.0398
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
REF = "data:image/png;base64," + base64.b64encode(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "ref/vladimir_bronze_owl.png"), "rb").read()).decode()
M = "fal-ai/nano-banana/edit"
BASE = ("Use this bronze owl statuette as the reference for style and character. Create a premium studio logo emblem: "
        "{v}. Keep the wise, calm, observant expression, pointed ear tufts, big round eyes, small beak, folded wings, "
        "polished aged bronze-gold metal with subtle craquelure. Clean, centered, symmetrical, high detail, studio lighting. "
        "{bg}. No text, no letters, no watermark.")
V = [
 ("b_medal_dark", "the owl statuette inside a thin polished gold ring medallion, front view", "Plain deep charcoal-black background"),
 ("b_medal_green", "the owl statuette inside a thin polished gold ring medallion, front view", "Plain deep dark green background"),
 ("b_relief", "the owl as a bas-relief embossed on a round bronze coin-like medallion, front view", "Plain deep charcoal-black background"),
 ("b_head", "head and shoulders of the bronze owl, slightly closer crop, inside a gold ring", "Plain deep charcoal-black background"),
 ("b_glow", "the bronze owl inside a gold ring, its eyes softly glowing warm amber light", "Plain deep charcoal-black background"),
 ("b_tq", "three-quarter view, the bronze owl slightly turned, looking at the viewer, inside a gold ring", "Plain deep charcoal-black background"),
 ("b_clean", "a smoother, more stylized and elegant version of the statuette, fewer cracks, sleek polished surfaces, inside a gold ring", "Plain deep charcoal-black background"),
 ("b_noring", "the bronze owl statuette alone, no frame, centered", "Plain deep charcoal-black background"),
 ("b_seal", "the owl inside a double gold ring like a royal seal, front view", "Plain deep navy-black background"),
 ("b_violet", "the owl statuette inside a thin polished gold ring medallion, front view", "Plain very dark violet background"),
]
for key, v, bg in V:
    for n in (1, 2):
        name = f"{key}_{n}"
        if os.path.exists(os.path.join(OUT, name + ".png")): continue
        try:
            res = L.call(M, {"prompt": BASE.format(v=v, bg=bg), "image_urls": [REF], "num_images": 1, "output_format": "png"})
        except SystemExit: print("LIMIT"); sys.exit(0)
        except Exception as e: print("ERR", name, e); continue
        urllib.request.urlretrieve(res["images"][0]["url"], os.path.join(OUT, name + ".png"))
        L.log(M, name + ".png"); print("ok", name, "spent $%.2f" % L.spent())
