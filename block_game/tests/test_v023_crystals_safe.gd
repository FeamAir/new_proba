extends SceneTree
## Тесты 0.23b: кристаллы не пропадают молча (жалоба: «ряды снизу легли поверх кристаллов, кристаллы исчезли,
## уровень выигран без них»). Проверяется каждое, что добавляет ряды или меняет клетки поля:
##   подъём ряда «Бесконечных глубин» (Endless.rise) и «Толчок» стража (Guardian.strike "wall") — всё поле
##   сдвигается вверх, каждая клетка (и кристалл) переезжает на ряд выше, ничего не стирается; верхний ряд занят —
##   поражение, поле не трогается;
##   «Камнепад»/«Побеги» кладут камни только в пустые клетки; «Иней» — кристалл становится кристаллом во льду;
##   лоза и светлячки (Obstacles.turn) кристаллы не трогают; «Волна» льёт воду только в пустые клетки;
##   «Помощь кристалла» в начале уровня: счётчик = кристаллам на поле;
##   0.25: угли разгораются только в простом камне, гейзер и «Извержение» голема поднимают колонку — кристаллы едут
##   вверх, но не пропадают; «Искры» — угли только в пустые клетки;
##   0.26: луны меняют фазу только у лун, метеорит кладёт камень только в пустую клетку; «Затмение» ската — тёмные
##   луны только из кусочков фигур и камня (кристалл не трогается), «Звездопад» — камни и метеорит в пустые клетки;
##   целые партии (уровни 1–400, уровень дня, роботом со случайными приёмами героев, «бомбой в руку» и отменой):
##   после каждой фигуры кристаллов на поле ровно столько, сколько осталось по счётчику (crystals_left) —
##   кристалл уходит только очисткой/взрывом/подкопом, которые его засчитали; победа по цели «кристаллы» —
##   только когда на поле их нет;
##   забеги «Бесконечных глубин»: кристаллов на поле = было − засчитанные + пришедшие с новыми рядами;
##   0.23 «Растущий камень» на уровнях (Rise.rise): всё поле вверх, кристаллы целы, пришедший с рядом кристалл —
##   в счётчике; партии всех уровней с подъёмом — в сверке «поле = счётчик»;
##   подъём рядов и его полоска — только в забеге: после забега/боя обычный уровень их не получает, даже если
##   mode остался от забега; состояние стража в забег не переходит.
## Запуск: godot --headless --path block_game -s tests/test_v023_crystals_safe.gd

const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Access := preload("res://scripts/access.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const Guardian := preload("res://scripts/guardian.gd")
const Endless := preload("res://scripts/endless.gd")
const HeroSkill := preload("res://scripts/hero_skill.gd")
const Assist := preload("res://scripts/assist.gd")
const Levels := preload("res://scripts/levels.gd")
const Rise := preload("res://scripts/rise.gd")
const SAVE := "user://save.cfg"
const HEROES := ["owl", "axolotl", "puppy", "kitten"]

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
var rng := RandomNumberGenerator.new()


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


func _finish() -> void:
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Итог: ", "ВСЁ ОК" if failed == 0 else "%d ошибок" % failed)
	quit(1 if failed else 0)


func _fresh(hero := "owl") -> void:
	g.tut.enabled = false
	g.assist.track = false
	g.tour.enabled = false
	g.access = Access.new()
	g.meta = Meta.new()
	g.meta.set_hero(hero)
	g.meta.lantern = 0
	g.meta.boost_next = ""
	g.level_override = {}
	g.max_level = 400
	g.stars = {}
	g.mode = ""


func _run() -> void:
	I18n.set_lang("ru")
	_fresh()
	g._layout()
	_test_rise_sweep()
	_test_level_rise_sweep()
	_test_wall_sweep()
	_test_drops_frost_sweep()
	_test_obstacles_sweep()
	_test_ch3_sweep()
	_test_ch4_sweep()
	_test_wave_sweep()
	_test_assist()
	_test_levels_play()
	_test_endless_play()
	_test_no_leak()
	_finish()


# ---------- Помощники ----------

func gems(b) -> int:
	return Obstacles.gems(b)


## Случайное поле: снизу rows рядов камня с дырами и кристаллами (в т.ч. в цепях и во льду), над ними — кусочки фигур.
func _random_board(r: RandomNumberGenerator, top_free := true) -> void:
	var c: int = g.COLS
	var rows: int = g.ROWS
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	g.fall_dist.fill(0)
	var h := r.randi_range(1, rows - 1)
	for y in range(rows - h, rows):
		for x in c:
			if r.randf() < 0.2:
				continue
			var v := Obstacles.STONE
			var q := r.randf()
			if q < 0.15:
				v = Obstacles.CRYSTAL
			elif q < 0.18:
				v = Obstacles.CHAIN_GEM
			elif q < 0.21:
				v = Obstacles.ICE_GEM
			elif q < 0.4:
				v = r.randi_range(0, 6)
			g.board[y * c + x] = v
	if not top_free:
		g.board[r.randi_range(0, c - 1)] = Obstacles.STONE


## Поле сдвинуто вверх на n рядов: старый ряд y — теперь ряд y − n.
func _shifted(before: Array, n: int) -> bool:
	var c: int = g.COLS
	for i in range(0, (g.ROWS - n) * c):
		if g.board[i] != before[i + n * c]:
			return false
	return true


# ---------- Подъём ряда «Бесконечных глубин» ----------

func _test_rise_sweep() -> void:
	print("— подъём ряда «Бесконечных глубин»: всё вверх, кристаллы целы (300 полей)")
	_fresh()
	g.start_endless()
	var bad_shift := 0
	var bad_gems := 0
	var bad_lose := 0
	for s in 300:
		var r := RandomNumberGenerator.new()
		r.seed = 9100 + s
		var top_free := s % 5 != 0
		_random_board(r, top_free)
		g.deep = Endless.new_state(s)
		g.deep.rows = r.randi_range(0, 80)
		g.state = g.State.PLAYING
		var before: Array = Array(g.board).duplicate()
		var row := Endless.make_row(g.deep, int(g.deep.rows), g.COLS)
		var lost := Endless.rise(g)
		if not top_free:
			if not lost or Array(g.board) != before:
				bad_lose += 1
			continue
		if lost or not _shifted(before, 1):
			bad_shift += 1
		if gems(g.board) != gems(before) + gems(row):
			bad_gems += 1
	check(bad_shift == 0, "каждая клетка (и кристалл) поднялась ровно на ряд, новый ряд — снизу (сбоев %d)" % bad_shift)
	check(bad_gems == 0, "кристаллов = было + в новом ряду (сбоев %d)" % bad_gems)
	check(bad_lose == 0, "верхний ряд занят — забег окончен, поле не тронуто (сбоев %d)" % bad_lose)


# ---------- «Растущий камень» на уровнях ----------

func _test_level_rise_sweep() -> void:
	print("— «Растущий камень» (Rise.rise): всё вверх, кристаллы целы, пришедшие — в счётчике (300 полей)")
	var bad_shift := 0
	var bad_gems := 0
	var bad_lose := 0
	for s in 300:
		_fresh()
		g.level_override = {"rise": 3 + s % 5}
		g.start_level(24 + s % 3)
		var r := RandomNumberGenerator.new()
		r.seed = 9700 + s
		var top_free := s % 5 != 0
		_random_board(r, top_free)
		g.rise_n = r.randi_range(0, 30)
		g.crystals_left = gems(g.board)
		g.state = g.State.PLAYING
		var before: Array = Array(g.board).duplicate()
		var row := Rise.next_row(g)
		var lost := Rise.rise(g)
		if not top_free:
			if not lost or Array(g.board) != before:
				bad_lose += 1
			continue
		if lost or not _shifted(before, 1):
			bad_shift += 1
		if gems(g.board) != gems(before) + gems(row) or gems(g.board) != g.crystals_left:
			bad_gems += 1
	check(bad_shift == 0, "каждая клетка (и кристалл) поднялась ровно на ряд (сбоев %d)" % bad_shift)
	check(bad_gems == 0, "кристаллов = было + в новом ряду = счётчику (сбоев %d)" % bad_gems)
	check(bad_lose == 0, "верхний ряд занят — уровень проигран, поле не тронуто (сбоев %d)" % bad_lose)


# ---------- «Толчок» стража ----------

func _guard_on(kind: String, pw: int, seed_v: int) -> void:
	_fresh()
	g.level_override = {"g_hp": 99, "g_every": 5, "g_pow": pw}
	g.start_level(10 if kind in ["rocks", "wall"] else (210 if kind in ["embers", "erupt"] else (310 if kind in ["eclipse", "starfall"] else 110)))
	g.level_override = {}
	g.guard.seed = seed_v
	g.guard.pow = pw


func _test_wall_sweep() -> void:
	print("— «Толчок» стража (сила 1–3): всё поле вверх, кристаллы целы (240 полей)")
	var bad_shift := 0
	var bad_gems := 0
	var bad_lose := 0
	for s in 240:
		var pw := 1 + s % 3
		_guard_on("wall", pw, s)
		var r := RandomNumberGenerator.new()
		r.seed = 7300 + s
		var top_free := s % 6 != 0
		_random_board(r, top_free)
		g.guard.kind = "wall"
		g.guard.tgt = []
		var before: Array = Array(g.board).duplicate()
		var g0 := gems(before)
		var lost := Guardian.strike(g)
		if lost:
			# поражение: поле не обрезано сверху — ни один кристалл не потерян
			if gems(g.board) != g0:
				bad_lose += 1
			if top_free and pw == 1:
				bad_lose += 1
			continue
		if not top_free:
			bad_lose += 1
			continue
		if not _shifted(before, pw):
			bad_shift += 1
		if gems(g.board) != g0:  # в рядах «Толчка» кристаллов нет
			bad_gems += 1
	check(bad_shift == 0, "поле поднялось ровно на силу удара, ряды с дырами — снизу (сбоев %d)" % bad_shift)
	check(bad_gems == 0, "кристаллов столько же, сколько было (сбоев %d)" % bad_gems)
	check(bad_lose == 0, "вал до верха — поражение без потери кристаллов (сбоев %d)" % bad_lose)


# ---------- «Камнепад», «Побеги», «Иней» ----------

func _test_drops_frost_sweep() -> void:
	print("— «Камнепад», «Побеги» — только в пустые клетки; «Иней» — кристалл во льду (300 полей)")
	var bad_drop := 0
	var bad_frost := 0
	for s in 300:
		var kind: String = ["rocks", "sprouts", "frost"][s % 3]
		_guard_on(kind, 1 + s % 2, s)
		var r := RandomNumberGenerator.new()
		r.seed = 5100 + s
		_random_board(r)
		var tg := Guardian.targets(g.board, kind, g.COLS, g.ROWS, r, int(g.guard.pow))
		if tg.is_empty():
			continue
		g.guard.kind = kind
		g.guard.tgt = tg
		var before: Array = Array(g.board).duplicate()
		Guardian.strike(g)
		for i in before.size():
			if before[i] == g.board[i]:
				continue
			if kind == "frost":
				var ok: bool = (before[i] == Obstacles.CRYSTAL and g.board[i] == Obstacles.ICE_GEM) or (not Obstacles.is_gem(before[i]) and g.board[i] == Obstacles.ICE)
				if not ok:
					bad_frost += 1
			elif before[i] != g.EMPTY:
				bad_drop += 1
		if gems(g.board) != gems(before):
			if kind == "frost":
				bad_frost += 1
			else:
				bad_drop += 1
	check(bad_drop == 0, "камни и ростки ложатся только в пустые клетки (сбоев %d)" % bad_drop)
	check(bad_frost == 0, "«Иней»: кристалл остаётся кристаллом (во льду), число кристаллов то же (сбоев %d)" % bad_frost)


# ---------- Лоза и светлячки ----------

func _test_obstacles_sweep() -> void:
	print("— лоза растёт и светлячки летают — кристаллы не трогаются (300 ходов)")
	_fresh()
	g.start_level(150)
	var bad := 0
	for s in 300:
		var r := RandomNumberGenerator.new()
		r.seed = 3300 + s
		_random_board(r)
		for k in 3:
			var i := r.randi_range(g.COLS * 6, g.board.size() - 1)
			g.board[i] = Obstacles.VINE if k < 2 else Obstacles.FIREFLY
		var before: Array = Array(g.board).duplicate()
		var st := {"vine_every": 1, "vine_timer": 0, "vine_cut": false, "ff_every": 1, "ff_timer": 0}
		Obstacles.turn(g.board, g.piece_ids, st, g.COLS, g.ROWS, s, s)
		for i in before.size():
			if Obstacles.is_gem(before[i]) and g.board[i] != before[i]:
				bad += 1
		if gems(g.board) != gems(before):
			bad += 1
	check(bad == 0, "лоза и светлячки не занимают клетки кристаллов (сбоев %d)" % bad)


# ---------- 0.25: угли, гейзеры, «Магмовый голем» ----------

## Кристаллы по колонкам (сколько в каждой) — подъём колонки сохраняет их колонку и число.
func _gem_cols(b) -> Array:
	var out: Array = []
	out.resize(g.COLS)
	out.fill(0)
	for i in b.size():
		if Obstacles.is_gem(b[i]):
			out[i % g.COLS] += 1
	return out


func _test_ch3_sweep() -> void:
	print("— 0.25: угли и гейзеры (ход) и удары «Магмового голема» — кристаллы целы (300 + 300 полей)")
	_fresh()
	g.start_level(250)
	var bad := 0
	var spread := 0
	var lifted := 0
	for s in 300:
		var r := RandomNumberGenerator.new()
		r.seed = 7300 + s
		_random_board(r)
		for k in 4:
			var i := r.randi_range(g.COLS * 6, g.board.size() - 1)
			if not Obstacles.is_gem(g.board[i]):
				g.board[i] = Obstacles.EMBER if k < 2 else Obstacles.GEYSER
		var before: Array = Array(g.board).duplicate()
		var st := {"ember_every": 1, "ember_timer": 0, "ember_cool": false, "gey_every": 1, "gey_timer": 0}
		var res: Dictionary = Obstacles.turn(g.board, g.piece_ids, st, g.COLS, g.ROWS, s, s)
		if int(res.get("spread", -1)) >= 0:
			spread += 1
			if before[int(res.spread)] != Obstacles.STONE:
				bad += 1
		lifted += res.get("erupt", []).size()
		if gems(g.board) != gems(before) or _gem_cols(g.board) != _gem_cols(before):
			bad += 1
	check(bad == 0 and spread > 50 and lifted > 50, "огонь — только в простой камень, извержение не трогает кристаллы (огонь %d, извержений %d, сбоев %d)" % [spread, lifted, bad])
	var bad_g := 0
	var hits := 0
	for s in 300:
		var kind: String = ["embers", "erupt"][s % 2]
		_guard_on(kind, 1 + s % 2, s)
		g.guard.id = "golem"
		var r := RandomNumberGenerator.new()
		r.seed = 8100 + s
		_random_board(r)
		var tg := Guardian.targets(g.board, kind, g.COLS, g.ROWS, r, int(g.guard.pow), g.piece_ids)
		if tg.is_empty():
			continue
		g.guard.kind = kind
		g.guard.tgt = tg
		var before: Array = Array(g.board).duplicate()
		Guardian.strike(g)
		hits += 1
		if kind == "embers":
			for i in before.size():
				if before[i] != g.board[i] and (before[i] != g.EMPTY or g.board[i] != Obstacles.EMBER):
					bad_g += 1
		if gems(g.board) != gems(before) or _gem_cols(g.board) != _gem_cols(before):
			bad_g += 1
	check(bad_g == 0 and hits > 100, "«Искры» — угли только в пустые клетки, «Извержение» кристаллы не стирает (ударов %d, сбоев %d)" % [hits, bad_g])


# ---------- 0.26: луны, метеориты, «Звёздный скат» ----------

func _test_ch4_sweep() -> void:
	print("— 0.26: луны и метеориты (ход) и удары «Звёздного ската» — кристаллы целы (300 + 300 полей)")
	_fresh()
	g.start_level(350)
	var bad := 0
	var phases := 0
	var dust := 0
	for s in 300:
		var r := RandomNumberGenerator.new()
		r.seed = 7700 + s
		_random_board(r)
		for k in 4:
			var i := r.randi_range(g.COLS * 6, g.board.size() - 1)
			if not Obstacles.is_gem(g.board[i]):
				g.board[i] = [Obstacles.MOON, Obstacles.MOON_FULL, Obstacles.METEOR, Obstacles.METEOR][k]
		var before: Array = Array(g.board).duplicate()
		var st := {"moon_every": 1, "moon_timer": 0, "met_every": 1, "met_timer": 0}
		var res: Dictionary = Obstacles.turn(g.board, g.piece_ids, st, g.COLS, g.ROWS, s, s)
		phases += res.get("phase", []).size()
		dust += res.get("dust", []).size()
		for d in res.get("dust", []):
			if before[int(d[1])] != g.EMPTY:
				bad += 1
		for i in before.size():
			if before[i] != g.board[i] and not (Obstacles.Ob4.is_moon(before[i]) and Obstacles.Ob4.is_moon(g.board[i])) and not (before[i] == g.EMPTY and g.board[i] == Obstacles.STONE):
				bad += 1
		if gems(g.board) != gems(before):
			bad += 1
	check(bad == 0 and phases > 300 and dust > 50, "фазы меняются только у лун, камень метеорита — только в пустую клетку, кристаллы целы (фаз %d, камней %d, сбоев %d)" % [phases, dust, bad])
	var bad_g := 0
	var hits := 0
	for s in 300:
		var kind: String = ["eclipse", "starfall"][s % 2]
		_guard_on(kind, 1 + s % 2, s)
		g.guard.id = "ray"
		var r := RandomNumberGenerator.new()
		r.seed = 8700 + s
		_random_board(r)
		var tg := Guardian.targets(g.board, kind, g.COLS, g.ROWS, r, int(g.guard.pow), g.piece_ids)
		if tg.is_empty():
			continue
		g.guard.kind = kind
		g.guard.tgt = tg
		var before: Array = Array(g.board).duplicate()
		Guardian.strike(g)
		hits += 1
		for i in before.size():
			if before[i] == g.board[i]:
				continue
			if kind == "eclipse":
				if not (g.board[i] == Obstacles.MOON and (before[i] == Obstacles.STONE or (before[i] >= 0 and before[i] <= 6))):
					bad_g += 1
			elif before[i] != g.EMPTY or not (g.board[i] in [Obstacles.STONE, Obstacles.METEOR]):
				bad_g += 1
		if gems(g.board) != gems(before):
			bad_g += 1
	check(bad_g == 0 and hits > 100, "«Затмение» — луны только из фигур и камня, «Звездопад» — только в пустые клетки, кристаллы целы (ударов %d, сбоев %d)" % [hits, bad_g])


# ---------- «Волна» ----------

func _test_wave_sweep() -> void:
	print("— «Волна» аксолотля: вода только в пустые клетки, кристаллы засчитываются очисткой")
	var bad := 0
	for s in 120:
		_fresh("axolotl")
		g.start_level(30 + s % 60)
		var r := RandomNumberGenerator.new()
		r.seed = 4100 + s
		_random_board(r)
		g.crystals_left = gems(g.board)
		var rows := HeroSkill.wave_rows(g.board, g.COLS, g.ROWS, [])
		if rows.is_empty():
			continue
		var y: int = rows[r.randi_range(0, rows.size() - 1)]
		var before: Array = Array(g.board).duplicate()
		g.has_piece = false
		g.skill._do_wave(g, y)
		for i in before.size():
			if before[i] != g.EMPTY and g.board[i] != before[i] and not g.clearing_rows.has(i / g.COLS):
				bad += 1
		_settle()
		if gems(g.board) != g.crystals_left:
			bad += 1
	check(bad == 0, "вода не ложится на кристаллы, счётчик = кристаллам на поле (сбоев %d)" % bad)


# ---------- «Помощь кристалла» ----------

func _test_assist() -> void:
	print("— «Помощь кристалла» (убирает нижние ряды до начала игры): счётчик = кристаллам на поле")
	var bad := 0
	for n in range(1, 401):
		if Guardian.is_level(n):
			continue
		for k in [1, 2, 3]:
			_fresh()
			g.assist.boost_level = n
			g.assist.boost_rows = k
			g.start_level(n)
			if g.goal == "crystals" and (gems(g.board) != g.crystals_left or g.crystals_left <= 0):
				bad += 1
				printerr("    уровень %d, помощь %d: на поле %d, счётчик %d из %d" % [n, k, gems(g.board), g.crystals_left, g.crystals_total])
	check(bad == 0, "после помощи кристаллов на поле — сколько показывает счётчик, и они есть (сбоев %d)" % bad)


# ---------- Целые партии ----------

func _settle() -> void:
	for i in 300:
		if g.state not in [g.State.CLEARING, g.State.SETTLE]:
			return
		g.step(0.1)


## Одна фигура случайно + помехи: приём героя, «бомба в руку», отмена.
func _piece(r: RandomNumberGenerator, allow_undo: bool) -> void:
	if g.state != g.State.PLAYING or not g.has_piece:
		return
	var q := r.randf()
	if q < 0.12:
		g.skill_charge = HeroSkill.MAX
		if g.skill.start(g):
			var t = g.skill.targets[r.randi_range(0, g.skill.targets.size() - 1)]
			g.skill.select(g, t)
			g.skill.confirm(g)
			_settle()
			if g.state != g.State.PLAYING or not g.has_piece:
				return
	elif q < 0.18:
		g.boost_bomb = true
	elif q < 0.22 and allow_undo:
		g.undo_piece()
	for k in r.randi_range(0, 3):
		g.rotate_piece()
	var dx := r.randi_range(-4, 4)
	for i in absi(dx):
		g.move(signi(dx))
	g.hard_drop()
	_settle()


func _test_levels_play() -> void:
	print("— партии уровней 1–400 и уровня дня: кристаллы на поле = счётчику после каждой фигуры")
	var bad := 0
	var wins_ok := 0
	var bad_win := 0
	var leak := 0
	var plays := 0
	var strikes := 0
	var lv: Array = range(1, 401, 3)
	for n in range(10, 401, 10):
		if not lv.has(n):
			lv.append(n)
	var rise_lv: Array = []
	for n in range(1, 401):  # 0.23: все уровни с «Растущим камнем» (0.25–0.26: и Глав 3–4)
		if int(Levels.params(n).get("rise", 0)) > 0:
			rise_lv.append(n)
			if not lv.has(n):
				lv.append(n)
	var rises := 0
	var first_bad := ""
	for idx in lv.size() + 6:
		for s in 2:
			var r := RandomNumberGenerator.new()
			r.seed = 600 + idx * 7 + s
			_fresh(HEROES[(idx + s) % HEROES.size()])
			if idx < lv.size():
				g.start_level(int(lv[idx]))
			else:
				g.daily.ref = 20 + 30 * (idx - lv.size())
				g.start_level(g.daily.ref, g.daily.make_level(20000 + idx * 3 + s, g.daily.ref))
			plays += 1
			for p in 28:
				if g.state != g.State.PLAYING:
					break
				_piece(r, s == 1)
				if g.mode == Endless.MODE or not g.deep.is_empty():
					leak += 1
				if gems(g.board) != g.crystals_left:
					bad += 1
					if first_bad == "":
						first_bad = "уровень %d, фигура %d: на поле %d, счётчик %d" % [g.level, p, gems(g.board), g.crystals_left]
				if g.state == g.State.WIN and g.goal == "crystals":
					if gems(g.board) == 0:
						wins_ok += 1
					else:
						bad_win += 1
			if not g.guard.is_empty():
				strikes += int(g.guard.hits)
			rises += int(g.rise_n)
	if first_bad != "":
		printerr("    первый сбой: ", first_bad)
	print("    партий %d, побед по кристаллам %d, ударов стража %d" % [plays, wins_ok, strikes])
	check(bad == 0, "кристалл уходит с поля только с зачётом в счётчик (сбоев %d)" % bad)
	check(bad_win == 0 and wins_ok > 0, "победа по кристаллам — только когда на поле их не осталось (побед %d, сбоев %d)" % [wins_ok, bad_win])
	check(strikes > 0, "в партиях были удары стража (их ряды тоже проверены)")
	check(rise_lv.size() > 0 and rises > rise_lv.size(), "в партиях поднимались ряды «Растущего камня» (%d раз на %d уровнях)" % [rises, rise_lv.size()])
	check(leak == 0, "в уровнях нет подъёма рядов «Бесконечных глубин» (сбоев %d)" % leak)


func _test_endless_play() -> void:
	print("— забеги «Бесконечных глубин»: кристаллы = было − засчитанные + пришедшие с рядами")
	var bad := 0
	var rises := 0
	for s in 12:
		var r := RandomNumberGenerator.new()
		r.seed = 800 + s
		_fresh(HEROES[s % HEROES.size()])
		g.start_endless()
		g.deep.seed = 1000 + s
		for p in 40:
			if g.state != g.State.PLAYING:
				break
			if Endless.holds(g):
				Endless.choose(g, 0)
			var g0 := gems(g.board)
			var c0: int = g.crystals_left
			var r0 := int(g.deep.rows)
			_piece(r, false)
			if Endless.holds(g):
				Endless.choose(g, 0)
			var came := 0
			for k in range(r0, int(g.deep.rows)):
				came += gems(Endless.make_row(g.deep, k, g.COLS))
			rises += int(g.deep.rows) - r0
			if gems(g.board) != g0 - (c0 - g.crystals_left) + came:
				bad += 1
	check(rises > 10, "ряды поднимались (%d раз)" % rises)
	check(bad == 0, "ни один кристалл не пропал при подъёме рядов (сбоев %d)" % bad)


# ---------- Подъём рядов — только в забеге ----------

func _test_no_leak() -> void:
	print("— после забега и боя со стражем обычный уровень не получает подъём рядов")
	_fresh()
	g.start_level(80)  # бой с крабом
	check(g.goal == Guardian.GOAL and not g.guard.is_empty(), "уровень 80 — бой со стражем")
	g.go_home()
	g.start_endless()
	check(g.guard.is_empty(), "состояние стража в забег не переходит")
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for p in 8:
		_piece(r, false)
	g.pause_game()
	g.go_home()  # «Домой» посреди забега: mode ещё "endless" до нового уровня
	g.start_level(83)
	check(g.mode == "" and g.deep.is_empty() and g.goal != Endless.GOAL, "новый уровень сбрасывает забег")
	# даже если mode остался от забега, обычный уровень рядов не поднимает и полоску не рисует
	g.mode = Endless.MODE
	var before: Array = Array(g.board).duplicate()
	g.has_piece = false
	g.obst_ticked = false
	g.pieces_used = 1
	var lost := Endless.after_piece(g)
	check(not lost and Array(g.board) == before, "цель уровня не «глубины» — подъём не срабатывает")
	check(not Endless.is_on(g), "Endless.is_on: только при цели «глубины» и идущем забеге")
	g.mode = ""
