extends RefCounted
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
## par — по «хорошей игре» (--tuck=1) и «человеку» вместе, как в levels.gd: фигур, которых хватило в 40% побед.

## Уровней в главе
const COUNT := 100
## Главное препятствие каждого зала (для интерфейса глав и тестов): ember, geyser, fire (оба), mix (всё)
const HALL_THEMES := ["ember", "ember", "geyser", "geyser", "ember", "geyser", "fire", "fire", "mix", "mix"]

const LEVELS := [
	# --- Зал 21 (201–210): Тлеющий зал — угли: огонь перекидывается на камень, линия тушит ---
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 3, "hang": 1, "h3": 1.3, "ember": 2, "ember_every": 4, "par": 5, "seed": 21050567, "rest": true},  # 201 — вступление (отдых)
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "embers", "ember": 4, "ember_every": 4, "par": 7, "seed": 21159599},  # 202
	{"rows": 5, "h2": 0.92, "c": 7, "deep": 4, "hang": 1, "h3": 1.8, "ember": 2, "ember_every": 4, "rise": 9, "par": 4, "seed": 1607570},  # 203
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 4, "hang": 1, "h3": 1.8, "goal": "pet", "ember": 2, "ember_every": 4, "moves": 60, "par": 8, "seed": 1615489},  # 204
	{"rows": 3, "h2": 0.84, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "bomb": 1, "ember": 1, "ember_every": 5, "par": 5, "seed": 21469535, "rest": true},  # 205 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "chest": 1, "goal": "embers", "ember": 6, "ember_every": 3, "par": 15, "seed": 21578509},  # 206
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "chest", "ember": 3, "ember_every": 3, "par": 14, "seed": 21683048},  # 207
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "ember": 7, "ember_every": 3, "rise": 8, "par": 6, "seed": 21783962},  # 208
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "ember": 6, "ember_every": 3, "par": 17, "seed": 1655084},  # 209
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "ember": 5, "ember_every": 3, "par": 15, "seed": 1663003},  # 210 — финал зала — страж
	# --- Зал 22 (211–220): Угольная штольня — угли быстрее, островки и колодцы ---
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.3, "isl": 1, "ember": 2, "ember_every": 4, "par": 11, "seed": 22097909, "rest": true},  # 211 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "ember": 7, "ember_every": 3, "par": 15, "seed": 22206643},  # 212
	{"rows": 4, "h2": 0.93, "c": 7, "deep": 4, "hang": 1, "h3": 1.85, "isl": 1, "goal": "pet", "ember": 2, "ember_every": 4, "moves": 60, "par": 8, "seed": 1686760},  # 213
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.85, "well": 3, "ember": 3, "ember_every": 3, "par": 18, "seed": 22416101},  # 214
	{"rows": 3, "h2": 0.85, "c": 6, "deep": 1, "hang": 1, "h3": 0.6, "isl": 2, "ic": 1, "ember": 2, "ember_every": 5, "par": 6, "seed": 22516971, "rest": true},  # 215 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "embers", "ember": 7, "ember_every": 3, "par": 12, "seed": 1710517},  # 216
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.85, "goal": "chest", "ember": 3, "ember_every": 3, "par": 6, "seed": 1718436},  # 217
	{"rows": 4, "h2": 0.93, "c": 7, "deep": 3, "hang": 1, "h3": 1.55, "chest": 1, "ember": 3, "ember_every": 3, "rise": 10, "par": 14, "seed": 1726355},  # 218
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "isl": 1, "goal": "embers", "ember": 7, "ember_every": 3, "par": 19, "seed": 1734274},  # 219
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "ember": 7, "ember_every": 3, "par": 16, "seed": 23044423},  # 220 — финал зала — страж
	# --- Зал 23 (221–230): Паровые ключи — гейзер толкает камень вверх, засыпь его ---
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 3, "hang": 1, "h3": 1.3, "geyser": 2, "gey_every": 4, "par": 6, "seed": 23145345, "rest": true},  # 221 — вступление (отдых)
	{"rows": 5, "h2": 0.94, "c": 7, "deep": 4, "hang": 1, "h3": 1.9, "chest": 1, "geyser": 1, "gey_every": 4, "par": 14, "seed": 1758031},  # 222
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.9, "goal": "chest", "geyser": 1, "gey_every": 4, "par": 10, "seed": 1765950},  # 223
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "geyser": 3, "gey_every": 3, "par": 18, "seed": 1773869},  # 224
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.3, "isl": 1, "geyser": 2, "gey_every": 4, "par": 13, "seed": 1781788, "rest": true},  # 225 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 3, "ff_every": 4, "geyser": 3, "gey_every": 3, "par": 12, "seed": 1789707},  # 226
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "geyser": 3, "gey_every": 3, "par": 14, "seed": 23777576},  # 227
	{"rows": 5, "h2": 0.94, "c": 7, "deep": 4, "hang": 1, "h3": 1.9, "goal": "chest", "geyser": 2, "gey_every": 4, "par": 15, "seed": 23878448},  # 228
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.9, "well": 3, "geyser": 2, "gey_every": 4, "rise": 10, "par": 8, "seed": 23987036},  # 229
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "geyser": 3, "gey_every": 3, "par": 17, "seed": 1821383},  # 230 — финал зала — страж
	# --- Зал 24 (231–240): Долина гейзеров — гейзеры чаще, с цепями и льдом ---
	{"rows": 4, "h2": 0.89, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "chain": 2, "geyser": 1, "gey_every": 4, "par": 14, "seed": 1829302, "rest": true},  # 231 — отдых после финала
	{"rows": 5, "h2": 0.95, "c": 7, "deep": 5, "hang": 1, "h3": 1.95, "goal": "chest", "ice": 2, "geyser": 2, "gey_every": 4, "par": 20, "seed": 24301171},  # 232
	{"rows": 4, "h2": 0.95, "c": 7, "deep": 5, "hang": 1, "h3": 1.95, "chain": 2, "geyser": 2, "gey_every": 3, "rise": 9, "par": 7, "seed": 1845140},  # 233
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 4, "ff_every": 4, "geyser": 3, "gey_every": 3, "par": 9, "seed": 24510729},  # 234
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.3, "ice_gem": 1, "geyser": 1, "gey_every": 5, "par": 10, "seed": 1860978, "rest": true},  # 235 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "geyser": 3, "gey_every": 3, "par": 20, "seed": 1868897},  # 236
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "ember": 6, "ember_every": 3, "geyser": 1, "gey_every": 5, "par": 22, "seed": 24824918},  # 237
	{"rows": 5, "h2": 0.95, "c": 7, "deep": 5, "hang": 1, "h3": 1.95, "goal": "chest", "chain_s": 2, "geyser": 2, "gey_every": 3, "par": 16, "seed": 24929793},  # 238
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.95, "ice_gem": 2, "geyser": 3, "gey_every": 3, "par": 17, "seed": 1892654},  # 239
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "chain": 2, "geyser": 3, "gey_every": 3, "par": 17, "seed": 1900573},  # 240 — финал зала — страж
	# --- Зал 25 (241–250): Пепельный грот — угли вместе с цепями, льдом и лозой ---
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.3, "chain": 2, "ember": 3, "ember_every": 3, "par": 13, "seed": 25239845, "rest": true},  # 241 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "embers", "ice": 2, "ember": 6, "ember_every": 3, "par": 16, "seed": 1916411},  # 242
	{"rows": 3, "h2": 0.96, "c": 7, "deep": 3, "hang": 1, "h3": 1.3, "chain": 3, "ember": 2, "ember_every": 4, "rise": 9, "par": 4, "seed": 25453408},  # 243
	{"rows": 4, "h2": 0.96, "c": 7, "deep": 3, "hang": 1, "h3": 1.3, "goal": "pet", "chain_s": 2, "ember": 2, "ember_every": 3, "moves": 60, "par": 8, "seed": 1932249},  # 244
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.3, "ice_gem": 1, "ember": 1, "ember_every": 5, "par": 12, "seed": 1940168, "rest": true},  # 245 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "vine": 1, "vine_every": 4, "ember": 7, "ember_every": 3, "par": 16, "seed": 1948087},  # 246
	{"rows": 4, "h2": 0.96, "c": 7, "deep": 5, "hang": 1, "h3": 2.0, "ice_gem": 3, "ember": 3, "ember_every": 3, "rise": 10, "par": 13, "seed": 25868101},  # 247
	{"rows": 5, "h2": 0.96, "c": 7, "deep": 5, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 2, "ember": 3, "ember_every": 3, "par": 16, "seed": 1963925},  # 248
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "chain_s": 2, "ember": 7, "ember_every": 3, "par": 17, "seed": 26077611},  # 249
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "chain": 3, "ice_gem": 2, "ember": 5, "ember_every": 3, "par": 16, "seed": 1979763},  # 250 — финал зала — страж
	# --- Зал 26 (251–260): Лавовый мост — гейзеры вместе с лозой и светлячками ---
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.3, "vine": 1, "vine_every": 4, "geyser": 2, "gey_every": 3, "par": 5, "seed": 1987682, "rest": true},  # 251 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 4, "ff_every": 3, "geyser": 3, "gey_every": 3, "par": 12, "seed": 1995601},  # 252
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "vine": 2, "vine_every": 3, "geyser": 2, "gey_every": 4, "rise": 10, "par": 8, "seed": 2003520},  # 253
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "chest", "ff": 2, "ff_every": 4, "geyser": 3, "gey_every": 3, "par": 12, "seed": 2011439},  # 254
	{"rows": 3, "h2": 0.91, "c": 6, "deep": 1, "hang": 1, "h3": 0.6, "isl": 2, "ic": 1, "geyser": 1, "gey_every": 5, "par": 7, "seed": 2019358, "rest": true},  # 255 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "ember": 6, "ember_every": 3, "geyser": 1, "gey_every": 4, "par": 19, "seed": 26810860},  # 256
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "chain": 2, "geyser": 3, "gey_every": 3, "rise": 9, "par": 8, "seed": 2035196},  # 257
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 5, "ff_every": 3, "geyser": 3, "gey_every": 3, "par": 9, "seed": 27024373},  # 258
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "vine": 2, "vine_every": 3, "geyser": 3, "gey_every": 4, "par": 12, "seed": 2051034},  # 259
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "ice_gem": 2, "vine": 2, "vine_every": 3, "geyser": 2, "gey_every": 3, "par": 21, "seed": 2058953},  # 260 — финал зала — страж
	# --- Зал 27 (261–270): Обсидиановая галерея — угли и гейзеры вместе ---
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "ember": 3, "ember_every": 3, "geyser": 1, "gey_every": 5, "par": 4, "seed": 2066872, "rest": true},  # 261 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "ember": 6, "ember_every": 3, "geyser": 1, "gey_every": 4, "par": 15, "seed": 27443333},  # 262
	{"rows": 5, "h2": 0.98, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "ember": 3, "ember_every": 3, "geyser": 2, "gey_every": 4, "rise": 10, "par": 9, "seed": 27543883},  # 263
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "pet", "ember": 4, "ember_every": 3, "moves": 60, "par": 13, "seed": 2090629},  # 264
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "ember": 3, "ember_every": 3, "geyser": 1, "gey_every": 5, "par": 16, "seed": 2098548, "rest": true},  # 265 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "ember": 2, "ember_every": 3, "geyser": 2, "gey_every": 4, "par": 13, "seed": 2106467},  # 266
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "ember": 5, "ember_every": 3, "geyser": 1, "gey_every": 3, "par": 9, "seed": 2114386},  # 267
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "ember": 7, "ember_every": 3, "geyser": 2, "gey_every": 4, "par": 17, "seed": 2122305},  # 268
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 4, "ff_every": 3, "ember": 6, "ember_every": 3, "par": 24, "seed": 28172191},  # 269
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "ember": 7, "ember_every": 3, "geyser": 2, "gey_every": 3, "par": 13, "seed": 2138143},  # 270 — финал зала — страж
	# --- Зал 28 (271–280): Искристый перевал — угли и гейзеры, островки и колодцы ---
	{"rows": 3, "h2": 0.94, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "isl": 1, "ember": 2, "ember_every": 4, "geyser": 1, "gey_every": 4, "par": 9, "seed": 2146062, "rest": true},  # 271 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "embers", "ember": 7, "ember_every": 3, "geyser": 2, "gey_every": 4, "par": 8, "seed": 2153981},  # 272
	{"rows": 4, "h2": 0.99, "c": 8, "deep": 5, "hang": 1, "h3": 1.85, "well": 3, "ember": 3, "ember_every": 3, "geyser": 2, "gey_every": 3, "rise": 10, "par": 7, "seed": 2161900},  # 273
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "chest", "ember": 5, "ember_every": 3, "geyser": 1, "gey_every": 3, "par": 19, "seed": 28695784},  # 274
	{"rows": 4, "h2": 0.94, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "bomb": 1, "ember": 2, "ember_every": 4, "par": 7, "seed": 2177738, "rest": true},  # 275 — отдых
	{"rows": 4, "h2": 0.99, "c": 8, "deep": 5, "hang": 1, "h3": 1.85, "isl": 1, "goal": "pet", "ember": 3, "ember_every": 3, "moves": 60, "par": 8, "seed": 2185657},  # 276
	{"rows": 5, "h2": 0.99, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "ember": 3, "ember_every": 3, "geyser": 2, "gey_every": 3, "rise": 9, "par": 12, "seed": 29014078},  # 277
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "ember": 7, "ember_every": 3, "geyser": 1, "gey_every": 4, "par": 18, "seed": 2201495},  # 278
	{"rows": 4, "h2": 0.99, "c": 8, "deep": 5, "hang": 1, "h3": 1.85, "goal": "chest", "ember": 2, "ember_every": 3, "geyser": 2, "gey_every": 3, "par": 7, "seed": 2209414},  # 279
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "ember": 6, "ember_every": 3, "geyser": 2, "gey_every": 3, "par": 12, "seed": 2217333},  # 280 — финал зала — страж
	# --- Зал 29 (281–290): Кипящий котёл — всё вместе ---
	{"rows": 4, "h2": 0.96, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "chain": 2, "ice_gem": 1, "ember": 2, "ember_every": 4, "par": 13, "seed": 2225252, "rest": true},  # 281 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "embers", "vine": 1, "vine_every": 4, "ember": 5, "ember_every": 3, "geyser": 1, "gey_every": 4, "par": 7, "seed": 29537671},  # 282
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.9, "chain": 3, "ice_gem": 2, "geyser": 2, "gey_every": 3, "rise": 10, "par": 12, "seed": 2241090},  # 283
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "ice": 2, "ff": 4, "ff_every": 3, "ember": 4, "ember_every": 3, "par": 11, "seed": 2249009},  # 284
	{"rows": 4, "h2": 0.96, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "chain": 1, "ember": 1, "ember_every": 5, "geyser": 1, "gey_every": 5, "par": 14, "seed": 2256928, "rest": true},  # 285 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "pet", "chain_s": 2, "vine": 1, "vine_every": 4, "ember": 2, "ember_every": 3, "moves": 60, "par": 8, "seed": 2264847},  # 286
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "ice_gem": 3, "ember": 5, "ember_every": 3, "geyser": 2, "gey_every": 3, "par": 22, "seed": 2272766},  # 287
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "chest", "ice": 3, "ff": 2, "ff_every": 3, "geyser": 2, "gey_every": 3, "par": 19, "seed": 2280685},  # 288
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "embers", "chain_s": 2, "ember": 6, "ember_every": 3, "geyser": 2, "gey_every": 4, "par": 6, "seed": 30270774},  # 289
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "chain": 3, "vine": 1, "vine_every": 3, "ember": 7, "ember_every": 3, "geyser": 2, "gey_every": 3, "par": 13, "seed": 2296523},  # 290 — финал зала — страж
	# --- Зал 30 (291–300): Сердце вулкана — всё вместе, финал главы ---
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.3, "goal": "embers", "ice": 2, "ember": 4, "ember_every": 4, "geyser": 1, "gey_every": 5, "par": 10, "seed": 2304442, "rest": true},  # 291 — отдых после финала
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chain": 3, "ember": 3, "ember_every": 3, "geyser": 2, "gey_every": 3, "rise": 10, "par": 8, "seed": 30584961},  # 292
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "pet", "vine": 2, "vine_every": 3, "ember": 3, "ember_every": 3, "moves": 60, "par": 12, "seed": 2320280},  # 293
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 5, "ff_every": 3, "geyser": 3, "gey_every": 3, "par": 14, "seed": 30790656},  # 294
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.3, "chain": 1, "ice_gem": 1, "ember": 2, "ember_every": 4, "par": 15, "seed": 2336118, "rest": true},  # 295 — отдых
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.55, "well": 3, "ice_gem": 3, "ember": 3, "ember_every": 3, "geyser": 2, "gey_every": 3, "rise": 9, "par": 10, "seed": 30999822},  # 296
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "chain_s": 2, "ember": 7, "ember_every": 3, "geyser": 2, "gey_every": 3, "par": 21, "seed": 31104843},  # 297
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "chest", "vine": 1, "vine_every": 3, "ember": 5, "ember_every": 3, "geyser": 2, "gey_every": 3, "par": 18, "seed": 2359875},  # 298
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "chain": 3, "ff": 2, "ff_every": 3, "ember": 6, "ember_every": 3, "geyser": 2, "gey_every": 3, "par": 9, "seed": 31318114},  # 299
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chain": 3, "ice_gem": 2, "vine": 1, "vine_every": 3, "ember": 4, "ember_every": 3, "geyser": 3, "gey_every": 3, "par": 16, "seed": 2375713},  # 300 — финал зала — страж
]


## Строка уровня i главы (1..COUNT) — копия, её можно менять.
static func def(i: int) -> Dictionary:
	return LEVELS[clampi(i, 1, COUNT) - 1].duplicate(true)


## Полные параметры уровня i главы (со скоростью) — то же, что Levels.params(200 + i).
static func params(i: int) -> Dictionary:
	return load("res://scripts/levels.gd").params(200 + clampi(i, 1, COUNT))
