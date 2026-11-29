# -*- coding: utf-8 -*-
"""Шаг 1. Генерация «надетых» картинок: герой в позе (boy_base; tag girl* — girl_base) + картинка вещи ->
тот же герой в этой вещи (fal-ai/nano-banana/edit), фон — fal-ai/birefnet (matte). Каждый вызов — в cost_log.csv.
    WORN_WORK=/tmp/worn python3 wear_gen.py ki_trench ow_star_scarf:idle,happy [--tag=b] [--extra=...]
"""
import sys, os, json, csv, time, io, base64, urllib.request
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
WORK = os.environ.get("WORN_WORK", "/tmp/worn")  # сырые картинки нейросети и промежуточные слои (не в проекте)
OUT = os.path.join(WORK, "gen")


class fal:
    """Очередь fal.ai: POST https://queue.fal.run/<модель>; ключ подставляет прокси окружения."""
    @staticmethod
    def call(model, payload):
        req = urllib.request.Request(f"https://queue.fal.run/{model}", data=json.dumps(payload).encode(),
                                     headers={"Content-Type": "application/json"}, method="POST")
        r = json.load(urllib.request.urlopen(req))
        while json.load(urllib.request.urlopen(r["status_url"]))["status"] != "COMPLETED":
            time.sleep(2)
        return json.load(urllib.request.urlopen(r["response_url"]))

    @staticmethod
    def datauri(p):
        return "data:image/png;base64," + base64.b64encode(open(p, "rb").read()).decode()

    @staticmethod
    def save(url, p):
        urllib.request.urlretrieve(url, p)
LOG = ROOT + "/art_src/wardrobe/cost_log.csv"
os.makedirs(OUT, exist_ok=True)
BUDGET = 5.0
NAME = {"owl": "owl", "kitten": "kitten", "axolotl": "axolotl", "puppy": "puppy"}
# id: (hero, [ref files], what, how-to-wear)
SPEC = {
 "ow_scholar_scarf": ("owl", ["ow_scholar_scarf"], "the striped knitted scarf",
   "wrapped snugly around the owl's short neck (the narrow place between the round head and the body, BELOW the beak and below the cheeks), hugging the neck tightly, with one fringed end hanging down over the chest. The beak, the face and the eyes stay completely visible and uncovered"),
 "ow_star_scarf": ("owl", ["ow_star_scarf"], "the blue starry scarf",
   "wrapped snugly around the owl's short neck (the narrow place between the round head and the body, BELOW the beak and below the cheeks), hugging the neck tightly, with one end hanging down over the chest. The beak, the face and the eyes stay completely visible and uncovered"),
 "ow_stargazer": ("owl", ["ow_stargazer_mantle"], "the midnight-blue starry mantle cloak",
   "worn as a cloak: fastened at the neck under the beak with a small golden clasp, resting on the shoulders and hanging down the back behind the body; the cloak is visible on both sides of the body and its hem shows below behind the feet; the front of the body (belly) stays visible between the open cloak edges; nothing on the head"),
 "ki_moustache": ("kitten", ["ki_moustache"], "the curly brown moustache",
   "a small fake moustache stuck on the muzzle directly UNDER the little pink nose and above the mouth; the nose stays fully visible above the moustache, the moustache is no wider than the muzzle"),
 "ki_masquerade": ("kitten", ["ki_masquerade"], "the purple masquerade eye mask",
   "worn on the face over the eyes, the eyes are visible through the eye holes of the mask, the mask sits exactly on the eyes and follows the face"),
 "ki_trench": ("kitten", ["ki_trench"], "the beige detective trench coat",
   "worn on the body: the coat collar (same khaki fabric, no fur trim) around the neck, the coat on the shoulders and around the torso, front legs in the sleeves with the paws sticking out unchanged, the coat open at the front showing a strip of the belly, the coat hem visible at the sides and slightly below; the coat fits closely to the body; nothing on the head; the tail stays visible"),
 "ki_ball_cloak": ("kitten", ["ki_ball_cloak"], "the purple ball cloak",
   "worn as a cloak: fastened at the neck with its clasp, resting on the shoulders and hanging down the back behind the body; the cloak is visible on both sides of the body and its hem shows below behind the feet; the front of the body (belly) stays visible between the open cloak edges; nothing on the head; the tail stays visible"),
 "ki_sweater": ("kitten", ["ki_sweater"], "the lilac knitted sweater with hearts",
   "worn on the torso: the collar around the neck, front paws in the sleeves, the sweater covers the chest and belly down to the hips and fits closely to the body; the head, the feet and the tail stay uncovered"),
 "ax_wave_cape": ("axolotl", ["ax_wave_cape", "ax_wave_clasp"], "the turquoise sea-wave cape with the seashell clasp",
   "worn as a cape: fastened at the neck under the chin with the seashell clasp, resting on the shoulders and hanging down the back behind the body; the cape is visible on both sides of the body and its foamy hem shows below behind the body; the front of the body (belly) stays fully visible; nothing on the head; the gills stay visible"),
 "ax_dive_mask": ("axolotl", ["ax_dive_mask"], "the orange diving mask with snorkel",
   "worn on the face over both eyes, the eyes visible through the glass, the strap around the head, the snorkel standing up at the side of the head"),
 "pu_flower_scarf": ("puppy", ["pu_flower_scarf"], "the light-blue neckerchief with daisies",
   "tied snugly around the puppy's neck just under the chin, the triangle hanging on the chest, the knot at the side"),
 "pu_hero_bandana": ("puppy", ["pu_hero_bandana"], "the red bandana with stars",
   "tied snugly around the puppy's neck just under the chin, the triangle hanging on the chest, the knot at the side"),
 "pu_hero": ("puppy", ["pu_hero_cape", "pu_hero_mask"], "the red superhero cape and the blue eye mask",
   "the eye mask worn on the face over the eyes (eyes visible through the holes), and the red cape fastened at the neck with its paw clasp, resting on the shoulders and hanging down the back behind the body; the cape is visible on both sides of the body and its hem shows below behind the body; the front of the body stays visible"),
}
def spent():
    return sum(float(r["est_usd"]) for r in csv.DictReader(open(LOG)) if r["time"] >= "2026-11-29")
def log(model, f, usd, note):
    with open(LOG, "a", newline="") as fh:
        csv.writer(fh).writerow([time.strftime("%Y-%m-%d %H:%M:%S"), model, f, usd, note])
def on_white(p):
    im = Image.open(p).convert("RGBA")
    W = max(im.size) + 80
    bg = Image.new("RGBA", (W, W), (255, 255, 255, 255))
    bg.alpha_composite(im, ((W - im.width) // 2, (W - im.height) // 2))
    b = io.BytesIO(); bg.convert("RGB").save(b, "PNG")
    return "data:image/png;base64," + base64.b64encode(b.getvalue()).decode()
def gen(iid, pose, tag="a", extra=""):
    hero, refs, what, how = SPEC[iid]
    out = f"{OUT}/{iid}_{pose}_{tag}.png"
    if os.path.exists(out): return out
    if spent() + 0.0418 > BUDGET: raise SystemExit("budget")
    g = "girl" if tag.startswith("girl") else "boy"
    urls = [on_white(f"{ROOT}/art_src/heroes/{hero}/{g}_base_{pose}.png")] + [on_white(f"{ROOT}/art_src/wardrobe/{hero}/{r}.png") for r in refs]
    prompt = (f"Image 1 shows a cute cartoon {hero} character. The other image(s) show {what}. "
              f"Redraw image 1 with exactly the same {hero}: same pose, same expression, same body proportions, same size and position in the frame, "
              f"same colors and the same soft painted art style - but now the {hero} is wearing {what}, {how}. "
              f"The clothing is worn correctly and fits snugly to this character's body, sized for this small character. {extra}"
              "Keep everything else unchanged. Plain pure white background, no shadow, no text.")
    r = fal.call("fal-ai/nano-banana/edit", {"prompt": prompt, "image_urls": urls, "num_images": 1, "output_format": "png"})
    log("fal-ai/nano-banana/edit", os.path.basename(out), 0.0398, f"worn layer {iid} {pose}")
    fal.save(r["images"][0]["url"], out)
    return out
if __name__ == "__main__":
    a = sys.argv[1:]
    tag = "a"; extra = ""
    jobs = []
    for x in a:
        if x.startswith("--tag="): tag = x[6:]
        elif x.startswith("--extra="): extra = x[8:] + " "
        else:
            iid, _, poses = x.partition(":")
            for p in (poses.split(",") if poses else ["idle","happy","wow","worried","sad"]):
                jobs.append((iid, p))
    with ThreadPoolExecutor(6) as ex:
        for r in ex.map(lambda j: gen(j[0], j[1], tag, extra), jobs):
            print(r)
    print("spent today", spent())

def matte(path):
    """Альфа сгенерированной картинки (fal-ai/birefnet) -> <path>_m.png"""
    out = path.replace(".png", "_m.png")
    if os.path.exists(out): return out
    r = fal.call("fal-ai/birefnet", {"image_url": fal.datauri(path)})
    log("fal-ai/birefnet", os.path.basename(path), 0.002, "bg removal (worn layer)")
    fal.save(r["image"]["url"], out)
    return out
