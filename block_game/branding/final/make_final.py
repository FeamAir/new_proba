"""OWLIGHT Games: чистовые картинки логотипа из выбранного черновика fal/drafts4/b_glow_1.png.

Запуск (из block_game/): python3 branding/final/make_final.py
Делает:
  branding/final/owlight_symbol_1024.png          — знак, глаза светятся (мастер)
  branding/final/owlight_symbol_eyes_off_1024.png — тот же знак, глаза погашены (для заставки)
  branding/final/owlight_symbol_512.png           — для страницы разработчика в Google Play (в игре не используется)
  branding/final/owlight_wordmark.png             — надпись OWLIGHT / GAMES золотом (шрифт Cinzel, SIL OFL)
  assets/intro/owl_on.webp, owl_off.webp, wordmark.webp — для заставки в игре (импорт в WebP с потерями)
  assets/splash.png — картинка загрузки движка (boot splash): знак с горящими глазами и надпись —
                      ровно там же и того же размера, что первый кадр заставки (scripts/studio_intro.gd)
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))  # block_game/
SRC = os.path.join(ROOT, "branding/fal/drafts4/b_glow_1.png")
FONT = os.path.join(HERE, "fonts/Cinzel[wght].ttf")
BG = (3, 3, 3)  # чёрный фон исходника (среднее по углам: 3.0, 2.98, 2.96)

# Разметка заставки (720x1280) — те же числа в scripts/studio_intro.gd
MEDAL_TEX = 600      # сторона картинки знака в игре = её размер на экране (точек при ширине 720)
MEDAL_CY = 550       # центр знака по высоте в кадре 1280 (от центра экрана: -90)
WORD_W = 480         # ширина надписи OWLIGHT / GAMES на экране
WORD_GAP = 30        # от низа знака до верха надписи

# Геометрия кольца в исходнике 1024: центр ~ (511.5, 511.5), внешний край ~ 508 (обрезан краем картинки)
CX = CY = 511.5
R_OUT = 507.0
R_MASTER = 460.0     # радиус внешнего края кольца в мастере 1024 (поля ~52 точки)


def radial(shape, cx, cy):
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32)
    return np.sqrt((xx + 0.5 - cx) ** 2 + (yy + 0.5 - cy) ** 2), xx, yy


def clean(a):
    """Всё за внешним краем кольца — ровно фон, край кольца сглажен."""
    r, _, _ = radial(a.shape, CX, CY)
    m = np.clip(R_OUT + 0.5 - r, 0.0, 1.0)[..., None]
    return a * m + np.array(BG, np.float32) * (1.0 - m)


def eyes_off(a):
    """Гасим свет глаз: светящийся ободок и зрачок — тёмное стекло в бронзе, ореол на фоне справа убираем."""
    out = a.copy()
    lum = a @ np.array([0.299, 0.587, 0.114], np.float32)
    for ex, ey, rx, ry in ((440.0, 419.0, 54.0, 54.0), (650.0, 417.0, 46.0, 52.0)):
        yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]].astype(np.float32)
        d = np.sqrt(((xx - ex) / rx) ** 2 + ((yy - ey) / ry) ** 2)
        w = np.clip((1.12 - d) / 0.22, 0.0, 1.0)  # 1 внутри глаза, мягкий край
        # чем ярче точка (свет), тем сильнее гасим; блик на зрачке оставляем чуть-чуть
        k = np.clip((lum - 70.0) / 150.0, 0.0, 1.0)
        dark = a * (0.16 + 0.30 * (1.0 - k))[..., None]
        dark = dark * np.array([1.0, 0.86, 0.66], np.float32)  # тёплое тёмное стекло
        out = out * (1.0 - w[..., None]) + dark * w[..., None]
    # тёплый ореол вокруг правого глаза на чёрном фоне (и слабый — вокруг левого)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]].astype(np.float32)
    for ex, ey, rr in ((650.0, 417.0, 175.0), (440.0, 419.0, 150.0)):
        d = np.sqrt((xx - ex) ** 2 + (yy - ey) ** 2) / rr
        w = np.clip(1.0 - d, 0.0, 1.0) ** 0.7
        warm = (out[..., 0] - out[..., 2])  # свет тёплый: красного больше синего
        lo = np.clip((110.0 - lum) / 50.0, 0.0, 1.0)  # только тёмные точки (фон, тень), не металл
        f = 1.0 - 0.92 * w * lo * np.clip(warm / 14.0, 0.0, 1.0)
        out = np.array(BG, np.float32) + (out - np.array(BG, np.float32)) * f[..., None]
    return out


def to_master(a):
    """Кладём знак на поле 1024 так, чтобы внешний край кольца был на радиусе R_MASTER."""
    s = R_MASTER / R_OUT
    n = int(round(1024 * s))
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((n, n), Image.LANCZOS)
    canvas = Image.new("RGB", (1024, 1024), BG)
    o = (1024 - n) // 2
    canvas.paste(im, (o, o))
    return canvas


def gold_text(text, size, track, weight):
    f = ImageFont.truetype(FONT, size)
    f.set_variation_by_axes([weight])
    asc, desc = f.getmetrics()
    w = int(sum(f.getlength(ch) for ch in text) + track * (len(text) - 1)) + 8
    h = asc + desc + 8
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    x = 4
    for ch in text:
        d.text((x, 4), ch, font=f, fill=255)
        x += f.getlength(ch) + track
    bb = mask.getbbox()
    return mask.crop((bb[0] - 2, bb[1] - 2, bb[2] + 2, bb[3] + 2))


def wordmark():
    big = gold_text("OWLIGHT", 88, 10, 700)
    small = gold_text("GAMES", 34, 22, 600)
    gap = 16
    W = max(big.width, small.width) + 24
    H = big.height + gap + small.height + 24
    mask = Image.new("L", (W, H), 0)
    mask.paste(big, ((W - big.width) // 2, 10))
    mask.paste(small, ((W - small.width) // 2, 10 + big.height + gap))
    m = np.asarray(mask, np.float32) / 255.0
    # золото: сверху светлее, к низу каждой строки — темнее (как на кольце), лёгкая тень
    yy = np.mgrid[0:H, 0:W][0].astype(np.float32)
    def grad(y0, y1):
        t = np.clip((yy - y0) / max(1.0, y1 - y0), 0, 1)
        top = np.array([250, 222, 150], np.float32)
        mid = np.array([214, 166, 74], np.float32)
        bot = np.array([150, 102, 40], np.float32)
        c = np.where((t < 0.5)[..., None], top + (mid - top) * (t * 2)[..., None], mid + (bot - mid) * ((t - 0.5) * 2)[..., None])
        return c
    b0 = 10; b1 = 10 + big.height
    s0 = b1 + gap; s1 = s0 + small.height
    col = np.where((yy < (b1 + s0) / 2)[..., None], grad(b0, b1), grad(s0, s1))
    shadow = np.asarray(mask.filter(ImageFilter.GaussianBlur(3)), np.float32) / 255.0
    shadow = np.roll(shadow, 3, axis=0)
    a = np.clip(m + shadow * 0.55 * (1 - m), 0, 1)
    rgb = (col * m[..., None]) / np.maximum(a, 1e-4)[..., None]  # тень — чёрная
    out = np.dstack([np.clip(rgb, 0, 255), a * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def main():
    a = np.asarray(Image.open(SRC).convert("RGB"), np.float32)
    on = clean(a)
    off = clean(eyes_off(a))
    m_on = to_master(on)
    m_off = to_master(off)
    m_on.save(os.path.join(HERE, "owlight_symbol_1024.png"), optimize=True)
    m_off.save(os.path.join(HERE, "owlight_symbol_eyes_off_1024.png"), optimize=True)
    m_on.resize((512, 512), Image.LANCZOS).save(os.path.join(HERE, "owlight_symbol_512.png"), optimize=True)
    wm = wordmark()
    wm.save(os.path.join(HERE, "owlight_wordmark.png"), optimize=True)

    intro = os.path.join(ROOT, "assets/intro")
    os.makedirs(intro, exist_ok=True)
    # исходники для игры — WebP высокого качества (в репозитории маленькие); Godot сам сожмёт их в WebP с потерями
    m_on.resize((MEDAL_TEX, MEDAL_TEX), Image.LANCZOS).save(os.path.join(intro, "owl_on.webp"), quality=94, method=6)
    m_off.resize((MEDAL_TEX, MEDAL_TEX), Image.LANCZOS).save(os.path.join(intro, "owl_off.webp"), quality=94, method=6)
    wm.save(os.path.join(intro, "wordmark.webp"), quality=94, method=6)

    # картинка загрузки движка: 720x1280 = первый кадр заставки (scripts/studio_intro.gd): знак с горящими
    # глазами в полную яркость на своём месте и надпись под ним. Движок читает сам PNG — палитра (меньше файл).
    boot = Image.new("RGB", (720, 1280), BG)
    boot.paste(m_on.resize((MEDAL_TEX, MEDAL_TEX), Image.LANCZOS), ((720 - MEDAL_TEX) // 2, MEDAL_CY - MEDAL_TEX // 2))
    wh = int(round(WORD_W * wm.height / wm.width))
    wsm = wm.resize((WORD_W, wh), Image.LANCZOS)
    boot.paste(wsm, ((720 - WORD_W) // 2, MEDAL_CY + MEDAL_TEX // 2 + WORD_GAP), wsm)
    boot = boot.quantize(colors=128, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG)
    boot.save(os.path.join(ROOT, "assets/splash.png"), optimize=True)
    for p in ["owlight_symbol_1024.png", "owlight_symbol_eyes_off_1024.png", "owlight_symbol_512.png", "owlight_wordmark.png"]:
        print(p, os.path.getsize(os.path.join(HERE, p)))
    for p in ["assets/intro/owl_on.webp", "assets/intro/owl_off.webp", "assets/intro/wordmark.webp", "assets/splash.png"]:
        print(p, os.path.getsize(os.path.join(ROOT, p)))


if __name__ == "__main__":
    main()
