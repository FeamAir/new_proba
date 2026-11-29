# -*- coding: utf-8 -*-
"""Сборка наряда из картинок (этап 2 перерисовки): герой + поза + список вещей -> одна картинка.

Это образец логики для игры: программист повторяет её в Godot (Sprite2D/TextureRect на каждый слой).

Запуск из командной строки:
    python3 compose.py <герой> <поза> [вещь ...] [--girl] [--skin=<id окраса>] [--out=файл.png] [--marks]
    пример: python3 compose.py owl idle ow_mortarboard ow_halfglasses ow_book --out=/tmp/owl.png

КАК СЧИТАЕТСЯ ПОСАДКА (подробно — fit.json, поле _about):
1. Картинка героя: art_src/heroes/<герой>/<облик>_<окрас>_<поза>.png, точки — art_src/heroes/anchors.json
   (доли ширины/высоты картинки героя).
2. Единица размера U — расстояние в пикселях от макушки head до шеи neck («высота головы»).
   Она одинаково ведёт себя во всех позах и окрасах, поэтому вещи масштабируются от неё.
   Ещё в anchors.json есть eye_l, eye_r (центры глаз; ими пользуются эффекты кода) и tilt — наклон головы
   в позе (градусы по часовой относительно idle).
3. Слой вещи (fit.json -> items -> <id> -> layers[]):
   file   — имя картинки вещи (art_src/wardrobe/<герой>/<file>.png; в игре assets/wardrobe_art/<герой>/<file>.webp);
   anchor — точка героя: head, eyes, neck, back, ground;
   pivot  — точка крепления на самой картинке вещи (доли её ширины/высоты);
   offset — сдвиг от точки героя, в U (x вправо, y вниз);
   width  — ширина вещи в U (высота — по пропорции картинки);
   sy     — сжатие/растяжение по высоте (множитель к высоте по пропорции; нет поля — 1): плащ, свитер
            покороче под пропорции героя;
   rot    — поворот в градусах вокруг pivot, по часовой стрелке (как rotation_degrees в Godot);
   tilt   — доля наклона головы (anchors -> tilt), которую получает слой: 1 — шапки, очки, маски (поворачиваются
            вместе с головой, offset тоже поворачивается вокруг точки героя), 0 или нет поля — не наклоняется;
   flip   — отразить по горизонтали (pivot тоже отражается);
   z      — "behind" (позади героя) или "front" (поверх); order — порядок среди слоёв (меньше — раньше);
   gender — если указан, слой только для этого облика ("boy"/"girl");
   poses  — поправки для поз: {"happy": {"dx":0.05, "dy":-0.1, "scale":1.1, "rot":-5}} (dx, dy в U, прибавляются
            к offset; scale умножает width; rot прибавляется).
   posed  — («надетые» слои, для шарфов, плащей, масок, свитера) у вещи: items.<id>.posed = {order, poses: {<поза>:
            [{anchor, pivot, width, front, back?, fit: {"<облик>_<окрас>": [dx, dy, scale, rot]}}]}}. Вещь нарисована
            нейросетью прямо на герое boy_base в этой позе и вырезана: front — поверх героя, back — за героем (вся вещь,
            видна по бокам и снизу). Для облика/окраса — поправка fit (нет ключа — [0, 0, 1, 0]). Обычные слои такой вещи
            не рисуются (кроме keep: true); они остаются для значка карточки. Подробно — worn/README.md.
   Кроме того, fit.json -> pose_fix -> <герой> -> <поза> -> <anchor> — такая же поправка для ВСЕХ слоёв на этой
   точке героя в этой позе (например, у котика в прыжке шея ниже). Сначала pose_fix, потом poses слоя.
4. Порядок рисования: слои z="behind" (по order) -> герой -> слои z="front" (по order).
"""
import os, sys, json, math
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
HEROES_SRC = os.path.join(ROOT, "art_src", "heroes")
FIT = json.load(open(os.path.join(HERE, "fit.json"), encoding="utf-8"))
ANCH = json.load(open(os.path.join(HEROES_SRC, "anchors.json"), encoding="utf-8"))["images"]

# окрас (id вещи из meta.gd) -> часть имени файла героя (art_src/heroes/README.md)
SKIN_FILE = {
    "ow_skin_snowy": "ow_skin_snowy", "ow_skin_starry": "skin_constellation",
    "ax_skin_pearl": "skin_pearl", "ax_skin_abyss": "skin_midnight",
    "pu_skin_corgi": "skin_moon", "pu_skin_dalmatian": "skin_gold", "pu_skin_cotton": "pu_skin_cotton",
    "ki_skin_tabby": "skin_mint", "ki_skin_siamese": "skin_moon",
}

_cache = {}


def _img(path):
    if path not in _cache:
        _cache[path] = Image.open(path).convert("RGBA")
    return _cache[path]


def item_path(hero, file, game=False):
    if game:
        return os.path.join(ROOT, "assets", "wardrobe_art", hero, file + ".webp")
    return os.path.join(HERE, hero, file + ".png")


def hero_key(hero, pose, gender="boy", skin=None):
    return f"{hero}/{gender}_{SKIN_FILE.get(skin, 'base') if skin else 'base'}_{pose}"


def posed_layers(iid, it, pose, gender="boy", skin=None):
    """«Надетые» слои вещи для позы (fit.json -> items.<id>.posed): перед (поверх героя) и зад (за героем).
    Нарисованы на героя boy_base этой позы; для других обликов и окрасов — поправка fit["<облик>_<окрас>"] =
    [dx, dy, scale, rot]: сдвиг в U от точки героя, множитель ширины, поворот (град. по часовой)."""
    P = it["posed"]
    # своя генерация для облика (ключ "<поза>@girl"), иначе — нарисованная на мальчике, иначе — idle
    entries = P["poses"].get(f"{pose}@{gender}") or P["poses"].get(pose) or P["poses"].get("idle", [])
    sk = SKIN_FILE.get(skin, "base") if skin else "base"
    out = []
    for e in entries:
        dx, dy, sc, rot = e.get("fit", {}).get(f"{gender}_{sk}", [0.0, 0.0, 1.0, 0.0])
        base = {"anchor": e["anchor"], "pivot": e["pivot"], "offset": [dx, dy], "width": e["width"] * sc, "rot": rot,
                "order": P.get("order", 0), "posed": True, "item": iid}
        if e.get("back"):
            out.append(dict(base, file=e["back"], z="behind"))
        out.append(dict(base, file=e["front"], z="front"))
    return out


def layers_for(hero, items, gender="boy", pose=None, skin=None):
    """Все слои надетых вещей (с учётом облика), уже отсортированные: behind..., front...
    У вещи с posed (и известной позой) обычные слои заменяются «надетыми», кроме слоёв с keep: true."""
    out = []
    for iid in items:
        it = FIT["items"].get(iid)
        if not it:
            continue
        posed = bool(it.get("posed")) and pose is not None
        for L in it["layers"]:
            if L.get("gender") and L["gender"] != gender:
                continue
            if posed and not L.get("keep"):
                continue
            out.append(dict(L, item=iid))
        if posed:
            out.extend(posed_layers(iid, it, pose, gender, skin))
    out.sort(key=lambda L: (0 if L.get("z") == "behind" else 1, L.get("order", 0)))
    return out


def unit(anchors, W, H):
    """U в px: расстояние от макушки (head) до шеи (neck) — «высота головы»."""
    return math.hypot((anchors["neck"][0] - anchors["head"][0]) * W, (anchors["neck"][1] - anchors["head"][1]) * H)


def place(L, anchors, W, H, pose, hero=""):
    """Где и каким размером рисовать слой: (центр-pivot в px героя, ширина px, поворот, U)."""
    U = unit(anchors, W, H)
    ax, ay = anchors[L["anchor"]]
    ox, oy = L.get("offset", [0, 0])
    w = L["width"]
    rot = L.get("rot", 0.0)
    # общая поправка позы героя для всех вещей на этой точке (fit.json -> pose_fix), потом — поправка слоя
    fixes = () if L.get("posed") else (FIT.get("pose_fix", {}).get(hero, {}).get(pose, {}).get(L["anchor"], {}), L.get("poses", {}).get(pose, {}))
    for p in fixes:
        ox += p.get("dx", 0.0)
        oy += p.get("dy", 0.0)
        w *= p.get("scale", 1.0)
        rot += p.get("rot", 0.0)
    # наклон головы (anchors -> tilt, градусы по часовой) — слой с полем tilt поворачивается вместе с головой:
    # сдвиг offset поворачивается вокруг точки героя, к rot прибавляется tilt * L.tilt
    t = anchors.get("tilt", 0.0) * L.get("tilt", 0.0)
    if t:
        c, s_ = math.cos(math.radians(t)), math.sin(math.radians(t))
        ox, oy = ox * c - oy * s_, ox * s_ + oy * c
        rot += t
    return (ax * W + ox * U, ay * H + oy * U), w * U, rot, U


def draw_layer(canvas, L, hero, at, width_px, rot, game=False):
    src = _img(item_path(hero, L["file"], game))
    k = width_px / src.width
    im = src.resize((max(1, round(src.width * k)), max(1, round(src.height * k * L.get("sy", 1.0)))), Image.LANCZOS)
    px, py = L.get("pivot", [0.5, 0.5])
    if L.get("flip"):
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
        px = 1.0 - px
    if L.get("alpha", 1.0) < 1.0:
        a = im.getchannel("A").point(lambda v: int(v * L["alpha"]))
        im.putalpha(a)
    pvx, pvy = px * im.width, py * im.height
    # квадрат с pivot в центре -> поворот вокруг центра
    r = int(max(((x - pvx) ** 2 + (y - pvy) ** 2) ** 0.5 for x in (0, im.width) for y in (0, im.height))) + 2
    sq = Image.new("RGBA", (2 * r, 2 * r), (0, 0, 0, 0))
    sq.alpha_composite(im, (int(round(r - pvx)), int(round(r - pvy))))
    if rot:
        sq = sq.rotate(-rot, resample=Image.BICUBIC)
    canvas.alpha_composite(sq, (int(round(at[0] - r)), int(round(at[1] - r))))


def compose(hero, pose="idle", items=(), gender="boy", skin=None, marks=False, margin=0.55, game=False):
    """Вернёт картинку RGBA: герой в наряде, поля вокруг — прозрачные (обрезаны по содержимому)."""
    key = hero_key(hero, pose, gender, skin)
    himg = _img(os.path.join(HEROES_SRC, key + ".png"))
    W, H = himg.size
    anchors = ANCH[key]
    mx, my = int(W * margin), int(H * margin)
    canvas = Image.new("RGBA", (W + 2 * mx, H + 2 * my), (0, 0, 0, 0))
    Ls = layers_for(hero, items, gender, pose, skin)
    for L in [L for L in Ls if L.get("z") == "behind"]:
        (x, y), wp, rot, U = place(L, anchors, W, H, pose, hero)
        draw_layer(canvas, L, hero, (x + mx, y + my), wp, rot, game)
    canvas.alpha_composite(himg, (mx, my))
    for L in [L for L in Ls if L.get("z") != "behind"]:
        (x, y), wp, rot, U = place(L, anchors, W, H, pose, hero)
        draw_layer(canvas, L, hero, (x + mx, y + my), wp, rot, game)
    if marks:
        d = ImageDraw.Draw(canvas)
        for n, c in (("head", "red"), ("eyes", "cyan"), ("neck", "yellow"), ("back", "lime"), ("ground", "magenta")):
            x, y = anchors[n][0] * W + mx, anchors[n][1] * H + my
            d.ellipse((x - 6, y - 6, x + 6, y + 6), outline=c, width=3)
    bb = canvas.getbbox()
    return canvas.crop(bb) if bb else canvas


if __name__ == "__main__":
    a = sys.argv[1:]
    opts = {x.split("=")[0]: (x.split("=", 1)[1] if "=" in x else True) for x in a if x.startswith("--")}
    pos = [x for x in a if not x.startswith("--")]
    hero, pose, items = pos[0], pos[1], pos[2:]
    skin = opts.get("--skin")
    im = compose(hero, pose, items, "girl" if opts.get("--girl") else "boy", skin, bool(opts.get("--marks")))
    out = opts.get("--out", f"/tmp/{hero}_{pose}.png")
    im.save(out)
    print(out, im.size)
