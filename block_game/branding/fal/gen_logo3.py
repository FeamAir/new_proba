"""Логотип студии, круг 3: золотой медальон в духе бронзовой совы (остаток одобренных $2)."""
import os, sys, urllib.request
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_logo_lib import call, log, spent
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
M = "fal-ai/nano-banana"
BASE = ("Professional flat vector brand logo emblem: a wise, calm, observant owl, front view, with pointed ear tufts, "
        "large round eyes, small sharp beak and wings folded at the sides, simplified into a strict, elegant geometric "
        "symbol. {v}. Single flat metallic gold color #C9A24A on a plain near-black charcoal #141416 background. "
        "Serious, timeless, premium, like a heraldic seal or a luxury brand mark; not cartoon, not cute, not a photo, "
        "no 3D, no gradients, no texture, no shading. Centered with generous empty space. No text, no letters.")
V = [
 ("g_ring", "inside a thin gold circular ring frame, medallion style"),
 ("g_double", "inside a double gold ring with a small gap, like a seal"),
 ("g_solid", "solid gold owl silhouette with eyes and face details cut out as negative space, no frame"),
 ("g_line", "fine uniform line art, monoline, inside a circle"),
 ("g_head", "head and shoulders only, bold and minimal, no frame"),
 ("g_bust", "full body standing upright, compact and symmetrical, inside a circle"),
 ("g_facets", "built from a few clean flat geometric facets, no frame"),
 ("g_coin", "like an engraved coin: owl in the center of a round disc with a thin rim"),
 ("g_eyes", "the eyes are the focus: two concentric gold rings, minimal body lines, inside a circle"),
]
for key, v in V:
    name = key
    if os.path.exists(os.path.join(OUT, name + ".png")): continue
    try:
        res = call(M, {"prompt": BASE.format(v=v), "num_images": 1, "output_format": "png"})
    except SystemExit: print("LIMIT"); break
    except Exception as e: print("ERR", name, e); continue
    urllib.request.urlretrieve(res["images"][0]["url"], os.path.join(OUT, name + ".png"))
    log(M, name + ".png"); print("ok", name, "spent $%.2f" % spent())
