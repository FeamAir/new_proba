# -*- coding: utf-8 -*-
"""Шаг 2. Выделение слоя вещи из «надетой» картинки: совмещение с героем (SIFT, подобие), разница по цвету (Lab)
и маске (birefnet), чистка (цвет героя, дыры, кромка, прорези для глаз, стекло маски). Результат — слой в кадре героя (с полями)."""
import sys, os, json, math
import numpy as np, cv2
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
FIT3 = os.environ.get("WORN_WORK", "/tmp/worn")
sys.path.insert(0, HERE)
from wear_gen import SPEC

def load_rgba(p):
    return np.array(Image.open(p).convert("RGBA"))

def hero_on_white(hero, pose, gender="boy", skin="base"):
    H = load_rgba(f"{ROOT}/art_src/heroes/{hero}/{gender}_{skin}_{pose}.png")
    h, w = H.shape[:2]
    M = max(w, h) + 80
    ox, oy = (M - w) // 2, (M - h) // 2
    return H, M, ox, oy

def register(src_rgb, src_mask, dst_rgb, init, dst_mask=None):
    """Подобие (поворот+масштаб+сдвиг) src -> dst по SIFT, начиная с init (2x3). Возвращает 2x3."""
    sift = cv2.SIFT_create(4000)
    g1 = cv2.cvtColor(src_rgb, cv2.COLOR_RGB2GRAY); g2 = cv2.cvtColor(dst_rgb, cv2.COLOR_RGB2GRAY)
    k1, d1 = sift.detectAndCompute(g1, src_mask)
    k2, d2 = sift.detectAndCompute(g2, dst_mask)
    bf = cv2.BFMatcher()
    ms = bf.knnMatch(d1, d2, k=2)
    p1, p2 = [], []
    for m in ms:
        if len(m) < 2 or m[0].distance > 0.8 * m[1].distance: continue
        a = np.array(k1[m[0].queryIdx].pt); b = np.array(k2[m[0].trainIdx].pt)
        pa = init @ np.array([a[0], a[1], 1.0])
        if np.hypot(*(pa - b)) > 90: continue
        p1.append(a); p2.append(b)
    p1 = np.float32(p1); p2 = np.float32(p2)
    A, inl = cv2.estimateAffinePartial2D(p1, p2, method=cv2.RANSAC, ransacReprojThreshold=4.0, maxIters=5000)
    return A, int(inl.sum()), len(p1)

def to_lab(rgb):
    return cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB).astype(np.float32)

def palette(rgb, mask, k=10):
    px = to_lab(rgb)[mask > 0].reshape(-1, 3)
    if len(px) > 40000: px = px[np.random.default_rng(0).choice(len(px), 40000, replace=False)]
    _, _, c = cv2.kmeans(px, k, None, (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 30, 0.5), 3, cv2.KMEANS_PP_CENTERS)
    return c

def nearest(lab, pal):
    d = ((lab[:, :, None, :] - pal[None, None]) ** 2).sum(-1)
    return np.sqrt(d.min(-1))

FACE = dict(face=True, max_hole=700)
BODY = dict(max_hole=6000)
TUNE = {"ki_moustache": dict(FACE, hero_tol=0, close=11, diff_thr=14, ref_palette=True), "ki_masquerade": dict(FACE, eyeholes=True), "ax_dive_mask": dict(FACE, glass=True), "pu_hero": dict(FACE, eyeholes=True),
        "ki_trench": dict(BODY, hero_tol=0, close=15, diff_thr=12), "ki_sweater": dict(BODY, hero_tol=6),
        "ow_stargazer": BODY, "ax_wave_cape": dict(BODY, close=17, deline=28), "ki_ball_cloak": dict(BODY, close=13),
        "ow_scholar_scarf": dict(BODY, hero_tol=0, edge=False), "ow_star_scarf": dict(BODY, hero_tol=0, edge=False),
        "pu_flower_scarf": dict(BODY, hero_tol=0, edge=False), "pu_hero_bandana": dict(BODY, hero_tol=0, edge=False)}
def extract(iid, pose, tag="a", diff_thr=20, hero_tol=9, max_hole=700, debug=True):
    t = TUNE.get(iid, {}); hero_tol = t.get("hero_tol", hero_tol); max_hole = t.get("max_hole", max_hole); diff_thr = t.get("diff_thr", diff_thr); close = t.get("close", 9)
    hero, refs = SPEC[iid][0], SPEC[iid][1]
    gp = f"{FIT3}/gen/{iid}_{pose}_{tag}.png"
    G = np.array(Image.open(gp).convert("RGB"))
    Am = np.array(Image.open(gp.replace(".png", "_m.png")).convert("RGBA"))[:, :, 3].astype(np.float32) / 255
    gender = "girl" if tag.startswith("girl") else "boy"
    H, M, ox, oy = hero_on_white(hero, pose, gender)
    h, w = H.shape[:2]
    # герой на белом как отправлен
    sent = np.full((M, M, 3), 255, np.float32)
    a = H[:, :, 3:4] / 255.0
    sent[oy:oy+h, ox:ox+w] = H[:, :, :3] * a + 255 * (1 - a)
    sent = sent.astype(np.uint8)
    smask = np.zeros((M, M), np.uint8); smask[oy:oy+h, ox:ox+w] = (H[:, :, 3] > 20) * 255
    s0 = G.shape[1] / M
    init = np.array([[s0, 0, 0], [0, s0, 0]], np.float64)
    A, ninl, nm = register(sent, smask, G, init)
    # hero -> G: сдвиг на (ox,oy) потом A
    T = A @ np.array([[1, 0, ox], [0, 1, oy], [0, 0, 1.0]])
    Hw = cv2.warpAffine(H, T, (G.shape[1], G.shape[0]), flags=cv2.INTER_LINEAR, borderValue=(0, 0, 0, 0))
    hm = Hw[:, :, 3].astype(np.float32) / 255
    # разница по цвету (Lab), с размытием против шума шерсти
    labG = to_lab(cv2.GaussianBlur(G, (5, 5), 0)); labH = to_lab(cv2.GaussianBlur(Hw[:, :, :3], (5, 5), 0))
    dif = np.sqrt(((labG - labH) ** 2).sum(-1))
    hpal = palette(H[:, :, :3], (H[:, :, 3] > 128).astype(np.uint8), 24)
    # отдельная палитра лица (глаза, нос, рот) — чтобы перерисованные глаза в прорезях маски не попали в слой
    import json as _j
    an = _j.load(open(f"{ROOT}/art_src/heroes/anchors.json"))["images"][f"{hero}/{gender}_base_{pose}"]
    fm = np.zeros(H.shape[:2], np.uint8)
    ex, ey = an["eyes"][0] * w, an["eyes"][1] * h
    U = (an["neck"][1] - an["head"][1]) * h
    cv2.ellipse(fm, (int(ex), int(ey + 0.15 * U)), (int(0.75 * U), int(0.45 * U)), 0, 0, 360, 1, -1)
    if t.get("face", False):
        hpal = np.concatenate([hpal, palette(H[:, :, :3], fm & (H[:, :, 3] > 128), 12)])
    labG0 = to_lab(G)
    dh = nearest(labG0, hpal)
    inside = hm > 0.5
    out_sil = (Am > 0.5) & ~(cv2.dilate((hm > 0.3).astype(np.uint8), np.ones((7, 7))) > 0)
    cand = (inside & (dif > diff_thr)) | out_sil
    # палитра вещи — из уверенных пикселей сгенерированной картинки (сильно отличаются и не похожи на героя)
    sure = cand & (dif > 45) & (dh > 14)
    if sure.sum() < 200: sure = cand & (dh > 10)
    px = labG0[sure]
    if len(px) > 30000: px = px[np.random.default_rng(0).choice(len(px), 30000, replace=False)]
    _, _, ipal = cv2.kmeans(px.astype(np.float32), 12, None, (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 30, 0.5), 3, cv2.KMEANS_PP_CENTERS)
    di = nearest(labG0, ipal)
    herolike = (dh < hero_tol) & (dh < di)
    if t.get("ref_palette"):
        R = load_rgba(f"{ROOT}/art_src/wardrobe/{hero}/{refs[0]}.png")
        rp = palette(R[:, :, :3], (R[:, :, 3] > 128).astype(np.uint8), 8)
        herolike = herolike | (dh + t.get("ref_margin", 10) < nearest(labG0, rp))
    in_item = cand & ~herolike
    in_item = inside & in_item
    out_sil = out_sil & ~(herolike | ((dh < 9) & (dh < di)))
    m = (out_sil | in_item).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (close, close)))
    n, lab, st, _ = cv2.connectedComponentsWithStats(m, 8)
    keep = np.zeros_like(m)
    big = max([st[i, cv2.CC_STAT_AREA] for i in range(1, n)] + [1])
    for i in range(1, n):
        if st[i, cv2.CC_STAT_AREA] >= max(400, 0.04 * big): keep[lab == i] = 1
    # заполнить дыры внутри вещи
    ff = keep.copy(); cv2.floodFill(ff, None, (0, 0), 2)
    holes = (ff == 0).astype(np.uint8)
    nh, hl, hs, _ = cv2.connectedComponentsWithStats(holes, 4)
    for i in range(1, nh):
        if hs[i, cv2.CC_STAT_AREA] <= max_hole: keep[hl == i] = 1
    # кромка: пиксели цвета героя на границе с героем (контур героя, просвечивающий сквозь вещь) — убрать
    nonitem_in = ((keep == 0) & inside).astype(np.uint8)
    edge = (keep > 0) & bool(t.get("edge", True)) & (cv2.dilate(nonitem_in, np.ones((5, 5), np.uint8)) > 0) & (dh < 14) & (dh < di)
    keep[edge] = 0
    if t.get("deline"):
        # тонкие тёмные линии внутри прозрачной ткани — контур героя, просвечивающий сквозь вещь: закрасить тканью
        Lm = cv2.cvtColor(G, cv2.COLOR_RGB2GRAY).astype(np.float32)
        med = cv2.medianBlur(G, 11)
        dark = (cv2.cvtColor(med, cv2.COLOR_RGB2GRAY).astype(np.float32) - Lm) > t.get("deline")
        dark &= (keep > 0)
        dark = cv2.dilate(dark.astype(np.uint8), np.ones((3, 3), np.uint8))
        G = cv2.inpaint(G, dark, 5, cv2.INPAINT_TELEA)
    if t.get("eyeholes"):
        # прорези маски: глаза героя (тёмная радужка и блики вокруг центров глаз) всегда видны целиком
        eyes = np.zeros(H.shape[:2], np.uint8)
        hv = cv2.cvtColor(H[:, :, :3], cv2.COLOR_RGB2HSV)
        for n in ("eye_l", "eye_r"):
            cx, cy = an[n][0] * w, an[n][1] * h
            ring = np.zeros_like(eyes); cv2.circle(ring, (int(cx), int(cy)), int(0.3 * U), 1, -1)
            dark = ((hv[:, :, 2] < 110) & (H[:, :, 3] > 128)).astype(np.uint8) & ring
            nn, ll, ss, _ = cv2.connectedComponentsWithStats(dark, 8)
            if nn > 1:
                k = 1 + int(np.argmax(ss[1:, cv2.CC_STAT_AREA]))
                comp = (ll == k).astype(np.uint8)
                ff3 = comp.copy(); cv2.floodFill(ff3, None, (0, 0), 2); comp[ff3 == 0] = 1
                eyes |= comp
        eyes = cv2.dilate(eyes, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))
        Ew = cv2.warpAffine(eyes * 255, T, (G.shape[1], G.shape[0]), flags=cv2.INTER_LINEAR) > 127
        keep[Ew] = 0
    glass = None
    if t.get("glass"):
        # стекло маски: внутри рамки — не перерисованные глаза героя, а лёгкий голубой отлив и блики
        hsv = cv2.cvtColor(G, cv2.COLOR_RGB2HSV)
        frame = ((keep > 0) & ((hsv[:, :, 1] > 115) | (hsv[:, :, 2] < 60))).astype(np.uint8)
        frame = cv2.morphologyEx(frame, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
        ff2 = frame.copy(); cv2.floodFill(ff2, None, (0, 0), 2)
        glass = (ff2 == 0)
        n2, l2, st2, _ = cv2.connectedComponentsWithStats(glass.astype(np.uint8), 4)
        glass = np.zeros_like(glass)
        for i in range(1, n2):
            if st2[i, cv2.CC_STAT_AREA] > 3000: glass |= (l2 == i)
        keep[glass] = 1
    alpha = cv2.GaussianBlur(keep.astype(np.float32), (3, 3), 0) * np.clip(Am * 1.2, 0, 1)
    # слой в кадре героя: обратное преобразование, холст с полями
    pad = int(0.6 * max(w, h))
    Ti = cv2.invertAffineTransform(T); Ti[:, 2] += pad
    if glass is not None:
        hsv = cv2.cvtColor(G, cv2.COLOR_RGB2HSV)
        hi = glass & (hsv[:, :, 2] > 235) & (hsv[:, :, 1] < 40)
        G = G.copy(); G[glass] = (205, 235, 255); G[hi] = (255, 255, 255)
        alpha = alpha.copy(); alpha[glass] = 0.22; alpha[hi] = 0.55
    rgba = np.dstack([G, (alpha * 255).astype(np.uint8)])
    L = cv2.warpAffine(rgba, Ti, (w + 2 * pad, h + 2 * pad), flags=cv2.INTER_LINEAR, borderValue=(0, 0, 0, 0))
    res = dict(T=T.tolist(), inliers=ninl, matches=nm, scale=float(math.hypot(T[0, 0], T[1, 0])), pad=pad)
    if debug:
        dbg = G.copy(); dbg[keep == 0] = (dbg[keep == 0] * 0.25 + 180).astype(np.uint8)
        Image.fromarray(dbg).save(f"{FIT3}/work/{iid}_{pose}_{tag}_dbg.png")
    return L, res

if __name__ == "__main__":
    L, r = extract(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "a")
    print(r)
    Image.fromarray(L).save(f"{FIT3}/work/{sys.argv[1]}_{sys.argv[2]}_layer.png")
