# -*- coding: utf-8 -*-
"""Шаг 3. Сборка «надетых» слоёв: слой вещи в кадре героя boy_base_<поза> (или girl_base для <поза>@girl) ->
файлы «перед»/«зад» (art_src/wardrobe/<герой>/<id>_w_<поза>[_back].png), точка, ширина, поправки fit для
остальных обликов и окрасов (по глазам — маски и усы; по силуэту, ECC, — шарфы и плащи) -> fit.json (items.<id>.posed)."""
import os, sys, json, math
import numpy as np, cv2
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
WARD = ROOT + "/art_src/wardrobe"
HEROES = ROOT + "/art_src/heroes"
WORK = os.path.join(os.environ.get("WORN_WORK", "/tmp/worn"), "work")
ANCH = json.load(open(HEROES + "/anchors.json"))["images"]
POSES = ["idle", "happy", "wow", "worried", "sad"]
SKINS = {"owl": ["base", "ow_skin_snowy", "skin_constellation"], "axolotl": ["base", "skin_pearl", "skin_midnight"],
         "puppy": ["base", "skin_moon", "skin_gold", "pu_skin_cotton"], "kitten": ["base", "skin_mint", "skin_moon"]}
# вещь: герой, порядок спереди, части [(имя, точка героя, способ подгонки, фильтр пикселей)]
ITEMS = {
 "ow_scholar_scarf": ("owl", 20, [("", "neck", "body", None)]),
 "ow_star_scarf": ("owl", 20, [("", "neck", "body", None)]),
 "ow_stargazer": ("owl", 15, [("", "neck", "body", None)]),
 "ki_moustache": ("kitten", 30, [("", "eyes", "eyes", None)]),
 "ki_masquerade": ("kitten", 30, [("", "eyes", "eyes", None)]),
 "ki_trench": ("kitten", 15, [("", "neck", "body", None)]),
 "ki_ball_cloak": ("kitten", 15, [("", "neck", "body", None)]),
 "ki_sweater": ("kitten", 10, [("", "neck", "body", None)]),
 "ax_wave_cape": ("axolotl", 15, [("", "neck", "body", None)]),
 "ax_dive_mask": ("axolotl", 30, [("", "eyes", "eyes", None)]),
 "pu_flower_scarf": ("puppy", 20, [("", "neck", "body", None)]),
 "pu_hero_bandana": ("puppy", 20, [("", "neck", "body", None)]),
 "pu_hero": ("puppy", 15, [("mask", "eyes", "eyes", "above_neck"), ("", "neck", "body", "below_neck")]),
}

def rgba(p): return np.array(Image.open(p).convert("RGBA"))
def pt(an, n, W, H): return np.array([an[n][0] * W, an[n][1] * H])
def unit(an, W, H): return float(np.hypot(*(pt(an, "neck", W, H) - pt(an, "head", W, H))))

def sim_from_pairs(a1, a2, b1, b2):
    """Подобие, переводящее a1->b1, a2->b2 (2x3)."""
    va, vb = a2 - a1, b2 - b1
    s = np.hypot(*vb) / max(1e-6, np.hypot(*va))
    th = math.atan2(vb[1], vb[0]) - math.atan2(va[1], va[0])
    c, si = s * math.cos(th), s * math.sin(th)
    R = np.array([[c, -si], [si, c]])
    t = b1 - R @ a1
    return np.hstack([R, t[:, None]])

def to_similarity(A, center):
    a, b, c, d = A[0, 0], A[0, 1], A[1, 0], A[1, 1]
    p, q = (a + d) / 2, (c - b) / 2
    R = np.array([[p, -q], [q, p]])
    t = (A[:, :2] @ center + A[:, 2]) - R @ center
    return np.hstack([R, t[:, None]])

def fit_body(hb, ab, ht, at):
    """boy_base -> цель по силуэту (ECC по размытой альфе в области шеи и тела), начиная с подобия по head/neck."""
    Hb, Wb = hb.shape[:2]; Ht, Wt = ht.shape[:2]
    init = sim_from_pairs(pt(ab, "head", Wb, Hb), pt(ab, "neck", Wb, Hb), pt(at, "head", Wt, Ht), pt(at, "neck", Wt, Ht))
    U = unit(ab, Wb, Hb); n = pt(ab, "neck", Wb, Hb)
    roi = np.zeros((Hb, Wb), np.float32)
    cv2.ellipse(roi, (int(n[0]), int(n[1] + 0.35 * U)), (int(1.25 * U), int(1.05 * U)), 0, 0, 360, 1.0, -1)
    roi = cv2.GaussianBlur(roi, (0, 0), 0.15 * U)
    tb = cv2.GaussianBlur(hb[:, :, 3].astype(np.float32) / 255, (0, 0), 0.04 * U) * roi
    # цель в кадре boy (через init), чтобы ECC сходился; потом сложить
    W0 = cv2.warpAffine(ht[:, :, 3].astype(np.float32) / 255, cv2.invertAffineTransform(init), (Wb, Hb))
    ti = cv2.GaussianBlur(W0, (0, 0), 0.04 * U) * roi
    warp = np.eye(2, 3, dtype=np.float32)
    try:
        _, warp = cv2.findTransformECC(tb, ti, warp, cv2.MOTION_AFFINE, (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 300, 1e-6), None, 5)
    except cv2.error:
        return init, False
    S = to_similarity(warp.astype(np.float64), n)
    # init ∘ S
    full = np.vstack([init, [0, 0, 1]]) @ np.vstack([S, [0, 0, 1]])
    s = math.hypot(S[0, 0], S[1, 0]); sh = math.hypot(*S[:, 2] + S[:, :2] @ n - n)
    if abs(s - 1) > 0.12 or sh > 0.35 * U:
        return init, False
    return full[:2], True

def fit_eyes(hb, ab, ht, at):
    Hb, Wb = hb.shape[:2]; Ht, Wt = ht.shape[:2]
    return sim_from_pairs(pt(ab, "eye_l", Wb, Hb), pt(ab, "eye_r", Wb, Hb), pt(at, "eye_l", Wt, Ht), pt(at, "eye_r", Wt, Ht)), True

def build(iid, write=True):
    hero, order, parts = ITEMS[iid]
    out = {"order": order, "poses": {}}
    reg = json.load(open(WORK + "/reg.json"))
    keys = POSES + sorted(k.split("/", 1)[1] for k in reg if k.startswith(iid + "/") and k.endswith("@girl"))
    for pk in keys:
        pose, _, only = pk.partition("@")
        g0 = only or "boy"
        L = rgba(f"{WORK}/{iid}_{pk}_layer.png")
        pad = reg[f"{iid}/{pk}"]["pad"]
        hb = rgba(f"{HEROES}/{hero}/{g0}_base_{pose}.png")
        Hb, Wb = hb.shape[:2]
        ab = ANCH[f"{hero}/{g0}_base_{pose}"]
        U = unit(ab, Wb, Hb)
        ha = np.zeros(L.shape[:2], np.float32); ha[pad:pad + Hb, pad:pad + Wb] = hb[:, :, 3] / 255.0
        # «перед» чуть шире силуэта героя (0.05 U): закрывает контур героя под вещью и мелкие отличия силуэтов
        r = max(2, int(0.05 * U))
        ha = cv2.GaussianBlur(cv2.dilate((ha > 0.5).astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))).astype(np.float32), (0, 0), r / 3.0)
        entries = []
        for pname, anchor, how, filt in parts:
            A = L.copy()
            if filt:
                ny = pad + pt(ab, "neck", Wb, Hb)[1] - 0.12 * U
                yy = np.arange(A.shape[0])[:, None]
                sel = (yy < ny) if filt == "above_neck" else (yy >= ny)
                A[:, :, 3] = (A[:, :, 3] * sel).astype(np.uint8)
            al = A[:, :, 3].astype(np.float32) / 255
            if al.max() < 0.1: continue
            ys, xs = np.where(al > 0.02)
            x0, x1, y0, y1 = xs.min() - 2, xs.max() + 3, ys.min() - 2, ys.max() + 3
            front = A.copy(); front[:, :, 3] = (al * ha * 255).astype(np.uint8)
            outside = (al * (1 - ha)).sum() / max(1, al.sum())
            name = f"{iid}_w{('_' + pname) if pname else ''}_{pose}" + (f"_{only}" if only else "")
            fr = front[y0:y1, x0:x1]; bk = A[y0:y1, x0:x1]
            ap = pt(ab, anchor, Wb, Hb) + pad
            e = {"anchor": anchor, "front": name, "pivot": [round((ap[0] - x0) / (x1 - x0), 4), round((ap[1] - y0) / (y1 - y0), 4)],
                 "width": round((x1 - x0) / U, 4)}
            if outside > 0.01:
                e["back"] = name + "_back"
            if write:
                Image.fromarray(fr).save(f"{WARD}/{hero}/{name}.png")
                if "back" in e: Image.fromarray(bk).save(f"{WARD}/{hero}/{name}_back.png")
                elif os.path.exists(f"{WARD}/{hero}/{name}_back.png"): os.remove(f"{WARD}/{hero}/{name}_back.png")
            # поправки для других обликов и окрасов
            fits = {}
            for g in ((only,) if only else ("boy", "girl")):
                for sk in SKINS[hero]:
                    if g == g0 and sk == "base": continue
                    key = f"{hero}/{g}_{sk}_{pose}"
                    ht = rgba(f"{HEROES}/{key}.png"); at = ANCH[key]
                    Ht, Wt = ht.shape[:2]
                    T, ok = (fit_eyes if how == "eyes" else fit_body)(hb, ab, ht, at)
                    Pb = pt(ab, anchor, Wb, Hb)
                    Pt = T[:, :2] @ Pb + T[:, 2]
                    s = math.hypot(T[0, 0], T[1, 0]); th = math.degrees(math.atan2(T[1, 0], T[0, 0]))
                    Ut = unit(at, Wt, Ht)
                    d = (Pt - pt(at, anchor, Wt, Ht)) / Ut
                    fits[f"{g}_{sk}"] = [round(d[0], 4), round(d[1], 4), round(s * U / Ut, 4), round(th, 2)]
                    if not ok: print("  fallback", iid, pose, key)
            e["fit"] = fits
            entries.append(e)
        out["poses"][pk] = entries
    return out

if __name__ == "__main__":
    F = json.load(open(WARD + "/fit.json"))
    KEEP = {"ow_stargazer": ["ow_stargazer_glow", "ow_stargazer_hat"], "pu_hero": ["pu_hero_glow", "pu_hero_medal"]}
    for iid in (sys.argv[1:] or list(ITEMS)):
        F["items"][iid]["posed"] = build(iid)
        for L in F["items"][iid]["layers"]:
            if L["file"] in KEEP.get(iid, []): L["keep"] = True
        print(iid, "ok")
    json.dump(F, open(WARD + "/fit.json", "w"), ensure_ascii=False, indent=1)
