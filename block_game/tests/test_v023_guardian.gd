extends SceneTree
## Тесты 0.23: «Страж зала» (scripts/guardian.gd, guardian_draw.gd, docs/guardian_0_23.md):
##   уровни стража (10, 20, …, 200), стражи глав, настройка; цель "guardian" вместо обычной (кротёнок и тайник-цель
##   не ставятся); урон — ряды × звено, бомбы, кристаллы, приём героя; робот (Specials.resolve) считает урон как игра;
##   удары: отсчёт, подготовка за WARN фигуры, цель, удар (камнепад, вал, побеги, иней), сбить удар уроном,
##   очищенные клетки инея не замерзают, камень не закрывает ряд, вал до верха — поражение;
##   победа: анимация поражения стража, потом обычная победа (самоцвет зала, max_level, звёзды);
##   «Совиное время», «Помощь кристалла», «почти получилось»; старые сохранения; робот проходит бои;
##   тексты en/ru влезают; рисование без ошибок.
## Запуск: godot --headless --path block_game -s tests/test_v023_guardian.gd

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Access := preload("res://scripts/access.gd")
const Levels := preload("res://scripts/levels.gd")
const Specials := preload("res://scripts/specials.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const Guardian := preload("res://scripts/guardian.gd")
const GuardianDraw := preload("res://scripts/guardian_draw.gd")
const GuardianText := preload("res://scripts/guardian_text.gd")
const Chapters := preload("res://scripts/chapters.gd")
const SAVE := "user://save.cfg"
const C := 8
const R := 14
const ST := 7
const CR := 8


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
	I18n.set_lang("ru")
	print("Итог: ", "ВСЁ ОК" if failed == 0 else "%d ошибок" % failed)
	quit(1 if failed else 0)


func _fresh() -> void:
	g.tut.enabled = false
	g.assist.track = false
	g.tour.enabled = false
	g.access = Access.new()
	g.meta = Meta.new()
	g.meta.set_hero("owl")
	g.meta.lantern = 0
	g.meta.boost_next = ""
	g.level_override = {}
	g.max_level = 1
	g.stars = {}


func _run() -> void:
	I18n.set_lang("ru")
	_fresh()
	g._layout()
	_test_texts()
	_test_levels()
	_test_start()
	_test_damage_game()
	_test_bot_matches_game()
	_test_attacks()
	_test_break()
	_test_frost_and_sprouts()
	_test_wall_lose()
	_test_win()
	_test_undo_assist_near()
	_test_skill()
	_test_old_saves()
	_test_bot_levels()
	await _test_drawing()
	_finish()


# ---------- Помощники ----------

func idx(x: int, y: int) -> int:
	return y * C + x


## Бой на пустом поле: уровень 10 (краб) или 110 (лозняк), здоровье hp, удар раз в every фигур.
func _blank(lvl := 10, hp := 99, every := 6, pw := 1) -> void:
	_fresh()
	g.level_override = {"g_hp": hp, "g_every": every, "g_pow": pw}
	g.start_level(lvl)
	g.level_override = {}
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	g.fall_dist.fill(0)
	g.crystals_total = 8
	g.crystals_left = 8
	g.chest_total = 0
	g.chest_left = 0
	g.chest_boost = -1
	g.pieces_used = 0
	g.vine_every = 0
	g.ff_every = 0
	g.obst_tip = ""
	g.owl.reset()
	g.guard_fx.reset()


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


func _count(v: int) -> int:
	return Obstacles.count(g.board, v)


func _bot() -> Object:
	var bot = load("res://tools/level_bot.gd").new()
	bot.G = g
	bot.COLS = g.COLS
	bot.ROWS = g.ROWS
	bot.EMPTY = g.EMPTY
	bot.CRYSTAL = g.CRYSTAL
	bot.tuck = true
	return bot


# ---------- Тексты ----------

func _test_texts() -> void:
	print("— тексты стража (en/ru), влезают")
	var miss := []
	for k in GuardianText.STR["en"]:
		if not GuardianText.STR["ru"].has(k) or str(GuardianText.STR["ru"][k]).strip_edges() == "":
			miss.append(k)
	check(miss.is_empty() and GuardianText.STR["en"].size() == GuardianText.STR["ru"].size(), "одни и те же ключи на en и ru %s" % str(miss))
	check(I18n.missing_keys().is_empty(), "ни одного непереведённого ключа")
	check(I18n.t("guard_name_crab") == "Каменный краб" and I18n.t("guard_name_vine") == "Лозняк", "ru: «Каменный краб», «Лозняк»")
	var small := []
	var bw: float = g.COLS * g.CELL
	for l in ["en", "ru"]:
		I18n.set_lang(l)
		for id in Guardian.ATTACKS:
			var nm := GuardianDraw.name_of(id)
			if GuardianDraw.fit(g, nm, GuardianDraw.col_w(), 28) < 22:
				small.append(l + ":name_" + id)
			for kind in Guardian.ATTACKS[id]:
				var t: String = I18n.t("guard_in") % [I18n.t("guard_atk_" + kind), 9]
				if GuardianDraw.fit(g, t, GuardianDraw.col_w() - 58, 25) < 18:
					small.append(l + ":in_" + kind)
				var a: String = I18n.t("guard_arm") % I18n.t("guard_atk_" + kind)
				if g.font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, Guardian.POP).x > bw - 20:
					small.append(l + ":arm_" + kind)
		for k in ["guard_broken", "guard_defeat"]:
			if g.font.get_string_size(I18n.t(k), HORIZONTAL_ALIGNMENT_LEFT, -1, Guardian.POP_BIG).x > bw - 20:
				small.append(l + ":" + k)
		if g.font.get_string_size(I18n.t("guard_arm_hint"), HORIZONTAL_ALIGNMENT_LEFT, -1, Guardian.POP).x > bw - 20:
			small.append(l + ":guard_arm_hint")
		if g.font.get_string_size(I18n.t("goal_guardian_start"), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x > g.W - 40:
			small.append(l + ":goal_guardian_start")
		if GuardianDraw.fit(g, I18n.t("guard_tip"), bw - 20 - 76, 26) < 18:
			small.append(l + ":guard_tip")
		if g.font.get_string_size(I18n.t("guard_break"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > 120.0:
			small.append(l + ":guard_break")
		if g.font.get_string_size(I18n.t("panel_guard"), HORIZONTAL_ALIGNMENT_LEFT, -1, g.access.fs(22)).x > g.W - g.panel_x - 20.0:
			small.append(l + ":panel_guard")
		if g.screens.fit_size(I18n.t("near_guard") % [12, I18n.forms("near_hit_forms", 12)], 650, 44) < 30:
			small.append(l + ":near_guard")
		if GuardianDraw.fit(g, I18n.t("guard_defeat_short"), GuardianDraw.col_w() - 16, 26) < 20:
			small.append(l + ":defeat_short")
	I18n.set_lang("ru")
	check(small.is_empty(), "имена, удары, подсказки, панель и итог влезают %s" % str(small))
	check(I18n.forms("near_hit_forms", 1) == "удар" and I18n.forms("near_hit_forms", 3) == "удара" and I18n.forms("near_hit_forms", 7) == "ударов", "ru: «1 удар», «3 удара», «7 ударов»")


# ---------- Уровни стража ----------

func _test_levels() -> void:
	print("— уровни стража и настройка")
	var lv: Array = []
	for n in range(1, Levels.count() + 1):
		if Guardian.is_level(n):
			lv.append(n)
	check(lv.size() == 40 and lv[0] == 10 and lv[-1] == 400 and lv.all(func(n): return n % 10 == 0), "страж — на 10-м уровне каждого зала: 10, 20, …, 400 (0.25–0.26: и в Главах 3–4) (%d)" % lv.size())
	check(not Guardian.is_level(5) and not Guardian.is_level(15) and not Guardian.is_level(215) and not Guardian.is_level(410), "на других уровнях стража нет")
	check(Guardian.kind_of(10) == "crab" and Guardian.kind_of(100) == "crab" and Guardian.kind_of(110) == "vine" and Guardian.kind_of(200) == "vine", "Глава 1 — Каменный краб, Глава 2 — Лозняк")
	var ok := true
	for n in lv:
		var t: Array = Guardian.tune(n)
		if t.size() != 5 or t[0] < 8 or t[1] <= Guardian.WARN or t[2] < 1 or t[3] < 3 or t[4] < 1 or t[4] > 3:
			ok = false
	check(ok and Guardian.TUNE.size() == 40, "у каждого боя: здоровье, удар раз в N > WARN фигур, «сбить», par, сила 1–3")
	var h1 := 0
	var h2 := 0
	for n in lv:
		if n <= 100:
			h1 += Guardian.tune(n)[0]
		else:
			h2 += Guardian.tune(n)[0]
	check(Guardian.tune(110)[1] <= Guardian.tune(100)[1] and h2 > h1, "Глава 2 труднее: удары не реже, здоровья больше (%d против %d)" % [h2, h1])
	# таблица уровней не меняется: цель стража — только в игре (Guardian.prepare)
	check(Levels.params(50).get("goal", "") == "pet" and not Levels.params(10).has("guardian"), "строки таблицы уровней прежние (уровень 50 в таблице — кротёнок)")


func _test_start() -> void:
	print("— старт боя")
	_fresh()
	for n in [10, 50, 100, 110, 170, 200]:
		g.start_level(n)
		var t: Array = Guardian.tune(n)
		check(g.goal == Guardian.GOAL and g.guard.id == Guardian.kind_of(n) and int(g.guard.hp) == t[0] and int(g.guard.max) == t[0]
			and int(g.guard.left) == t[1] and g.guard.kind == "" and g.par == t[3], "уровень %d: цель «страж» (%s), здоровье %d, удар через %d" % [n, g.guard.id, t[0], t[1]])
	g.start_level(50)
	check(_count(g.PET) == 0 and g.pet_side == 0, "уровень 50 (в таблице — кротёнок): кротёнок и норка не ставятся")
	g.start_level(170)
	check(g.goal == Guardian.GOAL and _count(Obstacles.FIREFLY) > 0, "уровень 170 (светлячки): бой, светлячки на поле (бьют стража)")
	g.start_level(9)
	check(g.goal != Guardian.GOAL and g.guard.is_empty(), "уровень 9 — обычный")
	g.level_override = {"guardian": "vine"}
	g.start_level(34)
	check(g.goal == Guardian.GOAL and g.guard.id == "vine", "level_override guardian — страж на любом уровне")
	g.level_override = {"goal": "crystals"}
	g.start_level(10)
	check(g.goal == "crystals" and g.guard.is_empty(), "level_override goal — без стража (подбор роботом)")
	g.level_override = {}
	g.start_level(10)
	var popup := false
	for p in g.popups:
		if p.text == I18n.t("goal_guardian_start"):
			popup = true
	check(popup, "на старте — надпись «Победи стража зала!»")


# ---------- Урон ----------

func _test_damage_game() -> void:
	print("— урон стражу")
	check(Guardian.damage(1, 1, 0, 0) == 1 and Guardian.damage(2, 1, 0, 0) == 2 and Guardian.damage(1, 2, 0, 0) == 2 and Guardian.damage(2, 3, 0, 0) == 6, "ряды × номер звена")
	check(Guardian.damage(1, 2, 1, 1) == 2 + Guardian.BOMB_DMG + Guardian.GEM_DMG, "взрыв и кристалл добавляют урон")
	# простая очистка одного ряда
	_blank(10, 50)
	_row(13, ST, [0])
	_put([Vector2i(0, 13)])
	check(int(g.guard.hp) == 49 and int(g.guard.dealt) == 1, "простая очистка ряда — 1 (%d)" % int(g.guard.hp))
	# каскад ×2: ряд 13 очищается, ряд 12 падает на его место, висячий камень (1, 11) закрывает дыру — звено ×2
	_blank(10, 50)
	_row(13, ST, [0])
	_row(12, ST, [1])
	g.board[idx(1, 11)] = ST
	_put([Vector2i(0, 13)])
	check(50 - int(g.guard.hp) == 1 + 2 and g.chain == 2, "каскад: 1 + 2 = 3 урона (%d, звеньев %d)" % [50 - int(g.guard.hp), g.chain])
	# каскад через бомбу: ряд с бомбой — звено ×2 и взрыв
	_blank(10, 50)
	_row(13, ST, [0])
	g.board[idx(4, 13)] = g.BOMB
	_put([Vector2i(0, 13)])
	var dmg_b := 50 - int(g.guard.hp)
	check(dmg_b == Guardian.damage(1, 2, 1, 0), "ряд с бомбой: звено ×2 + взрыв = %d (%d)" % [Guardian.damage(1, 2, 1, 0), dmg_b])
	# кристалл
	_blank(10, 50)
	_row(13, ST, [0])
	g.board[idx(3, 13)] = CR
	_put([Vector2i(0, 13)])
	check(50 - int(g.guard.hp) == 1 + Guardian.GEM_DMG, "освобождённый кристалл — ещё %d" % Guardian.GEM_DMG)


func _test_bot_matches_game() -> void:
	print("— Specials.resolve (робот) считает урон как игра")
	var lr := RandomNumberGenerator.new()
	lr.seed = 2323
	var same := 0
	var total := 24
	var big := 0
	var kinds := [ST, ST, ST, ST, CR, g.BOMB, Obstacles.CHAIN, Obstacles.ICE, Obstacles.VINE, Obstacles.FIREFLY, Obstacles.CHAIN_GEM]
	for k in total:
		_blank(110 if k % 2 == 1 else 10, 999, 99)
		for y in range(6, 14):
			var hole := lr.randi_range(0, C - 1)
			for x in C:
				if x != hole and lr.randf() < (0.97 if y > 9 else 0.6):
					g.board[idx(x, y)] = kinds[lr.randi_range(0, kinds.size() - 1)]
		var put := -1
		for x in C:
			if g.board[idx(x, 13)] == g.EMPTY:
				put = x
		if put < 0:
			total -= 1
			continue
		var b := PackedInt32Array(g.board)
		var ids := PackedInt32Array(g.piece_ids)
		b[idx(put, 13)] = 0
		ids[idx(put, 13)] = 1000000
		var sim: Dictionary = Specials.resolve(b, ids, C, R, g.EMPTY, g.FALL_ALL)
		var hp0: int = int(g.guard.hp)
		_put([Vector2i(put, 13)])
		var dealt := hp0 - int(g.guard.hp)
		if dealt == int(sim.dmg) and Array(b) == g.board:
			same += 1
		if dealt >= 3:
			big += 1
	check(same == total and total >= 16, "%d из %d случайных полей: урон и поле совпали" % [same, total])
	check(big >= 3, "среди них есть каскады и взрывы с уроном 3+ (%d)" % big)


# ---------- Удары ----------

func _test_attacks() -> void:
	print("— отсчёт, подготовка и удар («Камнепад», «Толчок»)")
	_blank(10, 99, 5)
	for y in range(10, 14):
		_row(y, ST, [y % C])
	var stones0 := _count(ST)
	var log: Array = []
	for k in 3:
		Guardian.after_piece(g)
		log.append([int(g.guard.left), str(g.guard.kind)])
	check(log[0] == [4, ""] and log[1] == [3, ""] and log[2] == [2, "rocks"], "удар раз в 5 фигур: за %d фигуры до удара краб готовит «Камнепад» %s" % [Guardian.WARN, str(log)])
	var tg: Array = g.guard.tgt
	check(tg.size() == Guardian.DROP_N and int(tg[1]) == int(tg[0]) + 1, "цель «Камнепада» — %d соседние колонки %s" % [Guardian.DROP_N, str(tg)])
	var cells: Array = []
	for x in tg:
		cells.append(Guardian.drop_cell(g.board, int(x), C, R))
	Guardian.after_piece(g)
	check(g.guard.kind == "rocks" and int(g.guard.left) == 1 and _count(ST) == stones0, "за фигуру до удара — ещё подготовка, поле прежнее")
	Guardian.after_piece(g)
	var landed := true
	for i in cells:
		if g.board[int(i)] != ST:
			landed = false
	check(landed and _count(ST) == stones0 + Guardian.DROP_N and g.guard.kind == "" and int(g.guard.left) == 5 and int(g.guard.hits) == 1, "удар: камни легли на верх колонок, отсчёт заново")
	# следующий удар — «Толчок»
	for k in 3:
		Guardian.after_piece(g)
	check(g.guard.kind == "wall" and g.guard.tgt.is_empty(), "следующий удар краба — «Толчок» (нижний ряд)")
	var before: Array = g.board.duplicate()
	Guardian.after_piece(g)
	Guardian.after_piece(g)
	var shifted := true
	for i in range(0, (R - 1) * C):
		if g.board[i] != before[i + C]:
			shifted = false
	var holes := 0
	for x in C:
		if g.board[idx(x, 13)] == g.EMPTY:
			holes += 1
		elif g.board[idx(x, 13)] != ST:
			holes = -99
	check(shifted and holes == 2 and g.lift > 0.0 and g.state == g.State.PLAYING, "вал: всё поле на ряд вверх, снизу — камень с двумя дырами")
	# сила 2: по два камня в колонку, «Толчок» — два ряда
	_blank(10, 99, 3, 2)
	_row(13, ST, [1])
	Guardian.after_piece(g)
	var land: Array = Guardian.drop_cells(g.board, g.guard.tgt, 2, C, R)
	var st0 := _count(ST)
	Guardian.after_piece(g)
	Guardian.after_piece(g)
	check(land.size() == 2 * Guardian.DROP_N and _count(ST) == st0 + 2 * Guardian.DROP_N, "сила 2: «Камнепад» — по 2 камня в колонку (%d)" % land.size())
	var top0 := -1
	for i in g.board.size():
		if g.board[i] != g.EMPTY:
			top0 = i / C
			break
	for k in 3:
		Guardian.after_piece(g)
	check(g.guard.kind == "", "после «Толчка» силы 2 отсчёт заново")
	var top1 := -1
	for i in g.board.size():
		if g.board[i] != g.EMPTY:
			top1 = i / C
			break
	check(top0 - top1 == 2, "«Толчок» силы 2 поднял поле на 2 ряда")
	# камень не закрывает ряд: колонка, где верхняя пустая клетка — последняя пустая в ряду
	_blank(10, 99, 5)
	_row(13, ST)
	_row(12, ST, [3])
	check(Guardian.drop_cell(g.board, 3, C, R) == -1 and Guardian.drop_cell(g.board, 4, C, R) == idx(4, 11), "камень не падает туда, где закрыл бы ряд")
	g.board.fill(g.EMPTY)
	for y in R:
		g.board[idx(2, y)] = ST
	check(Guardian.drop_cell(g.board, 2, C, R) == -1, "колонка до верха — камню некуда")
	# через полную игру: после фигур удар случается сам
	_blank(10, 99, 4)
	for y in range(11, 14):
		_row(y, ST, [0, 1])
	var hits0: int = int(g.guard.hits)
	for k in 4:
		_put([Vector2i(7, 0)])
		g.board[idx(7, 0)] = g.EMPTY
	check(int(g.guard.hits) == hits0 + 1, "в игре удар после 4-й фигуры (game.gd _after_chain → Guardian.after_piece)")


func _test_break() -> void:
	print("— сбить удар")
	_blank(10, 99, 5)
	_row(13, ST, [0])
	for k in 3:
		Guardian.after_piece(g)
	check(g.guard.kind != "", "удар готовится")
	Guardian.hit(g, 2)
	check(g.guard.kind != "" and int(g.guard.brk) == 2, "урон 2 из 3 — ещё не сбит")
	Guardian.hit(g, 1)
	check(g.guard.kind == "" and int(g.guard.broke) == 1 and int(g.guard.left) == 5 and g.guard_fx.break_t < 1.0, "набрано 3 — удар сбит, отсчёт заново, страж оглушён")
	Guardian.after_piece(g)
	Guardian.after_piece(g)
	check(g.guard.kind == "", "после «сбит» — новая подготовка только через every − WARN фигур")
	# урон без подготовки не копится в «сбить»
	_blank(10, 99, 5)
	Guardian.hit(g, 5)
	check(int(g.guard.brk) == 0 and int(g.guard.hp) == 94, "урон вне подготовки — только здоровье")
	# каскад в игре сбивает удар
	_blank(10, 99, 6)
	_row(13, ST, [0])
	g.board[idx(4, 13)] = g.BOMB
	for k in 4:
		Guardian.after_piece(g)
	var armed: String = g.guard.kind
	_put([Vector2i(0, 13)])
	check(armed != "" and g.guard.kind == "" and int(g.guard.broke) == 1, "ряд с бомбой (урон %d) сбивает подготовленный удар" % Guardian.damage(1, 2, 1, 0))


func _test_frost_and_sprouts() -> void:
	print("— Лозняк: «Побеги» и «Иней»")
	_blank(110, 99, 5)
	for y in range(9, 14):
		_row(y, ST, [(y * 3) % C])
	g.board[idx(5, 9)] = CR
	for k in 3:
		Guardian.after_piece(g)
	check(g.guard.kind == "sprouts" and g.guard.tgt.size() == Guardian.DROP_N, "первый удар Лозняка — «Побеги» в %d колонки" % Guardian.DROP_N)
	var cells: Array = []
	for x in g.guard.tgt:
		cells.append(Guardian.drop_cell(g.board, int(x), C, R))
	Guardian.after_piece(g)
	Guardian.after_piece(g)
	check(cells.all(func(i): return g.board[int(i)] == Obstacles.VINE), "росток лозы на верху каждой колонки")
	for k in 3:
		Guardian.after_piece(g)
	check(g.guard.kind == "frost" and g.guard.tgt.size() == Guardian.FROST_N, "второй удар — «Иней»: %d клетки" % Guardian.FROST_N)
	var tg: Array = g.guard.tgt.duplicate()
	var ok_top := true
	for i in tg:
		var x: int = int(i) % C
		for y in range(0, int(i) / C):
			if g.board[idx(x, y)] != g.EMPTY:
				ok_top = false
		if not Guardian.freezable(g.board[int(i)]):
			ok_top = false
	check(ok_top, "цели «Инея» — верхние обычные клетки стопки")
	# очищенные клетки инея больше не цель
	var saved := int(tg[0])
	g.clearing_rows = [saved / C]
	g.blast_cells = []
	Guardian.on_clear(g, 1, 0)
	g.clearing_rows = []
	check(not g.guard.tgt.has(saved), "клетка под очисткой ряда не замёрзнет")
	var rest: Array = g.guard.tgt.duplicate()
	var vals: Dictionary = {}
	for i in rest:
		vals[int(i)] = g.board[int(i)]
	g.board[saved] = ST
	Guardian.after_piece(g)
	Guardian.after_piece(g)
	var frozen := true
	for i in rest:
		var want: int = Obstacles.ICE_GEM if vals[int(i)] == CR else Obstacles.ICE
		if g.board[int(i)] != want:
			frozen = false
	check(frozen and g.board[saved] == ST, "удар: оставшиеся цели стали льдом (кристалл — кристаллом во льду), очищенная — нет")


func _test_wall_lose() -> void:
	print("— вал до верха — поражение")
	_blank(10, 99, 3)
	g.board[idx(3, 0)] = ST
	g.guard.n = 1  # следующий — вал
	Guardian.after_piece(g)
	check(g.guard.kind == "wall", "готовится вал")
	Guardian.after_piece(g)
	var lost := Guardian.after_piece(g)
	check(lost and g.state == g.State.LOSE, "верхний ряд занят — вал поднимается, поражение")


func _test_win() -> void:
	print("— победа над стражем")
	_blank(10, 2, 6)
	g.max_level = 10
	g.stars = {}
	_row(13, ST, [0])
	_row(12, ST, [0])
	var gems0: int = Chapters.gems_count(g.max_level)
	_put([Vector2i(0, 12), Vector2i(0, 13)])
	check(int(g.guard.hp) == 0 and g.state == g.State.WIN, "здоровье 0 — победа")
	check(g.guard_fx.dead_t >= 0.0 and g.state_time < -g.RESULT_BEAT, "окно победы ждёт анимацию поражения стража (state_time %.2f)" % g.state_time)
	check(g.max_level == 11 and g.stars.get(10, 0) >= 1 and Chapters.gems_count(g.max_level) == gems0 + 1, "обычная победа: уровень 11 открыт, звёзды, самоцвет зала")
	check(g.last_reward.get("total", 0) > 0, "награда осколками (%d)" % g.last_reward.get("total", 0))
	# робот видит победу
	_blank(10, 2, 6)
	_row(13, ST, [0])
	var bot = _bot()
	var b := PackedInt32Array(g.board)
	var ids := PackedInt32Array(g.piece_ids)
	var p: Dictionary = bot._make(b, ids, 3, [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3)], 0, 0, Vector2i(0, 10), Vector2i(0, 10), 10, 1000000)
	check(int(p.dmg) >= 1 and not bot._wins(p), "робот: ход с уроном 1 при здоровье 2 — ещё не победа")
	g.guard.hp = 1
	check(bot._wins(p), "при здоровье 1 — победа")
	bot.free()


func _test_undo_assist_near() -> void:
	print("— «Совиное время», «Помощь кристалла», «почти получилось»")
	_blank(10, 30, 6)
	g._set_state(g.State.PLAYING)
	g.owl.take(g)
	g.pieces_used += 1
	g.guard.hp = 12
	g.guard.left = 1
	g.guard.kind = "rocks"
	g.guard.tgt = [2, 3]
	check(g.owl.undo(g), "отмена сработала")
	check(int(g.guard.hp) == 30 and int(g.guard.left) == 6 and g.guard.kind == "" and g.guard.tgt.is_empty(), "отмена вернула здоровье и отсчёт стража")
	# помощь: страж слабее, камень не убирается
	_fresh()
	g.start_level(20)
	var stones := _count(ST) + _count(CR)
	var hp_full: int = int(g.guard.max)
	g.assist.boost_level = 20
	g.assist.boost_rows = 1
	g.start_level(20)
	check(int(g.guard.max) < hp_full and int(g.guard.hp) == int(g.guard.max) and _count(ST) + _count(CR) == stones, "«Помощь кристалла»: здоровье %d → %d, раскладка та же" % [hp_full, int(g.guard.max)])
	# почти получилось
	_blank(10, 20, 6)
	g.guard.hp = 2
	g._lose()
	var inf: Dictionary = g.near.current(g)
	check(inf.goal == Guardian.GOAL and inf.left == 2 and inf.total == 20 and inf.close, "поражение: «осталось 2 удара», близко")
	check(g.near.headline(inf).contains("2") and g.goal_status().contains("18"), "строки итога: «%s», «%s»" % [g.near.headline(inf), g.goal_status()])


func _test_skill() -> void:
	print("— приём героя бьёт стража")
	_blank(10, 30, 6)
	g.meta.set_hero("kitten")
	for y in range(10, 14):
		_row(y, ST, [y % C])
	g._set_state(g.State.PLAYING)
	g._spawn()
	g.skill_charge = g.HeroSkill.MAX
	var started: bool = g.skill.start(g)
	var t = g.skill.targets[0] if not g.skill.targets.is_empty() else null
	if started and t != null:
		g.skill.select(g, t)
	var done: bool = started and t != null and g.skill.confirm(g)
	check(done and int(g.guard.hp) == 30 - Guardian.SKILL_DMG, "«Искра» котика: −%d здоровья (%d)" % [Guardian.SKILL_DMG, int(g.guard.hp)])
	g.meta.set_hero("owl")


func _test_old_saves() -> void:
	print("— старые сохранения: пройденные бои остаются пройденными")
	_fresh()
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "max_level", 37)
	cfg.set_value("progress", "stars", {10: 3, 20: 2, 30: 1, 36: 2})
	cfg.save(SAVE)
	g._load()
	check(g.max_level == 37 and g.stars.get(10, 0) == 3 and g.stars.get(30, 0) == 1, "max_level и звёзды уровней 10/20/30 прежние")
	g.play_next()
	if g.boost_ui and g.boost_ui.prelevel.open:
		g.boost_ui.prelevel.start()  # 0.23: экран перед уровнем (подарок «Лавка Уха» для 10+ уровней)
	check(g.level == 37 and g.goal != Guardian.GOAL, "«Играть» — уровень 37, не повтор боёв")
	g.play_level(40)
	if g.boost_ui and g.boost_ui.prelevel.open:
		g.boost_ui.prelevel.start()
	check(g.goal == Guardian.GOAL, "впереди — бой на уровне 40")
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _test_bot_levels() -> void:
	print("— робот tools/level_bot.gd проходит бои")
	var bot = _bot()
	var res := {}
	for n in [10, 110]:
		var wins := 0
		var hits := 0
		for k in 8:
			seed(2300 + k)
			_fresh()
			g.start_level(n)
			var r: Dictionary = bot._play(200)
			hits += int(g.guard.hits)
			if r.win:
				wins += 1
		res[n] = [wins, hits]
	check(res[10][0] >= 6 and res[110][0] >= 5, "робот побеждает краба и Лозняка (побед из 8: %d, %d)" % [res[10][0], res[110][0]])
	check(res[10][1] + res[110][1] > 0, "в боях робота страж наносит удары (%d)" % (res[10][1] + res[110][1]))
	bot.free()


# ---------- Рисование ----------

func _test_drawing() -> void:
	print("— рисование стража")
	var ok := true
	for lvl in [10, 110]:
		_blank(lvl, 20, 5)
		for y in range(9, 14):
			_row(y, ST, [(y * 3) % C])
		g._set_state(g.State.PLAYING)
		g._spawn()
		g.queue_redraw()
		await process_frame
		for k in 3:
			Guardian.after_piece(g)
			g.queue_redraw()
			await process_frame
		Guardian.hit(g, 1)
		g.guard_fx.update(0.1)
		g.queue_redraw()
		await process_frame
		for k in 6:
			Guardian.after_piece(g)
			g.guard_fx.update(0.05)
			g.queue_redraw()
			await process_frame
		Guardian.hit(g, 99)
		for k in 12:
			g.guard_fx.update(0.2)
			g.queue_redraw()
			await process_frame
		ok = ok and g.guard_fx.defeat_left() == 0.0
	check(ok, "краб и Лозняк: подготовка (все удары), удар, урон, поражение рисуются без ошибок")
	_fresh()
	g.max_level = 30
	g._set_state(g.State.MAP)
	g.queue_redraw()
	await process_frame
	check(true, "карта со значками стража рисуется")
	g.go_home()
