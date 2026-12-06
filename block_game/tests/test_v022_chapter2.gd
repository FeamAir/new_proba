extends SceneTree
## Тесты 0.22: Глава 2 — уровни 101–200 (scripts/levels_ch2.gd, генератор tools/ch2_levels.py):
##   levels.gd берёт 101–200 из LevelsCh2 (0.25: дальше — Глава 3, tests/test_v025_chapter3.gd; по кругу — 295–300);
##   все 100 уровней запускаются, поля и препятствия допустимы, раскладка повторяется (детерминизм),
##   цель уровня не «сваливается» в кристаллы, препятствий на поле столько, сколько в строке;
##   поле не переполнено на старте; разнообразие: в каждом зале несколько целей, тема зала (цепи → лёд → лоза →
##   светлячки → всё вместе), новое препятствие вводится мягко (первый уровень зала — отдых, препятствие одно,
##   подсказка над полем — о нём); соседние уровни не одинаковы; отдых не реже чем через 7 уровней; финал зала
##   труднее (par больше среднего по залу); робот tools/level_bot.gd проходит выборку уровней.
## Запуск: godot --headless --path block_game -s tests/test_v022_chapter2.gd

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
const Levels := preload("res://scripts/levels.gd")
const LevelsCh2 := preload("res://scripts/levels_ch2.gd")
const Specials := preload("res://scripts/specials.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const SAVE := "user://save.cfg"
const FIRST := 101
const LAST := 200
## Поля строки уровня, которые понимают levels.gd / specials.gd / obstacles.gd / pet_walk.gd
const KNOWN := ["rows", "h2", "c", "deep", "hang", "h3", "well", "isl", "ic", "bomb", "chest", "boost", "goal",
	"side", "door", "perch", "moves", "par", "seed", "rest", "shaft",
	"chain", "chain_s", "ice", "ice_gem", "vine", "vine_every", "ff", "ff_every", "ff_need", "put", "rise"]
## Вид препятствия -> поля строки
const KINDS := {"chain": ["chain", "chain_s"], "ice": ["ice", "ice_gem"], "vine": ["vine"], "ff": ["ff"]}
## С какого зала главы (0..9) препятствие может встречаться
const FROM_HALL := {"chain": 0, "ice": 2, "vine": 4, "ff": 6}


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		failed += 1
		printerr("  FAIL ", msg)


func _initialize() -> void:
	had_save = FileAccess.file_exists(SAVE)
	save_bytes = FileAccess.get_file_as_bytes(SAVE) if had_save else PackedByteArray()
	g = load("res://scripts/game.gd").new()
	root.add_child(g)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 3:
		_run()
	return false


func _run() -> void:
	g.level_override = {"guardian": "off"}  # 0.23: на 10-х уровнях залов — бой со стражем; здесь проверяется таблица
	g.tut.enabled = false
	g.assist.track = false
	g.meta.lantern = 0
	g.meta.boost_next = ""
	_test_lookup()
	_test_fields()
	_test_load()
	_test_variety()
	_test_bot_sample()
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Итог: ", "все проверки прошли" if failed == 0 else "провалено %d" % failed)
	quit(1 if failed else 0)


func kinds_of(p: Dictionary) -> Array:
	var out: Array = []
	for k in KINDS:
		for f in KINDS[k]:
			if int(p.get(f, 0)) > 0 and not out.has(k):
				out.append(k)
	return out


func board_str() -> String:
	var s := ""
	for v in g.board:
		s += str(v) + ","
	return s


func count(v: int) -> int:
	var n := 0
	for c in g.board:
		if c == v:
			n += 1
	return n


# ---------- Таблица и подключение к levels.gd ----------

func _test_lookup() -> void:
	print("— Глава 2 в levels.gd")
	check(LevelsCh2.COUNT == 100 and LevelsCh2.LEVELS.size() == 100 and Levels.count() >= 200, "в Главе 2 100 уровней, всего готово не меньше 200 (0.25: с Главой 3 — 300)")
	check(LevelsCh2.HALL_THEMES.size() == 10, "у каждого из 10 залов есть тема")
	var same := true
	for i in range(1, 101):
		var a: Dictionary = Levels.params(100 + i)
		var b: Dictionary = LevelsCh2.def(i)
		for k in b:
			if str(a.get(k)) != str(b[k]):
				same = false
		if str(LevelsCh2.params(i)) != str(a):
			same = false
	check(same, "Levels.params(100 + i) = строка LevelsCh2.def(i) (+ скорость), LevelsCh2.params(i) — то же")
	var cyc := true
	var last := Levels.count()
	for n in range(last + 1, last + 13):
		if Levels.params(n).seed != Levels.params(last - 5 + (n - last - 1) % 6).seed:
			cyc = false
	check(cyc, "после последнего готового уровня (0.25: 300-го) — по кругу раскладки шести последних")
	var d: Dictionary = LevelsCh2.def(1)
	d.rows = 99
	check(int(LevelsCh2.def(1).rows) != 99, "def() отдаёт копию — таблицу не испортить")
	var speed_ok := true
	for n in range(FIRST, LAST + 1):
		var p: Dictionary = Levels.params(n)
		if p.base != Levels.base_speed(n) or p.speed > Levels.MAX_SPEED or (p.get("rest", false) and p.ramp <= Levels.ramp_sec(n)):
			speed_ok = false
	check(speed_ok, "скорость Главы 2 — по общим правилам levels.gd (отдых — разгон медленнее)")


func _test_fields() -> void:
	print("— поля строк")
	var known_ok := true
	var range_ok := true
	var seeds := {}
	for i in range(1, 101):
		var p: Dictionary = LevelsCh2.def(i)
		for k in p:
			if not KNOWN.has(k):
				known_ok = false
				printerr("    уровень ", 100 + i, ": неизвестное поле ", k)
		if not (p.has("seed") and p.has("par") and int(p.par) > 0 and int(p.rows) >= 2 and int(p.rows) <= 5 and int(p.c) >= 1 and int(p.c) <= 8):
			range_ok = false
		if float(p.get("h3", 0.0)) > 2.0 or int(p.get("well", 0)) > 6 or int(p.get("isl", 0)) > 3 or int(p.get("hang", 0)) > 2:
			range_ok = false
		if int(p.get("chain", 0)) + int(p.get("ice_gem", 0)) > int(p.c) or int(p.get("vine", 0)) > 3 or int(p.get("ff", 0)) > 8:
			range_ok = false
		if int(p.get("ff_need", 0)) > int(p.get("ff", 0)) or (str(p.get("goal", "")) == "fireflies" and int(p.get("ff", 0)) < 1):
			range_ok = false
		if not (str(p.get("goal", "crystals")) in ["crystals", "pet", "chest", "fireflies"]):
			range_ok = false
		seeds[int(p.seed)] = true
	check(known_ok, "в строках только известные поля")
	check(range_ok, "поля в допустимых пределах (ряды 2–5, кристаллов ≤ 8, лоза ≤ 3, светлячков ≤ 8, цель известна)")
	check(seeds.size() == 100, "у всех уровней свои зёрна")


# ---------- Запуск всех уровней ----------

func _test_load() -> void:
	print("— все 100 уровней запускаются")
	var goal_ok := true
	var obst_ok := true
	var det_ok := true
	var gems_ok := true
	var fill_ok := true
	var tip_ok := true
	var moves_ok := true
	for n in range(FIRST, LAST + 1):
		var p: Dictionary = Levels.params(n)
		g.start_level(n)
		var a := board_str()
		if g.goal != Specials.goal_of(p):
			goal_ok = false
			printerr("    уровень ", n, ": цель ", g.goal, " вместо ", Specials.goal_of(p))
		var want := {Obstacles.CHAIN_GEM: int(p.get("chain", 0)), Obstacles.CHAIN: int(p.get("chain_s", 0)),
			Obstacles.ICE_GEM: int(p.get("ice_gem", 0)), Obstacles.ICE: int(p.get("ice", 0)),
			Obstacles.VINE: int(p.get("vine", 0)), Obstacles.FIREFLY: int(p.get("ff", 0))}
		for v in want:
			if count(v) != want[v]:
				obst_ok = false
				printerr("    уровень ", n, ": клеток ", v, " — ", count(v), " вместо ", want[v])
		var gems := 0
		for v in Obstacles.GEMS:
			gems += count(v)
		if gems != g.crystals_total or g.crystals_total != mini(int(p.c), 8):
			gems_ok = false
			printerr("    уровень ", n, ": кристаллов ", gems, " из ", g.crystals_total)
		if g.goal == "fireflies" and (g.ff_need < 1 or g.ff_need > g.ff_total):
			goal_ok = false
		if g.goal == "pet" and g.pet_moves < int(p.par) + 10:
			moves_ok = false
		# стартовая заполненность (как tests/test_v018_levels.gd): не выше 6 рядов, не больше 30% клеток
		var top: int = g.ROWS
		var cells := 0
		for i in g.board.size():
			if g.board[i] != g.EMPTY and g.board[i] != g.PET and not g.pet_perch.has(i):
				cells += 1
				top = mini(top, i / g.COLS)
		if g.ROWS - top > 6 or cells > g.COLS * g.ROWS * 0.30:
			fill_ok = false
			printerr("    уровень ", n, ": занято ", g.ROWS - top, " рядов, ", cells, " клеток")
		# подсказка над полем — о препятствии уровня
		var ks := kinds_of(p)
		if (ks.is_empty() and g.obst_tip != "") or (not ks.is_empty() and g.obst_tip == ""):
			tip_ok = false
		g.start_level(n)
		if board_str() != a:
			det_ok = false
			printerr("    уровень ", n, ": раскладка не повторяется")
	check(goal_ok, "цель каждого уровня на месте (кротёнок, тайник, светлячки поместились)")
	check(obst_ok, "препятствий на поле ровно столько, сколько в строке уровня")
	check(gems_ok, "все кристаллы на месте (вместе с кристаллами в цепях и во льду)")
	check(det_ok, "уровни 101–200 всегда одинаковые")
	check(fill_ok, "старт свободный: занято не выше 6 рядов и не больше 30% клеток")
	check(tip_ok, "подсказка о препятствии есть на каждом уровне с препятствиями")
	check(moves_ok, "кротёнку хватает запаса фигур (не меньше par + 10)")


# ---------- Разнообразие и кривая ----------

func _test_variety() -> void:
	print("— разнообразие залов")
	var goals_ok := true
	var theme_ok := true
	var early_ok := true
	var intro_ok := true
	var finale_ok := true
	var rest_hall_ok := true
	var all_goals := {}
	var all_kinds := {}
	for h in 10:
		var theme: String = LevelsCh2.HALL_THEMES[h]
		var goals := {}
		var with_theme := 0
		var multi := 0
		var kinds_h := {}
		var par_sum := 0
		var rests := 0
		for j in 10:
			var i := h * 10 + j + 1
			var p: Dictionary = LevelsCh2.def(i)
			var gl := str(p.get("goal", "crystals"))
			goals[gl] = true
			all_goals[gl] = true
			var ks := kinds_of(p)
			for k in ks:
				kinds_h[k] = true
				all_kinds[k] = true
				if h < FROM_HALL[k]:
					early_ok = false
					printerr("    уровень ", 100 + i, ": ", k, " раньше своего зала")
			if ks.has(theme):
				with_theme += 1
			if ks.size() >= 2:
				multi += 1
			par_sum += int(p.par)
			if p.get("rest", false):
				rests += 1
		if goals.size() < 3:
			goals_ok = false
			printerr("    зал ", 11 + h, ": целей ", goals.size())
		if theme == "mix":
			if kinds_h.size() < 4 or multi < 7:
				theme_ok = false
				printerr("    зал ", 11 + h, ": видов ", kinds_h.size(), ", уровней с 2+ видами ", multi)
		elif with_theme < 7:
			theme_ok = false
			printerr("    зал ", 11 + h, ": тема ", theme, " на ", with_theme, " уровнях")
		# новое препятствие вводится мягко: первый уровень зала, где тема впервые, — отдых и одно препятствие
		if theme != "mix" and (h == 0 or LevelsCh2.HALL_THEMES[h - 1] != theme):
			var p1: Dictionary = LevelsCh2.def(h * 10 + 1)
			if not (p1.get("rest", false) and kinds_of(p1) == [theme] and int(p1.rows) <= 3):
				intro_ok = false
				printerr("    зал ", 11 + h, ": вступление не мягкое")
			g.start_level(100 + h * 10 + 1)
			if g.obst_tip != "tip_" + theme:
				intro_ok = false
		var fin: Dictionary = LevelsCh2.def(h * 10 + 10)
		if fin.get("rest", false) or int(fin.par) * 10 < par_sum:
			finale_ok = false
			printerr("    зал ", 11 + h, ": финал par ", fin.par, ", средний ", par_sum / 10.0)
		if rests < 1:
			rest_hall_ok = false
	check(goals_ok, "в каждом зале не меньше 3 разных целей")
	check(all_goals.size() == 4 and all_kinds.size() == 4, "в главе все 4 цели и все 4 препятствия")
	check(theme_ok, "тема зала: цепи / лёд / лоза / светлячки на 7+ уровнях зала; залы 19–20 — все виды вместе")
	check(early_ok, "препятствие не встречается раньше своего зала")
	check(intro_ok, "новое препятствие вводится мягко: первый уровень зала — отдых, препятствие одно, подсказка о нём")
	check(finale_ok and rest_hall_ok, "в каждом зале есть отдых; финал зала — не отдых, par не ниже среднего по залу")
	# соседние уровни разные: цель + виды препятствий + приёмы раскладки; цель-не-кристаллы не дважды подряд
	var diff_ok := true
	var prev_sig := ""
	var prev_goal := ""
	for i in range(1, 101):
		var p: Dictionary = LevelsCh2.def(i)
		var gl := str(p.get("goal", "crystals"))
		var sig := "%s|%s|b%d|i%d|w%d|c%d" % [gl, str(kinds_of(p)), int(p.get("bomb", 0)), int(p.get("isl", 0)), int(p.get("well", 0)), int(p.get("chest", 0))]
		if sig == prev_sig or (gl != "crystals" and gl == prev_goal):
			diff_ok = false
			printerr("    уровень ", 100 + i, " похож на предыдущий: ", sig)
		prev_sig = sig
		prev_goal = gl
	check(diff_ok, "соседние уровни отличаются (цель, препятствия, приёмы), особая цель не дважды подряд")
	# отдых не реже чем через 7 уровней (вместе с концом Главы 1)
	var last := 0
	for n in range(1, 101):
		if Levels.params(n).get("rest", false):
			last = n
	var gap_ok := true
	for n in range(FIRST, LAST + 1):
		if Levels.params(n).get("rest", false):
			if n - last > 7:
				gap_ok = false
			last = n
	check(gap_ok and LAST - last <= 7, "отдыхающие уровни — не реже чем через 7")
	# сложность растёт: средний par второй половины главы больше, чем первой
	var p1 := 0
	var p2 := 0
	for i in range(1, 101):
		var p: Dictionary = LevelsCh2.def(i)
		if str(p.get("goal", "")) == "pet":
			continue
		if i <= 50:
			p1 += int(p.par)
		else:
			p2 += int(p.par)
	check(p2 > p1, "вторая половина главы длиннее первой (сумма par %d → %d, без кротёнка)" % [p1, p2])


# ---------- Робот проходит выборку ----------

func _test_bot_sample() -> void:
	print("— робот tools/level_bot.gd проходит выборку уровней Главы 2")
	var bot = load("res://tools/level_bot.gd").new()
	bot.G = g
	bot.COLS = g.COLS
	bot.ROWS = g.ROWS
	bot.EMPTY = g.EMPTY
	bot.CRYSTAL = g.CRYSTAL
	bot.tuck = true
	var sample := [101, 110, 121, 130, 141, 150, 161, 170, 186, 194, 200]
	var res := {}
	var ok := true
	var t0 := Time.get_ticks_msec()
	for n in sample:
		var wins := 0
		for k in 5:
			seed(22000 + n * 31 + k)
			g.meta.lantern = 0
			g.level_override = {"guardian": "off"}  # 0.23: раскладки таблицы — без боя стража (test_v023_guardian.gd)
			g.start_level(n)
			var r: Dictionary = bot._play(200)
			if r.win:
				wins += 1
		res[n] = wins
		if wins < 4:
			ok = false
	check(ok, "робот («хорошая игра») побеждает не реже 4 из 5 на каждом уровне выборки %s (%.0f с)" % [str(res), (Time.get_ticks_msec() - t0) / 1000.0])
	bot.free()
