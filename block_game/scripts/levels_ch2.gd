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

## Уровней в главе
const COUNT := 100
## Главное препятствие каждого зала (для интерфейса глав и тестов): chain, ice, vine, ff, mix
const HALL_THEMES := ["chain", "chain", "ice", "ice", "vine", "vine", "ff", "ff", "mix", "mix"]

const LEVELS := [
	# --- Зал 11 (101–110): Цепной зал — цепи: кристалл в цепях освобождает только каскад или бомба ---
	{"rows": 3, "h2": 0.7, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "chain": 1, "par": 12, "seed": 799832, "rest": true},  # 101 — вступление (отдых)
	{"rows": 5, "h2": 0.9, "c": 7, "deep": 4, "hang": 1, "h3": 1.7, "chest": 1, "chain": 2, "par": 12, "seed": 807751},  # 102
	{"rows": 4, "h2": 0.9, "c": 7, "deep": 3, "hang": 1, "h3": 1.4, "goal": "pet", "chain_s": 2, "par": 20, "seed": 815670},  # 103
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 5, "hang": 2, "h3": 1.7, "chain": 3, "par": 12, "seed": 823589},  # 104
	{"rows": 3, "h2": 0.8, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "bomb": 1, "chain": 2, "par": 12, "seed": 831508, "rest": true},  # 105 — отдых
	{"rows": 4, "h2": 0.9, "c": 7, "deep": 4, "hang": 1, "h3": 1.7, "goal": "chest", "chain_s": 3, "par": 12, "seed": 839427},  # 106
	{"rows": 4, "h2": 0.9, "c": 7, "deep": 4, "hang": 1, "h3": 1.7, "bomb": 1, "chain": 3, "chain_s": 1, "par": 12, "seed": 847346},  # 107
	{"rows": 4, "h2": 0.9, "c": 7, "deep": 3, "hang": 1, "h3": 1.4, "bomb": 1, "goal": "pet", "chain_s": 2, "par": 20, "seed": 855265},  # 108
	{"rows": 5, "h2": 0.9, "c": 7, "deep": 4, "hang": 2, "h3": 1.7, "chest": 1, "chain": 4, "par": 12, "seed": 863184},  # 109
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 2, "h3": 2.0, "bomb": 1, "chain": 5, "chain_s": 2, "par": 12, "seed": 871103},  # 110 — финал зала
	# --- Зал 12 (111–120): Кузница каскадов — цепи, островки, колодцы ---
	{"rows": 3, "h2": 0.82, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "isl": 1, "chain": 3, "par": 12, "seed": 879022, "rest": true},  # 111 — отдых после финала
	{"rows": 5, "h2": 0.92, "c": 7, "deep": 4, "hang": 1, "h3": 1.78, "bomb": 1, "goal": "chest", "chain_s": 3, "par": 12, "seed": 886941},  # 112
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 4, "hang": 1, "h3": 1.78, "well": 3, "chain": 3, "chain_s": 2, "par": 12, "seed": 894860},  # 113
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 3, "hang": 1, "h3": 1.48, "isl": 1, "goal": "pet", "chain_s": 2, "par": 20, "seed": 902779},  # 114
	{"rows": 3, "h2": 0.82, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "isl": 2, "ic": 1, "chain": 2, "par": 12, "seed": 910698, "rest": true},  # 115 — отдых
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 3, "hang": 1, "h3": 1.48, "isl": 2, "ic": 1, "bomb": 2, "chain": 4, "par": 12, "seed": 918617},  # 116
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 5, "hang": 2, "h3": 1.78, "goal": "chest", "chain_s": 4, "par": 12, "seed": 926536},  # 117
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 4, "hang": 1, "h3": 1.78, "well": 3, "chest": 1, "chain": 4, "chain_s": 2, "par": 12, "seed": 934455},  # 118
	{"rows": 4, "h2": 0.92, "c": 7, "deep": 3, "hang": 1, "h3": 1.48, "isl": 1, "bomb": 1, "goal": "pet", "chain_s": 3, "par": 20, "seed": 942374},  # 119
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 2, "h3": 2.0, "isl": 1, "ic": 1, "bomb": 1, "chain": 6, "chain_s": 2, "par": 12, "seed": 950293},  # 120 — финал зала
	# --- Зал 13 (121–130): Ледяная галерея — лёд: два удара ---
	{"rows": 3, "h2": 0.7, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "ice": 2, "ice_gem": 1, "par": 12, "seed": 958212, "rest": true},  # 121 — вступление (отдых)
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "ice": 2, "ice_gem": 2, "par": 12, "seed": 966131},  # 122
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "goal": "chest", "ice": 4, "par": 12, "seed": 974050},  # 123
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "bomb": 1, "ice": 2, "ice_gem": 3, "par": 12, "seed": 981969},  # 124
	{"rows": 3, "h2": 0.84, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "isl": 2, "ic": 1, "ice_gem": 2, "par": 12, "seed": 989888, "rest": true},  # 125 — отдых
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 4, "hang": 1, "h3": 1.56, "goal": "pet", "ice": 4, "par": 20, "seed": 997807},  # 126
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "well": 3, "ice": 3, "ice_gem": 3, "par": 12, "seed": 1005726},  # 127
	{"rows": 5, "h2": 0.94, "c": 7, "deep": 5, "hang": 1, "h3": 1.86, "goal": "chest", "chain_s": 2, "ice": 3, "par": 12, "seed": 1013645},  # 128
	{"rows": 4, "h2": 0.94, "c": 7, "deep": 6, "hang": 1, "h3": 1.86, "isl": 1, "bomb": 1, "chain": 1, "ice_gem": 4, "par": 12, "seed": 1021564},  # 129
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 2.0, "well": 3, "bomb": 1, "ice": 4, "ice_gem": 4, "par": 12, "seed": 1029483},  # 130 — финал зала
	# --- Зал 14 (131–140): Морозные копи — лёд вместе с цепями и островками ---
	{"rows": 3, "h2": 0.86, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "isl": 2, "ic": 1, "ice_gem": 3, "par": 12, "seed": 1037402, "rest": true},  # 131 — отдых после финала
	{"rows": 4, "h2": 0.96, "c": 8, "deep": 4, "hang": 1, "h3": 1.64, "goal": "pet", "chain_s": 2, "ice": 3, "par": 20, "seed": 1045321},  # 132
	{"rows": 5, "h2": 0.96, "c": 8, "deep": 5, "hang": 1, "h3": 1.94, "bomb": 2, "chain": 2, "ice_gem": 3, "par": 12, "seed": 1053240},  # 133
	{"rows": 4, "h2": 0.96, "c": 8, "deep": 5, "hang": 1, "h3": 1.94, "isl": 1, "goal": "chest", "ice": 4, "par": 12, "seed": 1061159},  # 134
	{"rows": 3, "h2": 0.86, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "chain": 1, "ice_gem": 2, "par": 12, "seed": 1069078, "rest": true},  # 135 — отдых
	{"rows": 4, "h2": 0.96, "c": 8, "deep": 5, "hang": 1, "h3": 1.94, "well": 3, "chest": 1, "ice": 2, "ice_gem": 4, "par": 12, "seed": 1076997},  # 136
	{"rows": 4, "h2": 0.96, "c": 8, "deep": 4, "hang": 1, "h3": 1.64, "bomb": 1, "goal": "pet", "ice": 4, "par": 20, "seed": 1084916},  # 137
	{"rows": 5, "h2": 0.96, "c": 8, "deep": 5, "hang": 2, "h3": 1.94, "chain": 3, "ice_gem": 3, "par": 12, "seed": 1092835},  # 138
	{"rows": 5, "h2": 0.96, "c": 8, "deep": 5, "hang": 1, "h3": 1.94, "goal": "chest", "chain_s": 2, "ice": 5, "par": 12, "seed": 1100754},  # 139
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "isl": 2, "ic": 1, "bomb": 1, "chain": 2, "ice": 3, "ice_gem": 5, "par": 12, "seed": 1108673},  # 140 — финал зала
	# --- Зал 15 (141–150): Зелёный грот — лоза растёт, если её не срезать ---
	{"rows": 3, "h2": 0.7, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "vine": 1, "vine_every": 4, "par": 12, "seed": 1116592, "rest": true},  # 141 — вступление (отдых)
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "vine": 1, "vine_every": 3, "par": 12, "seed": 1124511},  # 142
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "vine": 2, "vine_every": 3, "par": 12, "seed": 1132430},  # 143
	{"rows": 5, "h2": 0.98, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "chain": 2, "vine": 2, "vine_every": 3, "par": 12, "seed": 1140349},  # 144
	{"rows": 3, "h2": 0.88, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "isl": 2, "ic": 1, "vine": 1, "vine_every": 3, "par": 12, "seed": 1148268, "rest": true},  # 145 — отдых
	{"rows": 4, "h2": 0.98, "c": 8, "deep": 5, "hang": 1, "h3": 1.72, "goal": "pet", "vine": 2, "vine_every": 3, "par": 20, "seed": 1156187},  # 146
	{"rows": 4, "h2": 0.98, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "ice_gem": 2, "vine": 2, "vine_every": 2, "par": 12, "seed": 1164106},  # 147
	{"rows": 5, "h2": 0.98, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "bomb": 1, "goal": "chest", "vine": 2, "vine_every": 3, "par": 12, "seed": 1172025},  # 148
	{"rows": 5, "h2": 0.98, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "well": 3, "vine": 3, "vine_every": 3, "par": 12, "seed": 1179944},  # 149
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "chain": 3, "vine": 3, "vine_every": 2, "par": 12, "seed": 1187863},  # 150 — финал зала
	# --- Зал 16 (151–160): Чаща — быстрая лоза вместе с цепями и льдом ---
	{"rows": 3, "h2": 0.9, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "isl": 1, "vine": 2, "vine_every": 2, "par": 12, "seed": 1195782, "rest": true},  # 151 — отдых после финала
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.8, "goal": "pet", "chain_s": 2, "vine": 2, "vine_every": 3, "par": 20, "seed": 1203701},  # 152
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "ice_gem": 3, "vine": 2, "vine_every": 2, "par": 12, "seed": 1211620},  # 153
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "chest", "vine": 3, "vine_every": 3, "par": 12, "seed": 1219539},  # 154
	{"rows": 3, "h2": 0.9, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "chain": 1, "vine": 1, "vine_every": 3, "par": 12, "seed": 1227458, "rest": true},  # 155 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "chest": 1, "chain": 3, "vine": 3, "vine_every": 2, "par": 12, "seed": 1235377},  # 156
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 5, "hang": 1, "h3": 1.8, "goal": "pet", "ice": 2, "vine": 2, "vine_every": 2, "par": 20, "seed": 1243296},  # 157
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "well": 3, "ice_gem": 2, "vine": 3, "vine_every": 2, "par": 12, "seed": 1251215},  # 158
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 2, "vine": 3, "vine_every": 2, "par": 12, "seed": 1259134},  # 159
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "chain": 3, "ice_gem": 2, "vine": 3, "vine_every": 2, "par": 12, "seed": 1267053},  # 160 — финал зала
	# --- Зал 17 (161–170): Светлячковая тропа — светлячки и цель «поймай светлячков» ---
	{"rows": 3, "h2": 0.7, "c": 5, "deep": 1, "hang": 1, "h3": 1.0, "goal": "fireflies", "ff": 2, "ff_every": 0, "par": 12, "seed": 1274972, "rest": true},  # 161 — вступление (отдых)
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chain": 2, "ff": 2, "ff_every": 4, "par": 12, "seed": 1282891},  # 162
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "ff": 4, "ff_every": 4, "par": 12, "seed": 1290810},  # 163
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 1, "goal": "fireflies", "ff": 3, "ff_every": 3, "par": 12, "seed": 1298729},  # 164
	{"rows": 3, "h2": 0.92, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "ice_gem": 1, "ff": 2, "ff_every": 4, "par": 12, "seed": 1306648, "rest": true},  # 165 — отдых
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.88, "goal": "pet", "ff": 2, "ff_every": 4, "par": 20, "seed": 1314567},  # 166
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "goal": "fireflies", "ff": 4, "ff_every": 3, "par": 12, "seed": 1322486},  # 167
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "ff": 2, "ff_every": 3, "par": 12, "seed": 1330405},  # 168
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chest": 1, "chain": 3, "ff": 3, "ff_every": 3, "par": 12, "seed": 1338324},  # 169
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 2, "h3": 2.0, "goal": "fireflies", "ice": 2, "ff": 5, "ff_every": 3, "par": 12, "seed": 1346243},  # 170 — финал зала
	# --- Зал 18 (171–180): Мерцающий лес — светлячки летают, всё вместе ---
	{"rows": 3, "h2": 0.94, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "ice_gem": 3, "ff": 2, "ff_every": 3, "par": 12, "seed": 1354162, "rest": true},  # 171 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "chain_s": 2, "ff": 4, "ff_every": 3, "par": 12, "seed": 1362081},  # 172
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.96, "goal": "pet", "vine": 1, "ff": 2, "ff_every": 3, "par": 20, "seed": 1370000},  # 173
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "goal": "fireflies", "ff": 4, "ff_every": 2, "par": 12, "seed": 1377919},  # 174
	{"rows": 3, "h2": 0.94, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "vine": 1, "vine_every": 4, "ff": 2, "ff_every": 4, "par": 12, "seed": 1385838, "rest": true},  # 175 — отдых
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 2, "ff": 3, "ff_every": 3, "par": 12, "seed": 1393757},  # 176
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "ice": 3, "ff": 5, "ff_every": 3, "par": 12, "seed": 1401676},  # 177
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "chain": 3, "vine": 2, "vine_every": 3, "ff": 2, "ff_every": 3, "par": 12, "seed": 1409595},  # 178
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 6, "hang": 1, "h3": 1.96, "goal": "pet", "ice": 2, "ff": 3, "ff_every": 3, "par": 20, "seed": 1417514},  # 179
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "chain_s": 3, "vine": 1, "vine_every": 3, "ff": 6, "ff_every": 2, "par": 12, "seed": 1425433},  # 180 — финал зала
	# --- Зал 19 (181–190): Перекрёсток — всё вместе ---
	{"rows": 3, "h2": 0.96, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "chain": 3, "ice_gem": 2, "par": 12, "seed": 1433352, "rest": true},  # 181 — отдых после финала
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "vine": 2, "vine_every": 3, "ff": 4, "ff_every": 3, "par": 12, "seed": 1441271},  # 182
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 2, "ice": 3, "vine": 1, "vine_every": 3, "par": 12, "seed": 1449190},  # 183
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "chain": 3, "ice_gem": 2, "vine": 2, "vine_every": 3, "par": 12, "seed": 1457109},  # 184
	{"rows": 3, "h2": 0.96, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "chain": 2, "ff": 1, "ff_every": 4, "par": 12, "seed": 1465028, "rest": true},  # 185 — отдых
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "pet", "chain_s": 2, "ice": 2, "vine": 1, "vine_every": 3, "par": 20, "seed": 1472947},  # 186
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "chain_s": 2, "ice": 2, "ff": 5, "ff_every": 3, "par": 12, "seed": 1480866},  # 187
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "chest": 1, "chain": 3, "ice_gem": 3, "par": 12, "seed": 1488785},  # 188
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "vine": 2, "vine_every": 2, "ff": 2, "ff_every": 3, "par": 12, "seed": 1496704},  # 189
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "chain": 4, "ice_gem": 3, "vine": 2, "vine_every": 3, "par": 12, "seed": 1504623},  # 190 — финал зала
	# --- Зал 20 (191–200): Сердце глубин — всё вместе, финал главы ---
	{"rows": 3, "h2": 0.98, "c": 6, "deep": 3, "hang": 1, "h3": 1.3, "goal": "fireflies", "ice": 3, "vine": 1, "vine_every": 3, "ff": 5, "ff_every": 3, "par": 12, "seed": 1512542, "rest": true},  # 191 — отдых после финала
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "isl": 2, "ic": 1, "chain": 4, "ice_gem": 3, "par": 12, "seed": 1520461},  # 192
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "pet", "chain_s": 3, "vine": 2, "vine_every": 3, "par": 20, "seed": 1528380},  # 193
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "ice": 4, "vine": 1, "vine_every": 3, "ff": 2, "ff_every": 3, "par": 12, "seed": 1536299},  # 194
	{"rows": 3, "h2": 0.98, "c": 6, "deep": 2, "hang": 1, "h3": 1.0, "chain": 2, "ice_gem": 1, "vine": 1, "vine_every": 4, "par": 12, "seed": 1544218, "rest": true},  # 195 — отдых
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "well": 3, "chain": 4, "ice_gem": 3, "ff": 2, "ff_every": 3, "par": 12, "seed": 1552137},  # 196
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "fireflies", "chain_s": 2, "vine": 2, "vine_every": 3, "ff": 6, "ff_every": 2, "par": 12, "seed": 1560056},  # 197
	{"rows": 4, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "bomb": 1, "goal": "pet", "ice": 3, "vine": 2, "vine_every": 3, "par": 20, "seed": 1567975},  # 198
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 1, "h3": 2.0, "goal": "chest", "chain_s": 3, "ice": 3, "ff": 2, "ff_every": 3, "par": 12, "seed": 1575894},  # 199
	{"rows": 5, "h2": 1.0, "c": 8, "deep": 7, "hang": 2, "h3": 2.0, "bomb": 1, "chain": 4, "ice_gem": 4, "vine": 2, "vine_every": 2, "ff": 2, "ff_every": 3, "par": 12, "seed": 1583813},  # 200 — финал зала
]


## Строка уровня i главы (1..COUNT) — копия, её можно менять.
static func def(i: int) -> Dictionary:
	return LEVELS[clampi(i, 1, COUNT) - 1].duplicate(true)


## Полные параметры уровня i главы (со скоростью) — то же, что Levels.params(100 + i).
static func params(i: int) -> Dictionary:
	return load("res://scripts/levels.gd").params(100 + clampi(i, 1, COUNT))
