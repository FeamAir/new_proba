extends SceneTree
## Робот-игрок для проверки уровней Cascado.
## Запуск (из корня репозитория):
##   godot --headless --path block_game -s tools/level_bot.gd -- --levels=1-100 --games=30 --seed=1 --tuck=1
## Параметры (все необязательные):
##   --levels=A-B   какие уровни гонять (по умолчанию 1-100)
##   --games=N      партий на уровень (по умолчанию 30)
##   --seed=S       зерно случайных фигур (один и тот же seed = одинаковые партии)
##   --max=N        предел фигур на партию (по умолчанию 200)
##   --look=1       смотреть и на следующую фигуру (сильнее, но в ~20 раз медленнее)
##   --csv=путь     дополнительно записать итог в CSV
##   --seeds=K      режим подбора раскладки: для каждого уровня пробует K зёрен
##                  (zerno = n*7919+13 + k*104729) и пишет в CSV строку на каждое
##   --k0=K         с какого k начинать перебор зёрен (по умолчанию 0)
##   --set=a:1,b:2  временно заменить поля строки таблицы (например --set=hang:1,rows:3;
##                  0.18: и строки — --set=goal:pet,bomb:0)
##   --tuck=1       кроме бросков сверху пробовать «подсунуть» фигуру: опустить до упора
##                  и сдвинуть вбок на 1–3 клетки (под островок камня, уровни 51+);
##                  так играет человек, в ~2 раза медленнее. Уровни 51–100 настроены с --tuck=1
##   --err=E        «человек с ошибками»: с вероятностью E×(0,9 с / интервал падения) фигура
##                  ложится на колонку левее или правее лучшей (промах пальцем). Так на робота
##                  влияет скорость: при E=0.05 на ступени 1 промах в 5% фигур, на ступени 21 — в ~17%
##   --pace=S       секунд на фигуру у модели игрока (по умолчанию 3.0): время в уровне = фигур × S,
##                  от него разгон скорости (Levels.speed_at: база зала + ступень за каждые ramp секунд).
##                  Время каскадов не считается, как и в игре. Скорость влияет на робота через --err и --rush
##   --rush=1       0.18 (финальная подстройка, по умолчанию включено при --err > 0): «спешка». Игроку
##                  нужно pace×(0,6…1,4) с на решение, а фигура сама падает: до приземления в выбранном
##                  месте у него (рядов падения × интервал + 0,5 с задержки) секунд. Не успевает —
##                  торопится (решает за время × --hurry, по умолчанию 0.6) и кладёт лучшую из фигур,
##                  что успевают долететь до места (обычно ниже по полю); не успевает и так — фигура падает почти там, где появилась
##                  (сдвиг до 1 колонки). Время в уровне тогда — сколько фигура падала. Так быстрый
##                  разгон наказывает медленного игрока. --rush=0 — прежняя модель (время = фигур × pace)
##   --fuzz=F       0.19: «оценка на глаз»: к оценке каждого хода добавляется случайный шум (нормальный,
##                  сигма F; для сравнения: кристалл = 1000, линия = 40). Человек не просчитывает каскады
##                  и не всегда видит лучший ход — с --err/--rush робот всё ещё играет почти идеально
##                  (3 звезды по старым нормам в ~50% побед при любом --err), а живые тестировщики почти
##                  всегда получали 1 звезду. Шум снижает и число побед: выигрываются в основном лёгкие партии,
##                  поэтому доля 3 звёзд среди побед с --fuzz даже растёт — для подбора норм он не годится
##   --slack=S      0.19: «живой игрок тратит в S раз больше фигур, чем робот»: звёзды в таблице и в итоге
##                  считаются по ceil(фигур × S) (сама партия не меняется). Под отзыв закрытого теста
##                  («почти всегда 1 звезда» по прежним нормам — у «человека» --err=0.05 это ~75% побед на 1★)
##                  подобрано S=2. Нормы звёзд 0.19 (scripts/star_goal.gd) подобраны с
##                  --tuck=1 --err=0.05 --pace=3 и --pace=6 при --slack=2; итог печатается и по прежним нормам
## Версия 0.18: зёрна подобраны с --tuck=1 --err=0.05 --pace=3 (режим «человек», со «спешкой») и
## проверены --pace=6 («медленный»), par — по «хорошей игре» (--tuck=1 без ошибок) вместе с «человеком». В таблице есть столбцы стартовой заполненности: клеток% и высота%
## (самая верхняя занятая клетка, считая островки и висячие блоки).
## Без --err робот ставит фигуры мгновенно и без ошибок: скорость падения на него не влияет.
## 0.18: робот знает новинки (scripts/specials.gd): взрыв кристалла-бомбы 3×3 и цепочку бомб,
## кротёнка (не исчезает при очистке, цель — нижний ряд) и янтарный тайник (2×2 падает целиком,
## цель — все 4 клетки). Оценка хода: на уровне «кротёнок» — глубина зверька и заполненность
## рядов под ним, на уровне «тайник» — исчезнувшие клетки тайника и заполненность его рядов;
## кристаллы там — только очки. Столбец «цель» в таблице: crystals / pet / chest, «бомб» — взрывов за партию.
## 0.21: умение героя (scripts/hero_skill.gd). Робот приёмом НЕ пользуется (par считается без него),
## но считает, сколько раз за партию шкала заполнилась бы, если тратить её сразу (шкала обнуляется без
## действия на поле): строка «умение героя» в итоге — приёмов за партию, за победу и доля партий с приёмом.
## --skill=line,x2,x3,bomb — подобрать деления за звенья (по умолчанию — как в игре, HeroSkill.GAINS).
## 0.21: кротёнок идёт к норке (scripts/pet_walk.gd). После каждой фигуры и её каскадов робот, как игра,
## делает шаг кротёнка (PetWalk.step_resolve), затем прогнозирует его путь без новых фигур на PET_LOOK
## шагов (PetWalk.forecast): дойдёт сам до норки за оставшийся запас — польза W_GOAL минус шаги; иначе —
## штраф W_PET за «расстояние» (колонки до стены с норкой + 1,5 × ряды до ряда норки) в лучшей точке пути.
## Так робот засыпает ямы на пути (мост), ставит ступеньку к норке (лесенка) и не строит перед кротёнком
## стенку в 2 клетки. Уровень с кротёнком проигрывается, когда кончился запас фигур (game.gd pet_moves).
## Для подбора par: --set=moves:200 (запас без предела), --set=side:-1,door:3 — сторона и ряд норки.
## --trace=1 — поле после каждой фигуры (K — кротёнок, < > — норка).
## 0.22: препятствия Главы 2 (scripts/obstacles.gd) — робот разыгрывает их через Specials.resolve, как игра:
## цепь рвётся каскадом или взрывом (простая очистка оставляет камень/кристалл), лёд — два удара, лоза исчезает
## от удара, светлячок ловится очисткой. Оценка хода: цель "fireflies" — пойманные светлячки (как кристаллы) и
## заполненность их рядов; кристаллы в цепях / во льду — тоже «ряды цели»; лоза — штраф W_VINE за клетку и бонус,
## если ход задел лозу (она не вырастет). Рост лозы и полёт светлячков делает игра после каждой фигуры.
## --endless=1 — «Бесконечные глубины» (scripts/endless.gd): --games забегов, итог — глубина (среднее, медиана,
## четверти) и доля забегов с бронзой/серебром/золотом (Endless.MEDALS); закон яруса робот выбирает случайно
## (--pick=N — всегда N-й из предложенных). Предел фигур на забег — --max (по умолчанию для забега 3000).
## 0.23: «Страж зала» (scripts/guardian.gd) — на 10-м уровне зала цель — здоровье стража. Робот считает урон хода так же,
## как игра (Specials.resolve → "dmg": ряды × звено, взрывы, кристаллы и светлячки), ценит его W_DMG за единицу и W_BREAK,
## если ход сбивает подготовленный удар (набранный за подготовку урон доходит до need). Удары делает игра после фигуры;
## цель удара робот не учитывает (как невнимательный игрок). Строка «страж» в итоге — ударов и сбитых ударов за партию.
## 0.23: «Растущий камень» (scripts/rise.gd, поле "rise" строки уровня): подъём делает игра после фигуры; робот держит
## безопасную высоту на ряд ниже (на два, когда до подъёма Rise.WARN фигуры) и перед самым подъёмом не оставляет
## блоков в верхнем ряду (иначе поражение). Подбор: --set=rise:N (rise_gem:0 — ряды без кристаллов); --rpad=a,b — на сколько
## рядов ниже держать безопасную высоту всегда и перед подъёмом (по умолчанию 1,1; на победы почти не влияет).
## 0.25: угли и гейзеры Главы 3 (scripts/obstacles3.gd) — робот разыгрывает их через Specials.resolve (уголёк тушится,
## гейзер засыпается любым ударом); огонь и извержения делает игра после фигуры. Оценка хода: цель "embers" — потушенные
## угли (как кристаллы, W_GOAL) и заполненность их рядов, победа — когда на поле не осталось углей; гейзер на поле —
## штраф W_GEYSER (робот старается его засыпать).
## 0.26: луны и метеориты Главы 4 (scripts/obstacles4.gd) — тоже через Specials.resolve (полная луна разбивается ударом,
## тёмная — только взрывом; метеорит — любым ударом); смена фаз и звездопад — в игре после фигуры. Оценка хода: цель
## "moons" — разбитые луны (W_GOAL) и заполненность рядов с ПОЛНЫМИ лунами (фазу робот видит, но не ждёт её),
## победа — когда лун не осталось; метеорит на поле — штраф W_METEOR.
## Прогресс игрока (user://save.cfg) сохраняется до прогона и возвращается после (при одновременных
## прогонах и при прерывании — проверьте сохранение сами: победа робота записывает save.cfg).

const SAVE := "user://save.cfg"
const Gravity := preload("res://scripts/gravity.gd")
const Specials := preload("res://scripts/specials.gd")
const Levels := preload("res://scripts/levels.gd")
const StarGoal := preload("res://scripts/star_goal.gd")  # 0.19: нормы звёзд (для --slack и итога)
const PetWalk := preload("res://scripts/pet_walk.gd")  # 0.21: шаг кротёнка к норке
const Obstacles := preload("res://scripts/obstacles.gd")  # 0.22: цепи, лёд, лоза, светлячки
const Endless := preload("res://scripts/endless.gd")  # 0.22: «Бесконечные глубины»
const Guardian := preload("res://scripts/guardian.gd")  # 0.23: «Страж зала»
const Rise := preload("res://scripts/rise.gd")  # 0.23: «Растущий камень»
# Номера фигур в расчётах робота — заведомо больше игровых, чтобы не совпасть.
const SIM_ID := 1000000

var G  # экземпляр игры
var COLS := 8
var ROWS := 14
var EMPTY := -1
var CRYSTAL := 8

# Веса оценки положения
const W_CRYSTAL := 1000.0
const W_LINE := 40.0
const W_HOLE := 45.0
const W_HEIGHT := 3.0
const W_BUMP := 4.0
const W_TOP := 25.0      # штраф за каждую клетку выше безопасной высоты
const SAFE_H := 8
const W_CROW := 2.0      # бонус за заполненность рядов с кристаллами (и рядов цели)
const W_GOAL := 1000.0   # 0.18: ряд глубже для кротёнка / клетка тайника — как кристалл
const W_SIDE := 60.0     # 0.18: кристалл на уровне с другой целью — только очки
const W_PET := 250.0     # 0.21: за единицу «расстояния» кротёнка до норки (PetWalk.forecast cost)
const PET_LOOK := 24     # 0.21: на сколько шагов вперёд робот прогнозирует путь кротёнка
const W_VINE := 30.0     # 0.22: за каждую клетку лозы на поле
const W_VINE_CUT := 40.0 # 0.22: ход задел лозу — в этот ход она не вырастет
const W_DMG := 250.0     # 0.23: за единицу урона стражу зала
const W_BREAK := 400.0   # 0.23: ход сбивает подготовленный удар стража
const W_GEYSER := 60.0   # 0.25: за каждый гейзер на поле
const W_METEOR := 60.0   # 0.26: за каждый метеорит на поле

var look := false
var tuck := false
var err := 0.0
var pace := 3.0
var rush := false
var fuzz := 0.0       # 0.19: --fuzz, шум в оценке хода
var seek := 1.0       # 0.19: --seek, насколько робот «охотится» за целью уровня
var slack := 1.0      # 0.19: --slack, во сколько раз больше фигур тратит живой игрок (только для звёзд)
var hurry := 0.6
var trace := false    # 0.21: --trace=1, поле после каждой фигуры
var spent := 0.0      # модельное время, потраченное на последнюю фигуру (секунды)
var rushed_n := 0     # фигур, положенных в спешке (за прогон)
var panic_n := 0      # фигур, упавших почти на месте появления (за прогон)
var placed_n := 0
var set_fields := {}
var mismatches := 0
var pick := -1        # 0.22: --pick=N — какой закон яруса выбирать в забеге (-1 — случайно)
var rise_pad := 0     # 0.23: «Растущий камень» — на сколько рядов ниже держать безопасную высоту
var rise_now := false # 0.23: после этой фигуры поднимется ряд — блок в верхнем ряду = поражение
var rpad := [1, 1]    # 0.23: --rpad=a,b — безопасная высота ниже на a рядов всегда и ещё на b перед подъёмом


func _initialize() -> void:
	var args := {"endless": "0", "pick": "-1", "skill": "", "levels": "1-100", "games": "30", "seed": "1", "max": "200", "look": "0", "csv": "", "seeds": "0", "dump": "0", "set": "", "k0": "0", "tuck": "0", "err": "0", "pace": "3.0", "rush": "", "hurry": "0.6", "fuzz": "0", "seek": "1", "slack": "1"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	var lv := String(args.levels).split("-")
	var l_from := int(lv[0])
	var l_to := int(lv[1]) if lv.size() > 1 else l_from
	var games := int(args.games)
	var base_seed := int(args.seed)
	var max_pieces := int(args.max)
	look = args.look == "1"
	tuck = args.tuck == "1"
	err = float(args.err)
	pace = float(args.pace)
	fuzz = float(args.fuzz)
	seek = float(args.seek)
	slack = float(args.slack)
	rush = (args.rush == "1") if args.rush != "" else err > 0.0
	hurry = float(args.hurry)
	trace = args.get("trace", "0") == "1"
	if args.has("rpad"):
		rpad = Array(String(args.rpad).split(",")).map(func(v): return int(v))
	for kv in String(args.set).split(",", false):
		var pr: PackedStringArray = kv.split(":")
		var val = (float(pr[1]) if pr[1].contains(".") else int(pr[1])) if pr[1].is_valid_float() else pr[1]  # 0.18: и строки (goal:pet)
		set_fields[pr[0]] = val

	# --- бережём сохранение игрока ---
	var had_save := FileAccess.file_exists(SAVE)
	var save_bytes := PackedByteArray()
	if had_save:
		save_bytes = FileAccess.get_file_as_bytes(SAVE)

	G = load("res://scripts/game.gd").new()
	root.add_child(G)
	G.tut.enabled = false     # 0.9: без обучения и без счётчика попыток
	if args.skill != "":  # 0.21: --skill=line,x2,x3,bomb — другие деления шкалы умения (для подбора)
		var sv := String(args.skill).split(",")
		G.skill.table = {"line": int(sv[0]), "x2": int(sv[1]), "x3": int(sv[2]), "bomb": int(sv[3])}
	G.assist.track = false
	G.meta.lantern = 0        # 0.21: без бонусов «Фонаря Уха» и бустера из сохранения игрока
	G.meta.boost_next = ""
	COLS = G.COLS
	ROWS = G.ROWS
	EMPTY = G.EMPTY
	CRYSTAL = G.CRYSTAL

	var lines: Array = []
	pick = int(args.pick)
	if args.endless == "1":  # 0.22: «Бесконечные глубины»
		var emax := 3000
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--max="):
				emax = int(a.substr(6))
		_endless_runs(games, base_seed, emax, args.csv)
		_restore(had_save, save_bytes)
		return
	if int(args.seeds) > 0:
		_seed_search(l_from, l_to, games, base_seed, max_pieces, int(args.seeds), args.csv, int(args.k0))
		_restore(had_save, save_bytes)
		return
	var header := "lvl | цель бомб | ряды крист par | клеток% высота% | интервал | побед% | фигур(побед) | 1*/2*/3* % | цепь ср | каскад% | макс цепь | медиана | par~40% | партий с каскадом% | партий с ×3+% | самая длинная"
	print(header)
	lines.append("level,goal,bombs_per_game,rows,crystals,par,fill_cells_pct,fill_height_pct,fall_interval,win_pct,avg_pieces_win,avg_pieces_all,star1_pct,star2_pct,star3_pct,avg_chain,cascade_pct,avg_max_chain,median_pieces,suggested_par,cascade_games_pct,chain3_games_pct,top_chain")
	var t0 := Time.get_ticks_msec()
	var c3_total := 0
	var c4_total := 0
	var top_chain := 0
	var games_total := 0
	var st_new := [0, 0, 0, 0]  # 0.19: звёзды всех побед — по нормам 0.19 (StarGoal.stars)
	var st_old := [0, 0, 0, 0]  # 0.19: и по прежним нормам (par и int(par × 1,4)) — для сравнения
	var sk := {"uses": 0, "games_with": 0, "win_uses": 0, "wins": 0, "earned": 0, "pieces": 0}  # 0.21: умение героя
	G.level_override = set_fields.duplicate()
	for n in range(l_from, l_to + 1):
		var wins := 0
		var pieces_win := 0
		var pieces_all := 0
		var st := [0, 0, 0, 0]
		var clears := 0
		var chain_sum := 0
		var cascades := 0
		var casc_games := 0
		var c3_games := 0
		var maxchain_sum := 0
		var lvl_top := 0
		var rows_n := 0
		var fill := [0.0, 0.0]
		var plist: Array = []
		var booms := 0
		var gstat := [0, 0, 0]  # 0.23: ударов стража, сбитых, партий-боёв
		for gi in games:
			seed(base_seed * 100003 + n * 1009 + gi)
			G.start_level(n)
			if gi == 0:
				rows_n = _stone_rows()
				fill = _fill()
			var r := _play(max_pieces)
			booms += G.bombs_blown
			if G.goal == Guardian.GOAL:
				gstat[0] += int(G.guard.hits)
				gstat[1] += int(G.guard.broke)
				gstat[2] += 1
			sk.uses += r.skill_uses
			sk.earned += G.skill_earned
			sk.pieces += r.pieces
			if r.skill_uses > 0:
				sk.games_with += 1
			if r.win:
				sk.wins += 1
				sk.win_uses += r.skill_uses
			pieces_all += r.pieces
			chain_sum += r.chain_sum
			clears += r.clears
			cascades += r.cascades
			maxchain_sum += r.max_chain
			if r.max_chain >= 2:
				casc_games += 1
			if r.max_chain >= 3:
				c3_games += 1
				c3_total += 1
			if r.max_chain >= 4:
				c4_total += 1
			top_chain = maxi(top_chain, r.max_chain)
			lvl_top = maxi(lvl_top, r.max_chain)
			games_total += 1
			if r.win:
				wins += 1
				pieces_win += r.pieces
				plist.append(r.pieces)
				var used := ceili(r.pieces * slack - 0.0001)  # 0.19: --slack (при 1 — как в игре)
				var sn: int = r.stars if slack == 1.0 else StarGoal.stars(G.par, used)
				st[sn] += 1
				st_new[sn] += 1
				st_old[3 if used <= G.par else (2 if used <= int(G.par * 1.4) else 1)] += 1
		var w := maxi(wins, 1)
		plist.sort()
		var med: int = plist[plist.size() / 2] if plist.size() > 0 else 0
		# предложение par: 3 звезды примерно в 40% побед робота
		var sug: int = plist[int(plist.size() * 0.4)] if plist.size() > 0 else 0
		var row := [n, rows_n, G.crystals_total, G.par, fill[0], fill[1], G.fall_interval(),
			100.0 * wins / games, float(pieces_win) / w, float(pieces_all) / games,
			100.0 * st[1] / w, 100.0 * st[2] / w, 100.0 * st[3] / w,
			float(chain_sum) / maxi(clears, 1), 100.0 * cascades / maxi(clears, 1), float(maxchain_sum) / games, med, sug,
			100.0 * casc_games / games, 100.0 * c3_games / games, lvl_top]
		print("%3d | %-8s %.1f | %2d %2d %3d | %3.0f %3.0f | %.2fs | %5.0f | %6.1f | %3.0f/%3.0f/%3.0f | %.2f | %4.1f | %.2f | %3d | %3d | %3.0f | %3.0f | ×%d" % [
			row[0], G.goal, float(booms) / games, row[1], row[2], row[3], row[4], row[5], row[6], row[7], row[8], row[10], row[11], row[12], row[13], row[14], row[15], row[16], row[17], row[18], row[19], row[20]])
		if gstat[2] > 0:
			print("    страж %s: здоровье %d, удар раз в %d, сбить %d; ударов за партию %.2f, сбито %.2f" % [G.guard.id, G.guard.max, G.guard.every, G.guard.need,
				float(gstat[0]) / gstat[2], float(gstat[1]) / gstat[2]])
		if args.get("dump", "") == "1":
			print("PIECES %d %s" % [n, ",".join(plist.map(func(v): return str(v)))])
		lines.append(("%d,%s,%.2f," % [n, G.goal, float(booms) / games]) + "%d,%d,%d,%.1f,%.1f,%.3f,%.1f,%.2f,%.2f,%.1f,%.1f,%.1f,%.3f,%.1f,%.3f,%d,%d,%.1f,%.1f,%d" % row.slice(1))
	print("партий с цепочкой ×3 и больше: %d из %d (%.1f%%), ×4 и больше: %d, самая длинная цепочка: ×%d" % [
		c3_total, games_total, 100.0 * c3_total / maxi(games_total, 1), c4_total, top_chain])
	var wt := maxi(st_new[1] + st_new[2] + st_new[3], 1)
	print("звёзды всех побед (%d), 1*/2*/3*: нормы 0.19 %.0f/%.0f/%.0f %%, прежние нормы %.0f/%.0f/%.0f %%" % [wt,
		100.0 * st_new[1] / wt, 100.0 * st_new[2] / wt, 100.0 * st_new[3] / wt,
		100.0 * st_old[1] / wt, 100.0 * st_old[2] / wt, 100.0 * st_old[3] / wt])
	print("умение героя: приёмов за партию %.2f, за победу %.2f, партий хотя бы с одним приёмом %.0f%%, делений за партию %.1f, фигур на приём %.1f" % [
		float(sk.uses) / maxi(games_total, 1), float(sk.win_uses) / maxi(sk.wins, 1), 100.0 * sk.games_with / maxi(games_total, 1),
		float(sk.earned) / maxi(games_total, 1), float(sk.pieces) / maxi(sk.uses, 1)])
	print("время: %.1f с, несовпадений хода: %d" % [(Time.get_ticks_msec() - t0) / 1000.0, mismatches])
	if rush:
		print("спешка: %.1f%% фигур, упали на месте: %.1f%%" % [100.0 * rushed_n / maxi(placed_n, 1), 100.0 * panic_n / maxi(placed_n, 1)])
	if args.csv != "":
		var f := FileAccess.open(args.csv, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
			f.close()

	_restore(had_save, save_bytes)


## 0.22: забеги «Бесконечных глубин»: глубина каждого забега, итог и доли медалей.
func _endless_runs(games: int, base_seed: int, max_pieces: int, csv: String) -> void:
	var t0 := Time.get_ticks_msec()
	var depths: Array = []
	var pieces := 0
	var medals := [0, 0, 0]
	var out: Array = ["run,depth_m,pieces,tier,twists"]
	for gi in games:
		seed(base_seed * 100003 + 777 + gi)
		Endless.start(G, base_seed * 1000 + gi)
		var r := _play(max_pieces)
		var m := Endless.depth(G.deep)
		depths.append(m)
		pieces += r.pieces
		for i in 3:
			if m >= Endless.MEDALS[i]:
				medals[i] += 1
		var line := "%d,%d,%d,%d,%s" % [gi, m, r.pieces, int(G.deep.tier), str(G.deep.tw).replace(",", ";")]
		out.append(line)
		print("забег %d: %d м, фигур %d, ярус %d, законы %s" % [gi, m, r.pieces, int(G.deep.tier) + 1, str(G.deep.tw)])
	depths.sort()
	var n := maxi(depths.size(), 1)
	var mean := 0.0
	for d in depths:
		mean += d
	mean /= n
	print("глубина: среднее %.0f м, медиана %d, четверти %d / %d, лучший %d; фигур на забег %.0f" % [mean, depths[n / 2], depths[n / 4], depths[n * 3 / 4], depths[-1], float(pieces) / n])
	print("медали (%s м): бронза %.0f%%, серебро %.0f%%, золото %.0f%%" % [str(Endless.MEDALS), 100.0 * medals[0] / n, 100.0 * medals[1] / n, 100.0 * medals[2] / n])
	print("время: %.1f с" % ((Time.get_ticks_msec() - t0) / 1000.0))
	if csv != "":
		var f := FileAccess.open(csv, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(out) + "\n")
			f.close()


func _restore(had_save: bool, save_bytes: PackedByteArray) -> void:
	# --- возвращаем сохранение как было ---
	if had_save:
		var f2 := FileAccess.open(SAVE, FileAccess.WRITE)
		f2.store_buffer(save_bytes)
		f2.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	G.free()
	quit(0)


## Стартовая заполненность поля: [доля занятых клеток %, высота самой верхней занятой клетки %].
## Считается до помощи «Подсказка кристалла» (робот её не берёт).
func _fill() -> Array:
	var filled := 0
	var top := ROWS
	for i in G.board.size():
		if G.board[i] != EMPTY:
			filled += 1
			top = mini(top, i / COLS)
	return [100.0 * filled / (COLS * ROWS), 100.0 * (ROWS - top) / ROWS]


func _stone_rows() -> int:
	# ряды камня: в них не больше двух дыр (висячие блоки над камнем не считаются)
	var n := 0
	for y in ROWS:
		var k := 0
		for x in COLS:
			if G.board[y * COLS + x] in [G.STONE, CRYSTAL, G.BOMB, G.CHEST] or Obstacles.ALL.has(G.board[y * COLS + x]):
				k += 1
		if k >= COLS - 2:
			n += 1
	return n


# Одна партия. Возвращает итог.
func _play(max_pieces: int) -> Dictionary:
	var res := {"win": false, "pieces": 0, "stars": 0, "clears": 0, "chain_sum": 0, "cascades": 0, "max_chain": 0, "skill_uses": 0}
	var lp: Dictionary = Levels.params(G.level)
	lp.merge(G.level_override, true)
	var t_model := 0.0
	var endless: bool = G.mode == Endless.MODE
	while G.state == G.State.PLAYING and G.has_piece and G.pieces_used < max_pieces:
		if Endless.holds(G):  # 0.22: выбор закона яруса
			Endless.choose(G, pick if pick >= 0 else randi() % G.deep.pick.size())
		# разгон внутри уровня: модельное время (без --rush — уже поставленные фигуры × pace);
		# 0.22: в забеге скорость задаёт ярус (Endless.speed_of)
		if not endless:
			G.speed_step = Levels.speed_at(int(lp.base), float(lp.ramp), t_model if rush else G.pieces_used * pace)
		spent = pace
		var best := _choose()
		t_model += spent
		placed_n += 1
		if best.is_empty():
			G.hard_drop()
		else:
			_execute(best)
		var guard := 0
		while (G.state == G.State.CLEARING or G.state == G.State.SETTLE) and guard < 1000:
			G.step(0.05)
			guard += 1
		if trace:
			_trace_board()
		if G.chain > 0:
			res.clears += 1
			res.chain_sum += G.chain
			if G.chain >= 2:
				res.cascades += 1
			res.max_chain = maxi(res.max_chain, G.chain)
		if G.skill_charge >= G.HeroSkill.MAX and G.state == G.State.PLAYING:
			res.skill_uses += 1  # 0.21: «приём» без действия — шкала сразу тратится
			G.skill_charge = 0
	res.pieces = G.pieces_used
	if G.state == G.State.WIN:
		res.win = true
		res.stars = G.last_stars
	return res


## 0.21: --trace=1 — поле после каждой фигуры (K — кротёнок, < или > — норка, # — камень, цифры — фигуры).
func _trace_board() -> void:
	print("фигура %d, кротёнок смотрит %s, состояние %d" % [G.pieces_used, "←" if G.pet_dir < 0 else "→", G.state])
	for y in ROWS:
		var s := "<" if (G.pet_side < 0 and y == G.pet_door) else "|"
		for x in COLS:
			var v: int = G.board[y * COLS + x]
			s += "." if v == EMPTY else ("K" if v == G.PET else ("#" if v == G.STONE else ("*" if v == CRYSTAL else ("B" if v == G.BOMB else
				({12: "c", 13: "C", 14: "i", 15: "j", 16: "I", 17: "J", 18: "V", 19: "F", 20: "E", 21: "G", 22: "m", 23: "M", 24: "T"}.get(v, str(v)) if v >= 12 else str(v))))))
		s += ">" if (G.pet_side > 0 and y == G.pet_door) else "|"
		print(s)


func _rotations(t: int) -> Array:
	var out: Array = []
	var cells: Array = G.SHAPES[t].cells.duplicate()
	var n: int = G.SHAPES[t].box
	var count := 1 if n == 0 else 4
	for r in count:
		out.append(cells)
		var rot: Array = []
		for c in cells:
			rot.append(Vector2i(n - 1 - c.y, c.x))
		cells = rot
	return out


func _fits(b: PackedInt32Array, cells: Array, pos: Vector2i) -> bool:
	for c in cells:
		var x: int = c.x + pos.x
		var y: int = c.y + pos.y
		if x < 0 or x >= COLS or y >= ROWS:
			return false
		if y >= 0 and b[y * COLS + x] != EMPTY:
			return false
	return true


# Все конечные положения фигуры: [{rot, x, board, ids, crystals, lines, chain, top_out}]
func _placements(b: PackedInt32Array, ids: PackedInt32Array, t: int, start_y: int, new_id: int) -> Array:
	var out: Array = []
	var seen := {}
	var rots := _rotations(t)
	for r in rots.size():
		var cells: Array = rots[r]
		for ox in range(-3, COLS + 1):
			var p := Vector2i(ox, start_y)
			if not _fits(b, cells, p):
				continue
			while _fits(b, cells, p + Vector2i(0, 1)):
				p.y += 1
			var finals: Array = [[p, p]]
			if tuck:
				# «подсунуть» фигуру: опустить до упора и сдвинуть вбок на 1–3 клетки
				# (под островок камня или под нависание), затем уронить дальше
				for dir in [-1, 1]:
					var q := p
					for st in 3:
						if not _fits(b, cells, q + Vector2i(dir, 0)):
							break
						q.x += dir
						var f := q
						while _fits(b, cells, f + Vector2i(0, 1)):
							f.y += 1
						finals.append([f, Vector2i(q.x, p.y)])
			for fin in finals:
				var key := "%d,%d,%d" % [r, fin[0].x, fin[0].y]
				if seen.has(key):
					continue
				seen[key] = true
				out.append(_make(b, ids, t, cells, r, ox, fin[0], fin[1], p.y, new_id))
	return out


func _make(b: PackedInt32Array, ids: PackedInt32Array, t: int, cells: Array, r: int, ox: int, p: Vector2i, slide: Vector2i, rest_y: int, new_id: int) -> Dictionary:
	var nb := b.duplicate()
	var nids := ids.duplicate()
	var top_out := false
	for c in cells:
		var y: int = c.y + p.y
		if y < 0:
			top_out = true
		else:
			nb[y * COLS + c.x + p.x] = t
			nids[y * COLS + c.x + p.x] = new_id
	var sim := _resolve(nb, nids)
	var out := {"rot": r, "x": ox, "tx": slide.x, "ty": rest_y, "board": nb, "ids": nids, "crystals": sim.crystals, "lines": sim.lines,
		"chain": sim.chain, "chest": sim.chest, "ff": sim.ff, "ember": sim.ember, "moon": sim.moon, "vine_cut": sim.vine_cut, "dmg": sim.dmg, "top_out": top_out, "home": false, "home_in": -1, "pet_cost": 0.0}
	if G.goal == "pet" and not top_out:
		# 0.21: после фигуры и каскадов кротёнок шагает (PetWalk), затем прогноз: дойдёт ли он сам до норки
		# за оставшиеся фигуры и насколько близко подойдёт (колонки до стены + ряды до ряда норки)
		var st := {"dir": G.pet_dir, "side": G.pet_side, "door": G.pet_door}
		var ps: Dictionary = PetWalk.step_resolve(nb, nids, COLS, ROWS, EMPTY, st, G.FALL_ALL)
		out.crystals += ps.crystals
		out.lines += ps.lines
		out.home = ps.home
		if not ps.home:
			var left: int = G.pet_moves - G.pieces_used - 1
			var fc: Dictionary = PetWalk.forecast(nb, nids, COLS, ROWS, EMPTY, st, PET_LOOK)
			out.home_in = fc.home if fc.home <= left else -1  # дойдёт, но запаса фигур не хватит
			out.pet_cost = fc.cost
	return out


# Очистка линий с каскадом, как в игре («липкая» гравитация из scripts/gravity.gd;
# 0.18: взрывы бомб, кротёнок, тайник — scripts/specials.gd). Меняет доску и номера фигур на месте.
func _resolve(b: PackedInt32Array, ids: PackedInt32Array) -> Dictionary:
	return Specials.resolve(b, ids, COLS, ROWS, EMPTY, G.FALL_ALL)


func _features(b: PackedInt32Array) -> float:
	var holes := 0
	var agg := 0
	var bump := 0
	var top_pen := 0
	var prev_h := -1
	for x in COLS:
		var h := 0
		var seen := false
		for y in ROWS:
			var v: int = b[y * COLS + x]
			if v != EMPTY:
				if not seen:
					seen = true
					h = ROWS - y
			elif seen:
				holes += 1
		agg += h
		top_pen += maxi(0, h - (SAFE_H - rise_pad))
		if prev_h >= 0:
			bump += absi(h - prev_h)
		prev_h = h
	var crow := 0
	# 0.18: «ряды цели» — с кристаллами (обычная цель), с тайником, под кротёнком
	var target: int = CRYSTAL if G.goal == "crystals" else (G.CHEST if G.goal == "chest" else (Obstacles.FIREFLY if G.goal == Obstacles.GOAL_FF else -2))
	if G.goal == Specials.GOAL_EMBERS:  # 0.25: ряды с угольками
		target = Obstacles.EMBER
	elif G.goal == Specials.GOAL_MOONS:  # 0.26: ряды с полными лунами
		target = Obstacles.MOON_FULL
	var vines := 0
	var geysers := 0
	var meteors := 0
	for y in ROWS:
		var has_c := false
		var filled := 0
		for x in COLS:
			var v: int = b[y * COLS + x]
			if v == Obstacles.VINE:
				vines += 1
			elif v == Obstacles.GEYSER:
				geysers += 1
			elif v == Obstacles.METEOR:  # 0.26
				meteors += 1
			if v == target or (target == CRYSTAL and Obstacles.is_gem(v)):  # 0.22: и кристаллы в цепях / во льду
				has_c = true
			if v != EMPTY:
				filled += 1
		if has_c:
			crow += filled * filled
	return -W_HOLE * holes - W_HEIGHT * agg - W_BUMP * bump - W_TOP * top_pen * top_pen + W_CROW * crow - W_VINE * vines - W_GEYSER * geysers - W_METEOR * meteors


func _score(p: Dictionary) -> float:
	if p.top_out:
		return -1e9
	if rise_now and not _wins(p):  # 0.23: ряд поднимется — занятый верхний ряд проиграет уровень
		for x in COLS:
			if p.board[x] != EMPTY:
				return -1e9 + 1.0
	return seek * _gain(p) + W_LINE * p.lines + _features(p.board) + (W_VINE_CUT if p.get("vine_cut", false) else 0.0)


## 0.18: польза хода для цели уровня: кристаллы, ряды, на которые опустился кротёнок, клетки тайника.
func _gain(p: Dictionary) -> float:
	match G.goal:
		"pet":  # 0.21: дойдёт сам — чем скорее, тем лучше; иначе — чем ближе подойдёт к норке
			var gp: float = W_SIDE * p.crystals - W_PET * p.pet_cost
			if p.home_in > 0:
				gp += W_GOAL - 20.0 * p.home_in
			return gp
		"chest":
			return W_SIDE * p.crystals + W_GOAL * p.chest
		Obstacles.GOAL_FF:  # 0.22: светлячок — как кристалл
			return W_SIDE * p.crystals + W_GOAL * p.ff
		Specials.GOAL_EMBERS:  # 0.25: потушенный уголёк — как кристалл
			return W_SIDE * p.crystals + W_GOAL * p.ember
		Specials.GOAL_MOONS:  # 0.26: разбитая луна — как кристалл
			return W_SIDE * p.crystals + W_GOAL * p.moon
		Endless.GOAL:  # 0.22: в забеге важно выжить — кристаллы и светлячки только очки
			return W_SIDE * (p.crystals + p.ff)
		Guardian.GOAL:  # 0.23: урон стражу; сбить подготовленный удар — ещё лучше
			var gd: float = W_DMG * p.dmg
			if str(G.guard.kind) != "" and int(G.guard.brk) + int(p.dmg) >= int(G.guard.need):
				gd += W_BREAK
			return gd
	return W_CRYSTAL * p.crystals


## 0.18: ход сразу даёт победу (цель уровня выполнена).
func _wins(p: Dictionary) -> bool:
	match G.goal:
		"pet":
			return p.home
		"chest":
			return G.chest_left - p.chest <= 0
		Obstacles.GOAL_FF:
			return G.ff_got + p.ff >= G.ff_need
		Specials.GOAL_EMBERS:
			return Obstacles.count(p.board, Obstacles.EMBER) == 0
		Specials.GOAL_MOONS:
			return Obstacles.count(p.board, Obstacles.MOON) + Obstacles.count(p.board, Obstacles.MOON_FULL) == 0
		Endless.GOAL:
			return false
		Guardian.GOAL:
			return int(G.guard.hp) - int(p.dmg) <= 0
	return G.crystals_left - p.crystals <= 0


func _choose() -> Dictionary:
	# 0.23: «Растущий камень» — робот знает про подъём: держит стопку ниже и не оставляет блоков наверху перед подъёмом
	var ron := Rise.on(G)
	rise_now = ron and int(G.rise_left) <= 1
	rise_pad = (int(rpad[0]) + (int(rpad[1]) if int(G.rise_left) <= Rise.WARN else 0)) if ron else 0
	var b := PackedInt32Array(G.board)
	var ids := PackedInt32Array(G.piece_ids)
	var cands := _placements(b, ids, G.piece_type, G.piece_pos.y, SIM_ID)
	var best := {}
	var best_s := -INF
	var scores: Array = []
	for p in cands:
		var s := _score(p)
		if look and s > -1e8 and not _wins(p):
			var nexts := _placements(p.board, p.ids, G.next_type, 0, SIM_ID + 1)
			var bn := -1e9
			for q in nexts:
				bn = maxf(bn, _score(q))
			s = seek * _gain(p) + W_LINE * p.lines + bn
		elif _wins(p) and not p.top_out:
			s += 1e6
		if fuzz > 0.0 and s > -1e8:
			s += randfn(0.0, fuzz)  # 0.19: человек оценивает ходы «на глаз»
		scores.append(s)
		if s > best_s:
			best_s = s
			best = p
	if rush and not best.is_empty():
		var r := _rushed(cands, scores, best)
		if r.get("panic", false):
			return r.p
		best = r.p
	if err > 0.0 and not best.is_empty() and randf() < err * 0.9 / G.fall_interval():
		# промах: та же фигура и поворот, на колонку в сторону, простой бросок сверху
		var miss: Array = []
		for p in cands:
			if p.rot == best.rot and p.tx == p.x and absi(p.x - best.x) == 1 and not p.top_out:
				miss.append(p)
		if miss.size() > 0:
			return miss[randi() % miss.size()]
	return best


## 0.18: «спешка» (--rush). Успевает ли игрок положить фигуру туда, куда решил, пока она падает.
func _rushed(cands: Array, scores: Array, best: Dictionary) -> Dictionary:
	var iv: float = G.fall_interval()
	var need := pace * randf_range(0.6, 1.4)
	var sy: int = G.piece_pos.y
	var avail := func(p: Dictionary) -> float: return (p.ty - sy) * iv + G.LOCK_DELAY
	var a_best: float = avail.call(best)
	if a_best >= need:
		spent = need
		return {"p": best}
	# не успевает обдумать спокойно — торопится: решает быстрее (need × hurry), но выбирает
	# только из мест, куда фигура успеет долететь
	rushed_n += 1
	need *= hurry
	var pick := {}
	var pick_s := -INF
	for i in cands.size():
		var p: Dictionary = cands[i]
		if p.top_out or avail.call(p) < need:
			continue
		if scores[i] > pick_s:
			pick_s = scores[i]
			pick = p
	if not pick.is_empty():
		spent = need
		return {"p": pick}
	# не успел никуда: фигура падает почти там, где появилась (сдвиг до 1 колонки, без подсовывания)
	panic_n += 1
	var sx: int = G.piece_pos.x
	for i in cands.size():
		var p: Dictionary = cands[i]
		if p.top_out or p.tx != p.x or absi(p.x - sx) > 1:
			continue
		if scores[i] > pick_s:
			pick_s = scores[i]
			pick = p
	if pick.is_empty():
		pick = best
	spent = avail.call(pick)
	return {"p": pick, "panic": true}


func _execute(p: Dictionary) -> void:
	for i in p.rot:
		G.rotate_piece()
	var guard := 0
	while G.piece_pos.x != p.x and guard < 20:
		if not G.move(1 if p.x > G.piece_pos.x else -1):
			break
		guard += 1
	if G.piece_pos.x != p.x:
		mismatches += 1
	if p.tx != p.x:
		while G.piece_pos.y < p.ty and G.soft_drop():
			pass
		guard = 0
		while G.piece_pos.x != p.tx and guard < 10:
			if not G.move(1 if p.tx > G.piece_pos.x else -1):
				break
			guard += 1
		if G.piece_pos.x != p.tx:
			mismatches += 1
	G.hard_drop()


func _seed_search(l_from: int, l_to: int, games: int, base_seed: int, max_pieces: int, k_count: int, csv: String, k0 := 0) -> void:
	var out: Array = ["level,k,seed,win_pct,median,p40,avg_win,cascade_pct,cascade_games_pct,chain3_games_pct,max_chain"]
	for n in range(l_from, l_to + 1):
		for k in range(k0, k0 + k_count):
			var sd := n * 7919 + 13 + k * 104729
			G.level_override = set_fields.duplicate()
			G.level_override["seed"] = sd
			var plist: Array = []
			var wins := 0
			var clears := 0
			var cascades := 0
			var cg := 0
			var c3g := 0
			var mc := 0
			for gi in games:
				seed(base_seed * 100003 + n * 1009 + gi)
				G.start_level(n)
				var r := _play(max_pieces)
				clears += r.clears
				cascades += r.cascades
				if r.max_chain >= 2:
					cg += 1
				if r.max_chain >= 3:
					c3g += 1
				mc = maxi(mc, r.max_chain)
				if r.win:
					wins += 1
					plist.append(r.pieces)
			plist.sort()
			var med: int = plist[plist.size() / 2] if plist.size() > 0 else 999
			var p40: int = plist[int(plist.size() * 0.4)] if plist.size() > 0 else 999
			var avg := 0.0
			for v in plist:
				avg += v
			avg /= maxi(plist.size(), 1)
			var line := "%d,%d,%d,%.1f,%d,%d,%.2f,%.1f,%.1f,%.1f,%d" % [n, k, sd, 100.0 * wins / games, med, p40, avg,
				100.0 * cascades / maxi(clears, 1), 100.0 * cg / games, 100.0 * c3g / games, mc]
			print(line)
			out.append(line)
	G.level_override = {}
	if csv != "":
		var f := FileAccess.open(csv, FileAccess.WRITE)
		f.store_string("\n".join(out) + "\n")
		f.close()
