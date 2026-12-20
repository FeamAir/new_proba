"""Логотип студии, круг 2: строже, «взрослее», не мультяшно (в пределах одобренных $2)."""
import os, sys, urllib.request
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_logo_lib import call, log, spent
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
M = "fal-ai/nano-banana"
BASE = ("Professional minimalist brand logo mark for a technology and entertainment company: a highly abstract, "
        "geometric owl symbol. {v}. Serious, elegant, premium, timeless corporate identity; NOT cartoon, NOT cute, "
        "NOT mascot, no face expression, no illustration. Strict geometry built from circles, arcs and straight lines, "
        "perfect symmetry, generous negative space. Exactly two flat colors: {c}, only the eyes use the amber accent. "
        "No gradients, no glow, no textures, no shadows. Centered small on a plain {bg} background. No text, no letters.")
V = [
 ("a_mono", "monoline symbol, uniform thick stroke, the owl reduced to two eye rings and a pointed head outline"),
 ("a_shield", "emblem inside a solid hexagon, owl formed by negative space"),
 ("a_letterO", "the owl merged with a perfect circle like the letter O, two eyes inside"),
 ("a_wings", "symmetrical folded wings forming a shield or diamond shape, two small amber eye dots at the top"),
 ("a_arch", "owl head as a pointed arch with two circular eyes, like an architectural emblem"),
 ("a_split", "two mirrored crescent shapes forming the owl head, eyes as two dots between them"),
 ("a_minimal", "ultra minimal: just an inverted triangle beak and two circles under a V-shaped brow line"),
 ("a_badge", "round badge with a thin outer ring, a calm geometric owl head inside, Swiss design style"),
]
for key, v in V:
    for dark in (True, False):
        name = f"{key}_{'dark' if dark else 'light'}"
        if os.path.exists(os.path.join(OUT, name + ".png")): continue
        p = BASE.format(v=v, c=("off-white #F3EEFF and amber #FFB547" if dark else "deep violet #2A1A4F and amber #E08A1E"),
                        bg=("very dark violet #120B24" if dark else "white"))
        try:
            res = call(M, {"prompt": p, "num_images": 1, "output_format": "png"})
        except SystemExit: raise
        except Exception as e: print("ERR", name, e); continue
        urllib.request.urlretrieve(res["images"][0]["url"], os.path.join(OUT, name + ".png"))
        log(M, name + ".png"); print("ok", name, "spent $%.2f" % spent())
