extends SceneTree
## Тесты 0.23: «Растущий камень» на обычных уровнях (scripts/rise.gd, рисунок — scripts/rise_ui.gd):
##   подъём ровно раз в N фигур (поле "rise"); общий подъём push_up сдвигает вверх каждую клетку (все виды особых
##   клеток, номера фигур, норку кротёнка, клетки «Инея»), ничего не стирает; верхний ряд занят — поражение (обычное,
##   с «почти получилось»), поле не тронуто; ряды с кристаллом прибавляют его к цели (счётчик и поле сходятся),
##   с другой целью ряды — простой камень; полоска-предупреждение и отсчёт — за 1–2 фигуры; плашка в начале уровня и
##   строка на экране перед уровнем (RU/EN, влезают); «Совиное время» откатывает подъём; подъёма нет в забеге, бою со
##   стражем и уровне дня; расстановка: ~каждый 5-й уровень с 15-го, не в первом зале, не на стражах, не подряд,
##   только цель «кристаллы»; шапка забега — «Бесконечные глубины».
## Запуск: godot --headless --path block_game -s tests/test_v023_rise.gd

const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Access := preload("res://scripts/access.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const Guardian := preload("res://scripts/guardian.gd")
const Endless := preload("res://scripts/endless.gd")
const Levels := preload("res://scripts/levels.gd")
const Specials := preload("res://scripts/specials.gd")
const Rise := preload("res://scripts/rise.gd")
const RiseUI := preload("res://scripts/rise_ui.gd")
const SAVE := "user://save.cfg"

var failed := 0
var frame := 0
var g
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


func _finish() -> void:
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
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
	g.max_level = 200
	g.stars = {}
	g.mode = ""
	g.boost_ui.prelevel.open = false


func _run() -> void:
	I18n.set_lang("ru")
	_fresh()
	g._layout()
	_test_placement()
	_test_start()
	_test_timing()
	_test_shift_all()
	_test_overflow()
	_test_gem_rows()
	_test_warning()
	_test_texts()
	_test_undo()
	_test_off_modes()
	_test_endless_header()
	_test_play()
	_finish()


func rise_levels() -> Array:
	var out: Array = []
	for n in range(1, Levels.count() + 1):
		if int(Levels.params(n).get("rise", 0)) > 0:
			out.append(n)
	return out


# ---------- Расстановка ----------

func _test_placement() -> void:
	print("— где стоит «Растущий камень»")
	var lv := rise_levels()
	var eligible := Levels.count() - Rise.FROM_LEVEL + 1
	var share := float(lv.size()) / eligible
	print("    уровни: ", lv)
	check(share >= 0.16 and share <= 0.24, "примерно каждый 5-й уровень с %d-го (%d из %d, %.0f%%)" % [Rise.FROM_LEVEL, lv.size(), eligible, 100.0 * share])
	var ch1 := lv.filter(func(n): return n <= 100).size()
	var ch2 := lv.filter(func(n): return n > 100 and n <= 200).size()
	check(ch1 >= 12 and ch2 >= 12, "и в Главе 1 (%d), и в Главе 2 (%d)" % [ch1, ch2])
	var early := 0
	var guard := 0
	var row := 0
	var bad_goal := 0
	var rest := 0
	var bad_n := 0
	for n in lv:
		var p: Dictionary = Levels.params(n)
		if n < Rise.FROM_LEVEL or n <= 10:
			early += 1
		if Guardian.is_level(n) or n % 10 == 0:
			guard += 1
		if lv.has(n + 1):
			row += 1
		if Specials.goal_of(p) != Specials.GOAL_CRYSTALS:
			bad_goal += 1
		if p.get("rest", false):
			rest += 1
		if int(p.rise) < Rise.MIN_EVERY or int(p.rise) > 12:
			bad_n += 1
	check(early == 0, "не раньше %d-го уровня, не в первом зале" % Rise.FROM_LEVEL)
	check(guard == 0, "не на уровнях стража (10, 20, …)")
	check(row == 0, "не два уровня подряд")
	check(bad_goal == 0, "только цель «кристаллы» (кротёнок, тайник, светлячки — без подъёма)")
	check(rest == 0, "не на «отдыхе»")
	check(bad_n == 0, "N от %d до 12 фигур" % Rise.MIN_EVERY)
	var ramp_ok := true
	for n in lv:
		if absf(float(Levels.params(n).ramp) - (Levels.ramp_sec(n) + Levels.RAMP_RISE)) > 0.001:
			ramp_ok = false
	var r16: float = Levels.params(16).ramp
	check(ramp_ok and absf(r16 - Levels.ramp_sec(16)) < 0.001, "разгон на уровнях с подъёмом на %.0f с медленнее (на других — как был)" % Levels.RAMP_RISE)


# ---------- Начало уровня ----------

func _test_start() -> void:
	print("— начало уровня")
	var lv := rise_levels()
	_fresh()
	g.start_level(int(lv[0]))
	var n0 := int(Levels.params(int(lv[0])).rise)
	check(Rise.on(g) and g.rise_every == n0 and g.rise_left == n0 and g.rise_n == 0, "уровень %d: подъём раз в %d фигур, отсчёт с начала" % [lv[0], n0])
	_fresh()
	g.start_level(int(lv[0]) + 1)
	check(not Rise.on(g) and g.rise_every == 0, "соседний уровень — без подъёма")
	_fresh()
	g.level_override = {"rise": 1}
	g.start_level(24)
	check(g.rise_every == Rise.MIN_EVERY, "N меньше %d не бывает" % Rise.MIN_EVERY)


# ---------- Ровно раз в N фигур ----------

func _test_timing() -> void:
	print("— подъём ровно раз в N фигур")
	for n in [3, 5, 7]:
		_fresh()
		g.level_override = {"rise": n}
		g.start_level(24)
		g.board.fill(g.EMPTY)
		var when: Array = []
		for k in range(1, 3 * n + 1):
			g.state = g.State.PLAYING
			var r0: int = g.rise_n
			var lost := Rise.after_piece(g)
			if lost:
				break
			if g.rise_n > r0:
				when.append(k)
		check(when == [n, 2 * n, 3 * n], "N = %d: ряды поднялись после фигур %s" % [n, str(when)])


# ---------- Сдвиг всех видов клеток ----------

func _test_shift_all() -> void:
	print("— подъём сдвигает вверх каждую клетку и всё, что к ним привязано")
	_fresh()
	g.level_override = {"rise": 4}
	g.start_level(24)
	var kinds: Array = [g.STONE, g.CRYSTAL, g.BOMB, g.PET, g.CHEST, g.CHEST] + Obstacles.ALL + [0, 1, 2, 3, 4, 5, 6]
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)
	var cols: int = g.COLS
	for i in kinds.size():
		var y := 6 + i / cols
		var x := i % cols
		g.board[y * cols + x] = kinds[i]
		g.piece_ids[y * cols + x] = 0 if kinds[i] >= 7 and kinds[i] != g.CHEST else 100 + i
	g.board[(g.ROWS - 1) * cols] = g.CRYSTAL
	var before: Array = Array(g.board).duplicate()
	var ids0: Array = Array(g.piece_ids).duplicate()
	g.pet_door = 5
	g.guard = {"kind": "frost", "tgt": [3, cols + 2, 5 * cols + 1]}
	g.hint_key = 77
	g.rise_every = 4
	g.mode = ""
	g.goal = Specials.GOAL_PET  # ряд без кристалла
	var lost := Rise.rise(g)
	var shift_ok := true
	for i in range(0, (g.ROWS - 1) * cols):
		if g.board[i] != before[i + cols] or g.piece_ids[i] != ids0[i + cols]:
			shift_ok = false
	check(not lost and shift_ok, "каждая клетка (камень, кристалл, бомба, кротёнок, тайник, цепи, лёд, лоза, светлячок, фигуры) и номера фигур — на ряд выше")
	var seen := {}
	for v in kinds:
		seen[v] = false
	for v in g.board:
		if seen.has(v):
			seen[v] = true
	check(not seen.values().has(false), "ни один вид клеток не пропал")
	var bottom: Array = Array(g.board).slice((g.ROWS - 1) * cols)
	var holes := bottom.count(g.EMPTY)
	check(holes >= 1 and holes <= 2 and bottom.count(g.STONE) == cols - holes, "снизу — ряд камня с %d дырами" % holes)
	check(Array(g.piece_ids).slice((g.ROWS - 1) * cols).count(0) == cols, "в новом ряду номера фигур — 0 (клетки падают поодиночке)")
	check(g.pet_door == 4, "норка кротёнка поднялась вместе с землёй")
	check(g.guard.tgt == [2, 4 * cols + 1], "клетки «Инея» сдвинуты, ушедшая за верх — убрана")
	check(g.hint_key == -1 and g.lift > 0.0, "«Совиная подсказка» пересчитается; анимация подъёма")
	g.guard = {}
	g.goal = "crystals"


# ---------- Переполнение ----------

func _test_overflow() -> void:
	print("— верхний ряд занят — уровень проигран, поле не тронуто")
	_fresh()
	g.level_override = {"rise": 3}
	g.start_level(24)
	g.board[2] = g.STONE
	var before: Array = Array(g.board).duplicate()
	g.state = g.State.PLAYING
	g.rise_left = 1
	var lost := Rise.after_piece(g)
	check(lost and g.state == g.State.LOSE, "подъём при занятом верхнем ряде — поражение")
	check(Array(g.board) == before, "поле не обрезано (ни один кристалл не потерян)")
	check(not g.near.shown.is_empty(), "обычное окно поражения с «почти получилось»")
	# Через игру: после фигуры (game.gd _after_chain)
	_fresh()
	g.level_override = {"rise": 3}
	g.start_level(24)
	g.board[g.COLS - 1] = g.STONE
	g.rise_left = 1
	g.has_piece = false
	g.obst_ticked = false
	g.state = g.State.PLAYING
	g._after_chain()
	check(g.state == g.State.LOSE, "game.gd _after_chain: подъём переполнил поле — поражение")


# ---------- Кристаллы в поднявшихся рядах ----------

func _test_gem_rows() -> void:
	print("— ряды с кристаллом: прибавляются к цели, счётчик = поле")
	_fresh()
	g.level_override = {"rise": 3}
	g.start_level(24)
	g.board.fill(g.EMPTY)
	g.crystals_left = 0
	var t0: int = g.crystals_total
	var came := 0
	var bad := 0
	var flagged: Array = []
	for k in 10:
		g.state = g.State.PLAYING
		var c0: int = g.crystals_left
		var row := Rise.next_row(g)
		if Rise.rise(g):
			bad += 1
		var add := Obstacles.gems(row)
		came += add
		if add > 0:
			flagged.append(k)
		if g.crystals_left != c0 + add or Obstacles.gems(g.board) != g.crystals_left:
			bad += 1
		for i in 5:  # поле не переполняется: убираем верх
			for x in g.COLS:
				g.board[i * g.COLS + x] = g.EMPTY
	check(bad == 0, "после каждого подъёма кристаллов на поле = счётчику (сбоев %d)" % bad)
	check(flagged == [1, 3, 6, 8], "кристалл — во 2-м, 4-м, 7-м, 9-м ряду (через 2 и 3): %s" % str(flagged))
	check(g.crystals_total == t0 + came and came == 4, "цель выросла на пришедшие кристаллы (%d → %d)" % [t0, g.crystals_total])
	check(g.rise_fx.in_flight() > 0, "огонёк летит к счётчику (счётчик прибавит по прилёту)")
	var k := 0
	while g.rise_fx.in_flight() > 0 and k < 100:
		g.rise_fx.update(0.05)
		k += 1
	check(g.rise_fx.in_flight() == 0 and g.rise_fx.ring < RiseUI.RING_TIME, "долетел — у счётчика кольцо и «+1»")
	# другая цель — простой камень
	_fresh()
	g.level_override = {"rise": 3}
	g.start_level(19)  # кротёнок
	var gems_any := 0
	for q in 10:
		g.rise_n = q
		gems_any += Obstacles.gems(Rise.next_row(g))
	check(g.goal == Specials.GOAL_PET and gems_any == 0, "уровень с кротёнком — ряды без кристаллов")
	# ряд детерминирован
	check(Rise.make_row(5, 3, 8, true) == Rise.make_row(5, 3, 8, true), "ряд зависит только от зерна уровня и номера")


# ---------- Предупреждение ----------

func _test_warning() -> void:
	print("— полоска-предупреждение и отсчёт")
	_fresh()
	g.level_override = {"rise": 5}
	g.start_level(24)
	g.state = g.State.PLAYING
	var seen: Array = []
	for left in [5, 4, 3, 2, 1]:
		g.rise_left = left
		seen.append(RiseUI.warning(g))
	check(seen == [false, false, false, true, true], "видна, когда до подъёма 1–2 фигуры: %s" % str(seen))
	g.state = g.State.CLEARING
	check(not RiseUI.warning(g), "во время каскада — нет")
	g.state = g.State.PLAYING
	g.pieces_used = 0
	check(RiseUI.tip_on(g), "плашка «Камень растёт снизу!» на первых фигурах")
	g.pieces_used = 2
	check(not RiseUI.tip_on(g), "после 2 фигур плашки нет")
	_fresh()
	g.start_level(25)
	g.rise_left = 1
	check(not RiseUI.warning(g) and not RiseUI.tip_on(g), "уровень без подъёма — ни полоски, ни плашки")
	# рисование не падает (полоска, отсчёт, плашка, огонёк, кольцо у счётчика)
	_fresh()
	g.level_override = {"rise": 3}
	g.start_level(24)
	g.rise_left = 1
	g.rise_fx.on_gem(g, 3, 1)
	g.rise_fx.ring = 0.2
	g.queue_redraw()


# ---------- Тексты ----------

func _test_texts() -> void:
	print("— тексты: экран перед уровнем, плашка, «+1», шапка забега (RU/EN, влезают)")
	var pl = g.boost_ui.prelevel
	var lv := rise_levels()
	var font: Font = g.font
	for l in ["ru", "en"]:
		I18n.set_lang(l)
		check(pl.rise_text(Levels.params(int(lv[0]))) == I18n.t("pre_rise") and pl.rise_text(Levels.params(int(lv[0]) + 1)) == "", "%s: строка на экране перед уровнем — только на уровне с подъёмом" % l)
		var want := "Камень растёт снизу!" if l == "ru" else "The stone rises from below!"
		check(I18n.t("pre_rise") == want and I18n.t("rise_tip") == want, "%s: «%s»" % [l, want])
		var w1 := font.get_string_size(I18n.t("pre_rise"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		check(w1 <= 330.0, "%s: строка перед уровнем влезает справа от «Цель» (%.0f из 330 px при 20)" % [l, w1])
		var w2 := font.get_string_size(I18n.t("rise_tip"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		check(w2 <= g.COLS * g.CELL - 20 - 84, "%s: плашка над полем влезает (%.0f px при 24)" % [l, w2])
		var w3 := font.get_string_size(I18n.t("rise_gem"), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		check(w3 <= g.COLS * g.CELL, "%s: «%s» влезает в ширину поля" % [l, I18n.t("rise_gem")])
		var w4 := font.get_string_size(I18n.t("end_header"), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		check(w4 <= g.owl.rect.position.x - 14.0 - 82.0, "%s: шапка «%s» влезает до кнопки отмены (%.0f px при 34)" % [l, I18n.t("end_header"), w4])
	I18n.set_lang("ru")


# ---------- «Совиное время» ----------

func _test_undo() -> void:
	print("— «Совиное время» откатывает подъём и кристалл")
	_fresh()
	g.level_override = {"rise": 3}
	g.start_level(24)
	g.rise_n = 1  # следующий ряд — с кристаллом
	g.rise_left = 1
	g.board.fill(g.EMPTY)
	var t0: int = g.crystals_total
	var l0: int = g.crystals_left
	g.state = g.State.PLAYING
	g._spawn()
	var b0: Array = Array(g.board).duplicate()
	g.hard_drop()
	for i in 100:
		if g.state not in [g.State.CLEARING, g.State.SETTLE]:
			break
		g.step(0.1)
	check(g.rise_n == 2 and g.crystals_total == t0 + 1, "фигура — ряд с кристаллом поднялся, цель +1")
	var undone: bool = g.undo_piece()
	check(undone and g.rise_n == 1 and g.rise_left == 1 and g.crystals_total == t0 and g.crystals_left == l0 and Array(g.board) == b0, "отмена: поле, отсчёт и цель — как до фигуры")


# ---------- Где подъёма нет ----------

func _test_off_modes() -> void:
	print("— подъёма нет в забеге, бою со стражем и уровне дня")
	var lv := rise_levels()
	_fresh()
	g.level_override = {"guardian": "crab"}
	g.start_level(int(lv[0]))
	check(g.goal == Guardian.GOAL and not Rise.on(g), "бой со стражем на уровне с подъёмом — подъём выключен (у стража свой «Толчок»)")
	_fresh()
	g.start_level(int(lv[0]))
	g.start_endless()
	check(not Rise.on(g) and g.rise_every == 0, "забег после уровня с подъёмом — подъём уровня не переходит")
	var before: Array = Array(g.board).duplicate()
	g.state = g.State.PLAYING
	check(not Rise.after_piece(g) and Array(g.board) == before, "Rise.after_piece в забеге ничего не делает")
	_fresh()
	g.daily.ref = 40
	g.start_level(40, g.daily.make_level(20500, 40))
	check(not Rise.on(g), "уровень дня — без подъёма")
	_fresh()
	g.start_level(int(lv[0]))
	g.mode = Endless.MODE  # даже если mode испорчен — подъём уровня не включается
	check(not Rise.on(g), "подъём уровня — только в обычном уровне (mode \"\")")
	g.mode = ""


# ---------- Шапка забега ----------

func _test_endless_header() -> void:
	print("— шапка «Бесконечных глубин»")
	I18n.set_lang("en")
	var en := I18n.t("end_header")
	var en_t := I18n.t("end_title")
	I18n.set_lang("ru")
	check(I18n.t("end_header") == "Бесконечные глубины" and en == "Endless Depths", "отдельный ключ end_header (RU/EN)")
	check(I18n.t("end_header") == I18n.t("end_title") and en == en_t, "совпадает с названием режима на кнопке")
	var src := FileAccess.get_file_as_string("res://scripts/game.gd")
	check(src.contains("EndlessUI.draw_header(self)"), "game.gd _draw_header рисует название режима в забеге")


# ---------- Целые партии ----------

func _test_play() -> void:
	print("— партии уровней с подъёмом (случайные ходы): кристаллы на поле = счётчику, подъёмы были")
	var lv := rise_levels()
	var bad := 0
	var rises := 0
	var loses_top := 0
	for i in lv.size():
		var r := RandomNumberGenerator.new()
		r.seed = 4400 + i
		_fresh()
		g.start_level(int(lv[i]))
		for p in 40:
			if g.state != g.State.PLAYING or not g.has_piece:
				break
			for k in r.randi_range(0, 3):
				g.rotate_piece()
			var dx := r.randi_range(-4, 4)
			for k in absi(dx):
				g.move(signi(dx))
			g.hard_drop()
			for k in 300:
				if g.state not in [g.State.CLEARING, g.State.SETTLE]:
					break
				g.step(0.1)
			if Obstacles.gems(g.board) != g.crystals_left:
				bad += 1
		rises += int(g.rise_n)
		if g.state == g.State.LOSE:
			loses_top += 1
	check(rises >= 10, "ряды поднимались (%d раз)" % rises)
	check(bad == 0, "кристалл не пропадает и не появляется без счётчика (сбоев %d)" % bad)
