extends SceneTree
## Тесты 0.25: Глава 3 «Огненные недра» — уровни 201–300 (scripts/levels_ch3.gd, генератор tools/ch3_levels.py),
## угли и гейзеры (scripts/obstacles3.gd, рисунок obstacles3_draw.gd), цель «потуши угли», страж «Магмовый голем»
## (scripts/guardian.gd), тексты (scripts/ch3_text.gd), прогрессия и корона главы 3 (scripts/chapters.gd).
##   таблица: 100 уровней, levels.gd берёт 201–300 отсюда, после 300-го — по кругу 295–300, Levels.count() = 300;
##   поля и пределы, все уровни запускаются, раскладка повторяется, препятствий столько, сколько в строке;
##   разнообразие залов, мягкое введение углей (зал 21) и гейзеров (зал 23), «Растущий камень» по правилам Главы 2;
##   правила углей и гейзеров: удар, огонь (только простой камень, «остыли» — нет огня), извержение (стопка вверх,
##   камень над жерлом; нет — в верхние ряды, если ряд закрылся бы сам, кротёнок/тайник, что-то повисло бы),
##   падение поодиночке, подъём «Растущего камня» вместе с ними, «Совиное время», взрыв и подкоп, робот = игра;
##   цель «потуши угли»: панель, итог, «почти получилось», помощь, победа;
##   страж: голем на 210…300, удары «Искры» и «Извержение», урон за потушенные угли;
##   тексты ru/en: все ключи, влезают; главы: 3 главы, названия залов, корона 3, ветераны за 200 продолжают в 201.
## Запуск: godot --headless --path block_game -s tests/test_v025_chapter3.gd

const Levels := preload("res://scripts/levels.gd")
const LevelsCh3 := preload("res://scripts/levels_ch3.gd")
const Specials := preload("res://scripts/specials.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const Ob3 := preload("res://scripts/obstacles3.gd")
const Ob3Draw := preload("res://scripts/obstacles3_draw.gd")
const ObstaclesDraw := preload("res://scripts/obstacles_draw.gd")
const Guardian := preload("res://scripts/guardian.gd")
const GuardianDraw := preload("res://scripts/guardian_draw.gd")
const Chapters := preload("res://scripts/chapters.gd")
const Rise := preload("res://scripts/rise.gd")
const Gravity := preload("res://scripts/gravity.gd")
const NearMiss := preload("res://scripts/near_miss.gd")
const I18n := preload("res://scripts/i18n.gd")
const Ch3Text := preload("res://scripts/ch3_text.gd")
const Meta := preload("res://scripts/meta.gd")
const SAVE := "user://save.cfg"
const FIRST := 201
const LAST := 300
const ST := 7
const CR := 8
const EM := 20
const GY := 21
const KNOWN := ["rows", "h2", "c", "deep", "hang", "h3", "well", "isl", "ic", "bomb", "chest", "boost", "goal",
	"side", "door", "perch", "moves", "par", "seed", "rest", "shaft",
	"chain", "chain_s", "ice", "ice_gem", "vine", "vine_every", "ff", "ff_every", "ff_need", "put", "rise",
	"ember", "ember_every", "geyser", "gey_every"]
const KINDS := {"ember": ["ember"], "geyser": ["geyser"], "chain": ["chain", "chain_s"], "ice": ["ice", "ice_gem"], "vine": ["vine"], "ff": ["ff"]}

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
	_test_ember_rules()
	_test_geyser_rules()
	_test_gravity_rise()
	_test_game_embers()
	_test_game_geyser()
	_test_blast_dig()
	_test_undo()
	_test_bot_matches()
	_test_guardian()
	_test_texts()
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
	return Ob3.count(g.board, v)


func board_str() -> String:
	var s := ""
	for v in g.board:
		s += str(v) + ","
	return s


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
	g.obst_tip = ""
	g.rise_every = 0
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
	print("— Глава 3 в levels.gd")
	check(LevelsCh3.COUNT == 100 and LevelsCh3.LEVELS.size() == 100 and Levels.count() >= 300, "в Главе 3 100 уровней, всего готово не меньше 300 (0.26: с Главой 4 — 400)")
	check(LevelsCh3.HALL_THEMES.size() == 10, "у каждого из 10 залов есть тема")
	var same := true
	for i in range(1, 101):
		var a: Dictionary = Levels.params(200 + i)
		var b: Dictionary = LevelsCh3.def(i)
		for k in b:
			if str(a.get(k)) != str(b[k]):
				same = false
		if str(LevelsCh3.params(i)) != str(a) or str(Levels.row(200 + i)) != str(LevelsCh3.LEVELS[i - 1]):
			same = false
	check(same, "Levels.params(200 + i) = LevelsCh3.def(i) (+ скорость), Levels.row — строка таблицы")
	check(str(Levels.row(150)) == str(load("res://scripts/levels_ch2.gd").LEVELS[49]) and str(Levels.row(7)) == str(Levels.LEVELS[6]), "Levels.row: главы 1 и 2 — их таблицы")
	var cyc := true
	var last := Levels.count()
	for n in range(last + 1, last + 19):
		if Levels.params(n).seed != Levels.params(last - 5 + (n - last - 1) % 6).seed:
			cyc = false
	check(cyc, "после последнего готового уровня (0.26: 400-го) — по кругу раскладки шести последних")
	var d: Dictionary = LevelsCh3.def(1)
	d.rows = 99
	check(int(LevelsCh3.def(1).rows) != 99, "def() отдаёт копию")
	var speed_ok := true
	for n in range(FIRST, LAST + 1):
		var p: Dictionary = Levels.params(n)
		if p.base != Levels.base_speed(n) or p.speed > Levels.MAX_SPEED:
			speed_ok = false
	check(speed_ok, "скорость Главы 3 — по общим правилам levels.gd")


func _test_fields() -> void:
	print("— поля строк")
	var known_ok := true
	var range_ok := true
	var seeds := {}
	for i in range(1, 101):
		var p: Dictionary = LevelsCh3.def(i)
		for k in p:
			if not KNOWN.has(k):
				known_ok = false
				printerr("    уровень ", 200 + i, ": неизвестное поле ", k)
		if not (p.has("seed") and p.has("par") and int(p.par) > 0 and int(p.rows) >= 2 and int(p.rows) <= 5 and int(p.c) >= 1 and int(p.c) <= 8):
			range_ok = false
		if float(p.get("h3", 0.0)) > 2.0 or int(p.get("well", 0)) > 6 or int(p.get("isl", 0)) > 3 or int(p.get("hang", 0)) > 2:
			range_ok = false
		if int(p.get("chain", 0)) + int(p.get("ice_gem", 0)) > int(p.c) or int(p.get("vine", 0)) > 3 or int(p.get("ff", 0)) > 8:
			range_ok = false
		if int(p.get("ember", 0)) > Ob3.MAX_EMBER or int(p.get("geyser", 0)) > Ob3.MAX_GEYSER:
			range_ok = false
		if (p.has("ember_every") and int(p.ember_every) < 2) or (p.has("gey_every") and int(p.gey_every) < 3):
			range_ok = false
		if not (str(p.get("goal", "crystals")) in ["crystals", "pet", "chest", "fireflies", "embers"]):
			range_ok = false
		if str(p.get("goal", "")) == "embers" and int(p.get("ember", 0)) < 1:
			range_ok = false
		if str(p.get("goal", "")) == "pet" and int(p.get("geyser", 0)) > 0:
			range_ok = false  # гейзер не поднимает кротёнка — на уровнях с ним гейзеров нет
		seeds[int(p.seed)] = true
	check(known_ok, "в строках только известные поля")
	check(range_ok, "поля в пределах (углей ≤ %d, гейзеров ≤ %d, огонь не чаще раза в 2 фигуры, извержение — в 3; цель известна)" % [Ob3.MAX_EMBER, Ob3.MAX_GEYSER])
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
	for n in range(FIRST, LAST + 1):
		var p: Dictionary = Levels.params(n)
		g.start_level(n)
		var a := board_str()
		if g.goal != Specials.goal_of(p):
			goal_ok = false
			printerr("    уровень ", n, ": цель ", g.goal, " вместо ", Specials.goal_of(p))
		var want := {EM: int(p.get("ember", 0)), GY: int(p.get("geyser", 0)), Obstacles.CHAIN_GEM: int(p.get("chain", 0)),
			Obstacles.CHAIN: int(p.get("chain_s", 0)), Obstacles.ICE_GEM: int(p.get("ice_gem", 0)), Obstacles.ICE: int(p.get("ice", 0)),
			Obstacles.VINE: int(p.get("vine", 0)), Obstacles.FIREFLY: int(p.get("ff", 0))}
		for v in want:
			if count(v) != want[v]:
				obst_ok = false
				printerr("    уровень ", n, ": клеток ", v, " — ", count(v), " вместо ", want[v])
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
		var want_tip := "tip_geyser" if int(p.get("geyser", 0)) > 0 else ("tip_ember" if int(p.get("ember", 0)) > 0 else "")
		if want_tip != "" and g.obst_tip != want_tip:
			tip_ok = false
		g.start_level(n)
		if board_str() != a:
			det_ok = false
	g.level_override = {}
	check(goal_ok, "цель каждого уровня на месте (угли, кротёнок, тайник, светлячки поместились)")
	check(obst_ok, "углей, гейзеров и препятствий Главы 2 на поле ровно столько, сколько в строке уровня")
	check(gems_ok, "все кристаллы на месте")
	check(det_ok, "уровни 201–300 всегда одинаковые")
	check(fill_ok, "старт свободный: не выше 6 рядов и не больше 30% клеток")
	check(tip_ok, "подсказка над полем — о гейзере или углях (они новее препятствий Главы 2)")


func _test_variety() -> void:
	print("— разнообразие залов и мягкое введение")
	var goals_ok := true
	var theme_ok := true
	var intro_ok := true
	var finale_ok := true
	var rest_ok := true
	var all_goals := {}
	for h in 10:
		var theme: String = LevelsCh3.HALL_THEMES[h]
		var goals := {}
		var with_theme := 0
		var rests := 0
		var multi := 0
		for j in 10:
			var p: Dictionary = LevelsCh3.def(h * 10 + j + 1)
			var gl := str(p.get("goal", "crystals"))
			goals[gl] = true
			all_goals[gl] = true
			var ks := kinds_of(p)
			var has_ch3 := ks.has("ember") or ks.has("geyser")
			if (theme in ["ember", "geyser"] and ks.has(theme)) or (theme in ["fire", "mix"] and has_ch3):
				with_theme += 1
			if ks.size() >= 2:
				multi += 1
			if p.get("rest", false):
				rests += 1
			# гейзеры не раньше зала 23
			if h < 2 and ks.has("geyser"):
				theme_ok = false
		if goals.size() < 3:
			goals_ok = false
			printerr("    зал ", 21 + h, ": целей ", goals.size())
		if with_theme < 7 or (theme == "mix" and multi < 7):
			theme_ok = false
			printerr("    зал ", 21 + h, ": тема ", theme, " на ", with_theme, " уровнях")
		if rests < 1:
			rest_ok = false
		var fin: Dictionary = LevelsCh3.def(h * 10 + 10)
		if fin.get("rest", false):
			finale_ok = false
	for pair in [[0, "ember"], [2, "geyser"]]:
		var p1: Dictionary = LevelsCh3.def(int(pair[0]) * 10 + 1)
		if not (p1.get("rest", false) and kinds_of(p1) == [pair[1]] and int(p1.rows) <= 3):
			intro_ok = false
		g.level_override = {}
		g.start_level(200 + int(pair[0]) * 10 + 1)
		if g.obst_tip != "tip_" + str(pair[1]):
			intro_ok = false
	check(goals_ok, "в каждом зале не меньше 3 разных целей")
	check(all_goals.size() == 5 and all_goals.has("embers"), "в главе все 5 целей, в т.ч. новая «потуши угли»")
	check(theme_ok, "тема зала на 7+ уровнях (угли / гейзеры / оба / всё вместе), гейзеры — не раньше зала 23")
	check(intro_ok, "угли (зал 21) и гейзер (зал 23) вводятся мягко: отдых, одно препятствие, подсказка о нём")
	check(finale_ok and rest_ok, "в каждом зале есть отдых; 10-й уровень — не отдых")
	var diff_ok := true
	var prev_goal := ""
	for i in range(1, 101):
		var gl := str(LevelsCh3.def(i).get("goal", "crystals"))
		if gl != "crystals" and gl == prev_goal:
			diff_ok = false
		prev_goal = gl
	check(diff_ok, "особая цель не два уровня подряд")
	var last := 0
	var gap_ok := true
	for n in range(190, LAST + 1):
		if Levels.params(n).get("rest", false):
			if last > 0 and n - last > 7:
				gap_ok = false
			last = n
	check(gap_ok and LAST - last <= 7, "отдых не реже чем через 7 уровней")


func _test_rise() -> void:
	print("— «Растущий камень» в Главе 3 (правила Главы 2)")
	var lv: Array = []
	for n in range(FIRST, LAST + 1):
		if int(Levels.params(n).get("rise", 0)) > 0:
			lv.append(n)
	var bad := 0
	for n in lv:
		var p: Dictionary = Levels.params(n)
		if n % 10 == 0 or p.get("rest", false) or Specials.goal_of(p) != "crystals" or lv.has(n + 1):
			bad += 1
	var crystal_lv := 0
	for n in range(FIRST, LAST + 1):
		if n % 10 != 0 and Specials.goal_of(Levels.params(n)) == "crystals" and not Levels.params(n).get("rest", false):
			crystal_lv += 1
	print("    уровни: ", lv, " из ", crystal_lv, " обычных с кристаллами")
	check(lv.size() >= 12 and lv.size() <= 20 and bad == 0, "%d уровней с подъёмом: только «кристаллы», не страж, не отдых, не два подряд" % lv.size())


# ---------- Правила ----------

func _test_ember_rules() -> void:
	print("— угли: удар, огонь, «остыли»")
	check(Obstacles.ALL.has(EM) and Obstacles.ALL.has(GY) and Obstacles.EMBER == Ob3.EMBER and Obstacles.GEYSER == Ob3.GEYSER, "угли и гейзер — препятствия (Obstacles.ALL)")
	check(Specials.LOOSE == Ob3.LOOSE, "Specials.LOOSE и Ob3.LOOSE совпадают (угли и гейзер падают поодиночке)")
	for cas in [[false, false], [true, false], [false, true]]:
		check(Obstacles.after_hit(EM, cas[0], cas[1]) == -1 and Obstacles.after_hit(GY, cas[0], cas[1]) == -1, "любой удар тушит уголёк и засыпает гейзер (каскад %s, взрыв %s)" % [cas[0], cas[1]])
	var b: Array = []
	b.resize(8 * 14)
	b.fill(-1)
	for x in 8:
		b[13 * 8 + x] = ST
	b[13 * 8 + 2] = EM
	b[13 * 8 + 5] = GY
	b[12 * 8 + 3] = EM
	var res: Dictionary = Obstacles.process(b, [13], [], [], false, 8, 14)
	check(res.ember == 1 and res.geyser == 1 and res.ember_cool, "очистка ряда: 1 уголёк потушен, 1 гейзер засыпан, угли «остыли»")
	res = Obstacles.process(b, [], [11 * 8 + 3], [], false, 8, 14)
	check(res.ember == 0 and res.ember_cool, "очищена клетка рядом с угольком — «остыли» (огня в этот ход не будет)")
	# огонь: только в простой камень рядом
	b.fill(-1)
	b[10 * 8 + 3] = EM
	b[10 * 8 + 4] = CR
	b[10 * 8 + 2] = 3
	b[11 * 8 + 3] = Obstacles.ICE
	b[9 * 8 + 3] = ST
	var ids: Array = []
	ids.resize(b.size())
	ids.fill(0)
	check(Ob3.ember_targets(b, 8, 14) == [9 * 8 + 3], "огонь — только в соседний простой камень (не кристалл, не фигура, не лёд)")
	var st := Ob3.new_state({"ember_every": 2})
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var t1 := Ob3.turn(b, ids, st, 8, 14, r)
	check(t1.spread == -1 and int(st.ember_timer) == 1, "первая фигура — отсчёт 1 из 2")
	var t2 := Ob3.turn(b, ids, st, 8, 14, r)
	check(t2.spread == 9 * 8 + 3 and b[9 * 8 + 3] == EM and b[10 * 8 + 4] == CR and int(st.ember_timer) == 0, "вторая — огонь перекинулся на камень, кристалл цел")
	st.ember_cool = true
	b[8 * 8 + 3] = ST
	st.ember_timer = 1
	var t3 := Ob3.turn(b, ids, st, 8, 14, r)
	check(t3.spread == -1 and int(st.ember_timer) == 0 and not st.ember_cool, "угли «остыли» — огня нет, отсчёт заново")
	var st0 := Ob3.new_state({"ember_every": 0})
	var t4 := Ob3.turn(b, ids, st0, 8, 14, r)
	check(t4.spread == -1, "ember_every: 0 — угли не разгораются")
	# повтор: тот же исход при том же зерне и номере фигуры
	var b1: Array = b.duplicate()
	var b2: Array = b.duplicate()
	var s1 := {"ember_every": 1, "ember_timer": 0, "ember_cool": false}
	var s2 := s1.duplicate()
	Obstacles.turn(b1, ids.duplicate(), s1, 8, 14, 77, 5)
	Obstacles.turn(b2, ids.duplicate(), s2, 8, 14, 77, 5)
	check(b1 == b2, "огонь зависит от зерна уровня и номера фигуры (повтор партии — тот же)")


func _test_geyser_rules() -> void:
	print("— гейзер: извержение")
	var b: Array = []
	b.resize(8 * 14)
	b.fill(-1)
	var ids: Array = []
	ids.resize(b.size())
	ids.fill(0)
	for x in 8:
		b[13 * 8 + x] = ST
	b[13 * 8 + 0] = -1
	b[13 * 8 + 4] = GY
	b[12 * 8 + 4] = CR
	b[11 * 8 + 4] = 2
	ids[11 * 8 + 4] = 5
	var st := Ob3.new_state({"gey_every": 2, "ember_every": 0})
	var r := RandomNumberGenerator.new()
	var t1 := Ob3.turn(b, ids, st, 8, 14, r)
	check(t1.erupt.is_empty() and int(st.gey_timer) == 1, "до извержения 1 фигура")
	var t2 := Ob3.turn(b, ids, st, 8, 14, r)
	check(t2.erupt == [13 * 8 + 4] and b[12 * 8 + 4] == ST and b[11 * 8 + 4] == CR and b[10 * 8 + 4] == 2 and ids[10 * 8 + 4] == 5 and ids[12 * 8 + 4] == 0,
		"извержение: стопка над жерлом (кристалл, фигура) на клетку выше, над жерлом — камень")
	check(b[13 * 8 + 4] == GY and Obstacles.gems(b) == 1, "гейзер на месте, кристалл не пропал")
	# не в верхние ряды
	var c: Array = []
	c.resize(8 * 14)
	c.fill(-1)
	var cid: Array = c.duplicate()
	cid.fill(0)
	c[13 * 8 + 1] = GY
	for y in range(Ob3.TOP, 13):
		c[y * 8 + 1] = ST
	check(not Ob3.can_lift(c, cid, 1, 12, 8, 14), "стопка дошла до 4 верхних рядов — извержения нет")
	c[Ob3.TOP * 8 + 1] = -1
	check(Ob3.can_lift(c, cid, 1, 12, 8, 14), "на ряд ниже — можно")
	# не закрывает ряд сам
	var d: Array = []
	d.resize(8 * 14)
	d.fill(-1)
	var did: Array = d.duplicate()
	did.fill(0)
	d[13 * 8 + 3] = GY
	for x in 8:
		if x != 3:
			d[12 * 8 + x] = ST
	check(not Ob3.can_lift(d, did, 3, 12, 8, 14), "камень над жерлом закрыл бы ряд — извержения нет")
	d[12 * 8 + 6] = -1
	check(Ob3.can_lift(d, did, 3, 12, 8, 14), "в ряду ещё дыра — можно")
	# кротёнок и тайник не поднимаются
	d[12 * 8 + 3] = g.PET
	check(not Ob3.can_lift(d, did, 3, 12, 8, 14), "кротёнок над жерлом — извержения нет")
	d[12 * 8 + 3] = g.CHEST
	check(not Ob3.can_lift(d, did, 3, 12, 8, 14), "тайник — тоже")
	# ничего не повисает: фигура-«Т» лежит на жерле только серединой — её «крылья» повисли бы
	var e: Array = []
	e.resize(8 * 14)
	e.fill(-1)
	var eid: Array = e.duplicate()
	eid.fill(0)
	e[13 * 8 + 3] = GY
	for q in [12 * 8 + 2, 12 * 8 + 3, 12 * 8 + 4, 11 * 8 + 3]:
		e[q] = 1
		eid[q] = 9
	check(Ob3.can_lift(e, eid, 3, 12, 8, 14) == false, "«Т» лежит на жерле серединой — поднять нельзя (крылья повисли бы)")
	var f: Array = e.duplicate()
	var fid: Array = eid.duplicate()
	for q in [12 * 8 + 2, 12 * 8 + 4]:
		f[q] = -1
		fid[q] = 0
	check(Ob3.can_lift(f, fid, 3, 12, 8, 14), "вертикальная фигура в колонке — поднимается целиком")


func _test_gravity_rise() -> void:
	print("— каскады, гравитация и «Растущий камень»")
	var b := PackedInt32Array()
	b.resize(8 * 14)
	b.fill(-1)
	var ids := PackedInt32Array()
	ids.resize(b.size())
	ids.fill(0)
	b[5 * 8 + 2] = EM
	b[4 * 8 + 6] = GY
	b[13 * 8 + 2] = ST
	var fall := Gravity.settle(b, ids, 8, 14, -1, Specials.LOOSE, -1)
	check(b[12 * 8 + 2] == EM and b[13 * 8 + 6] == GY and fall[13 * 8 + 6] == 9, "уголёк и гейзер падают поодиночке, как камень")
	# «Растущий камень» поднимает и их
	_blank("crystals", 1)
	g.board[idx(2, 13)] = EM
	g.board[idx(5, 13)] = GY
	g.board[idx(5, 12)] = CR
	g.board[idx(0, 12)] = ST
	var before: Array = Array(g.board).duplicate()
	var row: Array = []
	row.resize(C)
	row.fill(ST)
	row[1] = -1
	check(not Rise.push_up(g, row), "подъём ряда снизу")
	check(g.board[idx(2, 12)] == EM and g.board[idx(5, 12)] == GY and g.board[idx(5, 11)] == CR and Obstacles.gems(g.board) == Obstacles.gems(before), "уголёк, гейзер и кристалл над ним — на ряд выше, ничего не стёрто")
	g.ob3 = Ob3.new_state({"gey_every": 1, "ember_every": 0})
	g.obstacles_turn()
	check(g.board[idx(5, 11)] == ST and g.board[idx(5, 10)] == CR and Obstacles.gems(g.board) == 1, "после подъёма гейзер извергается с нового места")


# ---------- В игре ----------

func _test_game_embers() -> void:
	print("— цель «потуши угли»")
	g.level_override = {"guardian": "off"}
	var n0 := 0
	for n in range(FIRST, LAST + 1):
		if str(Levels.params(n).get("goal", "")) == "embers" and n0 == 0:
			n0 = n
	g.start_level(n0)
	g.level_override = {}
	check(g.goal == "embers" and count(EM) == int(Levels.params(n0).ember) and int(g.ob3.ember_start) == count(EM), "уровень %d: цель «потуши угли», угли на поле" % n0)
	_blank("embers", 0)
	_row(13, ST, [0])
	g.board[idx(3, 13)] = EM
	g.board[idx(6, 11)] = EM
	g.board[idx(6, 12)] = ST
	var sc0: int = g.score
	_put([Vector2i(0, 13)])
	check(g.state == g.State.PLAYING and count(EM) == 1 and g.score >= sc0 + Ob3.EMBER_SCORE and int(g.ob3.ember_out) == 1, "ряд с угольком очищен — потушен (+%d), до цели ещё один" % Ob3.EMBER_SCORE)
	check(g.goal_status() == "Углей осталось: 1", "строка итога «Углей осталось: 1»")
	var inf: Dictionary = g.near.info(g)
	check(inf.left == 1 and inf.total == 2 and inf.close and NearMiss.headline(inf) == "Осталось потушить 1 уголёк!", "«почти получилось»: «Осталось потушить 1 уголёк!»")
	check(I18n.forms("near_ember_forms", 3) == "уголька" and I18n.forms("near_ember_forms", 7) == "угольков", "ru: 3 уголька, 7 угольков")
	var ey := -1
	for i in g.board.size():
		if g.board[i] == EM:
			ey = i / C
	var cells: Array = []
	for x in C:
		if g.board[idx(x, ey)] == g.EMPTY:
			cells.append(Vector2i(x, ey))
	_put(cells)
	check(count(EM) == 0 and g.state == g.State.WIN, "последний уголёк потушен — победа")
	# огонь в игре
	_blank("embers", 0)
	g.board[idx(3, 13)] = EM
	g.board[idx(4, 13)] = ST
	g.ob3 = Ob3.new_state({"ember_every": 1, "gey_every": 0})
	_put([Vector2i(0, 13)])
	check(count(EM) == 2 and g.board[idx(4, 13)] == EM and g.state == g.State.PLAYING, "после фигуры огонь перекинулся на камень (угольков стало 2)")
	# помощь кристалла: часть углей остывает
	_blank("embers", 0)
	for x in 4:
		g.board[idx(x, 13)] = EM
	check(Ob3Draw.cool_some(g, 2) == 2 and count(EM) == 2 and count(ST) == 2, "помощь: 2 уголька остыли (стали камнем)")
	check(Ob3Draw.cool_some(g, 5) == 1 and count(EM) == 1, "хотя бы один уголёк остаётся")
	# цель без углей — кристаллы
	g.level_override = {"goal": "embers", "ember": 0, "rows": 3}
	g.start_level(34)
	g.level_override = {}
	check(g.goal == "crystals", "углей не поставлено — цель «кристаллы»")


func _test_game_geyser() -> void:
	print("— гейзер в игре")
	_blank("crystals", 1)
	_row(13, ST, [0, 1])
	g.board[idx(4, 13)] = GY
	g.board[idx(4, 12)] = CR
	g.ob3 = Ob3.new_state({"gey_every": 1, "ember_every": 0})
	_put([Vector2i(7, 12)])
	check(g.board[idx(4, 12)] == ST and g.board[idx(4, 11)] == CR and g.crystals_left == 1, "после фигуры гейзер извергся: кристалл выше, над жерлом камень")
	check(g.ob3_fx.erupts.size() == 1, "анимация извержения")
	var cells := [Vector2i(0, 13), Vector2i(1, 13)]
	var sc0: int = g.score
	_put(cells)
	check(count(GY) == 0 and g.score >= sc0 + Ob3.GEY_SCORE, "ряд с гейзером очищен — гейзер засыпан (+%d)" % Ob3.GEY_SCORE)


func _test_blast_dig() -> void:
	print("— взрыв и «Подкоп» тушат угли и засыпают гейзеры")
	_blank("embers", 0)
	g.board[idx(3, 12)] = EM
	g.board[idx(4, 12)] = GY
	g.board[idx(6, 6)] = EM
	for x in range(1, C):
		g.board[idx(x, 13)] = ST
	g.boost_bomb = true
	_put([Vector2i(3, 11)])
	check(count(GY) == 0 and count(EM) == 1 and int(g.ob3.ember_out) == 1, "«бомба в руку»: уголёк потушен, гейзер засыпан")
	_blank("embers", 0)
	g.board[idx(2, 13)] = EM
	g.board[idx(5, 5)] = EM
	g.has_piece = false
	g.skill._do_dig(g, 2)
	_settle()
	check(count(EM) == 1 and int(g.ob3.ember_out) == 1, "«Подкоп» тушит уголёк")


func _test_undo() -> void:
	print("— «Совиное время» возвращает угли, гейзер и отсчёты")
	_blank("crystals", 1)
	_row(13, ST, [0, 1])
	g.board[idx(3, 13)] = EM
	g.board[idx(6, 13)] = GY
	g.board[idx(5, 12)] = CR
	g.board[idx(6, 12)] = ST
	g.ob3 = Ob3.new_state({"ember_every": 1, "gey_every": 1})
	var before: Array = Array(g.board).duplicate()
	var st0: Dictionary = g.ob3.duplicate()
	g.piece_type = 0
	g.piece_cells = [Vector2i(0, 0)]
	g.piece_pos = Vector2i(7, 11)
	g.has_piece = true
	g._set_state(g.State.PLAYING)
	g.hard_drop()
	_settle()
	check(Array(g.board) != before and count(EM) == 2, "фигура: огонь перекинулся, гейзер извергся")
	g.next_type = 0
	if not g.has_piece:
		g._spawn()
	check(g.undo_piece() and Array(g.board) == before and str(g.ob3) == str(st0), "отмена: поле и отсчёты углей и гейзера — как до фигуры")


func _test_bot_matches() -> void:
	print("— робот (Specials.resolve) разыгрывает угли и гейзеры, как игра")
	var bad := 0
	for s in 24:
		var r := RandomNumberGenerator.new()
		r.seed = 9100 + s
		_blank("embers", 0)
		for y in range(9, 14):
			for x in C:
				if r.randf() < 0.85:
					var q := r.randf()
					g.board[idx(x, y)] = EM if q < 0.15 else (GY if q < 0.22 else (CR if q < 0.3 else ST))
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
		var e0 := count(EM)
		_put([Vector2i(hole, 13), Vector2i(hole, 12)])
		var gb := Array(g.board)
		if Array(sb) != gb and g.state != g.State.WIN:
			bad += 1
		if e0 - Ob3.count(sb, EM) != res.ember:
			bad += 1
	check(bad == 0, "24 случайных поля: поле и число потушенных углей у робота и в игре совпадают")


# ---------- Страж ----------

func _test_guardian() -> void:
	print("— «Магмовый голем»")
	var lv_ok := true
	for n in range(210, 301, 10):
		if not Guardian.is_level(n) or Guardian.kind_of(n) != "golem" or not Guardian.TUNE.has(n):
			lv_ok = false
	check(lv_ok and Guardian.kind_of(310) != "golem" and not Guardian.is_level(305), "бой на 210, 220, …, 300 — голем, у каждого своя настройка (0.26: дальше — страж Главы 4)")
	check(Guardian.ATTACKS.golem == ["embers", "erupt"], "удары: «Искры», «Извержение»")
	g.level_override = {}
	g.start_level(210)
	check(g.goal == Guardian.GOAL and str(g.guard.id) == "golem" and int(g.guard.max) == int(Guardian.TUNE[210][0]), "уровень 210 — бой с големом, здоровье по настройке")
	# «Искры»
	_blank("crystals", 1)
	g.guard = Guardian.new_state("golem", 30, 4, 3, 7, 2)
	g.goal = Guardian.GOAL
	_row(13, ST, [1])
	_row(12, ST, [1, 4])
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var tg := Guardian.targets(g.board, "embers", C, g.ROWS, r, 2, g.piece_ids)
	check(tg.size() == 3, "цель «Искр» — три соседние колонки")
	g.guard.kind = "embers"
	g.guard.tgt = tg
	var e0 := count(EM)
	Guardian.strike(g)
	check(count(EM) == e0 + 6, "по 2 уголька в каждую колонку (сила 2)")
	# «Извержение»
	_blank("crystals", 1)
	g.guard = Guardian.new_state("golem", 30, 4, 3, 7, 1)
	g.goal = Guardian.GOAL
	_row(13, ST, [0])
	g.board[idx(2, 12)] = CR
	g.board[idx(3, 12)] = ST
	tg = Guardian.targets(g.board, "erupt", C, g.ROWS, r, 1, g.piece_ids)
	check(tg.size() == 3 and not tg.has(0), "«Извержение» — три колонки, которые можно поднять (колонка с дырой внизу закрыла бы ряд — не она)")
	g.guard.kind = "erupt"
	g.guard.tgt = [2, 3, 4]
	Guardian.strike(g)
	check(g.board[idx(2, 11)] == CR and g.board[idx(2, 12)] == ST and g.board[idx(3, 11)] == ST and g.board[idx(4, 12)] == ST and Obstacles.gems(g.board) == 1, "колонки поднялись снизу на клетку, кристалл цел")
	# урон: потушенный уголёк — как светлячок
	var b := PackedInt32Array()
	b.resize(8 * 14)
	b.fill(-1)
	var ids := PackedInt32Array()
	ids.resize(b.size())
	ids.fill(0)
	for x in 8:
		b[13 * 8 + x] = ST
	b[13 * 8 + 2] = EM
	var res: Dictionary = Specials.resolve(b, ids, 8, 14, -1)
	check(res.ember == 1 and res.dmg == 1 + Guardian.GEM_DMG, "урон стражу: линия + потушенный уголёк (+%d)" % Guardian.GEM_DMG)


# ---------- Тексты ----------

func _test_texts() -> void:
	print("— тексты ru/en")
	var miss: Array = []
	for k in Ch3Text.STR["en"]:
		if not Ch3Text.STR["ru"].has(k) or str(Ch3Text.STR["ru"][k]).strip_edges() == "":
			miss.append(k)
	check(miss.is_empty() and Ch3Text.STR["en"].size() == Ch3Text.STR["ru"].size(), "одни и те же ключи на en и ru %s" % str(miss))
	check(I18n.missing_keys().is_empty(), "ни одного непереведённого ключа")
	I18n.set_lang("ru")
	check(I18n.t("chapter_name_3") == "Огненные недра" and I18n.t("guard_name_golem") == "Магмовый голем", "ru: «Огненные недра», «Магмовый голем»")
	var small := []
	var bw: float = g.COLS * g.CELL
	if g.screens == null:
		g.screens = load("res://scripts/screens.gd").new(g)
	for l in ["en", "ru"]:
		I18n.set_lang(l)
		for k in ["tip_ember", "tip_geyser"]:
			if g.screens.fit_size(I18n.t(k), bw - 20 - 84, 26) < 20:
				small.append(l + ":" + k)
		for k in ["pre_ember", "pre_geyser"]:
			if g.font.get_string_size(I18n.t(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > 330.0:
				small.append(l + ":" + k)
		for k in ["ember_out", "geyser_out", "ember_spread", "geyser_erupt", "boost_ember_popup", "goal_embers_start"]:
			if g.font.get_string_size(I18n.t(k).replace("%d", "9"), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x > bw:
				small.append(l + ":" + k)
		if g.font.get_string_size(I18n.t("ember_out_n") % 9, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x > bw:
			small.append(l + ":ember_out_n")
		for k in ["panel_embers", "panel_embers_left"]:
			if g.font.get_string_size(I18n.t(k), HORIZONTAL_ALIGNMENT_LEFT, -1, g.access.fs(22)).x > g.W - g.panel_x - 20.0:
				small.append(l + ":" + k)
		if g.screens.fit_size(I18n.t("near_ember") % [12, I18n.forms("near_ember_forms", 12)], 650, 44) < 30:
			small.append(l + ":near_ember")
		if GuardianDraw.fit(g, GuardianDraw.name_of("golem"), GuardianDraw.col_w(), 28) < 22:
			small.append(l + ":golem")
		for kind in Guardian.ATTACKS.golem:
			if GuardianDraw.fit(g, I18n.t("guard_in") % [I18n.t("guard_atk_" + kind), 9], GuardianDraw.col_w() - 58, 25) < 18:
				small.append(l + ":in_" + kind)
			if g.font.get_string_size(I18n.t("guard_arm") % I18n.t("guard_atk_" + kind), HORIZONTAL_ALIGNMENT_LEFT, -1, Guardian.POP).x > bw - 20:
				small.append(l + ":arm_" + kind)
		for k in range(1, 11):
			if g.screens.fit_size(I18n.t("hall_c3_%d" % k), 580, 24) < 20:
				small.append(l + ":hall_c3_%d" % k)
		if g.screens.fit_size(Chapters.chapter_title(3), 600, 40) < 28:
			small.append(l + ":chapter_title_3")
	I18n.set_lang("ru")
	check(small.is_empty(), "подсказки, строки перед уровнем, надписи, панель, «почти», голем, залы и глава влезают %s" % str(small))


# ---------- Главы и корона 3 ----------

func _test_chapters() -> void:
	print("— Глава 3: прогрессия и корона")
	Chapters.content_override = -1
	check(Chapters.count() >= 3 and Chapters.is_available(3) and Chapters.last_level() >= 300, "не меньше трёх глав, уровни до 300 и дальше (0.26: Глава 4 — tests/test_v026_chapter4.gd)")
	check(Chapters.chapter_of(201) == 3 and Chapters.chapter_of(300) == 3 and Chapters.playable(300), "201–300 — глава 3")
	check(Chapters.chapter_title(3) == "Глава 3 · Огненные недра", "название главы")
	var halls_ok := true
	var cols := {}
	for k in range(1, 11):
		var gh := Chapters.gem_id(3, k)
		if Chapters.hall_title(gh) != I18n.t("hall_c3_%d" % k) or not I18n.has("hall_c3_%d" % k):
			halls_ok = false
		cols[Chapters.gem_color(gh).to_html(false)] = true
	check(halls_ok and Chapters.hall_title(21) == "Тлеющий зал" and Chapters.hall_title(30) == "Сердце вулкана", "у залов 21–30 свои названия")
	check(cols.size() == 10, "у каждого зала главы 3 свой цвет самоцвета")
	var close := 0
	for k in range(1, 10):
		var a: Color = Chapters.gem_color(Chapters.gem_id(3, k))
		var b2: Color = Chapters.gem_color(Chapters.gem_id(3, k + 1))
		if absf(a.h - b2.h) < 0.02 and absf(a.v - b2.v) < 0.05:
			close += 1
	check(close == 0, "соседние залы заметно отличаются цветом")
	check(Chapters.chapter_gems(3, 201) == 0 and Chapters.chapter_gems(3, 251) == 5 and not Chapters.crown_done(3, 300), "по ходу главы самоцветы встают в корону 3")
	check(Chapters.gem_for_win(300, 300) == 30 and Chapters.completes_crown(30), "победа на 300-м — самоцвет 30, корона главы 3 собрана")
	check(Chapters.crown_done(3, 301) and Chapters.crowns_done(301) == 3 and Chapters.chapters_started(301) == 3 and Chapters.shelf_first(301) == 1, "после 300-го — три короны на полке")
	check(not Chapters.is_content_end(300), "после 300-го игра продолжается (0.26: Глава 4)")
	check(Meta.gem_count(301) == 30, "самоцветов 30")
	# ветеран, ждавший на конце готовых уровней (max_level 201), продолжает Главой 3
	var c := ConfigFile.new()
	var stars := {}
	for n in range(1, 201):
		stars[n] = 2
	c.set_value("progress", "max_level", 201)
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
	check(g.max_level == 201 and g.level == 201 and g.stars.size() == 200 and g.meta.shards == 777, "сохранение с max_level 201: продолжает с 201-го, звёзды и осколки на месте")
	check(not Chapters.is_content_end(g.max_level) and Chapters.playable(g.level) and Chapters.chapter_gems(2, g.max_level) == 10, "уровень 201 играбелен, корона главы 2 собрана")
	g.level_override = {"guardian": "off"}
	g.start_level(201)
	check(g.state == g.State.PLAYING and g.level == 201 and count(EM) == int(Levels.params(201).ember), "уровень 201 начинается (уголёк на поле)")
	g.level_override = {}
	# прошёл 250 до обновления (тестовая сборка) — ничего не теряет
	c.set_value("progress", "max_level", 251)
	c.save(SAVE)
	g._load()
	check(g.max_level == 251 and g.level == 251 and Chapters.chapter_gems(3, g.max_level) == 5, "сохранение с max_level 251 — продолжает с 251-го, 5 самоцветов главы 3")


# ---------- Рисунок ----------

func _test_drawing() -> void:
	print("— рисунок углей, гейзеров, голема, экрана перед уровнем")
	_blank("embers", 0)
	g.ob3 = Ob3.new_state({"ember_every": 3, "gey_every": 2})
	g.ob3.gey_timer = 1
	g.board[idx(2, 13)] = EM
	g.board[idx(3, 13)] = EM
	g.board[idx(5, 13)] = GY
	g.board[idx(5, 12)] = ST
	g.ob3_fx.on_turn(g, {"spread": idx(3, 13), "erupt": [idx(5, 13)], "lifted": [[5, 12, 13]]})
	for k in ["tip_ember", "tip_geyser"]:
		g.obst_tip = k
		g.queue_redraw()
		await process_frame
	g.guard = Guardian.new_state("golem", 30, 4, 3, 7, 1)
	g.goal = Guardian.GOAL
	for kind in ["embers", "erupt"]:
		g.guard.kind = kind
		g.guard.tgt = [2, 3, 4]
		g.queue_redraw()
		await process_frame
	g.guard = {}
	g.goal = "embers"
	g._lose()
	g.state_time = 2.0
	g.queue_redraw()
	await process_frame
	check(g.state == g.State.LOSE, "угли, гейзер (скоро извержение), анимации, подсказки, удары голема и итог рисуются без ошибок")
	check(ObstaclesDraw.tip_of([EM, Obstacles.CHAIN]) == "tip_ember" and ObstaclesDraw.tip_of([EM, GY]) == "tip_geyser", "подсказка — о новом препятствии главы")
	var pl = load("res://scripts/prelevel_ui.gd")
	check(pl.obst_key({"geyser": 1, "ember": 2}) == "pre_geyser" and pl.obst_key({"ember": 2}) == "pre_ember" and pl.obst_key({"chain": 2}) == "", "строка перед уровнем: гейзер / угли")


# ---------- Робот ----------

func _test_bot_sample() -> void:
	print("— робот tools/level_bot.gd проходит выборку уровней Главы 3")
	var bot = _bot()
	var sample := [201, 202, 212, 221, 226, 237, 246, 262, 272, 289, 297]
	var res := {}
	var ok := true
	var t0 := Time.get_ticks_msec()
	for n in sample:
		var wins := 0
		for k in 5:
			seed(25000 + n * 31 + k)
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
