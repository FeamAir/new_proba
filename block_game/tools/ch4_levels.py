#!/usr/bin/env python3
"""Cascado 0.26: генератор таблицы Главы 4 «Звёздный свод» (scripts/levels_ch4.gd, уровни 301–400).

Как tools/ch3_levels.py: замысел (SPEC ниже) — 10 залов по 10 уровней: цель, препятствия, приёмы раскладки.
Базовая раскладка растёт с номером зала; «настройка» (tools/ch4_tune.json: seed, par, правки полей и ступень
сложности "d" — step() ниже) подобрана роботом tools/level_bot.gd. Новые препятствия главы — лунный камень (moon,
moon_every) и метеорит (meteor, met_every), правила — scripts/obstacles4.gd, описание — docs/chapter4_0_26.md.
Запуск:  python3 block_game/tools/ch4_levels.py [tune.json]
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "scripts", "levels_ch4.gd")
TUNE = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "ch4_tune.json")
FIRST = 300  # уровень = FIRST + i, i = 1..100

# Залы: (тема для HALL_THEMES, комментарий)
HALLS = [
    ("moon", "Лунный грот — луны: полная разбивается, тёмная держится"),
    ("moon", "Приливная пещера — фазы чаще, островки и колодцы"),
    ("meteor", "Звездопадный зал — метеорит притягивает камни, разбей его"),
    ("meteor", "Метеоритное поле — метеориты чаще, с цепями и льдом"),
    ("moon", "Сумеречный сад — луны вместе с цепями, льдом, лозой и углями"),
    ("meteor", "Кометный путь — метеориты вместе с лозой, светлячками и гейзерами"),
    ("sky", "Обсерватория — луны и метеориты вместе"),
    ("sky", "Млечный мост — луны и метеориты, островки и колодцы"),
    ("mix", "Звёздная туманность — всё вместе"),
    ("mix", "Звёздный престол — всё вместе, финал главы"),
]

Mo = lambda n, k=3: {"moon": n, "moon_every": k}          # луны
Me = lambda n, k=4: {"meteor": n, "met_every": k}         # метеориты
E = lambda n, k=4: {"ember": n, "ember_every": k}         # угли (Глава 3)
G = lambda n, k=4: {"geyser": n, "gey_every": k}          # гейзеры (Глава 3)


def M(*ds, **kw):
    out = {}
    for d in ds:
        out.update(d)
    out.update(kw)
    return out


# kind: i — вступление зала (отдых, одно новое препятствие), o — первый уровень зала после финала (отдых с
# препятствиями зала), r — отдых, n — обычный, f — финал зала (бой со стражем: раскладка отсюда, цель — страж)
# (kind, goal, поля)
SPEC = [
    # Зал 31 (301–310): луны
    ("i", "crystals", Mo(1, 4)),
    ("n", "moons", Mo(3, 4)),
    ("n", "crystals", M(Mo(2), rise=9)),
    ("n", "pet", Mo(2)),
    ("r", "crystals", M(Mo(1, 4), bomb=1)),
    ("n", "moons", M(Mo(4), chest=1)),
    ("n", "chest", Mo(2)),
    ("n", "crystals", M(Mo(3), hang=2, rise=10)),
    ("n", "moons", M(Mo(4), bomb=1)),
    ("f", "crystals", Mo(3)),
    # Зал 32 (311–320): фазы чаще + островки, колодцы
    ("o", "crystals", M(Mo(2), isl=1)),
    ("n", "moons", Mo(4, 2)),
    ("n", "pet", M(Mo(2), isl=1)),
    ("n", "crystals", M(Mo(3, 2), well=3)),
    ("r", "crystals", M(Mo(2, 4), isl=2, ic=1)),
    ("n", "moons", M(Mo(5), bomb=1)),
    ("n", "chest", Mo(3, 2)),
    ("n", "crystals", M(Mo(3, 2), chest=1, rise=10)),
    ("n", "moons", M(Mo(5, 2), isl=1)),
    ("f", "crystals", M(Mo(4, 2), well=3)),
    # Зал 33 (321–330): метеориты
    ("i", "crystals", Me(1, 5)),
    ("n", "crystals", M(Me(1), chest=1)),
    ("n", "chest", Me(1)),
    ("n", "crystals", M(Me(2, 5), bomb=1)),
    ("r", "crystals", M(Me(1, 5), isl=1)),
    ("n", "fireflies", M(Me(1), ff=3, ff_every=4)),
    ("n", "crystals", M(Me(2), hang=2, rise=10)),
    ("n", "chest", Me(2)),
    ("n", "moons", M(Mo(4), Me(1, 5))),
    ("f", "crystals", M(Me(2), bomb=1)),
    # Зал 34 (331–340): метеориты чаще + цепи, лёд
    ("o", "crystals", M(Me(1), chain=2)),
    ("n", "chest", M(Me(2), ice=2)),
    ("n", "crystals", M(Me(2, 3), chain=2, rise=9)),
    ("n", "fireflies", M(Me(1), ff=4, ff_every=4)),
    ("r", "crystals", M(Me(1, 5), ice_gem=1)),
    ("n", "crystals", M(Me(3), bomb=1)),
    ("n", "moons", M(Mo(4), Me(1, 5))),
    ("n", "chest", M(Me(2, 3), chain_s=2)),
    ("n", "crystals", M(Me(2, 3), ice_gem=2, rise=10)),
    ("f", "crystals", M(Me(3, 3), chain=2)),
    # Зал 35 (341–350): луны + цепи, лёд, лоза, угли
    ("o", "crystals", M(Mo(2), chain=2)),
    ("n", "moons", M(Mo(4), ice=2)),
    ("n", "crystals", M(Mo(2), chain=3, rise=9)),
    ("n", "pet", M(Mo(2), chain_s=2)),
    ("r", "crystals", M(Mo(1, 4), ice_gem=1)),
    ("n", "moons", M(Mo(5), vine=1, vine_every=4)),
    ("n", "embers", M(E(4, 3), Mo(2))),
    ("n", "chest", M(Mo(3), chain_s=2)),
    ("n", "crystals", M(Mo(3), ice_gem=3, rise=10)),
    ("f", "crystals", M(Mo(3), chain=3, ice_gem=2)),
    # Зал 36 (351–360): метеориты + лоза, светлячки, гейзеры
    ("o", "crystals", M(Me(1), vine=1, vine_every=4)),
    ("n", "fireflies", M(Me(1), ff=4, ff_every=3)),
    ("n", "crystals", M(Me(2), vine=2, vine_every=3, rise=10)),
    ("n", "chest", M(Me(2, 3), ff=2, ff_every=4)),
    ("r", "crystals", M(Me(1, 5), isl=2, ic=1)),
    ("n", "moons", M(Mo(4), Me(1))),
    ("n", "crystals", M(Me(2, 3), G(1), isl=1, rise=9)),
    ("n", "fireflies", M(Me(2), ff=5, ff_every=3)),
    ("n", "crystals", M(Me(2), G(1), vine=2, vine_every=3)),
    ("f", "crystals", M(Me(2, 3), vine=2, vine_every=3, ice_gem=2)),
    # Зал 37 (361–370): луны и метеориты вместе
    ("o", "crystals", M(Mo(2), Me(1, 5))),
    ("n", "moons", M(Mo(4), Me(1))),
    ("n", "crystals", M(Mo(3), Me(2), rise=10)),
    ("n", "pet", Mo(3, 2)),
    ("r", "crystals", M(Mo(1, 4), Me(1, 5))),
    ("n", "chest", M(Mo(2), Me(2))),
    ("n", "crystals", M(Mo(3), Me(1, 3), bomb=1)),
    ("n", "moons", M(Mo(5), Me(2))),
    ("n", "fireflies", M(Mo(2), ff=4, ff_every=3)),
    ("f", "crystals", M(Mo(3), Me(2, 3))),
    # Зал 38 (371–380): луны и метеориты + островки, колодцы
    ("o", "crystals", M(Mo(2), Me(1), isl=1)),
    ("n", "moons", M(Mo(5), Me(2))),
    ("n", "crystals", M(Mo(3), Me(2, 3), well=3, rise=10)),
    ("n", "chest", M(Mo(3), Me(1, 3))),
    ("r", "crystals", M(Mo(2), bomb=1)),
    ("n", "pet", M(Mo(3, 2), isl=1)),
    ("n", "crystals", M(Mo(3), Me(2, 3), hang=2, rise=9)),
    ("n", "moons", M(Mo(6), Me(1))),
    ("n", "chest", M(Mo(2), Me(2, 3))),
    ("f", "crystals", M(Mo(4), Me(2, 3), bomb=1)),
    # Зал 39 (381–390): всё вместе
    ("o", "crystals", M(Mo(2), chain=2, ice_gem=1)),
    ("n", "moons", M(Mo(4), Me(1), vine=1, vine_every=4)),
    ("n", "crystals", M(Me(2, 3), chain=3, ice_gem=2, rise=10)),
    ("n", "fireflies", M(Mo(2), ff=4, ff_every=3, ice=2)),
    ("r", "crystals", M(Mo(1, 4), Me(1, 5), chain=1)),
    ("n", "pet", M(Mo(2), chain_s=2, vine=1, vine_every=4)),
    ("n", "embers", M(E(4, 3), Mo(2), Me(1))),
    ("n", "chest", M(Me(2, 3), ice=3, ff=2, ff_every=3)),
    ("n", "moons", M(Mo(5), Me(2), chain_s=2)),
    ("f", "crystals", M(Mo(3), Me(2, 3), chain=3, vine=1, vine_every=3)),
    # Зал 40 (391–400): финал главы
    ("o", "moons", M(Mo(4, 4), Me(1, 5), ice=2)),
    ("n", "crystals", M(Mo(3), Me(2, 3), chain=3, rise=10)),
    ("n", "pet", M(Mo(3), vine=2, vine_every=3)),
    ("n", "fireflies", M(Me(2), ff=5, ff_every=3)),
    ("r", "crystals", M(Mo(2), chain=1, ice_gem=1)),
    ("n", "crystals", M(Mo(3), Me(2, 3), ice_gem=3, well=3, rise=9)),
    ("n", "moons", M(Mo(6), Me(2, 3), chain_s=2)),
    ("n", "chest", M(Mo(3), Me(2, 3), G(1), vine=1, vine_every=3)),
    ("n", "crystals", M(Mo(4), Me(2, 3), E(2, 3), chain=3, ff=2, ff_every=3)),
    ("f", "crystals", M(Mo(4), Me(3, 3), chain=3, ice_gem=2, vine=1, vine_every=3)),
]
assert len(SPEC) == 100


def base(i, kind):
    """Базовая раскладка уровня 300+i (i = 1..100) по номеру зала s и виду уровня. Глава 4 начинает на уровне
    середины Главы 3 (у неё свои новые препятствия) и растёт медленно."""
    s = (i - 1) // 10
    if kind == "i":
        return {"rows": 3, "h2": 0.8, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "rest": True}
    if kind in ("r", "o"):
        return {"rows": 3, "h2": round(0.86 + 0.012 * s, 2), "c": 6, "deep": 2, "hang": 1, "h3": 1.1, "rest": True}
    if kind == "f":
        return {"rows": 4, "h2": 1.0, "c": 8, "deep": min(7, 5 + s // 3), "hang": 1, "h3": 2.0}
    return {"rows": 4, "h2": round(min(1.0, 0.93 + 0.01 * s), 2), "c": min(8, 7 + s // 4), "deep": min(7, 4 + s // 3),
            "hang": 1, "h3": round(min(2.0, 1.6 + 0.05 * s), 2)}


ORDER = ["rows", "h2", "c", "deep", "hang", "h3", "well", "isl", "ic", "bomb", "chest", "boost", "goal",
         "chain", "chain_s", "ice", "ice_gem", "vine", "vine_every", "ff", "ff_every", "ff_need",
         "ember", "ember_every", "geyser", "gey_every", "moon", "moon_every", "meteor", "met_every",
         "side", "door", "perch", "moves", "rise", "par", "seed", "rest"]


def _bump(p, k):
    """Ещё k «главных» препятствий (k < 0 — меньше): луны, метеориты, потом препятствия прежних глав."""
    if p.get("moon", 0) > 0:
        p["moon"] = max(p["moon"], min(7, p["moon"] + k)) if k > 0 else max(1, p["moon"] + k)
        return
    if p.get("meteor", 0) > 0:
        p["meteor"] = max(1, min(3, p["meteor"] + k))
        if k > 0 and p.get("met_every", 4) > 3:
            p["met_every"] = p.get("met_every", 4) - 1
        elif k < 0:
            p["met_every"] = p.get("met_every", 4) + 1
        return
    if p.get("ember", 0) > 0:
        p["ember"] = max(1, min(7, p["ember"] + k))
        return
    for f in ("chain", "ice_gem"):
        if p.get(f, 0) > 0:
            other = p.get("ice_gem" if f == "chain" else "chain", 0)
            p[f] = max(1, min(p["c"] - other, p[f] + k))
            return


def step(p, d):
    """Ступень сложности d (поле настройки "d"): > 0 — труднее, < 0 — легче. Подбирается роботом."""
    if d >= 1:
        p["h3"] = round(min(2.0, p["h3"] + 0.3), 2)
        p["deep"] = min(7, p["deep"] + 1)
    if d >= 2:
        if p.get("isl", 0) == 0 and p["rows"] < 5:
            p["rows"] += 1
        else:
            p["deep"] = min(7, p["deep"] + 1)
    if d >= 3:
        p["c"] = 8
        p["h2"] = 1.0
        p["deep"] = min(7, p["deep"] + 1)
    if d >= 4:
        _bump(p, 1)
    if d >= 5:
        if p.get("well", 0) == 0 and p.get("isl", 0) == 0:
            p["well"] = 3
        p["h3"] = 2.0
        p["deep"] = 7
    if d >= 6:
        _bump(p, 1)
        p["bomb"] = max(0, p.get("bomb", 0) - 1)
    if d >= 7:
        p["hang"] = 0 if p["hang"] == 1 else p["hang"]
    if d >= 8:
        _bump(p, 2)
        if p.get("rows", 4) < 5 and p.get("isl", 0) == 0:
            p["rows"] = 5
    if d >= 9:
        _bump(p, 2)
        p.pop("bomb", None)
    if d <= -1:
        p["h3"] = round(max(0.0, p["h3"] - 0.4), 2)
        p["deep"] = max(0, p["deep"] - 1)
    if d <= -2:
        p["rows"] = max(3, p["rows"] - 1)
    if d <= -3:
        _bump(p, -1)
        p["bomb"] = p.get("bomb", 0) + 1
    if d <= -4:
        p["h2"] = round(max(0.3, p["h2"] - 0.3), 2)
        p["h3"] = 0.0
    if d <= -5:
        p["c"] = max(4, p["c"] - 2)
        p["hang"] = max(1, p["hang"])
    if p.get("ic", 0) > 0 and p.get("isl", 0) == 0:
        p.pop("ic")
    p["deep"] = min(p["deep"], p["c"])
    if p.get("bomb", 0) == 0:
        p.pop("bomb", None)


def build(tune):
    out = []
    for i, (kind, goal, extra) in enumerate(SPEC, start=1):
        p = base(i, kind)
        if goal != "crystals":
            p["goal"] = goal
        p.update(extra)
        t = dict(tune.get(str(FIRST + i), {}))
        step(p, int(t.pop("d", 0)))
        if i in (1, 21):
            # первые встречи с луной и метеоритом — низкое поле при любой ступени
            p["rows"] = min(p["rows"], 3)
        for k, v in t.items():
            if v is None:
                p.pop(k, None)
            else:
                p[k] = v
        if p.get("goal") == "pet":
            p.setdefault("moves", 60)
        p.setdefault("seed", (FIRST + i) * 7919 + 13)
        p.setdefault("par", 14)
        out.append((kind, p))
    return out


def lit(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, float):
        return repr(round(v, 3))
    return str(v)


def emit(levels):
    lines = []
    for idx, (kind, p) in enumerate(levels):
        n = FIRST + 1 + idx
        if idx % 10 == 0:
            lines.append("\t# --- Зал %d (%d–%d): %s ---" % (31 + idx // 10, n, n + 9, HALLS[idx // 10][1]))
        tag = {"i": "вступление (отдых)", "o": "отдых после финала", "r": "отдых", "f": "финал зала — страж", "n": ""}[kind]
        keys = ORDER + [k for k in p if k not in ORDER]
        body = ", ".join('"%s": %s' % (k, lit(p[k])) for k in keys if k in p)
        lines.append("\t{%s},  # %d%s" % (body, n, (" — " + tag) if tag else ""))
    return lines


HEADER = '''extends RefCounted
## Cascado 0.26: таблица уровней Главы 4 «Звёздный свод» — уровни 301–400 (10 залов по 10). Формат строк — как в
## scripts/levels.gd (поля раскладки + поля препятствий scripts/obstacles.gd, obstacles3.gd и obstacles4.gd — луны moon /
## moon_every и метеориты meteor / met_every). levels.gd params(n) для n = 301..400 берёт строку отсюда: LevelsCh4.def(n - 300).
## Файл собран генератором tools/ch4_levels.py (замысел SPEC + настройка tools/ch4_tune.json) — правьте там.
## Описание главы, правила препятствий и итоги подбора — docs/chapter4_0_26.md.
##
## Дуга главы: залы 31–32 — луны (и цель «Разбей все луны»), 33–34 — метеориты, 35 — луны с препятствиями Глав 2–3,
## 36 — метеориты с лозой, светлячками и гейзерами, 37–38 — луны и метеориты вместе, 39–40 — всё вместе. Первый уровень
## зала с новым препятствием — лёгкий (отдых), препятствие одно, подсказка над полем — о нём; 5-й уровень зала — отдых;
## 10-й — бой со «Звёздным скатом» (scripts/guardian.gd: цель заменяется, раскладка — эта строка).
## Цели чередуются: кристаллы, луны, кротёнок к норке, тайник, светлячки, угли (+ бонусный тайник chest: 1).
## «Растущий камень» (rise) — на 16 уровнях с целью «кристаллы» (не отдых, не страж, не два подряд).
## Зёрна и ступени сложности подобраны роботом tools/level_bot.gd («средний человек» --tuck=1 --err=0.05 --pace=3).
## par — по «хорошей игре» (--tuck=1) и «человеку» вместе, как в levels.gd: фигур, которых хватило в 40%% побед.

## Уровней в главе
const COUNT := 100
## Главное препятствие каждого зала (для интерфейса глав и тестов): moon, meteor, sky (оба), mix (всё)
const HALL_THEMES := %s

const LEVELS := [
'''

FOOTER = ''']


## Строка уровня i главы (1..COUNT) — копия, её можно менять.
static func def(i: int) -> Dictionary:
	return LEVELS[clampi(i, 1, COUNT) - 1].duplicate(true)


## Полные параметры уровня i главы (со скоростью) — то же, что Levels.params(300 + i).
static func params(i: int) -> Dictionary:
	return load("res://scripts/levels.gd").params(300 + clampi(i, 1, COUNT))
'''


def main():
    tune = json.load(open(TUNE)) if os.path.exists(TUNE) else {}
    levels = build(tune)
    themes = "[" + ", ".join('"%s"' % h[0] for h in HALLS) + "]"
    text = HEADER % themes + "\n".join(emit(levels)) + "\n" + FOOTER
    open(OUT, "w").write(text)
    print("written", OUT, len(levels))


if __name__ == "__main__":
    main()
