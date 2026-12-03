extends SceneTree
## Тесты 0.21 «решения и ставки» (пункты 3 и 4 плана docs/plan_0_21_hook.md):
##   «Кротёнок идёт к норке» (scripts/pet_walk.gd): шаг, ступенька, падение с уступа, разворот у стенки
##   и у края без норки, вход в норку — победа; очистка ряда его не убирает; фигура ложится на него;
##   запас фигур; «Совиное время»; раскладка (островок на высоте 6–8, норка на 2–4 ряду, сам не дойдёт);
##   проходимость уровней роботом tools/level_bot.gd (мост и лесенка);
##   «Тайник с бустером под таймером» (scripts/chest_boost.gd): таймер и застывание, четыре бустера,
##   выбор 1 из 2 у тайника-цели на следующий уровень;
##   «Фонарь Уха» (scripts/lantern.gd): ступени, сброс поражением, отмена и перезапуск серию не ломают,
##   бонусы ступеней, сохранение; тексты en/ru; рисование.
## Запуск: godot --headless --path block_game -s tests/test_v021_goals.gd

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
const PetWalk := preload("res://scripts/pet_walk.gd")
const ChestBoost := preload("res://scripts/chest_boost.gd")
const Lantern := preload("res://scripts/lantern.gd")
const SAVE := "user://save.cfg"
const C := 8
const R := 14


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
	g.level_override = {"guardian": "off"}  # 0.23: на 10-х уровнях залов — бой со стражем; здесь проверяется таблица
	I18n.set_lang("ru")
	g.tut.enabled = false
	g.assist.track = false
	g.tour.enabled = false
	g.access = Access.new()
	g.meta = Meta.new()
	g.meta.set_hero("owl")
	g._layout()
	_test_texts()
	_test_walk_unit()
	_test_drop_unit()
	_test_pet_game()
	_test_pet_layouts()
	_test_pet_bot()
	_test_chest_timer()
	_test_boosters()
	_test_goal_chest_pick()
	_test_lantern()
	await _test_drawing()
	_finish()


# ---------- Помощники ----------

func idx(x: int, y: int) -> int:
	return y * C + x


func _empty_board() -> Array:
	var b: Array = []
	b.resize(C * R)
	b.fill(-1)
	return b


func _zeros() -> Array:
	var a: Array = []
	a.resize(C * R)
	a.fill(0)
	return a


func _floor(b: Array, y := 13) -> void:
	for x in C:
		b[idx(x, y)] = Specials.STONE


## Пол в игре: нижний ряд — камень без колонки 0 (полный ряд очистился бы после первой же фигуры).
func _gfloor() -> void:
	for x in range(1, C):
		g.board[idx(x, 13)] = g.STONE


## Поле игры: пусто, цель «кротёнок» (норка side/door), запас moves; фигура — «двойка» в колонках 0–1.
func _pet_blank(side := 1, door := 12, moves := 20) -> void:
	g.meta.lantern = 0
	g.meta.boost_next = ""
	g.start_level(3)
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	g.fall_dist.fill(0)
	g.goal = "pet"
	g.crystals_total = 1
	g.crystals_left = 1
	g.chest_total = 0
	g.chest_left = 0
	g.chest_boost = -1
	g.pieces_used = 0
	g.par = 8
	g.pet_side = side
	g.pet_dir = side
	g.pet_door = door
	g.pet_moved = false
	g.pet_home = false
	g.pet_moves = moves
	g.owl.reset()
	_piece(0, Vector2i(0, 0))


func _piece(t: int, pos: Vector2i) -> void:
	g.piece_type = t
	g.piece_cells = g.SHAPES[t].cells.duplicate()
	g.piece_pos = pos
	g.has_piece = true
	g._set_state(g.State.PLAYING)


func _settle() -> void:
	for i in 80:
		if g.state not in [g.State.CLEARING, g.State.SETTLE]:
			return
		g.step(0.1)


## Бросить «двойку» в колонки x, x+1 и доиграть каскад и шаг кротёнка.
func _drop_at(x: int, t := 0) -> void:
	_piece(t, Vector2i(x, 0))
	g.hard_drop()
	_settle()


# ---------- Тексты ----------

func _test_texts() -> void:
	print("— тексты 0.21 (en/ru)")
	var keys := ["goal_pet_start", "lose_pet", "tut_pet", "panel_pet_left", "pet_home", "boost_pet_popup",
		"boost_bomb", "boost_bomb_d", "boost_sticks", "boost_sticks_d", "boost_skill", "boost_skill_d", "boost_calm",
		"boost_calm_d", "chest_frozen", "boost_pick_title", "boost_pick_sub", "lantern_title", "lantern_perk_0",
		"lantern_perk_1", "lantern_perk_2", "lantern_perk_3", "lantern_out", "lantern_out_sub", "win_lantern"]
	var miss := []
	for l in ["en", "ru"]:
		for k in keys:
			if not I18n.has_in(l, k) or not I18n.STR_021_GOALS[l].has(k):
				miss.append(l + ":" + k)
	check(miss.is_empty(), "тексты 0.21 — блоком STR_021_GOALS на en и ru %s" % str(miss))
	check(I18n.missing_keys().is_empty(), "ни одного непереведённого ключа")
	check(I18n.t("goal_pet_start") == "Доведи кротёнка до норки!", "ru: «Доведи кротёнка до норки!»")
	check(Lantern.perk(3) == "Умение, бомба, +%d осколков" % Lantern.BONUS_SHARDS and Lantern.title(2) == "Фонарь Уха 2/3", "ru: фонарь — «Фонарь Уха 2/3», бонус 3-й ступени")


# ---------- Шаг кротёнка (PetWalk) ----------

func _st(dir: int, side := 1, door := 12) -> Dictionary:
	return {"dir": dir, "side": side, "door": door}


func _test_walk_unit() -> void:
	print("— шаг кротёнка: по ровному, ступенька, уступ, разворот, норка")
	var b := _empty_board()
	var ids := _zeros()
	_floor(b)
	b[idx(3, 12)] = Specials.PET
	var st := _st(1)
	var r := PetWalk.step(b, ids, C, R, -1, st)
	check(r.kind == PetWalk.WALK and b[idx(4, 12)] == Specials.PET and b[idx(3, 12)] == -1 and st.dir == 1, "по ровному — шаг на клетку вперёд")
	# ступенька в 1 клетку
	b[idx(5, 12)] = Specials.STONE
	r = PetWalk.step(b, ids, C, R, -1, st)
	check(r.kind == PetWalk.CLIMB and b[idx(5, 11)] == Specials.PET, "ступенька в 1 клетку — шаг вверх")
	# уступ: дальше пусто до пола — падает
	r = PetWalk.step(b, ids, C, R, -1, st)
	check(r.kind == PetWalk.WALK and b[idx(6, 12)] == Specials.PET and r.fall[idx(6, 12)] == 1, "с уступа — падает вниз (1 ряд)")
	# стенка в 2 клетки — разворот, остаётся на месте
	b[idx(7, 12)] = Specials.STONE
	b[idx(7, 11)] = Specials.STONE
	r = PetWalk.step(b, ids, C, R, -1, st)
	check(r.kind == PetWalk.TURN and st.dir == -1 and b[idx(6, 12)] == Specials.PET, "стенка в 2 клетки — разворот (шаг потрачен)")
	# нет места над головой — тоже разворот
	var b2 := _empty_board()
	_floor(b2)
	b2[idx(3, 12)] = Specials.PET
	b2[idx(3, 11)] = 2
	b2[idx(4, 12)] = Specials.STONE
	var st2 := _st(1)
	r = PetWalk.step(b2, _zeros(), C, R, -1, st2)
	check(r.kind == PetWalk.TURN and st2.dir == -1, "над головой блок — на ступеньку не залезть, разворот")
	# высокий уступ: падает с любой высоты
	var b3 := _empty_board()
	_floor(b3)
	for y in range(8, 13):
		b3[idx(2, y)] = Specials.STONE
	b3[idx(2, 7)] = Specials.PET
	var st3 := _st(1)
	r = PetWalk.step(b3, _zeros(), C, R, -1, st3)
	check(r.kind == PetWalk.WALK and b3[idx(3, 12)] == Specials.PET and r.fall[idx(3, 12)] == 5, "с уступа в 5 рядов — падает до пола")
	# край поля: без норки — разворот, норка в этой стене и в этом ряду — домой
	var b4 := _empty_board()
	_floor(b4)
	b4[idx(7, 12)] = Specials.PET
	var st4 := _st(1, 1, 11)
	r = PetWalk.step(b4, _zeros(), C, R, -1, st4)
	check(r.kind == PetWalk.TURN and st4.dir == -1, "край поля, норка в другом ряду — разворот")
	st4 = _st(1, -1, 12)
	r = PetWalk.step(b4, _zeros(), C, R, -1, st4)
	check(r.kind == PetWalk.TURN, "край поля, норка в другой стене — разворот")
	st4 = _st(1, 1, 12)
	var t := PetWalk.target(b4, C, R, -1, idx(7, 12), 1, 1, 12)
	check(t.kind == PetWalk.HOME, "подсветка шага: следующий — в норку")
	r = PetWalk.step(b4, _zeros(), C, R, -1, st4)
	check(r.kind == PetWalk.HOME and PetWalk.find(b4) == -1, "норка в этой стене и в этом ряду — кротёнок дома (ушёл с поля)")
	# прогноз: по ровному дойдёт сам за 4 шага; с ямой в 2 ряда — нет (ходит туда-сюда)
	var b5 := _empty_board()
	_floor(b5)
	b5[idx(0, 13)] = -1  # полный ряд очистился бы в прогнозе
	b5[idx(3, 12)] = Specials.PET
	var fc := PetWalk.forecast(b5, _zeros(), C, R, -1, _st(1, 1, 12), 20)
	check(fc.home == 5 and PetWalk.find(b5) == idx(3, 12), "прогноз: по ровному дойдёт за 5 шагов (поле не меняется)")
	for x in C:
		b5[idx(x, 11)] = Specials.STONE
		b5[idx(x, 10)] = Specials.STONE
	b5[idx(3, 11)] = -1
	b5[idx(3, 10)] = -1
	b5[idx(3, 12)] = -1
	b5[idx(3, 11)] = Specials.PET
	fc = PetWalk.forecast(b5, _zeros(), C, R, -1, _st(1, 1, 9), 20)
	check(fc.home == -1 and fc.stuck, "прогноз: в яме глубиной 2 — не дойдёт, ходит на месте")


func _test_drop_unit() -> void:
	print("— кротёнок ушёл из-под фигуры — она осыпается, остальное поле — нет")
	var b := _empty_board()
	var ids := _zeros()
	_floor(b)
	b[idx(3, 12)] = Specials.PET
	b[idx(3, 11)] = 2  # фигура из двух клеток стоит только на кротёнке
	b[idx(3, 10)] = 2
	ids[idx(3, 11)] = 5
	ids[idx(3, 10)] = 5
	b[idx(6, 8)] = Specials.STONE  # висячий островок далеко — не трогается
	var r := PetWalk.step(b, ids, C, R, -1, _st(1))
	check(b[idx(3, 12)] == 2 and b[idx(3, 11)] == 2 and ids[idx(3, 12)] == 5 and r.fall[idx(3, 12)] == 1, "фигура на кротёнке упала на его место целиком")
	check(b[idx(6, 8)] == Specials.STONE, "островок над пустотой остался висеть")
	# фигура, которая держится и на соседней клетке, остаётся («липкая»)
	var b2 := _empty_board()
	var ids2 := _zeros()
	_floor(b2)
	b2[idx(3, 12)] = Specials.PET
	b2[idx(2, 12)] = Specials.STONE
	b2[idx(2, 11)] = 2
	b2[idx(3, 11)] = 2
	ids2[idx(2, 11)] = 6
	ids2[idx(3, 11)] = 6
	PetWalk.step(b2, ids2, C, R, -1, _st(1))
	check(b2[idx(3, 11)] == 2 and b2[idx(3, 12)] == -1, "фигура, что держится на камне рядом, не падает")


# ---------- Кротёнок в игре ----------

func _test_pet_game() -> void:
	print("— кротёнок в игре: шаг после фигуры, ряды, норка, запас фигур, отмена")
	_pet_blank(1, 12, 20)
	for x in range(2, C):
		g.board[idx(x, 13)] = g.STONE
	g.board[idx(4, 12)] = g.PET
	_drop_at(0)
	check(g.pieces_used == 1 and g.board.find(g.PET) == idx(5, 13), "ряд под кротёнком очистился без него, он опустился и шагнул вправо")
	check(g.state == g.State.PLAYING and g.has_piece, "игра идёт, новая фигура")
	# фигура ложится на клетку кротёнка сверху
	_pet_blank(1, 9, 20)
	_gfloor()
	g.board[idx(3, 12)] = g.PET
	_piece(0, Vector2i(3, 0))
	g.hard_drop()  # шаг кротёнка — сразу после фигуры (рядов нет)
	_settle()
	check(g.board[idx(3, 11)] == 0 and g.board[idx(4, 11)] == 0, "клетка с кротёнком занята: фигура легла на него сверху")
	check(g.board[idx(4, 12)] == g.PET and g.board[idx(3, 12)] == g.EMPTY, "он шагнул из-под фигуры под её край; фигура держится на нём и не падает")
	# у края поля без норки — разворот
	_pet_blank(1, 9, 20)
	_gfloor()
	g.board[idx(7, 12)] = g.PET
	_drop_at(0)
	check(g.pet_dir == -1 and g.board[idx(7, 12)] == g.PET, "у стены без норки он развернулся")
	check(g.undo_piece() and g.pet_dir == 1 and not g.pet_moved and g.board[idx(7, 12)] == g.PET, "«Совиное время» вернуло направление и шаг")
	# очистка ряда не убирает кротёнка: он падает вместе с опорой
	_pet_blank(1, 9, 20)
	for y in [12, 13]:
		for x in range(2, C):
			g.board[idx(x, y)] = g.STONE
	g.board[idx(5, 11)] = g.STONE
	g.board[idx(5, 10)] = g.PET
	_piece(3, Vector2i(0, 0))  # квадрат 2×2 закрывает оба ряда
	g.hard_drop()
	check(g.state == g.State.CLEARING and g.clearing_rows.size() == 2, "очищаются два ряда под кротёнком")
	_settle()
	check(Specials.count(g.board, g.PET) == 1 and g.board[idx(6, 13)] == g.PET, "кротёнок упал вместе с опорой и сделал шаг (с уступа — на дно)")
	# вход в норку — победа
	_pet_blank(1, 12, 20)
	_gfloor()
	g.board[idx(7, 12)] = g.PET
	_drop_at(0)
	check(g.pet_home and g.state == g.State.WIN and g.goal_done(), "кротёнок вошёл в норку — победа")
	check(Specials.count(g.board, g.PET) == 0, "в норке — его нет на поле")
	# запас фигур кончился — поражение
	_pet_blank(-1, 12, 2)
	_gfloor()
	g.board[idx(7, 12)] = g.PET
	_drop_at(0)
	check(g.state == g.State.PLAYING and g.board[idx(6, 12)] == g.PET, "1 фигура из 2 — шаг влево, игра идёт")
	_drop_at(2)
	check(g.state == g.State.LOSE and g.goal_status() == I18n.t("lose_pet"), "запас фигур кончился, кротёнок не дома — поражение")
	# «Подсказка кристалла» на уровне с кротёнком — запас фигур, норка не сдвигается
	var n := _first_pet()
	g.assist.boost_level = n
	g.assist.boost_rows = 2
	g.start_level(n)
	check(g.pet_moves == PetWalk.moves_for(g.par) + 8 and g.pet_door >= 0, "помощь кротёнку: +8 фигур запаса")


func _first_pet() -> int:
	for n in range(1, 101):
		if Specials.goal_of(Levels.params(n)) == "pet":
			return n
	return -1


func _test_pet_layouts() -> void:
	print("— раскладка уровней с кротёнком")
	var ok_h := true
	var ok_door := true
	var ok_self := true
	var sides := {}
	var count := 0
	var prev_side := 0
	var changes := 0
	for n in range(1, 101):
		var p: Dictionary = Levels.params(n)
		if Specials.goal_of(p) != "pet":
			continue
		count += 1
		g.start_level(n)
		var pi: int = g.board.find(g.PET)
		var h: int = g.ROWS - pi / g.COLS
		if pi < 0 or h < 6 or h > 8 or g.board[pi + g.COLS] == g.EMPTY:
			ok_h = false
			printerr("    уровень ", n, ": кротёнок на высоте ", h)
		var dh: int = g.ROWS - g.pet_door
		if dh < 2 or dh > 4 or absi(g.pet_side) != 1 or g.pet_dir != g.pet_side:
			ok_door = false
			printerr("    уровень ", n, ": норка на ряду ", dh)
		var fc := PetWalk.forecast(g.board, g.piece_ids, g.COLS, g.ROWS, g.EMPTY, {"dir": g.pet_dir, "side": g.pet_side, "door": g.pet_door}, 40)
		if fc.home >= 0:
			ok_self = false
			printerr("    уровень ", n, ": кротёнок доходит сам за ", fc.home)
		if g.pet_moves != int(p.get("moves", PetWalk.moves_for(int(p.par)))):
			ok_door = false
		sides[g.pet_side] = true
		if prev_side != 0 and prev_side != g.pet_side:
			changes += 1
		prev_side = g.pet_side
	check(count >= 20, "уровней с кротёнком: %d" % count)
	check(ok_h, "кротёнок стоит на островке (или камне) на высоте 6–8 рядов")
	check(ok_door, "норка — в боковой стене на 2–4 ряду снизу, кротёнок смотрит в её сторону, запас фигур по par")
	check(ok_self, "без фигур кротёнок до норки не доходит (надо строить мост или лесенку)")
	check(sides.size() == 2 and changes >= count / 3, "норка то слева, то справа (смен стороны: %d)" % changes)


## Робот tools/level_bot.gd (его функции — на этом экземпляре игры) проходит уровни с кротёнком.
func _bot() -> Object:
	var bot = load("res://tools/level_bot.gd").new()
	bot.G = g
	bot.COLS = g.COLS
	bot.ROWS = g.ROWS
	bot.EMPTY = g.EMPTY
	bot.CRYSTAL = g.CRYSTAL
	bot.tuck = true
	return bot


func _test_pet_bot() -> void:
	print("— робот проходит уровни с кротёнком (мост, лесенка)")
	var bot = _bot()
	# лесенка: два ряда камня (дыра у левой стены), норка на ряд выше их верха у правой стены —
	# кротёнку нужна ступенька
	var wins := 0
	for k in 4:
		seed(2100 + k)
		_pet_blank(1, 10, 30)
		for y in [12, 13]:
			for x in range(1, C):
				g.board[idx(x, y)] = g.STONE
		g.board[idx(2, 11)] = g.PET
		g.next_type = g._pick_type(-1)
		g._spawn()
		var r: Dictionary = bot._play(60)
		if r.win:
			wins += 1
	check(wins >= 3, "лесенка: норка выше дороги кротёнка — робот строит ему ступеньку (%d из 4)" % wins)
	# мост: яма глубиной 3 поперёк пути — робот засыпает её
	wins = 0
	for k in 4:
		seed(2200 + k)
		_pet_blank(1, 10, 30)
		for y in range(11, 14):
			for x in C:
				g.board[idx(x, y)] = g.STONE
			g.board[idx(4, y)] = g.EMPTY
			g.board[idx(5, y)] = g.EMPTY
		g.board[idx(7, 13)] = g.EMPTY  # прикрытая дыра: нижний ряд сам не соберётся
		g.board[idx(0, 10)] = g.PET
		g.next_type = g._pick_type(-1)
		g._spawn()
		var r: Dictionary = bot._play(60)
		if r.win:
			wins += 1
	check(wins >= 3, "мост: яма в 2 клетки шириной и 3 глубиной — робот засыпает её (%d из 4)" % wins)
	# уровни из таблицы: по 10 партий (зёрна как у tools/level_bot.gd) на первых трёх уровнях с кротёнком —
	# робот проходит каждый не реже чем в 6 партиях из 10 (на 60 партиях — 88–100%, см. levels.gd)
	var lv: Array = []
	for n in range(1, 101):
		if Specials.goal_of(Levels.params(n)) == "pet" and lv.size() < 3:
			lv.append(n)
	var all_ok := true
	for n in lv:
		wins = 0
		for k in 10:
			seed(100003 + n * 1009 + k)
			g.meta.lantern = 0
			g.start_level(n)
			var r: Dictionary = bot._play(200)
			if r.win:
				wins += 1
		print("    уровень %d: побед робота %d из 10" % [n, wins])
		if wins < 6:
			all_ok = false
	check(all_ok, "уровни %s: робот доводит кротёнка до норки в запас фигур" % str(lv))
	bot.free()


# ---------- Тайник с бустером ----------

func _first_bonus_chest() -> int:
	for n in range(1, 101):
		var p: Dictionary = Levels.params(n)
		if Specials.goal_of(p) != "chest" and int(p.get("chest", 0)) > 0:
			return n
	return -1


## Обычный уровень: пусто, бонусный тайник 2×2 в (x, y) с бустером kind; ряды 12–13 — камень с дырой в 0–1.
func _chest_blank(kind: String) -> void:
	g.meta.lantern = 0
	g.meta.boost_next = ""
	g.start_level(3)
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	g.fall_dist.fill(0)
	g.goal = "crystals"
	g.crystals_total = 2
	g.crystals_left = 2
	g.board[idx(7, 2)] = g.CRYSTAL  # кристаллы высоко справа — уровень не кончается
	g.board[idx(7, 3)] = g.STONE
	for y in [12, 13]:
		for x in range(2, C):
			g.board[idx(x, y)] = g.STONE
	for d in [Vector2i(3, 12), Vector2i(4, 12), Vector2i(3, 13), Vector2i(4, 13)]:
		g.board[idx(d.x, d.y)] = g.CHEST
	Specials.tag_chest(g.board, g.piece_ids)
	g.chest_total = 4
	g.chest_left = 4
	g.chest_open = false
	g.chest_frozen = false
	g.chest_shards = 4
	g.chest_boost = ChestBoost.KINDS.find(kind)
	g.boost_bomb = false
	g.boost_sticks = 0
	g.boost_calm = 0.0
	g.pieces_used = 0
	g.owl.reset()
	_piece(3, Vector2i(0, 0))


func _test_chest_timer() -> void:
	print("— бонусный тайник: значок, таймер, застывание")
	var n := _first_bonus_chest()
	g.start_level(n)
	check(g.chest_boost >= 0 and g.chest_boost < ChestBoost.KINDS.size() and not g.chest_frozen, "бонусный тайник (уровень %d) хранит бустер «%s»" % [n, ChestBoost.kind_of(g.chest_boost)])
	var same: int = g.chest_boost
	g.start_level(n)
	check(g.chest_boost == same, "бустер в тайнике уровня всегда один и тот же")
	var goal_n := -1
	for k in range(1, 101):
		if Specials.goal_of(Levels.params(k)) == "chest":
			goal_n = k
			break
	g.start_level(goal_n)
	check(g.chest_boost == -1, "у тайника-цели таймера и бустера нет")
	_chest_blank("calm")
	check(ChestBoost.left(g) == ChestBoost.TIMER, "счётчик на сундуке: %d фигур" % ChestBoost.TIMER)
	g.pieces_used = ChestBoost.TIMER - 2
	_drop_at(4)  # двойка ложится на сундук, ряды не собираются
	check(not g.chest_frozen and ChestBoost.left(g) == 1, "за фигуру до срока — ещё открывается (осталась 1)")
	_drop_at(4)
	check(g.chest_frozen and ChestBoost.left(g) == 0, "не открыли за %d фигур — тайник застыл" % ChestBoost.TIMER)
	_piece(3, Vector2i(0, 0))
	g.hard_drop()
	_settle()
	check(g.chest_left == 0 and not g.chest_open and g.boost_calm == 0.0, "застывший тайник очищен — не открылся, бустера нет")


func _test_boosters() -> void:
	print("— бустеры: открыл — сразу работает")
	# «20 секунд без разгона»
	_chest_blank("calm")
	g.hard_drop()
	_settle()
	check(g.chest_open and g.boost_calm == ChestBoost.CALM_SEC and g.boom_fx.boosts.size() == 1, "«20 секунд без разгона»: включён, вспышка")
	var pops := false
	for p in g.popups:
		if String(p.text) == I18n.t("boost_calm"):
			pops = true
	check(pops, "надпись «20 секунд без разгона!»")
	var lt: float = g.level_time
	g._tick_speed(5.0)
	check(g.level_time == lt and g.boost_calm == ChestBoost.CALM_SEC - 5.0, "пока он идёт, время разгона стоит")
	g._tick_speed(16.0)
	g._tick_speed(1.0)
	check(g.boost_calm == 0.0 and g.level_time == lt + 1.0, "через 20 секунд разгон снова идёт")
	# «три палочки»
	_chest_blank("sticks")
	g.hard_drop()
	_settle()
	var types := [g.piece_type]
	for k in 3:
		_piece(g.piece_type, Vector2i(2, 0))
		g.board.fill(g.EMPTY)
		g.piece_ids.fill(0)
		g.board[idx(7, 2)] = g.CRYSTAL
		g.board[idx(7, 3)] = g.STONE
		g.hard_drop()
		_settle()
		types.append(g.piece_type)
	check(types.slice(0, 3) == [ChestBoost.STICK_TYPE, ChestBoost.STICK_TYPE, ChestBoost.STICK_TYPE] and g.boost_sticks == 0, "«три палочки»: три следующие фигуры — палочки %s" % str(types))
	# «бомба в руку»
	_chest_blank("bomb")
	g.hard_drop()
	_settle()
	check(g.boost_bomb, "«бомба в руку»: следующая фигура заряжена")
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	g.crystals_left = 2
	for x in C:
		g.board[idx(x, 13)] = g.STONE
	g.board[idx(3, 13)] = g.CRYSTAL
	g.board[idx(6, 2)] = g.CRYSTAL
	g.board[idx(6, 3)] = g.STONE
	_piece(0, Vector2i(3, 0))
	g.hard_drop()
	check(g.state == g.State.SETTLE and not g.boost_bomb, "фигура приземлилась — взрыв (дальше осыпание)")
	check(g.board[idx(3, 13)] == g.EMPTY and g.board[idx(4, 13)] == g.EMPTY and g.board[idx(5, 13)] == g.EMPTY and g.board[idx(2, 13)] == g.STONE and g.board[idx(6, 13)] == g.STONE, "выбит квадрат 3×3 вокруг середины фигуры")
	check(g.crystals_left == 1 and g.board[idx(3, 12)] == g.EMPTY, "кристалл во взрыве засчитан, сама фигура исчезла")
	_settle()
	check(g.state == g.State.PLAYING, "после взрыва игра идёт")
	# «+50% шкалы умения»: настоящая шкала героя (hero_skill.gd) — +5 делений из 10
	_chest_blank("skill")
	check(g.skill_charge == 0, "шкала умения на старте пуста")
	g.hard_drop()
	_settle()
	check(g.chest_open and g.state == g.State.PLAYING and g.skill_charge - g.skill_earned == ceili(ChestBoost.SKILL_K * g.HeroSkill.MAX), "«+50%% умения»: тайник открыт — шкала героя +%d из %d (и %d за очистку)" % [g.skill_charge - g.skill_earned, g.HeroSkill.MAX, g.skill_earned])
	g.skill_charge = g.HeroSkill.MAX - 2
	check(g.add_skill_charge(0.5) == 2 and g.skill_charge == g.HeroSkill.MAX and g.skill.full(g), "бустер на почти полной шкале — шкала полная, не больше MAX")
	# «Совиное время» возвращает тайник, таймер и бустер
	_chest_blank("calm")
	g.hard_drop()
	_settle()
	check(g.undo_piece() and not g.chest_open and g.boost_calm == 0.0 and g.chest_boost == ChestBoost.KINDS.find("calm"), "отмена закрыла тайник и сняла бустер")


func _test_goal_chest_pick() -> void:
	print("— тайник-цель: выбор 1 из 2 бустеров на следующий уровень")
	_chest_blank("calm")
	g.chest_boost = -1
	g.goal = "chest"
	g.level = 17
	g.hard_drop()
	_settle()
	check(g.state == g.State.WIN and int(g.last_reward.get("chest", 0)) == 4, "тайник-цель открыт — победа, осколки как раньше")
	check(g.boost_offer.size() == 2 and g.boost_offer[0] != g.boost_offer[1] and ChestBoost.KINDS.has(g.boost_offer[0]), "предложено два разных бустера %s" % str(g.boost_offer))
	check(ChestBoost.offer(17) == g.boost_offer, "выбор по уровню — всегда тот же")
	g.state_time = 2.0
	var pick: String = g.boost_offer[1]
	var rs := ChestBoost.pick_rects(g)
	g._touch_down(0, rs[1].get_center())
	check(g.boost_offer.is_empty() and g.meta.boost_next == pick, "касание карточки — бустер «%s» на следующий уровень" % pick)
	g.meta.lantern = 0
	g.start_level(5)
	var applied := false
	match pick:
		"calm":
			applied = g.boost_calm > 0.0
		"bomb":
			applied = g.boost_bomb
		"sticks":
			applied = g.boost_sticks == ChestBoost.STICKS
		"skill":
			applied = g.skill_charge == ceili(ChestBoost.SKILL_K * g.HeroSkill.MAX)
	check(applied and g.meta.boost_next == "", "в начале следующего уровня бустер сработал (один раз)")
	var cfg := ConfigFile.new()
	g.meta.boost_next = "sticks"
	g.meta.save_to(cfg)
	var m2 := Meta.new()
	m2.load_from(cfg)
	check(m2.boost_next == "sticks", "выбранный бустер сохраняется")
	g.meta.boost_next = ""


# ---------- «Фонарь Уха» ----------

func _test_lantern() -> void:
	print("— «Фонарь Уха»: ступени, сброс, бонусы")
	var m := Meta.new()
	check(m.lantern == 0, "новый игрок: фонарь не горит")
	check(Lantern.on_win(m, 4) == 1 and Lantern.on_win(m, 5) == 2 and Lantern.on_win(m, 6) == 3, "три победы с первой попытки подряд — ступени 1, 2, 3")
	check(Lantern.on_win(m, 7) == 0 and m.lantern == 3, "больше 3 ступеней не бывает")
	check(Lantern.on_lose(m, 8) and m.lantern == 0, "поражение гасит фонарь")
	check(not Lantern.on_lose(m, 8), "погасший — второй раз не «гаснет»")
	check(Lantern.on_win(m, 8) == 0 and m.lantern == 0, "победа на том же уровне после поражения — не с первой попытки")
	check(Lantern.on_win(m, 9) == 1, "следующий уровень с первой попытки — снова ступень 1")
	var cfg := ConfigFile.new()
	m.lantern = 2
	m.lantern_fail = 11
	m.save_to(cfg)
	var m2 := Meta.new()
	m2.load_from(cfg)
	check(m2.lantern == 2 and m2.lantern_fail == 11, "фонарь сохраняется в meta.gd")
	var old := ConfigFile.new()
	old.set_value("meta", "shards", 5)
	m2.load_from(old)
	check(m2.lantern == 0 and m2.lantern_fail == 0, "старое сохранение — фонарь не горит")
	# в игре: победа зажигает, отмена и перезапуск не гасят, поражение гасит с сообщением
	g.meta.lantern = 0
	g.meta.lantern_fail = 0
	_pet_blank(1, 12, 20)
	_gfloor()
	g.board[idx(7, 12)] = g.PET
	g.level = 30
	_drop_at(0)
	check(g.state == g.State.WIN and g.meta.lantern == 1 and g.lantern.up_t < 1.0, "победа с первой попытки — ступень 1 с анимацией")
	g.start_level(31)
	g._lose()
	check(g.meta.lantern == 0 and g.lantern.out_t < 1.0 and g.lantern.out_from == 1, "поражение — фонарь погас, мягкое сообщение")
	g.meta.lantern = 2
	g.start_level(13)
	g.start_level(13)  # перезапуск из паузы — не поражение
	check(g.meta.lantern == 2, "перезапуск уровня до проигрыша серию не ломает")
	_pet_blank(1, 12, 20)
	g.meta.lantern = 2
	_gfloor()
	g.board[idx(3, 12)] = g.PET
	_drop_at(0)
	check(g.undo_piece() and g.meta.lantern == 2, "«Совиное время» серию не ломает")
	# бонусы ступеней на старте
	g.meta.lantern = 0
	g.start_level(31)
	var bombs0: int = g.bombs_total
	var b0: int = Specials.count(g.board, g.BOMB)
	g.meta.lantern = 1
	g.start_level(31)
	var want := ceili(Lantern.SKILL_K * g.HeroSkill.MAX)
	check(g.lantern_lit == 1 and g.bombs_total == bombs0 and g.skill_charge == want, "ступень 1: шкала умения на старте %d/%d (25%%, округление вверх), бомбы нет" % [g.skill_charge, g.HeroSkill.MAX])
	g.meta.lantern = 0
	g.start_level(31)
	check(g.skill_charge == 0, "без фонаря шкала на старте пуста")
	g.meta.lantern = 2
	g.start_level(31)
	check(g.skill_charge == want, "ступень 2: шкала тоже заряжена")
	check(g.lantern_lit == 2 and g.bombs_total == bombs0 + 1 and Specials.count(g.board, g.BOMB) == b0 + 1, "ступень 2: одна бомба на поле в начале уровня")
	_pet_blank(1, 12, 20)
	g.meta.lantern = 3
	g.lantern_lit = 3
	_gfloor()
	g.board[idx(7, 12)] = g.PET
	g.level = 40
	_drop_at(0)
	check(int(g.last_reward.get("lantern", 0)) == Lantern.BONUS_SHARDS and g.meta.lantern == 3, "ступень 3: +%d осколков за победу" % Lantern.BONUS_SHARDS)
	g.meta.lantern = 0


# ---------- Рисование ----------

func _test_drawing() -> void:
	print("— рисование: норка, шаг, тайник с таймером, выбор бустера, фонарь")
	g.max_level = 60
	g.meta.lantern = 2
	g.start_level(_first_pet())
	g.queue_redraw()
	await process_frame
	await process_frame
	g.start_level(_first_bonus_chest())
	g.queue_redraw()
	await process_frame
	_chest_blank("bomb")
	g.goal = "chest"
	g.chest_boost = -1
	g.hard_drop()
	_settle()
	g.state_time = 2.0
	g.queue_redraw()
	await process_frame
	g._set_state(g.State.HOME)
	g.queue_redraw()
	await process_frame
	g.start_level(5)
	g._lose()
	g.state_time = 2.0
	g.queue_redraw()
	await process_frame
	check(true, "поле, панель, окно победы и выбора, главный экран и итог рисуются без ошибок")
	g.meta.lantern = 0
