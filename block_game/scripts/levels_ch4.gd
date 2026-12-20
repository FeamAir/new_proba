extends RefCounted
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
## par — по «хорошей игре» (--tuck=1) и «человеку» вместе, как в levels.gd: фигур, которых хватило в 40% побед.

## Уровней в главе
const COUNT := 100
## Главное препятствие каждого зала (для интерфейса глав и тестов): moon, meteor, sky (оба), mix (всё)
const HALL_THEMES := ["moon", "moon", "meteor", "meteor", "moon", "meteor", "sky", "sky", "mix", "mix"]

const LEVELS := [
	# --- Зал 31 (301–310): Лунный грот — луны: полная разбивается, тёмная держится ---
	{"rows": 3, "h2": 0.8, "c": 5, "deep": 1, "hang": 0, "h3": 1.0, "moon": 1, "moon_every": 4, "par": 10, "seed": 2383632, "rest": true},  # 301 — вступление (отдых)
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.9, "goal": "moons", "moon": 3, "moon_every": 4, "par": 16, "seed": 2391551},  # 302
	{"rows": 5, "h2": 0.93, "c": 7, "deep": 5, "hang": 1, "h3": 1.9, "moon": 2, "moon_every": 3, "rise": 9, "par": 7, "seed": 3237302},  # 303
	{"rows": 4, "h2": 0.93, "c": 7, "deep": 5, "hang": 1, "h3": 1.9, "goal": "pet", "moon": 2, "moon_every": 3, "moves": 60, "par": 8, "seed": 3349950},  # 304
	{"rows": 3, "h2": 0.86, "c": 6, "deep": 3, "hang": 1, "h3": 1.4, "bomb": 1, "moon": 1, "moon_every": 4, "par": 5, "seed": 2415308, "rest": true},  # 305 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.9, "chest": 1, "goal": "moons", "moon": 5, "moon_every": 3, "par": 22, "seed": 2423227},  # 306
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "chest", "moon": 4, "moon_every": 3, "par": 17, "seed": 2850062},  # 307
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "moon": 5, "moon_every": 3, "rise": 10, "par": 5, "seed": 2439065},  # 308
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "moons", "moon": 6, "moon_every": 3, "par": 23, "seed": 2446984},  # 309
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "moon": 5, "moon_every": 3, "par": 14, "seed": 2454903},  # 310 — финал зала — страж
	# --- Зал 32 (311–320): Приливная пещера — фазы чаще, островки и колодцы ---
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.4, "isl": 1, "moon": 2, "moon_every": 3, "par": 4, "seed": 2462822, "rest": true},  # 311 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "moons", "moon": 6, "moon_every": 2, "par": 15, "seed": 2680199},  # 312
	{"rows": 3, "h2": 0.94, "c": 7, "deep": 3, "hang": 1, "h3": 1.25, "isl": 1, "goal": "pet", "moon": 2, "moon_every": 3, "moves": 60, "par": 8, "seed": 3002305},  # 313
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.95, "well": 3, "moon": 3, "moon_every": 2, "par": 7, "seed": 2486579},  # 314
	{"rows": 3, "h2": 0.87, "c": 6, "deep": 1, "hang": 1, "h3": 0.7, "isl": 2, "ic": 1, "moon": 2, "moon_every": 4, "par": 7, "seed": 2494498, "rest": true},  # 315 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "moons", "moon": 7, "moon_every": 3, "par": 16, "seed": 2502417},  # 316
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.95, "goal": "chest", "moon": 3, "moon_every": 2, "par": 11, "seed": 2824523},  # 317
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 4, "hang": 1, "h3": 1.65, "chest": 1, "moon": 3, "moon_every": 2, "rise": 10, "par": 15, "seed": 2518255},  # 318
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "goal": "moons", "moon": 7, "moon_every": 2, "par": 22, "seed": 3468735},  # 319
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "moon": 6, "moon_every": 2, "par": 14, "seed": 4314486},  # 320 — финал зала — страж
	# --- Зал 33 (321–330): Звездопадный зал — метеорит притягивает камни, разбей его ---
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 3, "hang": 1, "h3": 1.3, "meteor": 2, "met_every": 4, "par": 5, "seed": 2542012, "rest": true},  # 321 — вступление (отдых)
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "chest": 1, "meteor": 1, "met_every": 4, "par": 10, "seed": 2549931},  # 322
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "chest", "meteor": 1, "met_every": 4, "par": 9, "seed": 2557850},  # 323
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "bomb": 1, "meteor": 3, "met_every": 4, "par": 11, "seed": 2565769},  # 324
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.4, "isl": 1, "meteor": 2, "met_every": 4, "par": 4, "seed": 2573688, "rest": true},  # 325 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 3, "ff_every": 4, "meteor": 2, "met_every": 3, "par": 4, "seed": 2791065},  # 326
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "meteor": 3, "met_every": 3, "rise": 10, "par": 6, "seed": 3636816},  # 327
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "chest", "meteor": 2, "met_every": 4, "par": 12, "seed": 3644735},  # 328
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "moons", "moon": 4, "moon_every": 3, "meteor": 1, "met_every": 5, "par": 12, "seed": 3129009},  # 329
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "meteor": 2, "met_every": 4, "par": 14, "seed": 2613283},  # 330 — финал зала — страж
	# --- Зал 34 (331–340): Метеоритное поле — метеориты чаще, с цепями и льдом ---
	{"rows": 4, "h2": 0.9, "c": 6, "deep": 3, "hang": 1, "h3": 1.4, "chain": 2, "meteor": 1, "met_every": 4, "par": 4, "seed": 2621202, "rest": true},  # 331 — отдых после финала
	{"rows": 5, "h2": 0.96, "c": 7, "deep": 6, "hang": 1, "h3": 2.0, "goal": "chest", "ice": 2, "meteor": 2, "met_every": 4, "par": 19, "seed": 3152766},  # 332
	{"rows": 5, "h2": 0.96, "c": 7, "deep": 6, "hang": 1, "h3": 2.0, "chain": 2, "meteor": 2, "met_every": 3, "rise": 9, "par": 6, "seed": 2637040},  # 333
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 4, "ff_every": 4, "meteor": 3, "met_every": 3, "par": 13, "seed": 2644959},  # 334
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.4, "ice_gem": 1, "meteor": 1, "met_every": 5, "par": 9, "seed": 2652878, "rest": true},  # 335 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "meteor": 3, "met_every": 4, "par": 12, "seed": 3708087},  # 336
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "moons", "moon": 5, "moon_every": 3, "meteor": 1, "met_every": 5, "par": 18, "seed": 3087632},  # 337
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "chest", "chain_s": 2, "meteor": 3, "met_every": 3, "par": 14, "seed": 2781364},  # 338
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "ice_gem": 2, "meteor": 3, "met_every": 3, "rise": 10, "par": 11, "seed": 3208199},  # 339
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "chain": 2, "meteor": 3, "met_every": 3, "par": 14, "seed": 2692473},  # 340 — финал зала — страж
	# --- Зал 35 (341–350): Сумеречный сад — луны вместе с цепями, льдом, лозой и углями ---
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.4, "chain": 2, "moon": 2, "moon_every": 3, "par": 10, "seed": 2700392, "rest": true},  # 341 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "moons", "ice": 2, "moon": 5, "moon_every": 3, "par": 13, "seed": 2917769},  # 342
	{"rows": 3, "h2": 0.97, "c": 8, "deep": 4, "hang": 1, "h3": 1.4, "chain": 3, "moon": 2, "moon_every": 3, "rise": 9, "par": 8, "seed": 2716230},  # 343
	{"rows": 3, "h2": 0.97, "c": 8, "deep": 4, "hang": 1, "h3": 1.4, "bomb": 1, "goal": "pet", "chain_s": 2, "moon": 1, "moon_every": 3, "moves": 60, "par": 12, "seed": 3980897},  # 344
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.4, "ice_gem": 1, "moon": 1, "moon_every": 4, "par": 5, "seed": 2732068, "rest": true},  # 345 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "moons", "vine": 1, "vine_every": 4, "moon": 6, "moon_every": 3, "par": 23, "seed": 2739987},  # 346
	{"rows": 5, "h2": 0.97, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "embers", "ember": 4, "ember_every": 3, "moon": 2, "moon_every": 3, "par": 16, "seed": 2747906},  # 347
	{"rows": 5, "h2": 0.97, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 2, "moon": 3, "moon_every": 3, "par": 16, "seed": 4326760},  # 348
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "ice_gem": 3, "moon": 4, "moon_every": 3, "rise": 10, "par": 6, "seed": 4648866},  # 349
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "chain": 3, "ice_gem": 2, "moon": 5, "moon_every": 3, "par": 14, "seed": 2771663},  # 350 — финал зала — страж
	# --- Зал 36 (351–360): Кометный путь — метеориты вместе с лозой, светлячками и гейзерами ---
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.4, "vine": 1, "vine_every": 4, "meteor": 2, "met_every": 3, "par": 6, "seed": 2779582, "rest": true},  # 351 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 4, "ff_every": 3, "meteor": 3, "met_every": 3, "par": 6, "seed": 3206417},  # 352
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "vine": 2, "vine_every": 3, "meteor": 2, "met_every": 4, "rise": 10, "par": 11, "seed": 3528523},  # 353
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "chest", "ff": 2, "ff_every": 4, "meteor": 3, "met_every": 3, "par": 10, "seed": 2803339},  # 354
	{"rows": 3, "h2": 0.92, "c": 6, "deep": 1, "hang": 1, "h3": 0.7, "isl": 2, "ic": 1, "meteor": 1, "met_every": 5, "par": 4, "seed": 2811258, "rest": true},  # 355 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "moons", "moon": 6, "moon_every": 3, "meteor": 1, "met_every": 4, "par": 21, "seed": 2819177},  # 356
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "geyser": 1, "gey_every": 4, "meteor": 3, "met_every": 3, "rise": 9, "par": 5, "seed": 4712218},  # 357
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 5, "ff_every": 3, "meteor": 3, "met_every": 3, "par": 4, "seed": 2835015},  # 358
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "vine": 2, "vine_every": 3, "geyser": 1, "gey_every": 4, "meteor": 2, "met_every": 4, "par": 14, "seed": 2842934},  # 359
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "ice_gem": 2, "vine": 2, "vine_every": 3, "meteor": 2, "met_every": 3, "par": 14, "seed": 4421788},  # 360 — финал зала — страж
	# --- Зал 37 (361–370): Обсерватория — луны и метеориты вместе ---
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "moon": 3, "moon_every": 3, "meteor": 1, "met_every": 5, "par": 6, "seed": 2858772, "rest": true},  # 361 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "moons", "moon": 5, "moon_every": 3, "meteor": 1, "met_every": 4, "par": 10, "seed": 2866691},  # 362
	{"rows": 5, "h2": 0.99, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "moon": 3, "moon_every": 3, "meteor": 2, "met_every": 4, "rise": 10, "par": 8, "seed": 3502984},  # 363
	{"rows": 4, "h2": 0.99, "c": 8, "deep": 6, "hang": 1, "h3": 1.9, "goal": "pet", "moon": 3, "moon_every": 2, "moves": 60, "par": 8, "seed": 3720361},  # 364
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "moon": 3, "moon_every": 4, "meteor": 1, "met_every": 5, "par": 18, "seed": 2890448, "rest": true},  # 365 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "moon": 2, "moon_every": 3, "meteor": 2, "met_every": 4, "par": 6, "seed": 3317283},  # 366
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "moon": 5, "moon_every": 3, "meteor": 1, "met_every": 3, "par": 15, "seed": 4058305},  # 367
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "moons", "moon": 6, "moon_every": 3, "meteor": 2, "met_every": 4, "par": 18, "seed": 2914205},  # 368
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 4, "ff_every": 3, "moon": 6, "moon_every": 3, "par": 19, "seed": 4493059},  # 369
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "moon": 4, "moon_every": 3, "meteor": 2, "met_every": 3, "par": 14, "seed": 3767875},  # 370 — финал зала — страж
	# --- Зал 38 (371–380): Млечный мост — луны и метеориты, островки и колодцы ---
	{"rows": 3, "h2": 0.94, "c": 6, "deep": 3, "hang": 1, "h3": 1.4, "isl": 1, "moon": 2, "moon_every": 3, "meteor": 1, "met_every": 4, "par": 3, "seed": 2937962, "rest": true},  # 371 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "moons", "moon": 5, "moon_every": 3, "meteor": 2, "met_every": 4, "par": 17, "seed": 3364797},  # 372
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "moon": 3, "moon_every": 3, "meteor": 2, "met_every": 3, "rise": 10, "par": 4, "seed": 2953800},  # 373
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "chest", "moon": 4, "moon_every": 3, "meteor": 1, "met_every": 3, "par": 10, "seed": 3171177},  # 374
	{"rows": 4, "h2": 0.94, "c": 6, "deep": 3, "hang": 1, "h3": 1.4, "bomb": 1, "moon": 2, "moon_every": 3, "par": 7, "seed": 2969638, "rest": true},  # 375 — отдых
	{"rows": 3, "h2": 0.7, "c": 6, "deep": 5, "hang": 1, "h3": 0.0, "isl": 1, "bomb": 1, "goal": "pet", "moon": 2, "moon_every": 2, "moves": 60, "par": 8, "seed": 2977557},  # 376
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 2, "h3": 2.0, "moon": 4, "moon_every": 3, "meteor": 2, "met_every": 3, "rise": 9, "par": 5, "seed": 3299663},  # 377
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "moons", "moon": 7, "moon_every": 3, "meteor": 1, "met_every": 4, "par": 14, "seed": 3412311},  # 378
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "moon": 3, "moon_every": 3, "meteor": 2, "met_every": 3, "par": 7, "seed": 3420230},  # 379
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "moon": 5, "moon_every": 3, "meteor": 2, "met_every": 3, "par": 14, "seed": 3009233},  # 380 — финал зала — страж
	# --- Зал 39 (381–390): Звёздная туманность — всё вместе ---
	{"rows": 4, "h2": 0.96, "c": 6, "deep": 3, "hang": 1, "h3": 1.4, "chain": 2, "ice_gem": 1, "moon": 2, "moon_every": 3, "par": 11, "seed": 3017152, "rest": true},  # 381 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "moons", "vine": 1, "vine_every": 4, "moon": 5, "moon_every": 3, "meteor": 1, "met_every": 4, "par": 16, "seed": 3025071},  # 382
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.6, "chain": 3, "ice_gem": 2, "meteor": 2, "met_every": 3, "rise": 10, "par": 7, "seed": 3032990},  # 383
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "fireflies", "ice": 2, "ff": 4, "ff_every": 3, "moon": 7, "moon_every": 3, "par": 23, "seed": 3040909},  # 384
	{"rows": 4, "h2": 0.96, "c": 6, "deep": 3, "hang": 1, "h3": 1.4, "chain": 1, "moon": 1, "moon_every": 4, "meteor": 1, "met_every": 5, "par": 9, "seed": 3048828, "rest": true},  # 385 — отдых
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "pet", "chain_s": 2, "vine": 1, "vine_every": 4, "moon": 2, "moon_every": 3, "moves": 60, "par": 8, "seed": 3370934},  # 386
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "embers", "ember": 4, "ember_every": 3, "moon": 4, "moon_every": 3, "meteor": 1, "met_every": 4, "par": 10, "seed": 4845059},  # 387
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "ice": 3, "ff": 2, "ff_every": 3, "meteor": 2, "met_every": 3, "par": 12, "seed": 4015146},  # 388
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "moons", "chain_s": 2, "moon": 6, "moon_every": 3, "meteor": 2, "met_every": 4, "par": 13, "seed": 5070355},  # 389
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "chain": 3, "vine": 1, "vine_every": 3, "moon": 4, "moon_every": 3, "meteor": 2, "met_every": 3, "par": 14, "seed": 4764087},  # 390 — финал зала — страж
	# --- Зал 40 (391–400): Звёздный престол — всё вместе, финал главы ---
	{"rows": 3, "h2": 0.97, "c": 6, "deep": 3, "hang": 1, "h3": 1.4, "goal": "moons", "ice": 2, "moon": 4, "moon_every": 4, "meteor": 1, "met_every": 5, "par": 7, "seed": 3096342, "rest": true},  # 391 — отдых после финала
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chain": 3, "moon": 3, "moon_every": 3, "meteor": 2, "met_every": 3, "rise": 10, "par": 8, "seed": 3523177},  # 392
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.6, "goal": "pet", "vine": 2, "vine_every": 3, "moon": 3, "moon_every": 3, "moves": 60, "par": 8, "seed": 4368928},  # 393
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 5, "ff_every": 3, "meteor": 3, "met_every": 3, "par": 10, "seed": 3120099},  # 394
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.4, "chain": 1, "ice_gem": 1, "moon": 2, "moon_every": 3, "par": 5, "seed": 3128018, "rest": true},  # 395 — отдых
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.6, "well": 3, "ice_gem": 3, "moon": 3, "moon_every": 3, "meteor": 2, "met_every": 3, "rise": 9, "par": 10, "seed": 3135937},  # 396
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "moons", "chain_s": 2, "moon": 7, "moon_every": 3, "meteor": 2, "met_every": 3, "par": 23, "seed": 3143856},  # 397
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "chest", "vine": 1, "vine_every": 3, "geyser": 1, "gey_every": 4, "moon": 4, "moon_every": 3, "meteor": 2, "met_every": 3, "par": 16, "seed": 3570691},  # 398
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "chain": 3, "ff": 2, "ff_every": 3, "ember": 2, "ember_every": 3, "moon": 6, "moon_every": 3, "meteor": 2, "met_every": 3, "par": 9, "seed": 4102255},  # 399
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chain": 3, "ice_gem": 2, "vine": 1, "vine_every": 3, "moon": 4, "moon_every": 3, "meteor": 3, "met_every": 3, "par": 14, "seed": 4110174},  # 400 — финал зала — страж
]


## Строка уровня i главы (1..COUNT) — копия, её можно менять.
static func def(i: int) -> Dictionary:
	return LEVELS[clampi(i, 1, COUNT) - 1].duplicate(true)


## Полные параметры уровня i главы (со скоростью) — то же, что Levels.params(300 + i).
static func params(i: int) -> Dictionary:
	return load("res://scripts/levels.gd").params(300 + clampi(i, 1, COUNT))
