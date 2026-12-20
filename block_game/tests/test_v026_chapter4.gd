extends SceneTree
## Тесты 0.26: Глава 4 «Звёздный свод» — уровни 301–400 (scripts/levels_ch4.gd, генератор tools/ch4_levels.py),
## луны и метеориты (scripts/obstacles4.gd, рисунок obstacles4_draw.gd), цель «Разбей все луны», страж «Звёздный скат»
## (scripts/guardian.gd), тексты (scripts/ch4_text.gd), прогрессия и корона главы 4 (scripts/chapters.gd).
##   таблица: 100 уровней, levels.gd берёт 301–400 отсюда, после 400-го — по кругу 395–400, Levels.count() = 400;
##   поля и пределы, все уровни запускаются, раскладка повторяется, препятствий столько, сколько в строке;
##   разнообразие залов, мягкое введение лун (зал 31) и метеоритов (зал 33), «Растущий камень» по правилам Главы 2;
##   правила лун: полная разбивается любым ударом, тёмная выдерживает очистку и каскад (её берёт взрыв), ряд из одних
##   тёмных лун не «залипает»; смена фазы по отсчёту; метеорит: любой удар, камень на верх колонки (не в верхние ряды,
##   не закрывает ряд сам, не на кротёнка, только в пустую клетку); падение поодиночке, подъём «Растущего камня» вместе
##   с ними, «Совиное время», взрыв и подкоп, робот = игра;
##   цель «Разбей все луны»: панель, итог, «почти получилось», помощь, победа;
##   страж: скат на 310…400, удары «Затмение» и «Звездопад», урон за разбитые луны;
##   тексты ru/en: все ключи, влезают; главы: 4 главы, названия залов, корона 4, ветераны за 300 продолжают в 301;
##   единое английское имя совы-лавочника (Hoot).
## Запуск: godot --headless --path block_game -s tests/test_v026_chapter4.gd

const Levels := preload("res://scripts/levels.gd")
const LevelsCh4 := preload("res://scripts/levels_ch4.gd")
const Specials := preload("res://scripts/specials.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const Ob3 := preload("res://scripts/obstacles3.gd")
const Ob4 := preload("res://scripts/obstacles4.gd")
const Ob4Draw := preload("res://scripts/obstacles4_draw.gd")
const ObstaclesDraw := preload("res://scripts/obstacles_draw.gd")
const Guardian := preload("res://scripts/guardian.gd")
const GuardianDraw := preload("res://scripts/guardian_draw.gd")
const Chapters := preload("res://scripts/chapters.gd")
const Rise := preload("res://scripts/rise.gd")
const Gravity := preload("res://scripts/gravity.gd")
const NearMiss := preload("res://scripts/near_miss.gd")
const I18n := preload("res://scripts/i18n.gd")
const Ch4Text := preload("res://scripts/ch4_text.gd")
const Meta := preload("res://scripts/meta.gd")
const Daily := preload("res://scripts/daily.gd")
const SAVE := "user://save.cfg"
const FIRST := 301
const LAST := 400
const ST := 7
const CR := 8
const MD := 22   # тёмная луна
const MF := 23   # полная луна
const MT := 24   # метеорит
const KNOWN := ["rows", "h2", "c", "deep", "hang", "h3", "well", "isl", "ic", "bomb", "chest", "boost", "goal",
	"side", "door", "perch", "moves", "par", "seed", "rest", "shaft",
	"chain", "chain_s", "ice", "ice_gem", "vine", "vine_every", "ff", "ff_every", "ff_need", "put", "rise",
	"ember", "ember_every", "geyser", "gey_every", "moon", "moon_every", "meteor", "met_every"]
const KINDS := {"moon": ["moon"], "meteor": ["meteor"], "ember": ["ember"], "geyser": ["geyser"], "chain": ["chain", "chain_s"],
	"ice": ["ice", "ice_gem"], "vine": ["vine"], "ff": ["ff"]}

var failed := 0
var frame := 0
var g
var C := 8
var had_save := false
var save_bytes := PackedByteArray()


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
	I18n.set_lang("ru")
	g.tut.enabled = false
	g.assist.track = false
	g.meta.lantern = 0
	g.meta.boost_next = ""
	C = g.COLS
	_test_lookup()
	_test_fields()
	_test_load()
	_test_variety()
	_test_rise()
	_test_moon_rules()
	_test_meteor_rules()
	_test_gravity_rise()
	_test_game_moons()
	_test_game_meteor()
	_test_blast_dig()
	_test_undo()
	_test_bot_matches()
	_test_guardian()
	_test_texts()
	_test_hoot()
	_test_chapters()
	await _test_drawing()
	_test_bot_sample()
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Итог: ", "все проверки прошли" if failed == 0 else "провалено %d" % failed)
	quit(1 if failed else 0)


# ---------- Помощники ----------

func idx(x: int, y: int) -> int:
	return y * C + x


func kinds_of(p: Dictionary) -> Array:
	var out: Array = []
	for k in KINDS:
		for f in KINDS[k]:
			if int(p.get(f, 0)) > 0 and not out.has(k):
				out.append(k)
	return out


func count(v: int) -> int:
	return Ob4.count(g.board, v)


func moons() -> int:
	return Ob4.moons(g.board)


func board_str() -> String:
	var s := ""
	for v in g.board:
		s += str(v) + ","
	return s


func empty_board() -> Array:
	var b: Array = []
	b.resize(8 * 14)
	b.fill(-1)
	return b


## Пустое поле в игре (уровень 3), цель goal, ход препятствий выключен.
func _blank(goal := "crystals", crystals := 1) -> void:
	g.level_override = {}
	g.start_level(3)
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	g.fall_dist.fill(0)
	g.goal = goal
	g.crystals_total = crystals
	g.crystals_left = crystals
	g.chest_total = 0
	g.chest_left = 0
	g.chest_boost = -1
	g.pieces_used = 0
	g.vine_every = 0
	g.ff_every = 0
	g.ob3 = Ob3.new_state({"ember_every": 0, "gey_every": 0})
	g.ob4 = Ob4.new_state({"moon_every": 0, "met_every": 0})
	g.obst_tip = ""
	g.rise_every = 0
	g.guard = {}
	g.owl.reset()


func _put(cells: Array) -> void:
	g.piece_type = 0
	g.piece_cells = cells.duplicate()
	g.piece_pos = Vector2i.ZERO
	g.has_piece = true
	g._set_state(g.State.PLAYING)
	g._lock(true)
	_settle()


func _settle() -> void:
	for i in 80:
		if g.state not in [g.State.CLEARING, g.State.SETTLE]:
			return
		g.step(0.1)


func _row(y: int, v := ST, skip: Array = []) -> void:
	for x in C:
		if not skip.has(x):
			g.board[idx(x, y)] = v


func _bot() -> Object:
	var bot = load("res://tools/level_bot.gd").new()
	bot.G = g
	bot.COLS = g.COLS
	bot.ROWS = g.ROWS
	bot.EMPTY = g.EMPTY
	bot.CRYSTAL = g.CRYSTAL
	bot.tuck = true
	return bot


# ---------- Таблица ----------

func _test_lookup() -> void:
	print("— Глава 4 в levels.gd")
	check(LevelsCh4.COUNT == 100 and LevelsCh4.LEVELS.size() == 100 and Levels.count() == 400, "в Главе 4 100 уровней, всего готово 400")
	check(LevelsCh4.HALL_THEMES.size() == 10, "у каждого из 10 залов есть тема")
	var same := true
	for i in range(1, 101):
		var a: Dictionary = Levels.params(300 + i)
		var b: Dictionary = LevelsCh4.def(i)
		for k in b:
			if str(a.get(k)) != str(b[k]):
				same = false
		if str(LevelsCh4.params(i)) != str(a) or str(Levels.row(300 + i)) != str(LevelsCh4.LEVELS[i - 1]):
			same = false
	check(same, "Levels.params(300 + i) = LevelsCh4.def(i) (+ скорость), Levels.row — строка таблицы")
	check(str(Levels.row(250)) == str(load("res://scripts/levels_ch3.gd").LEVELS[49]) and str(Levels.row(150)) == str(load("res://scripts/levels_ch2.gd").LEVELS[49]),
		"Levels.row: главы 2 и 3 — их таблицы")
	var cyc := true
	for n in range(401, 419):
		if Levels.params(n).seed != Levels.params(395 + (n - 401) % 6).seed:
			cyc = false
	check(cyc, "после 400-го — по кругу раскладки 395–400")
	var d: Dictionary = LevelsCh4.def(1)
	d.rows = 99
	check(int(LevelsCh4.def(1).rows) != 99, "def() отдаёт копию")
	var speed_ok := true
	for n in range(FIRST, LAST + 1):
		var p: Dictionary = Levels.params(n)
		if p.base != Levels.base_speed(n) or p.speed > Levels.MAX_SPEED:
			speed_ok = false
	check(speed_ok, "скорость Главы 4 — по общим правилам levels.gd")
	check(Daily.ref_for(401) == 400 and Daily.ref_for(9999) == 400 and Daily.met(400).has("ff"), "уровень дня: уровень игрока до 400, обзор встреченного читает и Главу 4")


func _test_fields() -> void:
	print("— поля строк")
	var known_ok := true
	var range_ok := true
	var seeds := {}
	for i in range(1, 101):
		var p: Dictionary = LevelsCh4.def(i)
		for k in p:
			if not KNOWN.has(k):
				known_ok = false
				printerr("    уровень ", 300 + i, ": неизвестное поле ", k)
		if not (p.has("seed") and p.has("par") and int(p.par) > 0 and int(p.rows) >= 2 and int(p.rows) <= 5 and int(p.c) >= 1 and int(p.c) <= 8):
			range_ok = false
		if float(p.get("h3", 0.0)) > 2.0 or int(p.get("well", 0)) > 6 or int(p.get("isl", 0)) > 3 or int(p.get("hang", 0)) > 2:
			range_ok = false
		if int(p.get("chain", 0)) + int(p.get("ice_gem", 0)) > int(p.c) or int(p.get("vine", 0)) > 3 or int(p.get("ff", 0)) > 8:
			range_ok = false
		if int(p.get("moon", 0)) > Ob4.MAX_MOON or int(p.get("meteor", 0)) > Ob4.MAX_METEOR or int(p.get("ember", 0)) > Ob3.MAX_EMBER or int(p.get("geyser", 0)) > Ob3.MAX_GEYSER:
			range_ok = false
		if (p.has("moon_every") and int(p.moon_every) < 2) or (p.has("met_every") and int(p.met_every) < 3):
			range_ok = false
		if not (str(p.get("goal", "crystals")) in ["crystals", "pet", "chest", "fireflies", "embers", "moons"]):
			range_ok = false
		if str(p.get("goal", "")) == "moons" and int(p.get("moon", 0)) < 1:
			range_ok = false
		if str(p.get("goal", "")) == "pet" and int(p.get("geyser", 0)) + int(p.get("meteor", 0)) > 0:
			range_ok = false  # гейзер и метеорит не трогают кротёнка — на уровнях с ним их нет
		seeds[int(p.seed)] = true
	check(known_ok, "в строках только известные поля")
	check(range_ok, "поля в пределах (лун ≤ %d, метеоритов ≤ %d, фаза не чаще раза в 2 фигуры, звездопад — в 3; цель известна)" % [Ob4.MAX_MOON, Ob4.MAX_METEOR])
	check(seeds.size() == 100, "у всех уровней свои зёрна")


func _test_load() -> void:
	print("— все 100 уровней запускаются")
	g.level_override = {"guardian": "off"}
	var goal_ok := true
	var obst_ok := true
	var det_ok := true
	var gems_ok := true
	var fill_ok := true
	var tip_ok := true
	var phase_ok := true
	for n in range(FIRST, LAST + 1):
		var p: Dictionary = Levels.params(n)
		g.start_level(n)
		var a := board_str()
		if g.goal != Specials.goal_of(p):
			goal_ok = false
			printerr("    уровень ", n, ": цель ", g.goal, " вместо ", Specials.goal_of(p))
		var want := {MT: int(p.get("meteor", 0)), Obstacles.EMBER: int(p.get("ember", 0)), Obstacles.GEYSER: int(p.get("geyser", 0)),
			Obstacles.CHAIN_GEM: int(p.get("chain", 0)), Obstacles.CHAIN: int(p.get("chain_s", 0)), Obstacles.ICE_GEM: int(p.get("ice_gem", 0)),
			Obstacles.ICE: int(p.get("ice", 0)), Obstacles.VINE: int(p.get("vine", 0)), Obstacles.FIREFLY: int(p.get("ff", 0))}
		for v in want:
			if count(v) != want[v]:
				obst_ok = false
				printerr("    уровень ", n, ": клеток ", v, " — ", count(v), " вместо ", want[v])
		if moons() != int(p.get("moon", 0)):
			obst_ok = false
			printerr("    уровень ", n, ": лун ", moons(), " вместо ", int(p.get("moon", 0)))
		if moons() > 0 and (count(MF) < 1 or count(MF) - count(MD) < 0 or count(MF) - count(MD) > 1):
			phase_ok = false
		if Obstacles.gems(g.board) != g.crystals_total or g.crystals_total != mini(int(p.c), 8):
			gems_ok = false
		var top: int = g.ROWS
		var cells := 0
		for i in g.board.size():
			if g.board[i] != g.EMPTY and g.board[i] != g.PET and not g.pet_perch.has(i):
				cells += 1
				top = mini(top, i / C)
		if g.ROWS - top > 6 or cells > g.COLS * g.ROWS * 0.30:
			fill_ok = false
			printerr("    уровень ", n, ": занято ", g.ROWS - top, " рядов, ", cells, " клеток")
		var want_tip := "tip_meteor" if int(p.get("meteor", 0)) > 0 else ("tip_moon" if int(p.get("moon", 0)) > 0 else "")
		if want_tip != "" and g.obst_tip != want_tip:
			tip_ok = false
		g.start_level(n)
		if board_str() != a:
			det_ok = false
	g.level_override = {}
	check(goal_ok, "цель каждого уровня на месте (луны, угли, кротёнок, тайник, светлячки поместились)")
	check(obst_ok, "лун, метеоритов и препятствий Глав 2–3 на поле ровно столько, сколько в строке уровня")
	check(phase_ok, "фазы на старте чередуются: полных лун столько же или на одну больше, чем тёмных")
	check(gems_ok, "все кристаллы на месте")
	check(det_ok, "уровни 301–400 всегда одинаковые")
	check(fill_ok, "старт свободный: не выше 6 рядов и не больше 30% клеток")
	check(tip_ok, "подсказка над полем — о метеорите или лунах (они новее прежних препятствий)")


func _test_variety() -> void:
	print("— разнообразие залов и мягкое введение")
	var goals_ok := true
	var theme_ok := true
	var intro_ok := true
	var finale_ok := true
	var rest_ok := true
	var all_goals := {}
	for h in 10:
		var theme: String = LevelsCh4.HALL_THEMES[h]
		var goals := {}
		var with_theme := 0
		var rests := 0
		var multi := 0
		for j in 10:
			var p: Dictionary = LevelsCh4.def(h * 10 + j + 1)
			var gl := str(p.get("goal", "crystals"))
			goals[gl] = true
			all_goals[gl] = true
			var ks := kinds_of(p)
			var has_ch4 := ks.has("moon") or ks.has("meteor")
			if (theme in ["moon", "meteor"] and ks.has(theme)) or (theme in ["sky", "mix"] and has_ch4):
				with_theme += 1
			if ks.size() >= 2:
				multi += 1
			if p.get("rest", false):
				rests += 1
			if h < 2 and ks.has("meteor"):
				theme_ok = false  # метеориты не раньше зала 33
		if goals.size() < 3:
			goals_ok = false
			printerr("    зал ", 31 + h, ": целей ", goals.size())
		if with_theme < 7 or (theme == "mix" and multi < 7):
			theme_ok = false
			printerr("    зал ", 31 + h, ": тема ", theme, " на ", with_theme, " уровнях")
		if rests < 1:
			rest_ok = false
		var fin: Dictionary = LevelsCh4.def(h * 10 + 10)
		if fin.get("rest", false):
			finale_ok = false
	for pair in [[0, "moon"], [2, "meteor"]]:
		var p1: Dictionary = LevelsCh4.def(int(pair[0]) * 10 + 1)
		if not (p1.get("rest", false) and kinds_of(p1) == [pair[1]] and int(p1.rows) <= 3):
			intro_ok = false
		g.level_override = {}
		g.start_level(300 + int(pair[0]) * 10 + 1)
		if g.obst_tip != "tip_" + str(pair[1]):
			intro_ok = false
	check(goals_ok, "в каждом зале не меньше 3 разных целей")
	check(all_goals.size() == 6 and all_goals.has("moons"), "в главе все 6 целей, в т.ч. новая «Разбей все луны»")
	check(theme_ok, "тема зала на 7+ уровнях (луны / метеориты / оба / всё вместе), метеориты — не раньше зала 33")
	check(intro_ok, "луны (зал 31) и метеорит (зал 33) вводятся мягко: отдых, одно препятствие, подсказка о нём")
	check(finale_ok and rest_ok, "в каждом зале есть отдых; 10-й уровень — не отдых")
	var diff_ok := true
	var prev_goal := ""
	for i in range(1, 101):
		var gl := str(LevelsCh4.def(i).get("goal", "crystals"))
		if gl != "crystals" and gl == prev_goal:
			diff_ok = false
		prev_goal = gl
	check(diff_ok, "особая цель не два уровня подряд")
	var last := 0
	var gap_ok := true
	for n in range(290, LAST + 1):
		if Levels.params(n).get("rest", false):
			if last > 0 and n - last > 7:
				gap_ok = false
			last = n
	check(gap_ok and LAST - last <= 7, "отдых не реже чем через 7 уровней")


func _test_rise() -> void:
	print("— «Растущий камень» в Главе 4 (правила Главы 2)")
	var lv: Array = []
	for n in range(FIRST, LAST + 1):
		if int(Levels.params(n).get("rise", 0)) > 0:
			lv.append(n)
	var bad := 0
	for n in lv:
		var p: Dictionary = Levels.params(n)
		if n % 10 == 0 or p.get("rest", false) or Specials.goal_of(p) != "crystals" or lv.has(n + 1):
			bad += 1
	print("    уровни: ", lv)
	check(lv.size() >= 12 and lv.size() <= 20 and bad == 0, "%d уровней с подъёмом: только «кристаллы», не страж, не отдых, не два подряд" % lv.size())


# ---------- Правила ----------

func _test_moon_rules() -> void:
	print("— луны: удар, фазы")
	check(Obstacles.ALL.has(MD) and Obstacles.ALL.has(MF) and Obstacles.ALL.has(MT) and Obstacles.MOON == Ob4.MOON and Obstacles.MOON_FULL == Ob4.MOON_FULL and Obstacles.METEOR == Ob4.METEOR, "луны и метеорит — препятствия (Obstacles.ALL)")
	check(Specials.LOOSE == Ob4.LOOSE and Specials.LOOSE == Ob3.LOOSE, "Specials.LOOSE, Ob3.LOOSE и Ob4.LOOSE совпадают (луны и метеорит падают поодиночке)")
	check(Obstacles.after_hit(MF, false, false) == -1 and Obstacles.after_hit(MF, true, false) == -1 and Obstacles.after_hit(MF, false, true) == -1, "полная луна разбивается любым ударом")
	check(Obstacles.after_hit(MD, false, false) == MD and Obstacles.after_hit(MD, true, false) == MD and Obstacles.after_hit(MD, false, true) == -1, "тёмная выдерживает очистку и каскад, взрыв её разбивает")
	check(Obstacles.after_hit(MT, false, false) == -1 and Obstacles.after_hit(MT, true, true) == -1, "метеорит разбивается любым ударом")
	var b := empty_board()
	for x in 8:
		b[13 * 8 + x] = ST
	b[13 * 8 + 1] = MF
	b[13 * 8 + 3] = MD
	b[13 * 8 + 6] = MT
	var res: Dictionary = Obstacles.process(b, [13], [], [], false, 8, 14)
	check(res.moon == 1 and res.moon_held == 1 and res.meteor == 1 and res.keep.get(13 * 8 + 3, -9) == MD, "очистка ряда: полная луна и метеорит разбиты, тёмная луна осталась")
	res = Obstacles.process(b, [13], [], [], true, 8, 14)
	check(res.moon == 1 and res.keep.has(13 * 8 + 3), "каскад тёмную луну тоже не берёт")
	res = Obstacles.process(b, [], [13 * 8 + 3], [], false, 8, 14)
	check(res.moon == 1 and res.keep.is_empty(), "взрыв разбивает тёмную луну")
	# ряд из одних тёмных лун не очищается бесконечно
	var c := PackedInt32Array(empty_board())
	var ids := PackedInt32Array()
	ids.resize(c.size())
	ids.fill(0)
	for x in 8:
		c[13 * 8 + x] = MD
	var r: Dictionary = Specials.resolve(c, ids, 8, 14, -1)
	check(r.moon == 8 and r.lines == 1 and Ob4.moons(c) == 0, "ряд из 8 тёмных лун: очищается один раз, луны разбиваются (без бесконечной очистки)")
	for x in 8:
		c[13 * 8 + x] = MD if x != 4 else ST
	r = Specials.resolve(c, ids, 8, 14, -1)
	check(r.moon == 0 and Ob4.moons(c) == 7 and Gravity.full_rows(c, 8, 14, -1).is_empty(), "7 тёмных лун и камень: камень убран, луны остались, ряд больше не полный")
	# смена фазы
	var bb := empty_board()
	var bid: Array = bb.duplicate()
	bid.fill(0)
	bb[13 * 8 + 0] = MD
	bb[13 * 8 + 1] = MF
	bb[12 * 8 + 0] = CR
	var st := Ob4.new_state({"moon_every": 2})
	var t1 := Ob4.turn(bb, bid, st, 8, 14)
	check(t1.phase.is_empty() and int(st.moon_timer) == 1, "первая фигура — отсчёт 1 из 2")
	var t2 := Ob4.turn(bb, bid, st, 8, 14)
	check(t2.phase.size() == 2 and bb[13 * 8 + 0] == MF and bb[13 * 8 + 1] == MD and bb[12 * 8 + 0] == CR and int(st.moon_timer) == 0, "вторая — все луны разом сменили фазу, кристалл цел")
	var st0 := Ob4.new_state({"moon_every": 0})
	check(Ob4.turn(bb, bid, st0, 8, 14).phase.is_empty(), "moon_every: 0 — фаза не меняется")
	# раскладка: фазы чередуются
	var pb: Array = empty_board()
	for y in range(9, 14):
		for x in 8:
			pb[y * 8 + x] = ST
	var pr := Ob4.place(pb, {"seed": 5, "moon": 5, "meteor": 2}, 8, 14)
	check(pr.moon == 5 and pr.meteor == 2 and Ob4.count(pb, MF) == 3 and Ob4.count(pb, MD) == 2, "раскладка: 5 лун (3 полные, 2 тёмные), 2 метеорита")


func _test_meteor_rules() -> void:
	print("— метеорит: звёздная пыль")
	var b := empty_board()
	var ids: Array = b.duplicate()
	ids.fill(0)
	for x in 8:
		b[13 * 8 + x] = ST
	b[13 * 8 + 0] = -1
	b[13 * 8 + 4] = MT
	b[12 * 8 + 4] = CR
	var st := Ob4.new_state({"met_every": 2, "moon_every": 0})
	var t1 := Ob4.turn(b, ids, st, 8, 14)
	check(t1.dust.is_empty() and int(st.met_timer) == 1, "до звездопада 1 фигура")
	var t2 := Ob4.turn(b, ids, st, 8, 14)
	check(t2.dust == [[13 * 8 + 4, 11 * 8 + 4]] and b[11 * 8 + 4] == ST and b[12 * 8 + 4] == CR and b[13 * 8 + 4] == MT, "камень лёг на верх стопки колонки метеорита (над кристаллом), кристалл и метеорит на месте")
	# не в верхние ряды
	var c := empty_board()
	c[13 * 8 + 1] = MT
	for y in range(Ob4.TOP, 13):
		c[y * 8 + 1] = ST
	check(Ob4.dust_cell(c, 1, 8, 14) == -1, "стопка дошла до 4 верхних рядов — камня нет")
	c[Ob4.TOP * 8 + 1] = -1
	check(Ob4.dust_cell(c, 1, 8, 14) == Ob4.TOP * 8 + 1, "на ряд ниже — можно")
	# не закрывает ряд сам
	var d := empty_board()
	d[13 * 8 + 3] = MT
	for x in 8:
		if x != 3:
			d[12 * 8 + x] = ST
	check(Ob4.dust_cell(d, 3, 8, 14) == -1, "камень закрыл бы ряд — камня нет")
	d[12 * 8 + 6] = -1
	check(Ob4.dust_cell(d, 3, 8, 14) == 12 * 8 + 3, "в ряду ещё дыра — можно")
	d[12 * 8 + 3] = g.PET
	check(Ob4.dust_cell(d, 3, 8, 14) == -1, "на кротёнка камень не падает")
	# метеорит и луны кристаллы не трогают (случайные поля)
	var bad := 0
	var drops := 0
	for s in 200:
		var r := RandomNumberGenerator.new()
		r.seed = 4400 + s
		var e := empty_board()
		var eid: Array = e.duplicate()
		eid.fill(0)
		var h := r.randi_range(2, 9)
		for y in range(14 - h, 14):
			for x in 8:
				if r.randf() < 0.8:
					var q := r.randf()
					e[y * 8 + x] = MT if q < 0.06 else (MD if q < 0.12 else (MF if q < 0.18 else (CR if q < 0.35 else ST)))
		var before: Array = e.duplicate()
		var sts := {"moon_every": 1, "moon_timer": 0, "met_every": 1, "met_timer": 0}
		var res: Dictionary = Ob4.turn(e, eid, sts, 8, 14)
		drops += res.dust.size()
		for i in e.size():
			if before[i] == CR and e[i] != CR:
				bad += 1
			if before[i] != e[i] and not ((Ob4.is_moon(before[i]) and Ob4.is_moon(e[i])) or (before[i] == -1 and e[i] == ST)):
				bad += 1
		for dd in res.dust:
			if Gravity.full_rows(e, 8, 14, -1).has(int(dd[1]) / 8):
				bad += 1
	check(bad == 0 and drops > 50, "200 полей: камни только в пустые клетки, ряд сам не закрылся, кристаллы целы (камней %d, сбоев %d)" % [drops, bad])


func _test_gravity_rise() -> void:
	print("— каскады, гравитация и «Растущий камень»")
	var b := PackedInt32Array(empty_board())
	var ids := PackedInt32Array()
	ids.resize(b.size())
	ids.fill(0)
	b[5 * 8 + 2] = MD
	b[4 * 8 + 6] = MT
	b[3 * 8 + 4] = MF
	b[13 * 8 + 2] = ST
	var fall := Gravity.settle(b, ids, 8, 14, -1, Specials.LOOSE, -1)
	check(b[12 * 8 + 2] == MD and b[13 * 8 + 6] == MT and b[13 * 8 + 4] == MF and fall[13 * 8 + 6] == 9, "луны и метеорит падают поодиночке, как камень")
	# каскад: тёмная луна осталась висеть — следующая очистка роняет её на место
	_blank("crystals", 1)
	_row(13, ST, [0])
	_row(12, ST, [0, 5, 7])
	g.board[idx(5, 11)] = MD
	g.board[idx(3, 12)] = CR
	_put([Vector2i(0, 13), Vector2i(0, 12)])
	check(Obstacles.gems(g.board) == 1 and g.crystals_left == 1 and moons() == 1 and g.board[idx(5, 13)] == MD, "после очистки тёмная луна упала вниз и уцелела")
	# «Растущий камень» поднимает и их
	_blank("crystals", 1)
	g.board[idx(2, 13)] = MD
	g.board[idx(5, 13)] = MT
	g.board[idx(5, 12)] = CR
	g.board[idx(0, 12)] = ST
	var before: Array = Array(g.board).duplicate()
	var row: Array = []
	row.resize(C)
	row.fill(ST)
	row[1] = -1
	check(not Rise.push_up(g, row), "подъём ряда снизу")
	check(g.board[idx(2, 12)] == MD and g.board[idx(5, 12)] == MT and g.board[idx(5, 11)] == CR and Obstacles.gems(g.board) == Obstacles.gems(before), "луна, метеорит и кристалл над ним — на ряд выше, ничего не стёрто")
	g.ob4 = Ob4.new_state({"met_every": 1, "moon_every": 1})
	g.obstacles_turn()
	check(g.board[idx(5, 10)] == ST and g.board[idx(5, 11)] == CR and g.board[idx(2, 12)] == MF and Obstacles.gems(g.board) == 1, "после подъёма метеорит сыплет камень с нового места, луна сменила фазу")


# ---------- В игре ----------

func _test_game_moons() -> void:
	print("— цель «Разбей все луны»")
	g.level_override = {"guardian": "off"}
	var n0 := 0
	for n in range(FIRST, LAST + 1):
		if str(Levels.params(n).get("goal", "")) == "moons" and n0 == 0:
			n0 = n
	g.start_level(n0)
	g.level_override = {}
	check(g.goal == "moons" and moons() == int(Levels.params(n0).moon) and not g.ob4.is_empty(), "уровень %d: цель «Разбей все луны», луны на поле" % n0)
	_blank("moons", 0)
	_row(13, ST, [0])
	g.board[idx(3, 13)] = MF
	g.board[idx(6, 11)] = MD
	g.board[idx(6, 12)] = ST
	var sc0: int = g.score
	_put([Vector2i(0, 13)])
	check(g.state == g.State.PLAYING and moons() == 1 and g.score >= sc0 + Ob4.MOON_SCORE and int(g.ob4.moon_out) == 1, "ряд с полной луной очищен — разбита (+%d), до цели ещё одна" % Ob4.MOON_SCORE)
	check(g.goal_status() == "Лун осталось: 1", "строка итога «Лун осталось: 1»")
	var inf: Dictionary = g.near.info(g)
	check(inf.left == 1 and inf.total == 2 and inf.close and NearMiss.headline(inf) == "Осталось разбить 1 луну!", "«почти получилось»: «Осталось разбить 1 луну!»")
	check(I18n.forms("near_moon_forms", 3) == "луны" and I18n.forms("near_moon_forms", 7) == "лун", "ru: 3 луны, 7 лун")
	# тёмная луна выдерживает очистку
	var my := -1
	for i in g.board.size():
		if g.board[i] == MD:
			my = i / C
	var cells: Array = []
	for x in C:
		if g.board[idx(x, my)] == g.EMPTY:
			cells.append(Vector2i(x, my))
	_put(cells)
	check(moons() == 1 and g.state == g.State.PLAYING, "ряд с тёмной луной очищен — луна уцелела")
	# полнолуние — и последняя луна разбита
	for i in g.board.size():
		if g.board[i] == MD:
			g.board[i] = MF
			my = i / C
	cells = []
	for x in C:
		if g.board[idx(x, my)] == g.EMPTY:
			cells.append(Vector2i(x, my))
	_put(cells)
	check(moons() == 0 and g.state == g.State.WIN, "в полнолуние последняя луна разбита — победа")
	# смена фазы в игре
	_blank("moons", 0)
	g.board[idx(3, 13)] = MD
	g.board[idx(4, 13)] = MF
	g.ob4 = Ob4.new_state({"moon_every": 1, "met_every": 0})
	_put([Vector2i(0, 13)])
	check(g.board[idx(3, 13)] == MF and g.board[idx(4, 13)] == MD and g.ob4_fx.phases.size() == 2, "после фигуры луны сменили фазу (с анимацией)")
	# помощь кристалла: часть лун гаснет
	_blank("moons", 0)
	for x in 4:
		g.board[idx(x, 13)] = MD if x % 2 else MF
	check(Ob4Draw.calm_some(g, 2) == 2 and moons() == 2 and count(ST) == 2, "помощь: 2 луны погасли (стали камнем)")
	check(Ob4Draw.calm_some(g, 5) == 1 and moons() == 1, "хотя бы одна луна остаётся")
	# цель без лун — кристаллы
	g.level_override = {"goal": "moons", "moon": 0, "rows": 3}
	g.start_level(34)
	g.level_override = {}
	check(g.goal == "crystals", "лун не поставлено — цель «кристаллы»")


func _test_game_meteor() -> void:
	print("— метеорит в игре")
	_blank("crystals", 1)
	_row(13, ST, [0, 1])
	g.board[idx(4, 13)] = MT
	g.board[idx(4, 12)] = CR
	g.ob4 = Ob4.new_state({"met_every": 1, "moon_every": 0})
	_put([Vector2i(7, 12)])
	check(g.board[idx(4, 11)] == ST and g.board[idx(4, 12)] == CR and g.crystals_left == 1, "после фигуры метеорит притянул камень на верх своей колонки")
	check(g.ob4_fx.dusts.size() == 1, "анимация звёздной пыли")
	var sc0: int = g.score
	_put([Vector2i(0, 13), Vector2i(1, 13)])
	check(count(MT) == 0 and g.score >= sc0 + Ob4.METEOR_SCORE, "ряд с метеоритом очищен — метеорит разбит (+%d)" % Ob4.METEOR_SCORE)


func _test_blast_dig() -> void:
	print("— взрыв и «Подкоп» разбивают и тёмные луны, и метеориты")
	_blank("moons", 0)
	g.board[idx(3, 12)] = MD
	g.board[idx(4, 12)] = MT
	g.board[idx(6, 6)] = MF
	for x in range(1, C):
		g.board[idx(x, 13)] = ST
	g.boost_bomb = true
	_put([Vector2i(3, 11)])
	check(count(MT) == 0 and moons() == 1 and int(g.ob4.moon_out) == 1, "«бомба в руку»: тёмная луна и метеорит разбиты")
	_blank("moons", 0)
	g.board[idx(2, 13)] = MD
	g.board[idx(5, 5)] = MF
	g.has_piece = false
	g.skill._do_dig(g, 2)
	_settle()
	check(moons() == 1 and int(g.ob4.moon_out) == 1, "«Подкоп» разбивает тёмную луну")


func _test_undo() -> void:
	print("— «Совиное время» возвращает луны, метеорит и отсчёты")
	_blank("crystals", 1)
	_row(13, ST, [0, 1])
	g.board[idx(3, 13)] = MD
	g.board[idx(6, 13)] = MT
	g.board[idx(5, 12)] = CR
	g.ob4 = Ob4.new_state({"moon_every": 1, "met_every": 1})
	var before: Array = Array(g.board).duplicate()
	var st0: Dictionary = g.ob4.duplicate()
	g.piece_type = 0
	g.piece_cells = [Vector2i(0, 0)]
	g.piece_pos = Vector2i(7, 11)
	g.has_piece = true
	g._set_state(g.State.PLAYING)
	g.hard_drop()
	_settle()
	check(Array(g.board) != before and count(MF) == 1 and g.board[idx(6, 12)] == ST, "фигура: луна стала полной, метеорит притянул камень")
	g.next_type = 0
	if not g.has_piece:
		g._spawn()
	check(g.undo_piece() and Array(g.board) == before and str(g.ob4) == str(st0), "отмена: поле и отсчёты лун и метеорита — как до фигуры")


func _test_bot_matches() -> void:
	print("— робот (Specials.resolve) разыгрывает луны и метеориты, как игра")
	var bad := 0
	for s in 24:
		var r := RandomNumberGenerator.new()
		r.seed = 9300 + s
		_blank("moons", 0)
		for y in range(9, 14):
			for x in C:
				if r.randf() < 0.85:
					var q := r.randf()
					g.board[idx(x, y)] = MD if q < 0.1 else (MF if q < 0.2 else (MT if q < 0.26 else (CR if q < 0.34 else ST)))
		var hole := -1
		for x in C:
			if g.board[idx(x, 13)] == g.EMPTY:
				hole = x
		if hole < 0:
			g.board[idx(0, 13)] = g.EMPTY
			hole = 0
		_row(12, ST, [hole])
		g.board[idx(hole, 12)] = g.EMPTY
		var sb := PackedInt32Array(g.board)
		var si := PackedInt32Array(g.piece_ids)
		sb[idx(hole, 13)] = 0
		sb[idx(hole, 12)] = 0
		si[idx(hole, 13)] = 77
		si[idx(hole, 12)] = 77
		var res: Dictionary = Specials.resolve(sb, si, C, g.ROWS, g.EMPTY, g.FALL_ALL)
		var m0 := moons()
		_put([Vector2i(hole, 13), Vector2i(hole, 12)])
		var gb := Array(g.board)
		if Array(sb) != gb and g.state != g.State.WIN:
			bad += 1
		if m0 - Ob4.moons(sb) != res.moon:
			bad += 1
	check(bad == 0, "24 случайных поля: поле и число разбитых лун у робота и в игре совпадают")


# ---------- Страж ----------

func _test_guardian() -> void:
	print("— «Звёздный скат»")
	var lv_ok := true
	for n in range(310, 401, 10):
		if not Guardian.is_level(n) or Guardian.kind_of(n) != "ray" or not Guardian.TUNE.has(n):
			lv_ok = false
	check(lv_ok and not Guardian.is_level(410) and not Guardian.is_level(305), "бой на 310, 320, …, 400 — скат, у каждого своя настройка")
	check(Guardian.ATTACKS.ray == ["eclipse", "starfall"], "удары: «Затмение», «Звездопад»")
	g.level_override = {}
	g.start_level(310)
	check(g.goal == Guardian.GOAL and str(g.guard.id) == "ray" and int(g.guard.max) == int(Guardian.TUNE[310][0]), "уровень 310 — бой со скатом, здоровье по настройке")
	# «Затмение»
	_blank("crystals", 1)
	g.guard = Guardian.new_state("ray", 30, 4, 3, 7, 2)
	g.goal = Guardian.GOAL
	_row(13, ST, [1])
	_row(12, ST, [1, 4])
	g.board[idx(0, 11)] = CR
	g.board[idx(2, 11)] = 3
	g.piece_ids[idx(2, 11)] = 9
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var tg := Guardian.targets(g.board, "eclipse", C, g.ROWS, r, 2, g.piece_ids)
	var tg_ok := tg.size() == Guardian.FROST_N + 2 and not tg.has(idx(0, 11))
	for i in tg:
		if not (g.board[i] == ST or (g.board[i] >= 0 and g.board[i] <= 6)):
			tg_ok = false
	check(tg_ok, "цель «Затмения» — 5 верхних клеток стопок (сила 2), кристалл не выбирается")
	g.guard.kind = "eclipse"
	g.guard.tgt = tg
	var before: Array = Array(g.board).duplicate()
	Guardian.strike(g)
	var ecl_ok := true
	for i in before.size():
		if before[i] != g.board[i] and not (tg.has(i) and g.board[i] == MD):
			ecl_ok = false
	check(ecl_ok and count(MD) == tg.size() and g.board[idx(0, 11)] == CR, "клетки цели стали тёмными лунами, остальное (и кристалл) не тронуто")
	# висячие кусочки фигур не выбираются: превращение не оставляет ничего висеть
	var e := empty_board()
	var eid: Array = e.duplicate()
	eid.fill(0)
	for q in [12 * 8 + 2, 12 * 8 + 3, 12 * 8 + 4]:
		e[q] = 1
		eid[q] = 9
	e[13 * 8 + 3] = ST
	var r2 := RandomNumberGenerator.new()
	r2.seed = 1
	var et := Ob4.eclipse_targets(e, eid, 8, 14, r2, 8)
	check(not et.has(12 * 8 + 3) and et.has(13 * 8 + 0) == false, "середина «полки» на опоре не превращается — её крылья повисли бы")
	# «Звездопад»
	_blank("crystals", 1)
	g.guard = Guardian.new_state("ray", 30, 4, 3, 7, 2)
	g.goal = Guardian.GOAL
	_row(13, ST, [1])
	_row(12, ST, [1, 4])
	tg = Guardian.targets(g.board, "starfall", C, g.ROWS, r, 2, g.piece_ids)
	check(tg.size() == 3, "цель «Звездопада» — три соседние колонки")
	g.guard.kind = "starfall"
	g.guard.tgt = tg
	var s0 := count(ST)
	before = Array(g.board).duplicate()
	Guardian.strike(g)
	var only_empty := true
	for i in before.size():
		if before[i] != g.board[i] and before[i] != g.EMPTY:
			only_empty = false
	check(count(MT) == 1 and count(ST) == s0 + 5 and only_empty, "6 камней (сила 2), один из них — метеорит; только в пустые клетки")
	# урон: разбитая луна — как кристалл
	var b := PackedInt32Array(empty_board())
	var ids := PackedInt32Array()
	ids.resize(b.size())
	ids.fill(0)
	for x in 8:
		b[13 * 8 + x] = ST
	b[13 * 8 + 2] = MF
	var res: Dictionary = Specials.resolve(b, ids, 8, 14, -1)
	check(res.moon == 1 and res.dmg == 1 + Guardian.GEM_DMG, "урон стражу: линия + разбитая луна (+%d)" % Guardian.GEM_DMG)
	# «Растущий камень» сдвигает клетки цели «Затмения»
	_blank("crystals", 1)
	g.guard = Guardian.new_state("ray", 30, 4, 3, 7, 1)
	g.guard.kind = "eclipse"
	g.guard.tgt = [idx(3, 12)]
	var row: Array = []
	row.resize(C)
	row.fill(ST)
	row[0] = -1
	Rise.push_up(g, row)
	check(g.guard.tgt == [idx(3, 11)], "подъём ряда сдвигает цель «Затмения» вместе с полем")
	g.guard = {}


# ---------- Тексты ----------

func _test_texts() -> void:
	print("— тексты ru/en")
	var miss: Array = []
	for k in Ch4Text.STR["en"]:
		if not Ch4Text.STR["ru"].has(k) or str(Ch4Text.STR["ru"][k]).strip_edges() == "":
			miss.append(k)
	check(miss.is_empty() and Ch4Text.STR["en"].size() == Ch4Text.STR["ru"].size(), "одни и те же ключи на en и ru %s" % str(miss))
	check(I18n.missing_keys().is_empty(), "ни одного непереведённого ключа")
	I18n.set_lang("ru")
	check(I18n.t("chapter_name_4") == "Звёздный свод" and I18n.t("guard_name_ray") == "Звёздный скат", "ru: «Звёздный свод», «Звёздный скат»")
	var small := []
	var bw: float = g.COLS * g.CELL
	if g.screens == null:
		g.screens = load("res://scripts/screens.gd").new(g)
	for l in ["en", "ru"]:
		I18n.set_lang(l)
		for k in ["tip_moon", "tip_meteor"]:
			if g.screens.fit_size(I18n.t(k), bw - 20 - 84, 26) < 20:
				small.append(l + ":" + k)
		for k in ["pre_moon", "pre_meteor"]:
			# как в prelevel_ui.gd: от конца слова «Цель» (+ значок) до края блока цели шириной 600
			var lw: float = g.font.get_string_size(I18n.t("pre_goal"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			if g.font.get_string_size(I18n.t(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > minf(330.0, 600.0 - 22.0 - 156.0 - lw - 52.0):
				small.append(l + ":" + k)
		for k in ["moon_out", "meteor_out", "moon_held", "moon_rise", "meteor_dust", "boost_moon_popup", "goal_moons_start"]:
			if g.font.get_string_size(I18n.t(k).replace("%d", "9"), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x > bw:
				small.append(l + ":" + k)
		if g.font.get_string_size(I18n.t("moon_out_n") % 9, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x > bw:
			small.append(l + ":moon_out_n")
		for k in ["panel_moons", "panel_moons_left"]:
			if g.font.get_string_size(I18n.t(k), HORIZONTAL_ALIGNMENT_LEFT, -1, g.access.fs(22)).x > g.W - g.panel_x - 20.0:
				small.append(l + ":" + k)
		if g.screens.fit_size(I18n.t("near_moon") % [12, I18n.forms("near_moon_forms", 12)], 650, 44) < 30:
			small.append(l + ":near_moon")
		if GuardianDraw.fit(g, GuardianDraw.name_of("ray"), GuardianDraw.col_w(), 28) < 22:
			small.append(l + ":ray")
		for kind in Guardian.ATTACKS.ray:
			if GuardianDraw.fit(g, I18n.t("guard_in") % [I18n.t("guard_atk_" + kind), 9], GuardianDraw.col_w() - 58, 25) < 18:
				small.append(l + ":in_" + kind)
			if g.font.get_string_size(I18n.t("guard_arm") % I18n.t("guard_atk_" + kind), HORIZONTAL_ALIGNMENT_LEFT, -1, Guardian.POP).x > bw - 20:
				small.append(l + ":arm_" + kind)
		for k in range(1, 11):
			if g.screens.fit_size(I18n.t("hall_c4_%d" % k), 580, 24) < 20:
				small.append(l + ":hall_c4_%d" % k)
		if g.screens.fit_size(Chapters.chapter_title(4), 600, 40) < 28:
			small.append(l + ":chapter_title_4")
	I18n.set_lang("ru")
	check(small.is_empty(), "подсказки, строки перед уровнем, надписи, панель, «почти», скат, залы и глава влезают %s" % str(small))


## 0.26: сова-лавочник по-английски везде Hoot (раньше в кузнице — Master Hoot, в лавке/фонаре/подарках — Uh).
func _test_hoot() -> void:
	print("— английское имя совы-лавочника")
	I18n.set_lang("en")
	var uh: Array = []
	var hoot := 0
	var re := RegEx.new()
	re.compile("\\bUh\\b")
	for dct in I18n._dicts("en"):
		for k in dct:
			var t := str(dct[k])
			if re.search(t) != null:
				uh.append(k)
			if t.contains("Hoot"):
				hoot += 1
	check(uh.is_empty() and hoot >= 8, "в английских строках нет «Uh», везде Hoot (%d строк) %s" % [hoot, str(uh)])
	check(I18n.t("shop_title") == "Hoot's Shop" and I18n.t("forge_master") == "Master Hoot" and I18n.t("lantern_title").begins_with("Hoot's Lantern"), "лавка, кузница и фонарь — Hoot")
	I18n.set_lang("ru")
	check(I18n.t("shop_title") == "Лавка Уха" and I18n.t("forge_master") == "Мастер Ух", "по-русски сова по-прежнему Ух")


# ---------- Главы и корона 4 ----------

func _test_chapters() -> void:
	print("— Глава 4: прогрессия и корона")
	Chapters.content_override = -1
	check(Chapters.count() == 4 and Chapters.is_available(4) and not Chapters.is_available(5) and Chapters.last_level() == 400, "четыре главы, уровни до 400, глава 5 «скоро»")
	check(Chapters.chapter_of(301) == 4 and Chapters.chapter_of(400) == 4 and Chapters.playable(400) and not Chapters.playable(401), "301–400 — глава 4")
	check(Chapters.chapter_title(4) == "Глава 4 · Звёздный свод", "название главы")
	var halls_ok := true
	var cols := {}
	for k in range(1, 11):
		var gh := Chapters.gem_id(4, k)
		if Chapters.hall_title(gh) != I18n.t("hall_c4_%d" % k) or not I18n.has("hall_c4_%d" % k):
			halls_ok = false
		cols[Chapters.gem_color(gh).to_html(false)] = true
	check(halls_ok and Chapters.hall_title(31) == "Лунный грот" and Chapters.hall_title(40) == "Звёздный престол", "у залов 31–40 свои названия")
	check(cols.size() == 10, "у каждого зала главы 4 свой цвет самоцвета")
	var close := 0
	for k in range(1, 10):
		var a: Color = Chapters.gem_color(Chapters.gem_id(4, k))
		var b2: Color = Chapters.gem_color(Chapters.gem_id(4, k + 1))
		if absf(a.h - b2.h) < 0.02 and absf(a.v - b2.v) < 0.05:
			close += 1
	check(close == 0, "соседние залы заметно отличаются цветом")
	var c3: Color = Chapters.gem_color(Chapters.gem_id(3, 1))
	check(Chapters.gem_color(Chapters.gem_id(4, 1)) != c3 and Chapters.gem_color(Chapters.gem_id(4, 1)) != Chapters.gem_color(Chapters.gem_id(2, 1)), "палитра главы 4 своя (не повтор глав 2–3)")
	check(Chapters.chapter_gems(4, 301) == 0 and Chapters.chapter_gems(4, 351) == 5 and not Chapters.crown_done(4, 400), "по ходу главы самоцветы встают в корону 4")
	check(Chapters.gem_for_win(400, 400) == 40 and Chapters.completes_crown(40), "победа на 400-м — самоцвет 40, корона главы 4 собрана")
	check(Chapters.crown_done(4, 401) and Chapters.crowns_done(401) == 4 and Chapters.chapters_started(401) == 4 and Chapters.shelf_first(401) == 1, "после 400-го — четыре короны на полке")
	check(Chapters.is_content_end(401) and not Chapters.is_content_end(400), "после 400-го — «Новая глава скоро»")
	check(Meta.gem_count(401) == 40 and Meta.gem_count(9999) == 40, "самоцветов 40, больше не бывает")
	# ветеран, ждавший на конце готовых уровней (max_level 301), продолжает Главой 4
	var c := ConfigFile.new()
	var stars := {}
	for n in range(1, 301):
		stars[n] = 2
	c.set_value("progress", "max_level", 301)
	c.set_value("progress", "chapters", Chapters.SAVE_VERSION)
	c.set_value("progress", "stars", stars)
	c.set_value("meta", "hero", "owl")
	c.set_value("meta", "shards", 777)
	c.set_value("tour", "done", true)
	c.set_value("stats", "gift", true)
	c.save(SAVE)
	g.meta = Meta.new()
	g.stars = {}
	g.max_level = 1
	g._load()
	check(g.max_level == 301 and g.level == 301 and g.stars.size() == 300 and g.meta.shards == 777, "сохранение с max_level 301: продолжает с 301-го, звёзды и осколки на месте")
	check(not Chapters.is_content_end(g.max_level) and Chapters.playable(g.level) and Chapters.chapter_gems(3, g.max_level) == 10 and Chapters.crowns_done(g.max_level) == 3, "уровень 301 играбелен, три короны собраны")
	g.level_override = {"guardian": "off"}
	g.start_level(301)
	check(g.state == g.State.PLAYING and g.level == 301 and moons() == int(Levels.params(301).moon), "уровень 301 начинается (луна на поле)")
	g.level_override = {}
	# прошёл 350 (тестовая сборка) — ничего не теряет
	c.set_value("progress", "max_level", 351)
	c.save(SAVE)
	g._load()
	check(g.max_level == 351 and g.level == 351 and Chapters.chapter_gems(4, g.max_level) == 5, "сохранение с max_level 351 — продолжает с 351-го, 5 самоцветов главы 4")


# ---------- Рисунок ----------

func _test_drawing() -> void:
	print("— рисунок лун, метеорита, ската, экрана перед уровнем")
	_blank("moons", 0)
	g.ob4 = Ob4.new_state({"moon_every": 3, "met_every": 2})
	g.ob4.met_timer = 1
	g.board[idx(2, 13)] = MD
	g.board[idx(3, 13)] = MF
	g.board[idx(5, 13)] = MT
	g.board[idx(5, 12)] = ST
	g.ob4_fx.on_turn(g, {"phase": [idx(3, 13)], "dust": [[idx(5, 13), idx(5, 11)]]})
	for k in ["tip_moon", "tip_meteor"]:
		g.obst_tip = k
		g.queue_redraw()
		await process_frame
	g.guard = Guardian.new_state("ray", 30, 4, 3, 7, 1)
	g.goal = Guardian.GOAL
	for kind in ["eclipse", "starfall"]:
		g.guard.kind = kind
		g.guard.tgt = [idx(5, 12), idx(2, 13)] if kind == "eclipse" else [2, 3, 4]
		g.queue_redraw()
		await process_frame
	g.guard = {}
	g.goal = "moons"
	g._lose()
	g.state_time = 2.0
	g.queue_redraw()
	await process_frame
	check(g.state == g.State.LOSE, "луны, метеорит (скоро звездопад), анимации, подсказки, удары ската и итог рисуются без ошибок")
	check(ObstaclesDraw.tip_of([MD, Obstacles.EMBER]) == "tip_moon" and ObstaclesDraw.tip_of([MF, MT, Obstacles.GEYSER]) == "tip_meteor", "подсказка — о новом препятствии главы")
	var pl = load("res://scripts/prelevel_ui.gd")
	check(pl.obst_key({"meteor": 1, "moon": 2}) == "pre_meteor" and pl.obst_key({"moon": 2, "ember": 1}) == "pre_moon" and pl.obst_key({"ember": 2}) == "pre_ember", "строка перед уровнем: метеорит / луны (прежние — как были)")


# ---------- Робот ----------

func _test_bot_sample() -> void:
	print("— робот tools/level_bot.gd проходит выборку уровней Главы 4")
	var bot = _bot()
	var sample := [301, 302, 312, 321, 326, 337, 346, 362, 372, 389, 397]
	var res := {}
	var ok := true
	var t0 := Time.get_ticks_msec()
	for n in sample:
		var wins := 0
		for k in 5:
			seed(26000 + n * 31 + k)
			g.meta.lantern = 0
			g.level_override = {"guardian": "off"}
			g.start_level(n)
			var r: Dictionary = bot._play(200)
			if r.win:
				wins += 1
		res[n] = wins
		if wins < 3:
			ok = false
	g.level_override = {}
	check(ok, "робот («хорошая игра») побеждает не реже 3 из 5 на каждом уровне выборки %s (%.0f с)" % [str(res), (Time.get_ticks_msec() - t0) / 1000.0])
	bot.free()
