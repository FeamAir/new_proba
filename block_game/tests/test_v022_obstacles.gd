extends SceneTree
## Тесты 0.22: препятствия Главы 2 (scripts/obstacles.gd, docs/obstacles_0_22.md):
##   цепи — простая очистка рвёт цепь (камень/кристалл остаётся), каскад и взрыв — сразу;
##   лёд — два удара (трещина, потом исчезает), кристалл во льду засчитывается со второго;
##   лоза — растёт раз в N фигур (вверх или вбок на опору, не выше VINE_TOP, сама ряд не закрывает),
##   очистка рядом сбрасывает рост, удар её убирает;
##   светлячки — пойманы очисткой ряда, перелетают на соседний камень раз в N фигур, цель «поймай светлячков»;
##   раскладка из строки уровня (случайно и точно — поле put), прежние уровни не меняются;
##   приёмы героя и бустер «бомба в руку» с препятствиями; «Совиное время»;
##   робот (Specials.resolve) разыгрывает так же, как игра; робот tools/level_bot.gd проходит уровни с препятствиями;
##   тексты en/ru влезают; рисование без ошибок.
## Запуск: godot --headless --path block_game -s tests/test_v022_obstacles.gd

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
const ObstaclesDraw := preload("res://scripts/obstacles_draw.gd")
const NearMiss := preload("res://scripts/near_miss.gd")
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


func _run() -> void:
	I18n.set_lang("ru")
	g.tut.enabled = false
	g.assist.track = false
	g.tour.enabled = false
	g.access = Access.new()
	g.meta = Meta.new()
	g.meta.set_hero("owl")
	g.meta.lantern = 0
	g.meta.boost_next = ""
	g._layout()
	_test_texts()
	_test_rules_unit()
	_test_chain_game()
	_test_ice_game()
	_test_bomb_game()
	_test_vine()
	_test_fireflies()
	_test_ff_goal()
	_test_bot_matches_game()
	_test_placement()
	_test_skills()
	_test_hand_bomb()
	_test_undo()
	_test_bot_levels()
	await _test_drawing()
	_finish()


# ---------- Помощники ----------

func idx(x: int, y: int) -> int:
	return y * C + x


## Пустое поле в игре, цель goal, без хода препятствий (vine_every / ff_every = 0).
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
	g.par = 8
	g.vine_every = 0
	g.ff_every = 0
	g.vine_timer = 0
	g.ff_timer = 0
	g.ff_got = 0
	g.ff_need = 0
	g.ff_total = 0
	g.obst_tip = ""
	g.owl.reset()


## Положить клетки cells (абсолютные Vector2i) как фигуру и доиграть очистку и каскад.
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


# ---------- Тексты ----------

func _test_texts() -> void:
	print("— тексты 0.22 (en/ru), влезают")
	var miss := []
	for l in ["en", "ru"]:
		for k in I18n.STR_022_DEPTHS["en"]:
			if not I18n.STR_022_DEPTHS[l].has(k) or str(I18n.STR_022_DEPTHS[l][k]).strip_edges() == "":
				miss.append(l + ":" + k)
	check(miss.is_empty() and I18n.STR_022_DEPTHS["en"].size() == I18n.STR_022_DEPTHS["ru"].size(), "блок STR_022_DEPTHS: одни и те же ключи на en и ru %s" % str(miss))
	check(I18n.missing_keys().is_empty(), "ни одного непереведённого ключа")
	check(I18n.t("tip_chain") == "Цепь рвёт каскад или бомба" and I18n.t("goal_fireflies_start") == "Поймай светлячков!", "ru: подсказка о цепях и цель «Поймай светлячков!»")
	# подсказки над полем: ширина плашки (поле − отступы − значок) при шрифте не мельче 18
	var w: float = g.COLS * g.CELL - 20 - 84
	var small := []
	for l in ["en", "ru"]:
		I18n.set_lang(l)
		for k in ["tip_chain", "tip_ice", "tip_vine", "tip_ff"]:
			var fs: int = g.screens.fit_size(I18n.t(k), w, 26)
			if fs < 18:
				small.append("%s:%s=%d" % [l, k, fs])
		for k in ["panel_ff"]:
			if g.font.get_string_size(I18n.t(k), HORIZONTAL_ALIGNMENT_LEFT, -1, g.access.fs(22)).x > g.W - g.panel_x - 20.0:
				small.append(l + ":" + k)
	I18n.set_lang("ru")
	check(small.is_empty(), "подсказки и подпись панели влезают (шрифт ≥ 18) %s" % str(small))
	check(I18n.forms("near_ff_forms", 1) == "светлячка" and I18n.forms("near_ff_forms", 5) == "светлячков", "ru: «1 светлячка», «5 светлячков»")


# ---------- Правила удара ----------

func _test_rules_unit() -> void:
	print("— удар по клетке: цепь, лёд, лоза, светлячок")
	check(Obstacles.after_hit(Obstacles.CHAIN, false, false) == ST and Obstacles.after_hit(Obstacles.CHAIN_GEM, false, false) == CR, "простая очистка рвёт цепь: остаётся камень / кристалл")
	check(Obstacles.after_hit(Obstacles.CHAIN, true, false) == -1 and Obstacles.after_hit(Obstacles.CHAIN_GEM, true, false) == -1, "звено каскада — цепь исчезает сразу")
	check(Obstacles.after_hit(Obstacles.CHAIN_GEM, false, true) == -1, "взрыв — цепь исчезает сразу")
	check(Obstacles.after_hit(Obstacles.ICE, true, true) == Obstacles.ICE_CRACK and Obstacles.after_hit(Obstacles.ICE_GEM, false, false) == Obstacles.ICE_GEM_CRACK, "лёд: любой удар — трещина (и каскад, и взрыв)")
	check(Obstacles.after_hit(Obstacles.ICE_CRACK, false, false) == -1 and Obstacles.after_hit(Obstacles.ICE_GEM_CRACK, false, false) == -1, "треснувший лёд — второй удар убирает")
	check(Obstacles.after_hit(Obstacles.VINE, false, false) == -1 and Obstacles.after_hit(Obstacles.FIREFLY, false, false) == -1, "лоза и светлячок исчезают от удара")
	check(Obstacles.is_gem(Obstacles.CHAIN_GEM) and Obstacles.is_gem(Obstacles.ICE_GEM_CRACK) and not Obstacles.is_gem(Obstacles.ICE), "кристаллы в цепях и во льду — кристаллы цели")
	for v in Obstacles.ALL:
		if not Specials.LOOSE.has(v):
			check(false, "препятствие %d падает поодиночке (Specials.LOOSE)" % v)
	check(Specials.goal_of({"goal": "fireflies"}) == "fireflies", "цель «fireflies» известна Specials.goal_of")
	# process: ряд с цепью, льдом, лозой, светлячком
	var b: Array = []
	b.resize(C * R)
	b.fill(-1)
	for x in C:
		b[idx(x, 13)] = ST
	b[idx(1, 13)] = Obstacles.CHAIN_GEM
	b[idx(2, 13)] = Obstacles.ICE
	b[idx(3, 13)] = Obstacles.FIREFLY
	b[idx(5, 12)] = Obstacles.VINE
	var r: Dictionary = Obstacles.process(b, [13], [], [], false, C, R)
	check(r.keep.get(idx(1, 13), -9) == CR and r.keep.get(idx(2, 13), -9) == Obstacles.ICE_CRACK and r.ff == 1 and r.gems == 0, "простая очистка: кристалл без цепи и треснувший лёд остаются, светлячок пойман")
	check(r.vine_cut, "очистка под лозой (соседняя клетка) — лоза задета")
	var r2: Dictionary = Obstacles.process(b, [13], [], [], true, C, R)
	check(not r2.keep.has(idx(1, 13)) and r2.gems == 1 and r2.keep.has(idx(2, 13)), "звено каскада: кристалл в цепях освобождён, лёд только треснул")
	var r3: Dictionary = Obstacles.process(b, [13], [], [Vector2i(0, 13)], false, C, R)
	check(not r3.keep.has(idx(1, 13)) and r3.keep.has(idx(2, 13)), "бомба рядом (квадрат 3×3) рвёт цепь и в очищаемом ряду; вне квадрата — нет")


# ---------- Цепи в игре ----------

func _test_chain_game() -> void:
	print("— цепи в игре: простая очистка и каскад")
	_blank("crystals", 1)
	_row(13, ST, [0])
	g.board[idx(4, 13)] = Obstacles.CHAIN_GEM
	_row(12, ST, [0, 1, 2, 3, 5, 6, 7])
	_put([Vector2i(0, 13)])
	check(g.board[idx(4, 13)] == CR and g.crystals_left == 1 and g.state == g.State.PLAYING, "простая очистка: цепь порвана, кристалл остался на месте и не засчитан")
	check(g.board[idx(4, 12)] == ST, "камень над ним держится на нём")
	# каскад: нижний ряд очищается, верхний осыпается вместе с висячим камнем и собирается — звено ×2
	_blank("crystals", 1)
	_row(13, ST, [0])
	_row(12, ST, [5])
	g.board[idx(3, 12)] = Obstacles.CHAIN_GEM
	g.board[idx(5, 11)] = ST
	_put([Vector2i(0, 13)])
	check(g.crystals_left == 0 and g.state == g.State.WIN, "каскад ×2 освобождает кристалл в цепях — победа")
	# каскад для простого камня в цепях: исчезает целиком
	_blank("crystals", 1)
	_row(13, ST, [0])
	_row(12, ST, [5])
	g.board[idx(3, 12)] = Obstacles.CHAIN
	g.board[idx(6, 12)] = CR
	g.board[idx(5, 11)] = ST
	_put([Vector2i(0, 13)])
	check(Obstacles.count(g.board, Obstacles.CHAIN) == 0 and Obstacles.count(g.board, ST) == 0, "каскад: камень в цепях исчезает вместе с рядом")


# ---------- Лёд в игре ----------

func _test_ice_game() -> void:
	print("— лёд: два удара")
	_blank("crystals", 1)
	_row(13, ST, [0])
	g.board[idx(4, 13)] = Obstacles.ICE_GEM
	_put([Vector2i(0, 13)])
	check(g.board[idx(4, 13)] == Obstacles.ICE_GEM_CRACK and g.crystals_left == 1, "первая очистка: лёд треснул, кристалл ещё во льду")
	var cells: Array = []
	for x in C:
		if x != 4:
			cells.append(Vector2i(x, 13))
	_put(cells)
	check(g.board[idx(4, 13)] == g.EMPTY and g.crystals_left == 0, "вторая очистка: лёд разбит, кристалл освобождён")
	_blank("crystals", 1)
	_row(13, ST, [0])
	g.board[idx(2, 13)] = Obstacles.ICE
	g.board[idx(6, 13)] = CR
	_put([Vector2i(0, 13)])
	check(g.board[idx(2, 13)] == Obstacles.ICE_CRACK and Obstacles.count(g.board, ST) == 0, "камень во льду: после первой очистки — треснувший лёд, остальное убрано")


# ---------- Бомба и препятствия ----------

func _test_bomb_game() -> void:
	print("— бомба: рвёт цепи в квадрате 3×3, лёд — трещина")
	_blank("crystals", 2)
	_row(13, ST, [0])
	g.board[idx(3, 13)] = g.BOMB
	g.board[idx(4, 13)] = Obstacles.CHAIN
	g.board[idx(7, 13)] = Obstacles.CHAIN
	g.board[idx(3, 12)] = Obstacles.CHAIN_GEM
	g.board[idx(2, 12)] = Obstacles.ICE
	g.board[idx(7, 12)] = CR
	_put([Vector2i(0, 13)])
	check(g.board[idx(4, 13)] == g.EMPTY, "цепь в квадрате взрыва (в очищаемом ряду) — исчезла")
	check(g.board[idx(7, 13)] == ST, "цепь вне квадрата в том же ряду — только порвалась (камень остался)")
	check(g.crystals_left == 1, "кристалл в цепях над бомбой освобождён взрывом")
	check(Obstacles.count(g.board, Obstacles.ICE_CRACK) == 1, "лёд во взрыве треснул и остался")


# ---------- Лоза ----------

func _test_vine() -> void:
	print("— лоза: рост, сброс очисткой, предел высоты")
	var b: Array = []
	b.resize(C * R)
	b.fill(-1)
	var ids: Array = b.duplicate()
	ids.fill(0)
	for x in range(1, C):
		b[idx(x, 13)] = ST
	b[idx(3, 12)] = Obstacles.VINE
	var st := {"vine_every": 2, "vine_timer": 0, "vine_cut": false, "ff_every": 0, "ff_timer": 0}
	var r: Dictionary = Obstacles.turn(b, ids, st, C, R, 5, 1)
	check(r.grew < 0 and st.vine_timer == 1, "после 1-й фигуры не растёт (раз в 2 фигуры)")
	r = Obstacles.turn(b, ids, st, C, R, 5, 2)
	var grew: int = r.grew
	check(grew in [idx(3, 11), idx(2, 12), idx(4, 12)] and b[grew] == Obstacles.VINE and st.vine_timer == 0, "после 2-й — новая клетка лозы рядом (вверх или вбок на опору)")
	st.vine_cut = true
	var before := Obstacles.count(b, Obstacles.VINE)
	Obstacles.turn(b, ids, st, C, R, 5, 3)
	st.vine_cut = true
	r = Obstacles.turn(b, ids, st, C, R, 5, 4)
	check(Obstacles.count(b, Obstacles.VINE) == before and r.grew < 0 and st.vine_timer == 0 and not st.vine_cut, "очистка у лозы в этот ход — роста нет, счётчик сброшен")
	# предел высоты и «сама ряд не закрывает»
	var b2: Array = []
	b2.resize(C * R)
	b2.fill(-1)
	b2[idx(3, Obstacles.VINE_TOP)] = Obstacles.VINE
	for x in C:
		if x != 3:
			b2[idx(x, Obstacles.VINE_TOP + 1)] = ST
	var t2 := Obstacles.vine_targets(b2, C, R)
	check(not t2.has(idx(3, Obstacles.VINE_TOP - 1)) and t2.has(idx(2, Obstacles.VINE_TOP)), "выше ряда VINE_TOP не растёт, вбок на опору — растёт")
	var b3: Array = []
	b3.resize(C * R)
	b3.fill(-1)
	for x in C:
		b3[idx(x, 13)] = ST
	for x in C - 1:
		b3[idx(x, 12)] = ST
	b3[idx(6, 12)] = Obstacles.VINE
	check(not Obstacles.vine_targets(b3, C, R).has(idx(7, 12)), "лоза не заполняет последнюю дыру ряда (ряд сам не закрывается)")
	# в игре: рост раз в vine_every фигур, очистка рядом — сброс
	_blank("crystals", 1)
	g.board[idx(0, 13)] = CR
	_row(13, ST, [0, 1, 2])
	g.board[idx(5, 12)] = Obstacles.VINE
	g.vine_every = 2
	_put([Vector2i(1, 0)])
	_put([Vector2i(2, 0)])
	check(Obstacles.count(g.board, Obstacles.VINE) == 2, "в игре: после 2 фигур лоза выросла на клетку")
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	g.crystals_left = 5
	_row(13, ST, [0])
	g.board[idx(1, 13)] = CR
	g.board[idx(4, 12)] = Obstacles.VINE
	g.vine_timer = 1
	_put([Vector2i(0, 13)])
	check(Obstacles.count(g.board, Obstacles.VINE) == 1 and g.vine_timer == 0, "очистка ряда под лозой: лоза не выросла, счётчик сброшен")


# ---------- Светлячки ----------

func _test_fireflies() -> void:
	print("— светлячки: перелёт на соседний камень")
	var b: Array = []
	b.resize(C * R)
	b.fill(-1)
	var ids: Array = b.duplicate()
	ids.fill(0)
	b[idx(3, 12)] = Obstacles.FIREFLY
	b[idx(2, 12)] = ST
	b[idx(4, 12)] = ST
	b[idx(3, 13)] = ST
	b[idx(4, 13)] = CR
	var b_copy := b.duplicate()
	var st := {"vine_every": 0, "ff_every": 2, "ff_timer": 0}
	var r: Dictionary = Obstacles.turn(b, ids, st, C, R, 9, 1)
	check(r.flew.is_empty() and b[idx(3, 12)] == Obstacles.FIREFLY, "после 1-й фигуры сидит (раз в 2 фигуры)")
	r = Obstacles.turn(b, ids, st, C, R, 9, 2)
	check(r.flew.size() == 1 and r.flew[0][1] in [idx(2, 12), idx(4, 12), idx(3, 13)] and b[idx(3, 12)] == ST and Obstacles.count(b, Obstacles.FIREFLY) == 1, "перелетел на соседний простой камень (камень встал на его место)")
	check(b[idx(4, 13)] == CR, "на кристалл не перелетает")
	var st2 := {"vine_every": 0, "ff_every": 2, "ff_timer": 0}
	Obstacles.turn(b_copy, ids, st2, C, R, 9, 1)
	Obstacles.turn(b_copy, ids, st2, C, R, 9, 2)
	check(b_copy == b, "перелёт повторяется при том же зерне уровня и номере фигуры")
	var lone: Array = []
	lone.resize(C * R)
	lone.fill(-1)
	lone[idx(0, 13)] = Obstacles.FIREFLY
	var st3 := {"ff_every": 1, "ff_timer": 0}
	Obstacles.turn(lone, ids, st3, C, R, 9, 1)
	check(lone[idx(0, 13)] == Obstacles.FIREFLY, "без камня рядом — остаётся на месте")


func _test_ff_goal() -> void:
	print("— цель «Поймай светлячков»")
	g.level_override = {"goal": "fireflies", "ff": 3, "bomb": 0, "chest": 0, "rows": 4}
	g.start_level(34)
	check(g.goal == "fireflies" and g.ff_total == 3 and g.ff_need == 3 and Obstacles.count(g.board, Obstacles.FIREFLY) == 3, "уровень: 3 светлячка в камне, поймать нужно 3")
	check(g.obst_tip == "tip_ff", "на первых фигурах — подсказка о светлячках")
	g.level_override = {"goal": "fireflies", "ff": 4, "ff_need": 2, "bomb": 0, "chest": 0, "rows": 4}
	g.start_level(34)
	check(g.ff_need == 2, "ff_need — сколько поймать из поставленных")
	g.level_override = {}
	_blank("fireflies", 0)
	g.ff_need = 2
	g.ff_total = 2
	_row(13, ST, [0])
	g.board[idx(5, 13)] = Obstacles.FIREFLY
	g.board[idx(2, 12)] = Obstacles.FIREFLY
	g.board[idx(3, 12)] = ST
	var sc0: int = g.score
	_put([Vector2i(0, 13)])
	check(g.ff_got == 1 and g.state == g.State.PLAYING and g.score >= sc0 + Obstacles.FF_SCORE, "очистка ряда со светлячком — пойман (+%d очков), до цели ещё один" % Obstacles.FF_SCORE)
	check(g.goal_status() == "Светлячки: 1 из 2", "строка итога «Светлячки: 1 из 2»")
	var inf: Dictionary = g.near.info(g)
	check(inf.left == 1 and inf.close and NearMiss.headline(inf) == "Осталось поймать 1 светлячка!", "«почти получилось»: «Осталось поймать 1 светлячка!»")
	var cells: Array = []
	for x in C:
		if g.board[idx(x, 13)] == g.EMPTY:
			cells.append(Vector2i(x, 13))
	_put(cells)
	check(g.ff_got == 2 and g.state == g.State.WIN, "второй пойман — победа")


# ---------- Робот разыгрывает как игра ----------

func _test_bot_matches_game() -> void:
	print("— Specials.resolve (робот) и игра дают одно и то же поле")
	var lr := RandomNumberGenerator.new()
	lr.seed = 2202
	var same := 0
	var total := 24
	var kinds := [ST, ST, ST, CR, g.BOMB, Obstacles.CHAIN, Obstacles.CHAIN_GEM, Obstacles.ICE, Obstacles.ICE_GEM, Obstacles.ICE_CRACK, Obstacles.VINE, Obstacles.FIREFLY]
	for k in total:
		_blank("crystals", 99)
		for y in range(7, 14):
			var hole := lr.randi_range(0, C - 1)
			for x in C:
				if x != hole and lr.randf() < (0.97 if y > 9 else 0.6):
					g.board[idx(x, y)] = kinds[lr.randi_range(0, kinds.size() - 1)]
		# место, куда положим клетку: дыра нижнего ряда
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
		var ff0: int = g.ff_got
		var cl0: int = g.crystals_left
		_put([Vector2i(put, 13)])
		if Array(b) == g.board and cl0 - g.crystals_left == sim.crystals and g.ff_got - ff0 == sim.ff:
			same += 1
	check(same == total and total >= 16, "%d из %d случайных полей с цепями, льдом, лозой, светлячками и бомбами совпали" % [same, total])


# ---------- Раскладка ----------

func _test_placement() -> void:
	print("— раскладка препятствий из строки уровня")
	var p: Dictionary = Levels.params(34)
	var base: Array = _layout(p)
	var p2 := p.duplicate()
	p2.merge({"chain": 2, "chain_s": 1, "ice": 2, "ice_gem": 1, "vine": 1, "ff": 2})
	var b2: Array = _layout(p2)
	check(Obstacles.count(b2, Obstacles.CHAIN_GEM) == 2 and Obstacles.count(b2, Obstacles.CHAIN) == 1 and Obstacles.count(b2, Obstacles.ICE) == 2
		and Obstacles.count(b2, Obstacles.ICE_GEM) == 1 and Obstacles.count(b2, Obstacles.VINE) == 1 and Obstacles.count(b2, Obstacles.FIREFLY) == 2, "поставлено ровно по строке уровня")
	check(Obstacles.gems(b2) == Obstacles.gems(base), "число кристаллов то же (часть — в цепях и во льду)")
	var diff_ok := true
	for i in base.size():
		if base[i] != b2[i] and not (base[i] in [ST, CR] and Obstacles.ALL.has(b2[i])):
			diff_ok = false
	check(diff_ok, "прежняя раскладка не сдвинулась: препятствия встали только на камень и кристаллы")
	check(_layout(p2) == b2, "раскладка повторяется (своё зерно)")
	var vy := -1
	for i in b2.size():
		if b2[i] == Obstacles.VINE:
			vy = i
	check(vy >= 0 and b2[vy - C] == g.EMPTY, "росток лозы — на поверхности камня (над ним пусто)")
	var p3 := p.duplicate()
	p3.put = [["chain", 0, 1], ["ice", 1, 1], ["ff", 7, 2], ["vine", 3, 6], ["gem", 5, 1]]
	var b3: Array = _layout(p3)
	check(b3[idx(0, 13)] in [Obstacles.CHAIN, Obstacles.CHAIN_GEM] and b3[idx(1, 13)] in [Obstacles.ICE, Obstacles.ICE_GEM] and b3[idx(7, 12)] == Obstacles.FIREFLY
		and b3[idx(3, 8)] == Obstacles.VINE and b3[idx(5, 13)] == CR, "поле put: точная расстановка (колонка, ряд снизу)")
	var clean := true
	for n in range(1, 101):
		if Obstacles.wanted(Levels.params(n)):
			clean = false
	check(clean and not Obstacles.wanted({}), "уровни 1–100 без препятствий — раскладка прежняя")
	var obst_any := false
	g.level_override = {}
	for n in [1, 13, 34, 60, 100]:
		g.start_level(n)
		for v in g.board:
			if Obstacles.ALL.has(v):
				obst_any = true
	check(not obst_any, "в игре на старых уровнях препятствий нет")


func _layout(p: Dictionary) -> Array:
	g.meta.lantern = 0  # без бомбы «Фонаря Уха» (её место зависит от раскладки)
	g.level_override = p.duplicate()
	g.start_level(34)
	var b: Array = g.board.duplicate()
	g.level_override = {}
	return b


# ---------- Приёмы героя ----------

func _test_skills() -> void:
	print("— приёмы героя с препятствиями")
	_blank("crystals", 1)
	g.board[idx(2, 11)] = Obstacles.CHAIN_GEM
	g.board[idx(2, 12)] = Obstacles.ICE
	g.board[idx(2, 13)] = ST
	g.board[idx(5, 13)] = ST
	g.has_piece = false
	check(g.skill.dig_for(g, 2) == [idx(2, 11), idx(2, 12), idx(2, 13)], "«Подкоп» берёт 3 клетки колонки")
	g.skill._do_dig(g, 2)
	_settle()
	check(g.crystals_left == 0 and g.board[idx(2, 13)] == Obstacles.ICE_CRACK, "«Подкоп»: цепь рвётся сразу (кристалл засчитан), лёд трескается и остаётся")
	_blank("crystals", 1)
	g.board[idx(1, 13)] = Obstacles.CHAIN
	g.board[idx(2, 13)] = Obstacles.ICE
	g.board[idx(3, 13)] = ST
	check(g.skill.targets_for(g, "spark") == [idx(3, 13)], "«Искра»: в бомбу превращается только простой камень (не цепь и не лёд)")
	_blank("crystals", 1)
	_row(13, ST, [0, 6])
	g.board[idx(3, 13)] = Obstacles.CHAIN
	g.board[idx(1, 10)] = CR
	g.has_piece = false
	g.skill._do_wave(g, 13)
	_settle()
	check(g.board[idx(3, 13)] == ST and Obstacles.count(g.board, ST) == 1, "«Волна»: ряд закрылся водой — простая очистка, цепь только порвалась")
	_blank("fireflies", 0)
	g.ff_need = 2
	g.board[idx(4, 13)] = Obstacles.FIREFLY
	g.has_piece = false
	g.skill._do_dig(g, 4)
	_settle()
	check(g.ff_got == 1, "«Подкоп» ловит светлячка")


func _test_hand_bomb() -> void:
	print("— бустер «бомба в руку» с препятствиями")
	_blank("crystals", 1)
	g.board[idx(3, 12)] = Obstacles.CHAIN_GEM
	g.board[idx(4, 12)] = Obstacles.ICE
	g.board[idx(2, 12)] = Obstacles.VINE
	for x in range(1, C):
		g.board[idx(x, 13)] = ST
	g.boost_bomb = true
	_put([Vector2i(3, 11)])
	check(g.crystals_left == 0, "взрыв освобождает кристалл в цепях")
	check(Obstacles.count(g.board, Obstacles.VINE) == 0 and Obstacles.count(g.board, Obstacles.ICE_CRACK) == 1, "лоза срезана, лёд треснул")


# ---------- «Совиное время» ----------

func _test_undo() -> void:
	print("— «Совиное время» возвращает препятствия")
	_blank("fireflies", 0)
	g.ff_need = 2
	g.ff_total = 2
	g.ff_every = 1
	_row(13, ST, [0])
	g.board[idx(5, 13)] = Obstacles.FIREFLY
	g.board[idx(5, 10)] = Obstacles.FIREFLY
	g.board[idx(5, 11)] = ST
	g.board[idx(4, 12)] = Obstacles.ICE
	g.board[idx(4, 13)] = Obstacles.CHAIN_GEM
	var before: Array = g.board.duplicate()
	g.piece_type = 0
	g.piece_cells = [Vector2i(0, 0)]
	g.piece_pos = Vector2i(0, 13)
	g.has_piece = true
	g._set_state(g.State.PLAYING)
	g.hard_drop()
	_settle()
	check(g.ff_got == 1 and g.board != before, "фигура: светлячок пойман, поле изменилось")
	g.next_type = 0
	if not g.has_piece:
		g._spawn()
	check(g.undo_piece() and g.ff_got == 0 and g.ff_timer == 0 and g.board == before, "отмена: поле, светлячки и таймер — как до фигуры")


# ---------- Робот проходит уровни с препятствиями ----------

func _test_bot_levels() -> void:
	print("— робот tools/level_bot.gd проходит уровни с препятствиями")
	var bot = _bot()
	var res := {}
	for set in [{"chain": 3, "chain_s": 2}, {"ice": 4, "ice_gem": 3}, {"vine": 2, "vine_every": 2}, {"goal": "fireflies", "ff": 4, "ff_every": 3}]:
		var key := str(set.keys())
		var wins := 0
		var pieces := 0
		for k in 8:
			seed(3400 + k)
			g.meta.lantern = 0
			g.level_override = set.duplicate()
			g.level_override.merge({"bomb": 0, "chest": 0})
			g.start_level(34)
			var r: Dictionary = bot._play(120)
			if r.win:
				wins += 1
				pieces += r.pieces
		res[key] = [wins, pieces / maxi(wins, 1)]
	g.level_override = {}
	var ok := true
	for k in res:
		if res[k][0] < 6:
			ok = false
	check(ok, "уровень 34 с цепями / льдом / лозой / светлячками — робот побеждает не реже 6 из 8 %s" % str(res))
	# цепи делают уровень дольше: робот тратит больше фигур, чем без них
	var plain := 0
	var plain_w := 0
	for k in 8:
		seed(3400 + k)
		g.meta.lantern = 0
		g.level_override = {"bomb": 0, "chest": 0}
		g.start_level(34)
		var r: Dictionary = bot._play(120)
		if r.win:
			plain_w += 1
			plain += r.pieces
	g.level_override = {}
	var chain_avg: int = res[str(["chain", "chain_s"])][1]
	check(plain_w > 0 and chain_avg > plain / maxi(plain_w, 1), "с цепями робот тратит больше фигур (%d против %d) — каскад важен" % [chain_avg, plain / maxi(plain_w, 1)])
	bot.free()


# ---------- Рисование ----------

func _test_drawing() -> void:
	print("— рисование препятствий")
	_blank("fireflies", 0)
	g.ff_need = 3
	g.ff_every = 3
	g.vine_every = 2
	var vals := Obstacles.ALL
	for i in vals.size():
		g.board[idx(i % C, 13 - i / C)] = vals[i]
	g.obst_tip = "tip_chain"
	g.obst_fx.fly(Vector2(0, 12), Vector2(7, 13))
	g.obst_fx.grow(idx(6, 13))
	g.queue_redraw()
	await process_frame
	await process_frame
	g.clearing_rows = [13]
	g.clear_keep = {idx(0, 13): ST, idx(2, 13): Obstacles.ICE_CRACK}
	g._set_state(g.State.CLEARING)
	g.clear_timer = 0.1
	g.queue_redraw()
	await process_frame
	g._set_state(g.State.PLAYING)
	g.clear_keep = {}
	g.clearing_rows = []
	for k in ["tip_ice", "tip_vine", "tip_ff"]:
		g.obst_tip = k
		g.queue_redraw()
		await process_frame
	g._lose()
	g.state_time = 2.0
	g.queue_redraw()
	await process_frame
	check(g.state == g.State.LOSE, "все препятствия, подсказки, вспышка очистки, панель светлячков и итог рисуются без ошибок")
	check(ObstaclesDraw.tip_of([Obstacles.ICE]) == "tip_ice" and ObstaclesDraw.tip_of([ST]) == "", "подсказка — по первому препятствию на поле")
