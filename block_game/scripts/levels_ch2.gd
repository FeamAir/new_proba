extends RefCounted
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
## побед ~85–95% на обычных уровнях, 65–80% на финалах залов, отдых — 95%+. par — по «хорошей игре»
## (--tuck=1) и «человеку» вместе, как в levels.gd: фигур, которых хватило в 40% побед.
## 0.23: поле rise — «Растущий камень» (scripts/rise.gd, подбор — см. levels.gd).

## Уровней в главе
const COUNT := 100
## Главное препятствие каждого зала (для интерфейса глав и тестов): chain, ice, vine, ff, mix
const HALL_THEMES := ["chain", "chain", "ice", "ice", "vine", "vine", "ff", "ff", "mix", "mix"]

const LEVELS := [
	# --- Зал 11 (101–110): Цепной зал — цепи: кристалл в цепях освобождает только каскад или бомба ---
	{"rows": 3, "h2": 0.7, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "chain": 1, "par": 5, "seed": 1323477, "rest": true},  # 101 — вступление (отдых)
	{"rows": 5, "h2": 0.9, "c": 7, "deep": 4, "hang": 1, "h3": 1.7, "chest": 1, "chain": 2, "rise": 9, "par": 10, "seed": 2378686},  # 102
	{"rows": 4, "h2": 0.9, "c": 7, "deep": 3, "hang": 1, "h3": 1.4, "goal": "pet", "chain_s": 2, "moves": 60, "par": 10, "seed": 2910250},  # 103
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 5, "hang": 2, "h3": 1.7, "chain": 3, "par": 8, "seed": 3127627},  # 104
	{"rows": 3, "h2": 0.8, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "bomb": 1, "chain": 2, "par": 7, "seed": 1459882, "rest": true},  # 105 — отдых
	{"rows": 4, "h2": 0.9, "c": 7, "deep": 4, "hang": 1, "h3": 1.7, "goal": "chest", "chain_s": 3, "par": 9, "seed": 2410362},  # 106
	{"rows": 4, "h2": 0.9, "c": 7, "deep": 4, "hang": 1, "h3": 1.7, "bomb": 1, "chain": 3, "chain_s": 1, "rise": 9, "par": 13, "seed": 1370991},  # 107
	{"rows": 4, "h2": 0.9, "c": 7, "deep": 3, "hang": 1, "h3": 1.4, "bomb": 1, "goal": "pet", "chain_s": 2, "moves": 60, "par": 8, "seed": 959994},  # 108
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 5, "hang": 2, "h3": 1.7, "chest": 1, "chain": 4, "par": 10, "seed": 2748306},  # 109
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "chain": 7, "chain_s": 2, "par": 18, "seed": 975832},  # 110 — финал зала
	# --- Зал 12 (111–120): Кузница каскадов — цепи, островки, колодцы ---
	{"rows": 3, "h2": 0.82, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "isl": 1, "chain": 3, "par": 8, "seed": 3078331, "rest": true},  # 111 — отдых после финала
	{"rows": 5, "h2": 0.92, "c": 7, "deep": 4, "hang": 1, "h3": 1.78, "bomb": 1, "goal": "chest", "chain_s": 3, "par": 6, "seed": 3295708},  # 112
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 4, "hang": 1, "h3": 1.78, "well": 3, "chain": 3, "chain_s": 2, "rise": 10, "par": 12, "seed": 1732692},  # 113
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 3, "hang": 1, "h3": 1.48, "isl": 1, "goal": "pet", "chain_s": 2, "moves": 50, "par": 14, "seed": 1845340},  # 114
	{"rows": 3, "h2": 0.82, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "isl": 2, "ic": 1, "chain": 2, "par": 6, "seed": 3110007, "rest": true},  # 115 — отдых
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 3, "hang": 1, "h3": 1.48, "isl": 2, "ic": 1, "bomb": 2, "chain": 4, "rise": 12, "par": 16, "seed": 1965907},  # 116
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 5, "hang": 2, "h3": 1.78, "goal": "chest", "chain_s": 4, "par": 9, "seed": 2916387},  # 117
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 4, "hang": 1, "h3": 1.78, "well": 3, "chest": 1, "chain": 4, "chain_s": 2, "par": 14, "seed": 2086474},  # 118
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 3, "hang": 1, "h3": 1.48, "isl": 1, "bomb": 1, "goal": "pet", "chain_s": 3, "moves": 56, "par": 8, "seed": 942374},  # 119
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "ic": 1, "chain": 7, "chain_s": 2, "par": 25, "seed": 1264480},  # 120 — финал зала
	# --- Зал 13 (121–130): Ледяная галерея — лёд: два удара ---
	{"rows": 3, "h2": 0.7, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "ice": 2, "ice_gem": 1, "par": 6, "seed": 3366979, "rest": true},  # 121 — вступление (отдых)
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "chest": 1, "ice": 2, "ice_gem": 2, "par": 14, "seed": 1175589},  # 122
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "goal": "chest", "ice": 4, "par": 15, "seed": 2544985},  # 123
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "bomb": 1, "ice": 2, "ice_gem": 3, "rise": 12, "par": 19, "seed": 3076549},  # 124
	{"rows": 3, "h2": 0.84, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "isl": 2, "ic": 1, "ice_gem": 2, "par": 8, "seed": 1094617, "rest": true},  # 125 — отдых
	{"rows": 3, "h2": 0.94, "c": 7, "deep": 3, "hang": 1, "h3": 1.16, "goal": "pet", "ice": 4, "moves": 54, "par": 8, "seed": 1521452},  # 126
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "well": 3, "ice": 3, "ice_gem": 3, "par": 13, "seed": 1005726},  # 127
	{"rows": 5, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "goal": "chest", "chain_s": 2, "ice": 3, "par": 14, "seed": 1327832},  # 128
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 6, "hang": 1, "h3": 1.86, "isl": 1, "bomb": 1, "chain": 1, "ice_gem": 4, "rise": 9, "par": 12, "seed": 1126293},  # 129
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 2.0, "well": 3, "bomb": 1, "ice": 4, "ice_gem": 4, "par": 23, "seed": 1238941},  # 130 — финал зала
	# --- Зал 14 (131–140): Морозные копи — лёд вместе с цепями и островками ---
	{"rows": 3, "h2": 0.86, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "isl": 2, "ic": 1, "ice_gem": 3, "par": 10, "seed": 2608337, "rest": true},  # 131 — отдых после финала
	{"rows": 4, "h2": 0.96, "c": 8, "deep": 3, "hang": 1, "h3": 1.24, "goal": "pet", "chain_s": 2, "ice": 3, "moves": 60, "par": 8, "seed": 1568966},  # 132
	{"rows": 5, "h2": 0.96, "c": 8, "deep": 5, "hang": 1, "h3": 1.94, "bomb": 2, "chain": 2, "ice_gem": 3, "par": 21, "seed": 2728904},  # 133
	{"rows": 4, "h2": 0.96, "c": 8, "deep": 5, "hang": 1, "h3": 1.94, "isl": 1, "goal": "chest", "ice": 4, "par": 9, "seed": 3155739},  # 134
	{"rows": 3, "h2": 0.86, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "chain": 1, "ice_gem": 2, "par": 8, "seed": 2116368, "rest": true},  # 135 — отдых
	{"rows": 4, "h2": 0.96, "c": 8, "deep": 5, "hang": 1, "h3": 1.94, "well": 3, "chest": 1, "ice": 2, "ice_gem": 4, "rise": 9, "par": 17, "seed": 1495913},  # 136
	{"rows": 4, "h2": 0.96, "c": 8, "deep": 3, "hang": 1, "h3": 1.24, "bomb": 1, "goal": "pet", "ice": 4, "moves": 48, "par": 14, "seed": 2551122},  # 137
	{"rows": 5, "h2": 0.96, "c": 8, "deep": 5, "hang": 2, "h3": 1.94, "chain": 3, "ice_gem": 3, "par": 17, "seed": 3082686},  # 138
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.94, "goal": "chest", "chain_s": 2, "ice": 5, "par": 14, "seed": 3509521},  # 139
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "isl": 2, "ic": 1, "bomb": 1, "chain": 2, "ice": 3, "ice_gem": 5, "par": 23, "seed": 3098524},  # 140 — финал зала
	# --- Зал 15 (141–150): Зелёный грот — лоза растёт, если её не срезать ---
	{"rows": 3, "h2": 0.7, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "vine": 1, "vine_every": 4, "par": 5, "seed": 3315901, "rest": true},  # 141 — вступление (отдых)
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "vine": 2, "vine_every": 2, "rise": 10, "par": 11, "seed": 3428549},  # 142
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "vine": 2, "vine_every": 3, "par": 15, "seed": 3541197},  # 143
	{"rows": 5, "h2": 0.98, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "chain": 2, "vine": 2, "vine_every": 3, "rise": 12, "par": 14, "seed": 2711284},  # 144
	{"rows": 3, "h2": 0.88, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "isl": 2, "ic": 1, "vine": 1, "vine_every": 3, "par": 9, "seed": 3557035, "rest": true},  # 145 — отдых
	{"rows": 4, "h2": 0.98, "c": 8, "deep": 5, "hang": 1, "h3": 1.72, "goal": "pet", "vine": 2, "vine_every": 3, "moves": 40, "par": 8, "seed": 1365645},  # 146
	{"rows": 4, "h2": 0.98, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "ice_gem": 2, "vine": 2, "vine_every": 2, "rise": 9, "par": 10, "seed": 3049228},  # 147
	{"rows": 5, "h2": 0.98, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "bomb": 1, "goal": "chest", "vine": 2, "vine_every": 3, "par": 13, "seed": 2428773},  # 148
	{"rows": 5, "h2": 0.98, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "well": 3, "vine": 3, "vine_every": 3, "par": 14, "seed": 2960337},  # 149
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "chain": 5, "vine": 3, "vine_every": 2, "par": 29, "seed": 1187863},  # 150 — финал зала
	# --- Зал 16 (151–160): Чаща — быстрая лоза вместе с цепями и льдом ---
	{"rows": 3, "h2": 0.9, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "isl": 1, "vine": 2, "vine_every": 2, "par": 6, "seed": 2243072, "rest": true},  # 151 — отдых после финала
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.8, "goal": "pet", "chain_s": 2, "vine": 2, "vine_every": 3, "moves": 60, "par": 16, "seed": 1203701},  # 152
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "ice_gem": 3, "vine": 2, "vine_every": 2, "rise": 12, "par": 19, "seed": 2782555},  # 153
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "chest", "vine": 3, "vine_every": 3, "par": 16, "seed": 3314119},  # 154
	{"rows": 3, "h2": 0.9, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "chain": 1, "vine": 1, "vine_every": 3, "par": 5, "seed": 3322038, "rest": true},  # 155 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "chest": 1, "chain": 3, "vine": 3, "vine_every": 2, "rise": 12, "par": 16, "seed": 1759022},  # 156
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 4, "hang": 1, "h3": 1.4, "goal": "pet", "ice": 2, "vine": 2, "vine_every": 2, "moves": 42, "par": 8, "seed": 2604773},  # 157
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "well": 3, "ice_gem": 2, "vine": 3, "vine_every": 2, "par": 19, "seed": 1670131},  # 158
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 2, "vine": 3, "vine_every": 2, "par": 17, "seed": 3144256},  # 159
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "chain": 3, "ice_gem": 2, "vine": 3, "vine_every": 2, "par": 30, "seed": 1476511},  # 160 — финал зала
	# --- Зал 17 (161–170): Светлячковая тропа — светлячки и цель «поймай светлячков» ---
	{"rows": 3, "h2": 0.7, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "goal": "fireflies", "ff": 2, "ff_every": 0, "par": 5, "seed": 2531720, "rest": true},  # 161 — вступление (отдых)
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chain": 2, "ff": 2, "ff_every": 4, "rise": 11, "par": 20, "seed": 2015994},  # 162
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "ff": 4, "ff_every": 4, "par": 10, "seed": 3175932},  # 163
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "ff": 4, "ff_every": 3, "rise": 10, "par": 14, "seed": 2764935},  # 164
	{"rows": 3, "h2": 0.92, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "ice_gem": 1, "ff": 2, "ff_every": 4, "par": 6, "seed": 2772854, "rest": true},  # 165 — отдых
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.48, "goal": "pet", "ff": 2, "ff_every": 4, "moves": 60, "par": 12, "seed": 3513876},  # 166
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "goal": "fireflies", "ff": 4, "ff_every": 3, "par": 12, "seed": 2369776},  # 167
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "ff": 2, "ff_every": 3, "par": 19, "seed": 1854050},  # 168
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chest": 1, "chain": 3, "ff": 3, "ff_every": 3, "par": 20, "seed": 3118717},  # 169
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "goal": "fireflies", "ice": 3, "ff": 7, "ff_every": 2, "par": 28, "seed": 1974617},  # 170 — финал зала
	# --- Зал 18 (171–180): Мерцающий лес — светлячки летают, всё вместе ---
	{"rows": 3, "h2": 0.94, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "ice_gem": 3, "ff": 2, "ff_every": 3, "par": 12, "seed": 2820368, "rest": true},  # 171 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "chain_s": 2, "ff": 4, "ff_every": 3, "par": 14, "seed": 1466810},  # 172
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.56, "goal": "pet", "vine": 1, "ff": 2, "ff_every": 3, "moves": 40, "par": 8, "seed": 1893645},  # 173
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 4, "ff_every": 2, "par": 17, "seed": 1482648},  # 174
	{"rows": 3, "h2": 0.94, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "vine": 1, "vine_every": 4, "ff": 2, "ff_every": 4, "par": 7, "seed": 1700025, "rest": true},  # 175 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 2, "ff": 3, "ff_every": 3, "par": 18, "seed": 3488337},  # 176
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "ice": 3, "ff": 5, "ff_every": 3, "par": 17, "seed": 2134779},  # 177
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chain": 3, "vine": 2, "vine_every": 3, "ff": 2, "ff_every": 3, "par": 21, "seed": 2561614},  # 178
	{"rows": 3, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.56, "goal": "pet", "ice": 2, "ff": 3, "ff_every": 3, "moves": 44, "par": 8, "seed": 3302636},  # 179
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "chain_s": 3, "vine": 1, "vine_every": 3, "ff": 7, "ff_every": 2, "par": 20, "seed": 2891639},  # 180 — финал зала
	# --- Зал 19 (181–190): Перекрёсток — всё вместе ---
	{"rows": 3, "h2": 0.96, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "chain": 3, "ice_gem": 2, "par": 12, "seed": 2690100, "rest": true},  # 181 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "vine": 2, "vine_every": 3, "ff": 6, "ff_every": 3, "par": 14, "seed": 2174374},  # 182
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 2, "ice": 3, "vine": 1, "vine_every": 3, "par": 16, "seed": 3229583},  # 183
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "chain": 3, "ice_gem": 2, "vine": 2, "vine_every": 3, "rise": 12, "par": 18, "seed": 2190212},  # 184
	{"rows": 3, "h2": 0.96, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "chain": 2, "ff": 1, "ff_every": 4, "par": 10, "seed": 2198131, "rest": true},  # 185 — отдых
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "pet", "chain_s": 2, "ice": 2, "vine": 1, "vine_every": 3, "moves": 40, "par": 12, "seed": 3672256},  # 186
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "chain_s": 2, "ice": 2, "ff": 5, "ff_every": 3, "par": 13, "seed": 2213969},  # 187
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "chest": 1, "chain": 3, "ice_gem": 3, "par": 21, "seed": 3583365},  # 188
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "vine": 2, "vine_every": 2, "ff": 2, "ff_every": 3, "par": 18, "seed": 2648723},  # 189
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "chain": 4, "ice_gem": 3, "vine": 2, "vine_every": 3, "par": 30, "seed": 3808661},  # 190 — финал зала
	# --- Зал 20 (191–200): Сердце глубин — всё вместе, финал главы ---
	{"rows": 3, "h2": 0.98, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "goal": "fireflies", "ice": 3, "vine": 1, "vine_every": 3, "ff": 5, "ff_every": 3, "par": 9, "seed": 2559832, "rest": true},  # 191 — отдых после финала
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 2, "ic": 1, "chain": 4, "ice_gem": 3, "rise": 12, "par": 20, "seed": 2148835},  # 192
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.6, "goal": "pet", "chain_s": 3, "vine": 2, "vine_every": 3, "moves": 56, "par": 14, "seed": 3099315},  # 193
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "ice": 4, "vine": 1, "vine_every": 3, "ff": 2, "ff_every": 3, "par": 16, "seed": 2688318},  # 194
	{"rows": 3, "h2": 0.98, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "chain": 2, "ice_gem": 1, "vine": 1, "vine_every": 4, "par": 11, "seed": 2486779, "rest": true},  # 195 — отдых
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "chain": 4, "ice_gem": 3, "ff": 2, "ff_every": 3, "par": 19, "seed": 1552137},  # 196
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "chain_s": 2, "vine": 2, "vine_every": 3, "ff": 6, "ff_every": 2, "par": 16, "seed": 3235720},  # 197
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.6, "bomb": 1, "goal": "pet", "ice": 3, "vine": 2, "vine_every": 3, "moves": 52, "par": 12, "seed": 3872013},  # 198
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 3, "ice": 3, "ff": 2, "ff_every": 3, "par": 13, "seed": 3042100},  # 199
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 0, "h3": 2.0, "well": 3, "chain": 4, "ice_gem": 4, "vine": 2, "vine_every": 2, "ff": 2, "ff_every": 3, "par": 31, "seed": 1583813},  # 200 — финал зала
]


## Строка уровня i главы (1..COUNT) — копия, её можно менять.
static func def(i: int) -> Dictionary:
	return LEVELS[clampi(i, 1, COUNT) - 1].duplicate(true)


## Полные параметры уровня i главы (со скоростью) — то же, что Levels.params(100 + i).
static func params(i: int) -> Dictionary:
	return load("res://scripts/levels.gd").params(100 + clampi(i, 1, COUNT))
