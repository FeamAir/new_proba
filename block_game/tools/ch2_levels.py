#!/usr/bin/env python3
"""Cascado 0.22: генератор таблицы Главы 2 (scripts/levels_ch2.gd, уровни 101–200).

Замысел (SPEC ниже) — 10 залов по 10 уровней: цель, препятствия, приёмы раскладки. Базовая раскладка
(ряды, дыры, кристаллы) растёт с номером зала; «настройка» (tools/ch2_tune.json: seed, par и правки полей)
подобрана роботом tools/level_bot.gd; поле настройки "d" — ступень сложности (step() ниже). Запуск:  python3 block_game/tools/ch2_levels.py [tune.json]
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "scripts", "levels_ch2.gd")
TUNE = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "ch2_tune.json")

# Залы: (тема для HALL_THEMES, комментарий)
HALLS = [
    ("chain", "Цепной зал — цепи: кристалл в цепях освобождает только каскад или бомба"),
    ("chain", "Кузница каскадов — цепи, островки, колодцы"),
    ("ice", "Ледяная галерея — лёд: два удара"),
    ("ice", "Морозные копи — лёд вместе с цепями и островками"),
    ("vine", "Зелёный грот — лоза растёт, если её не срезать"),
    ("vine", "Чаща — быстрая лоза вместе с цепями и льдом"),
    ("ff", "Светлячковая тропа — светлячки и цель «поймай светлячков»"),
    ("ff", "Мерцающий лес — светлячки летают, всё вместе"),
    ("mix", "Перекрёсток — всё вместе"),
    ("mix", "Сердце глубин — всё вместе, финал главы"),
]

# kind: i — вступление зала (легко, одно препятствие, отдых), o — первый уровень зала после финала (отдых,
# но с препятствиями зала), r — отдых, n — обычный, f — финал зала
# (kind, goal, поля)
SPEC = [
    # Зал 11 (101–110): цепи
    ("i", "crystals", {"chain": 1}),
    ("n", "crystals", {"chain": 2, "chest": 1}),
    ("n", "pet", {"chain_s": 2}),
    ("n", "crystals", {"chain": 3, "hang": 2}),
    ("r", "crystals", {"chain": 2, "bomb": 1}),
    ("n", "chest", {"chain_s": 3}),
    ("n", "crystals", {"chain": 3, "chain_s": 1, "bomb": 1}),
    ("n", "pet", {"chain_s": 2, "bomb": 1}),
    ("n", "crystals", {"chain": 4, "hang": 2, "chest": 1}),
    ("f", "crystals", {"chain": 5, "chain_s": 2, "bomb": 1}),
    # Зал 12 (111–120): цепи + островки, колодцы
    ("o", "crystals", {"chain": 3, "isl": 1}),
    ("n", "chest", {"chain_s": 3, "bomb": 1}),
    ("n", "crystals", {"chain": 3, "chain_s": 2, "well": 3}),
    ("n", "pet", {"chain_s": 2, "isl": 1}),
    ("r", "crystals", {"chain": 2, "isl": 2, "ic": 1}),
    ("n", "crystals", {"chain": 4, "isl": 2, "ic": 1, "bomb": 2}),
    ("n", "chest", {"chain_s": 4, "hang": 2}),
    ("n", "crystals", {"chain": 4, "chain_s": 2, "well": 3, "chest": 1}),
    ("n", "pet", {"chain_s": 3, "bomb": 1, "isl": 1}),
    ("f", "crystals", {"chain": 6, "chain_s": 2, "isl": 1, "ic": 1}),
    # Зал 13 (121–130): лёд
    ("i", "crystals", {"ice_gem": 1, "ice": 2}),
    ("n", "crystals", {"ice_gem": 2, "ice": 2, "chest": 1}),
    ("n", "chest", {"ice": 4}),
    ("n", "crystals", {"ice_gem": 3, "ice": 2, "bomb": 1}),
    ("r", "crystals", {"ice_gem": 2, "isl": 2, "ic": 1}),
    ("n", "pet", {"ice": 4}),
    ("n", "crystals", {"ice_gem": 3, "ice": 3, "well": 3}),
    ("n", "chest", {"ice": 3, "chain_s": 2}),
    ("n", "crystals", {"ice_gem": 4, "chain": 1, "bomb": 1, "isl": 1}),
    ("f", "crystals", {"ice_gem": 4, "ice": 4, "well": 3, "bomb": 1}),
    # Зал 14 (131–140): лёд + цепи, островки
    ("o", "crystals", {"ice_gem": 3, "isl": 2, "ic": 1}),
    ("n", "pet", {"ice": 3, "chain_s": 2}),
    ("n", "crystals", {"ice_gem": 3, "chain": 2, "bomb": 2}),
    ("n", "chest", {"ice": 4, "isl": 1}),
    ("r", "crystals", {"ice_gem": 2, "chain": 1}),
    ("n", "crystals", {"ice_gem": 4, "ice": 2, "well": 3, "chest": 1}),
    ("n", "pet", {"ice": 4, "bomb": 1}),
    ("n", "crystals", {"ice_gem": 3, "chain": 3, "hang": 2}),
    ("n", "chest", {"ice": 5, "chain_s": 2}),
    ("f", "crystals", {"ice_gem": 5, "ice": 3, "chain": 2, "isl": 2, "ic": 1, "bomb": 1}),
    # Зал 15 (141–150): лоза
    ("i", "crystals", {"vine": 1, "vine_every": 4}),
    ("n", "crystals", {"vine": 1, "vine_every": 3, "isl": 1}),
    ("n", "chest", {"vine": 2, "vine_every": 3}),
    ("n", "crystals", {"vine": 2, "vine_every": 3, "chain": 2}),
    ("r", "crystals", {"vine": 1, "vine_every": 3, "isl": 2, "ic": 1}),
    ("n", "pet", {"vine": 2, "vine_every": 3}),
    ("n", "crystals", {"vine": 2, "vine_every": 2, "ice_gem": 2}),
    ("n", "chest", {"vine": 2, "vine_every": 3, "bomb": 1}),
    ("n", "crystals", {"vine": 3, "vine_every": 3, "well": 3}),
    ("f", "crystals", {"vine": 3, "vine_every": 2, "chain": 3}),
    # Зал 16 (151–160): быстрая лоза + всё
    ("o", "crystals", {"vine": 2, "vine_every": 2, "isl": 1}),
    ("n", "pet", {"vine": 2, "vine_every": 3, "chain_s": 2}),
    ("n", "crystals", {"vine": 2, "vine_every": 2, "ice_gem": 3}),
    ("n", "chest", {"vine": 3, "vine_every": 3}),
    ("r", "crystals", {"vine": 1, "vine_every": 3, "chain": 1}),
    ("n", "crystals", {"vine": 3, "vine_every": 2, "chain": 3, "bomb": 1, "chest": 1}),
    ("n", "pet", {"vine": 2, "vine_every": 2, "ice": 2}),
    ("n", "crystals", {"vine": 3, "vine_every": 2, "well": 3, "ice_gem": 2}),
    ("n", "chest", {"vine": 3, "vine_every": 2, "chain_s": 2}),
    ("f", "crystals", {"vine": 3, "vine_every": 2, "chain": 3, "ice_gem": 2, "isl": 1}),
    # Зал 17 (161–170): светлячки
    ("i", "fireflies", {"ff": 2, "ff_every": 0}),
    ("n", "crystals", {"ff": 2, "ff_every": 4, "chain": 2}),
    ("n", "fireflies", {"ff": 4, "ff_every": 4}),
    ("n", "crystals", {"ff": 3, "ff_every": 3, "isl": 1}),
    ("r", "crystals", {"ff": 2, "ff_every": 4, "ice_gem": 1}),
    ("n", "pet", {"ff": 2, "ff_every": 4}),
    ("n", "fireflies", {"ff": 4, "ff_every": 3, "bomb": 1}),
    ("n", "chest", {"ff": 2, "ff_every": 3}),
    ("n", "crystals", {"ff": 3, "ff_every": 3, "chain": 3, "chest": 1}),
    ("f", "fireflies", {"ff": 5, "ff_every": 2, "ice": 3}),
    # Зал 18 (171–180): светлячки летают + всё
    ("o", "crystals", {"ff": 2, "ff_every": 3, "ice_gem": 3}),
    ("n", "fireflies", {"ff": 4, "ff_every": 3, "chain_s": 2}),
    ("n", "pet", {"ff": 2, "ff_every": 3, "vine": 1}),
    ("n", "fireflies", {"ff": 4, "ff_every": 2, "well": 3}),
    ("r", "crystals", {"ff": 2, "ff_every": 4, "vine": 1, "vine_every": 4}),
    ("n", "chest", {"ff": 3, "ff_every": 3, "chain_s": 2}),
    ("n", "fireflies", {"ff": 5, "ff_every": 3, "ice": 3}),
    ("n", "crystals", {"ff": 2, "ff_every": 3, "chain": 3, "vine": 2, "vine_every": 3}),
    ("n", "pet", {"ff": 3, "ff_every": 3, "ice": 2}),
    ("f", "fireflies", {"ff": 6, "ff_every": 2, "chain_s": 3, "vine": 1, "vine_every": 3}),
    # Зал 19 (181–190): всё вместе
    ("o", "crystals", {"chain": 3, "ice_gem": 2}),
    ("n", "fireflies", {"ff": 4, "ff_every": 3, "vine": 2, "vine_every": 3}),
    ("n", "chest", {"ice": 3, "chain_s": 2, "vine": 1, "vine_every": 3}),
    ("n", "crystals", {"chain": 3, "ice_gem": 2, "vine": 2, "vine_every": 3, "bomb": 1}),
    ("r", "crystals", {"chain": 2, "ff": 1, "ff_every": 4}),
    ("n", "pet", {"chain_s": 2, "ice": 2, "vine": 1, "vine_every": 3}),
    ("n", "fireflies", {"ff": 5, "ff_every": 3, "chain_s": 2, "ice": 2}),
    ("n", "crystals", {"ice_gem": 3, "chain": 3, "well": 3, "chest": 1}),
    ("n", "chest", {"vine": 2, "vine_every": 2, "ff": 2, "ff_every": 3}),
    ("f", "crystals", {"chain": 4, "ice_gem": 3, "vine": 2, "vine_every": 3, "bomb": 1}),
    # Зал 20 (191–200): финал главы
    ("o", "fireflies", {"ff": 5, "ff_every": 3, "ice": 3, "vine": 1, "vine_every": 3}),
    ("n", "crystals", {"chain": 4, "ice_gem": 3, "isl": 2, "ic": 1}),
    ("n", "pet", {"vine": 2, "vine_every": 3, "chain_s": 3}),
    ("n", "chest", {"ice": 4, "ff": 2, "ff_every": 3, "vine": 1, "vine_every": 3}),
    ("r", "crystals", {"chain": 2, "ice_gem": 1, "vine": 1, "vine_every": 4}),
    ("n", "crystals", {"chain": 4, "ice_gem": 3, "ff": 2, "ff_every": 3, "well": 3}),
    ("n", "fireflies", {"ff": 6, "ff_every": 2, "chain_s": 2, "vine": 2, "vine_every": 3}),
    ("n", "pet", {"ice": 3, "vine": 2, "vine_every": 3, "bomb": 1}),
    ("n", "chest", {"chain_s": 3, "ice": 3, "ff": 2, "ff_every": 3}),
    ("f", "crystals", {"chain": 4, "ice_gem": 4, "vine": 2, "vine_every": 2, "ff": 2, "ff_every": 3, "bomb": 1}),
]
assert len(SPEC) == 100


def base(i, kind):
    """Базовая раскладка уровня 100+i (i = 1..100) по номеру зала s и виду уровня."""
    s = (i - 1) // 10
    if kind == "i":
        return {"rows": 3, "h2": 0.7, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "rest": True}
    if kind in ("r", "o"):
        return {"rows": 3, "h2": round(0.8 + 0.02 * s, 2), "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "rest": True}
    if kind == "f":
        return {"rows": 4, "h2": 1.0, "c": 8, "deep": min(7, 5 + s // 3), "hang": 1, "h3": 2.0}
    return {"rows": 4, "h2": round(min(1.0, 0.9 + 0.02 * s), 2), "c": min(8, 7 + s // 3), "deep": min(7, 3 + s // 2),
            "hang": 1, "h3": round(min(2.0, 1.4 + 0.08 * s), 2)}


ORDER = ["rows", "h2", "c", "deep", "hang", "h3", "well", "isl", "ic", "bomb", "chest", "boost", "goal",
         "chain", "chain_s", "ice", "ice_gem", "vine", "vine_every", "ff", "ff_every", "ff_need",
         "side", "door", "perch", "moves", "rise", "par", "seed", "rest"]


MAIN = ["chain", "ice_gem", "ff", "vine"]  # «главное» препятствие уровня для ступеней d (первое из есть в строке)


def _bump_obstacle(p, k):
    """Ещё k препятствий того вида, что главный в строке (k < 0 — меньше, не меньше 1)."""
    for f in MAIN:
        if p.get(f, 0) > 0:
            if f == "chain" or f == "ice_gem":
                other = p.get("ice_gem" if f == "chain" else "chain", 0)
                p[f] = max(1, min(p["c"] - other, p[f] + k))
            elif f == "ff":
                p[f] = max(1, min(8, p[f] + k))
                if p.get("ff_need"):
                    p["ff_need"] = min(p["ff_need"], p[f])
            else:
                p[f] = max(1, min(3, p[f] + k))
                if k > 0 and p.get("vine_every", 3) > 2:
                    p["vine_every"] = p.get("vine_every", 3) - 1
                elif k < 0:
                    p["vine_every"] = p.get("vine_every", 3) + 1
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
        _bump_obstacle(p, 1)
    if d >= 5:
        if p.get("well", 0) == 0 and p.get("isl", 0) == 0:
            p["well"] = 3
        p["h3"] = 2.0
        p["deep"] = 7
    if d >= 6:
        _bump_obstacle(p, 1)
        p["bomb"] = max(0, p.get("bomb", 0) - 1)
    if d >= 7:
        p["hang"] = 0 if p["hang"] == 1 else p["hang"]
    if d <= -1:
        p["h3"] = round(max(0.0, p["h3"] - 0.4), 2)
        p["deep"] = max(0, p["deep"] - 1)
    if d <= -2:
        p["rows"] = max(3, p["rows"] - 1)
    if d <= -3:
        _bump_obstacle(p, -1)
        p["bomb"] = p.get("bomb", 0) + 1
    if d <= -4:
        p["h2"] = round(max(0.3, p["h2"] - 0.3), 2)
        p["h3"] = 0.0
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
        t = dict(tune.get(str(100 + i), {}))
        step(p, int(t.pop("d", 0)))
        for k, v in t.items():
            if v is None:
                p.pop(k, None)
            else:
                p[k] = v
        p.setdefault("seed", (100 + i) * 7919 + 13)
        p.setdefault("par", 12)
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
        n = 101 + idx
        if idx % 10 == 0:
            lines.append("\t# --- Зал %d (%d–%d): %s ---" % (11 + idx // 10, n, n + 9, HALLS[idx // 10][1]))
        tag = {"i": "вступление (отдых)", "o": "отдых после финала", "r": "отдых", "f": "финал зала", "n": ""}[kind]
        keys = ORDER + [k for k in p if k not in ORDER]
        body = ", ".join('"%s": %s' % (k, lit(p[k])) for k in keys if k in p)
        lines.append("\t{%s},  # %d%s" % (body, n, (" — " + tag) if tag else ""))
    return lines


HEADER = '''extends RefCounted
## Cascado 0.22: таблица уровней Главы 2 — уровни 101–200 (10 залов по 10). Формат строк — как в scripts/levels.gd
## (те же поля раскладки + поля препятствий scripts/obstacles.gd, docs/obstacles_0_22.md). levels.gd params(n)
## для n = 101..200 берёт строку отсюда: LevelsCh2.def(n - 100).
## Файл собран генератором tools/ch2_levels.py (замысел SPEC + настройка tools/ch2_tune.json) — правьте там.
##
## Дуга главы: залы 11–12 — цепи (каскад обязателен), 13–14 — лёд, 15–16 — лоза, 17–18 — светлячки
## (и цель «поймай светлячков»), 19–20 — всё вместе. Первый уровень зала с новым препятствием — лёгкий, препятствие
## одно (подсказка над полем показывает именно его); 5-й уровень зала — отдых; 10-й — финал зала (труднее).
## Цели чередуются: кристаллы, кротёнок к норке, тайник, светлячки (+ бонусный тайник chest: 1).
## Зёрна подобраны роботом tools/level_bot.gd в режиме «средний человек» (--tuck=1 --err=0.05 --pace=3):
## побед ~85–95%% на обычных уровнях, 65–80%% на финалах залов, отдых — 95%%+. par — по «хорошей игре»
## (--tuck=1) и «человеку» вместе, как в levels.gd: фигур, которых хватило в 40%% побед.
## 0.23: поле rise — «Растущий камень» (scripts/rise.gd, подбор — см. levels.gd).

## Уровней в главе
const COUNT := 100
## Главное препятствие каждого зала (для интерфейса глав и тестов): chain, ice, vine, ff, mix
const HALL_THEMES := %s

const LEVELS := [
'''

FOOTER = ''']


## Строка уровня i главы (1..COUNT) — копия, её можно менять.
static func def(i: int) -> Dictionary:
	return LEVELS[clampi(i, 1, COUNT) - 1].duplicate(true)


## Полные параметры уровня i главы (со скоростью) — то же, что Levels.params(100 + i).
static func params(i: int) -> Dictionary:
	return load("res://scripts/levels.gd").params(100 + clampi(i, 1, COUNT))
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
