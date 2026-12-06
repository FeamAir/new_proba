#!/usr/bin/env python3
"""Cascado 0.25: генератор таблицы Главы 3 «Огненные недра» (scripts/levels_ch3.gd, уровни 201–300).

Как tools/ch2_levels.py: замысел (SPEC ниже) — 10 залов по 10 уровней: цель, препятствия, приёмы раскладки.
Базовая раскладка растёт с номером зала; «настройка» (tools/ch3_tune.json: seed, par, правки полей и ступень
сложности "d" — step() ниже) подобрана роботом tools/level_bot.gd. Новые препятствия главы — угли (ember,
ember_every) и гейзеры (geyser, gey_every), правила — scripts/obstacles3.gd, описание — docs/chapter3_0_25.md.
Запуск:  python3 block_game/tools/ch3_levels.py [tune.json]
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "scripts", "levels_ch3.gd")
TUNE = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "ch3_tune.json")
FIRST = 200  # уровень = FIRST + i, i = 1..100

# Залы: (тема для HALL_THEMES, комментарий)
HALLS = [
    ("ember", "Тлеющий зал — угли: огонь перекидывается на камень, линия тушит"),
    ("ember", "Угольная штольня — угли быстрее, островки и колодцы"),
    ("geyser", "Паровые ключи — гейзер толкает камень вверх, засыпь его"),
    ("geyser", "Долина гейзеров — гейзеры чаще, с цепями и льдом"),
    ("ember", "Пепельный грот — угли вместе с цепями, льдом и лозой"),
    ("geyser", "Лавовый мост — гейзеры вместе с лозой и светлячками"),
    ("fire", "Обсидиановая галерея — угли и гейзеры вместе"),
    ("fire", "Искристый перевал — угли и гейзеры, островки и колодцы"),
    ("mix", "Кипящий котёл — всё вместе"),
    ("mix", "Сердце вулкана — всё вместе, финал главы"),
]

E = lambda n, k=4: {"ember": n, "ember_every": k}          # угли
G = lambda n, k=4: {"geyser": n, "gey_every": k}           # гейзеры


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
    # Зал 21 (201–210): угли
    ("i", "crystals", E(1, 5)),
    ("n", "embers", E(3, 5)),
    ("n", "crystals", M(E(2), rise=9)),
    ("n", "pet", E(2)),
    ("r", "crystals", M(E(1, 5), bomb=1)),
    ("n", "embers", M(E(4), chest=1)),
    ("n", "chest", E(2)),
    ("n", "crystals", M(E(3), hang=2, rise=10)),
    ("n", "embers", M(E(4), bomb=1)),
    ("f", "crystals", E(3)),
    # Зал 22 (211–220): угли быстрее + островки, колодцы
    ("o", "crystals", M(E(2), isl=1)),
    ("n", "embers", E(4, 3)),
    ("n", "pet", M(E(2), isl=1)),
    ("n", "crystals", M(E(3, 3), well=3)),
    ("r", "crystals", M(E(2, 5), isl=2, ic=1)),
    ("n", "embers", M(E(5), bomb=1)),
    ("n", "chest", E(3, 3)),
    ("n", "crystals", M(E(3, 3), chest=1, rise=10)),
    ("n", "embers", M(E(5, 3), isl=1)),
    ("f", "crystals", M(E(4, 3), well=3)),
    # Зал 23 (221–230): гейзеры
    ("i", "crystals", G(1, 5)),
    ("n", "crystals", M(G(1), chest=1)),
    ("n", "chest", G(1)),
    ("n", "crystals", M(G(2, 5), bomb=1)),
    ("r", "crystals", M(G(1, 5), isl=1)),
    ("n", "fireflies", M(G(1), ff=3, ff_every=4)),
    ("n", "crystals", M(G(2), hang=2)),
    ("n", "chest", G(2)),
    ("n", "crystals", M(G(2), well=3, rise=10)),
    ("f", "crystals", M(G(2), bomb=1)),
    # Зал 24 (231–240): гейзеры чаще + цепи, лёд
    ("o", "crystals", M(G(1), chain=2)),
    ("n", "chest", M(G(2), ice=2)),
    ("n", "crystals", M(G(2, 3), chain=2, rise=9)),
    ("n", "fireflies", M(G(1), ff=4, ff_every=4)),
    ("r", "crystals", M(G(1, 5), ice_gem=1)),
    ("n", "crystals", M(G(3), bomb=1)),
    ("n", "embers", M(E(4), G(1, 5))),
    ("n", "chest", M(G(2, 3), chain_s=2)),
    ("n", "crystals", M(G(2, 3), ice_gem=2)),
    ("f", "crystals", M(G(3, 3), chain=2)),
    # Зал 25 (241–250): угли + цепи, лёд, лоза
    ("o", "crystals", M(E(2), chain=2)),
    ("n", "embers", M(E(4, 3), ice=2)),
    ("n", "crystals", M(E(2), chain=3, rise=9)),
    ("n", "pet", M(E(2, 3), chain_s=2)),
    ("r", "crystals", M(E(1, 5), ice_gem=1)),
    ("n", "embers", M(E(5, 3), vine=1, vine_every=4)),
    ("n", "crystals", M(E(3, 3), ice_gem=3, rise=10)),
    ("n", "chest", M(E(3, 3), chain_s=2)),
    ("n", "embers", M(E(5, 3), chain_s=2, bomb=1)),
    ("f", "crystals", M(E(3, 3), chain=3, ice_gem=2)),
    # Зал 26 (251–260): гейзеры + лоза, светлячки
    ("o", "crystals", M(G(1), vine=1, vine_every=4)),
    ("n", "fireflies", M(G(1), ff=4, ff_every=3)),
    ("n", "crystals", M(G(2), vine=2, vine_every=3, rise=10)),
    ("n", "chest", M(G(2, 3), ff=2, ff_every=4)),
    ("r", "crystals", M(G(1, 5), isl=2, ic=1)),
    ("n", "embers", M(E(4), G(1))),
    ("n", "crystals", M(G(2, 3), chain=2, isl=1, rise=9)),
    ("n", "fireflies", M(G(2), ff=5, ff_every=3)),
    ("n", "crystals", M(G(3), vine=2, vine_every=3)),
    ("f", "crystals", M(G(2, 3), vine=2, vine_every=3, ice_gem=2)),
    # Зал 27 (261–270): угли и гейзеры вместе
    ("o", "crystals", M(E(2), G(1, 5))),
    ("n", "embers", M(E(4, 3), G(1))),
    ("n", "crystals", M(E(3, 3), G(2), rise=10)),
    ("n", "pet", E(3, 3)),
    ("r", "crystals", M(E(1, 5), G(1, 5))),
    ("n", "chest", M(E(2, 3), G(2))),
    ("n", "crystals", M(E(3, 3), G(1, 3), bomb=1)),
    ("n", "embers", M(E(5, 3), G(2))),
    ("n", "fireflies", M(E(2), ff=4, ff_every=3)),
    ("f", "crystals", M(E(3, 3), G(2, 3))),
    # Зал 28 (271–280): угли и гейзеры + островки, колодцы
    ("o", "crystals", M(E(2), G(1), isl=1)),
    ("n", "embers", M(E(5, 3), G(2))),
    ("n", "crystals", M(E(3, 3), G(2, 3), well=3, rise=10)),
    ("n", "chest", M(E(3, 3), G(1, 3))),
    ("r", "crystals", M(E(2), bomb=1)),
    ("n", "pet", M(E(3, 3), isl=1)),
    ("n", "crystals", M(E(3, 3), G(2, 3), hang=2, rise=9)),
    ("n", "embers", M(E(6, 3), G(1))),
    ("n", "chest", M(E(2, 3), G(2, 3))),
    ("f", "crystals", M(E(4, 3), G(2, 3), bomb=1)),
    # Зал 29 (281–290): всё вместе
    ("o", "crystals", M(E(2), chain=2, ice_gem=1)),
    ("n", "embers", M(E(4, 3), G(1), vine=1, vine_every=4)),
    ("n", "crystals", M(G(2, 3), chain=3, ice_gem=2, rise=10)),
    ("n", "fireflies", M(E(2), ff=4, ff_every=3, ice=2)),
    ("r", "crystals", M(E(1, 5), G(1, 5), chain=1)),
    ("n", "pet", M(E(2, 3), chain_s=2, vine=1, vine_every=4)),
    ("n", "crystals", M(E(3, 3), G(2, 3), ice_gem=3)),
    ("n", "chest", M(G(2, 3), ice=3, ff=2, ff_every=3)),
    ("n", "embers", M(E(5, 3), G(2), chain_s=2)),
    ("f", "crystals", M(E(3, 3), G(2, 3), chain=3, vine=1, vine_every=3)),
    # Зал 30 (291–300): финал главы
    ("o", "embers", M(E(4), G(1, 5), ice=2)),
    ("n", "crystals", M(E(3, 3), G(2, 3), chain=3, rise=10)),
    ("n", "pet", M(E(3, 3), vine=2, vine_every=3)),
    ("n", "fireflies", M(G(2), ff=5, ff_every=3)),
    ("r", "crystals", M(E(2), chain=1, ice_gem=1)),
    ("n", "crystals", M(E(3, 3), G(2, 3), ice_gem=3, well=3, rise=9)),
    ("n", "embers", M(E(6, 3), G(2, 3), chain_s=2)),
    ("n", "chest", M(E(3, 3), G(2, 3), vine=1, vine_every=3)),
    ("n", "crystals", M(E(4, 3), G(2, 3), chain=3, ff=2, ff_every=3)),
    ("f", "crystals", M(E(4, 3), G(3, 3), chain=3, ice_gem=2, vine=1, vine_every=3)),
]
assert len(SPEC) == 100


def base(i, kind):
    """Базовая раскладка уровня 200+i (i = 1..100) по номеру зала s и виду уровня. Глава 3 начинает чуть труднее
    середины Главы 2 (у неё свои новые препятствия) и растёт медленнее."""
    s = (i - 1) // 10
    if kind == "i":
        return {"rows": 3, "h2": 0.8, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "rest": True}
    if kind in ("r", "o"):
        return {"rows": 3, "h2": round(0.84 + 0.015 * s, 2), "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "rest": True}
    if kind == "f":
        return {"rows": 4, "h2": 1.0, "c": 8, "deep": min(7, 5 + s // 3), "hang": 1, "h3": 2.0}
    return {"rows": 4, "h2": round(min(1.0, 0.92 + 0.01 * s), 2), "c": min(8, 7 + s // 5), "deep": min(7, 3 + s // 3),
            "hang": 1, "h3": round(min(2.0, 1.5 + 0.05 * s), 2)}


ORDER = ["rows", "h2", "c", "deep", "hang", "h3", "well", "isl", "ic", "bomb", "chest", "boost", "goal",
         "chain", "chain_s", "ice", "ice_gem", "vine", "vine_every", "ff", "ff_every", "ff_need",
         "ember", "ember_every", "geyser", "gey_every",
         "side", "door", "perch", "moves", "rise", "par", "seed", "rest"]


def _bump(p, k):
    """Ещё k «главных» препятствий (k < 0 — меньше): угли, гейзеры, потом препятствия Главы 2."""
    if p.get("ember", 0) > 0:
        p["ember"] = max(p["ember"], min(7, p["ember"] + k)) if k > 0 else max(1, p["ember"] + k)
        if k > 0 and p.get("ember_every", 4) > 3:
            p["ember_every"] = p.get("ember_every", 4) - 1
        elif k < 0:
            p["ember_every"] = p.get("ember_every", 4) + 1
        return
    if p.get("geyser", 0) > 0:
        p["geyser"] = max(1, min(3, p["geyser"] + k))
        if k > 0 and p.get("gey_every", 4) > 3:
            p["gey_every"] = p.get("gey_every", 4) - 1
        elif k < 0:
            p["gey_every"] = p.get("gey_every", 4) + 1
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
            # первые встречи с углями и гейзером — низкое поле при любой ступени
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
            lines.append("\t# --- Зал %d (%d–%d): %s ---" % (21 + idx // 10, n, n + 9, HALLS[idx // 10][1]))
        tag = {"i": "вступление (отдых)", "o": "отдых после финала", "r": "отдых", "f": "финал зала — страж", "n": ""}[kind]
        keys = ORDER + [k for k in p if k not in ORDER]
        body = ", ".join('"%s": %s' % (k, lit(p[k])) for k in keys if k in p)
        lines.append("\t{%s},  # %d%s" % (body, n, (" — " + tag) if tag else ""))
    return lines


HEADER = '''extends RefCounted
## Cascado 0.25: таблица уровней Главы 3 «Огненные недра» — уровни 201–300 (10 залов по 10). Формат строк — как в
## scripts/levels.gd (поля раскладки + поля препятствий scripts/obstacles.gd и scripts/obstacles3.gd — угли ember /
## ember_every и гейзеры geyser / gey_every). levels.gd params(n) для n = 201..300 берёт строку отсюда: LevelsCh3.def(n - 200).
## Файл собран генератором tools/ch3_levels.py (замысел SPEC + настройка tools/ch3_tune.json) — правьте там.
## Описание главы, правила препятствий и итоги подбора — docs/chapter3_0_25.md.
##
## Дуга главы: залы 21–22 — угли (и цель «потуши угли»), 23–24 — гейзеры, 25 — угли с препятствиями Главы 2,
## 26 — гейзеры с лозой и светлячками, 27–28 — угли и гейзеры вместе, 29–30 — всё вместе. Первый уровень зала
## с новым препятствием — лёгкий (отдых), препятствие одно, подсказка над полем — о нём; 5-й уровень зала — отдых;
## 10-й — бой с «Магмовым големом» (scripts/guardian.gd: цель заменяется, раскладка — эта строка).
## Цели чередуются: кристаллы, угли, кротёнок к норке, тайник, светлячки (+ бонусный тайник chest: 1).
## «Растущий камень» (rise) — на 15 уровнях с целью «кристаллы» (не отдых, не страж, не два подряд).
## Зёрна и ступени сложности подобраны роботом tools/level_bot.gd («средний человек» --tuck=1 --err=0.05 --pace=3).
## par — по «хорошей игре» (--tuck=1) и «человеку» вместе, как в levels.gd: фигур, которых хватило в 40%% побед.

## Уровней в главе
const COUNT := 100
## Главное препятствие каждого зала (для интерфейса глав и тестов): ember, geyser, fire (оба), mix (всё)
const HALL_THEMES := %s

const LEVELS := [
'''

FOOTER = ''']


## Строка уровня i главы (1..COUNT) — копия, её можно менять.
static func def(i: int) -> Dictionary:
	return LEVELS[clampi(i, 1, COUNT) - 1].duplicate(true)


## Полные параметры уровня i главы (со скоростью) — то же, что Levels.params(200 + i).
static func params(i: int) -> Dictionary:
	return load("res://scripts/levels.gd").params(200 + clampi(i, 1, COUNT))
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
