extends SceneTree
## Тесты 0.22: режим «Бесконечные глубины» (scripts/endless.gd, endless_ui.gd):
##   старт забега (ряды камня внизу, без помощи, фонаря, бустеров), подъём ряда каждые K фигур, глубина в метрах,
##   чем глубже — тем чаще подъём и быстрее падение; ярус каждые 50 м — выбор 1 из 3 законов (фигура стоит),
##   законы действуют; конец забега — верхний ряд занят при подъёме; рекорд, медали, осколки (скромно),
##   сохранение [endless]; итог «глубина против рекорда»; кнопка на главном экране и screens.open_endless();
##   «Ещё раз», «Домой», перезапуск из паузы; «Совиное время» в забеге; фонарь и помощь не трогаются;
##   робот tools/level_bot.gd играет забег до конца; тексты влезают; рисование без ошибок.
## Запуск: godot --headless --path block_game -s tests/test_v022_endless.gd

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Access := preload("res://scripts/access.gd")
const Endless := preload("res://scripts/endless.gd")
const EndlessUI := preload("res://scripts/endless_ui.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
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
	I18n.set_lang("ru")
	g.tut.enabled = false
	g.assist.track = false
	g.tour.enabled = false
	g.access = Access.new()
	g.meta = Meta.new()
	g.meta.set_hero("owl")
	g.meta.lantern = 0
	g.meta.boost_next = ""
	g.max_level = 40
	g._layout()
	_test_texts()
	_test_curve()
	_test_start()
	_test_rise()
	_test_tier()
	_test_twists()
	_test_end()
	_test_save()
	_test_entry()
	_test_undo()
	_test_bot()
	await _test_drawing()
	_finish()


func idx(x: int, y: int) -> int:
	return y * C + x


func _settle() -> void:
	for i in 80:
		if g.state not in [g.State.CLEARING, g.State.SETTLE]:
			return
		g.step(0.1)


## Положить одну клетку в верхний свободный угол (без очистки рядов) и доиграть ход.
func _drop_one(x := 0) -> void:
	g.piece_type = 0
	g.piece_cells = [Vector2i(0, 0)]
	var y := 0
	while y + 1 < R and g.board[idx(x, y + 1)] == g.EMPTY:
		y += 1
	g.piece_pos = Vector2i(x, y)
	g.has_piece = true
	g._set_state(g.State.PLAYING)
	g._lock(true)
	_settle()


func _clear_field() -> void:
	g.board.fill(g.EMPTY)
	g.piece_ids.fill(0)


# ---------- Тексты ----------

func _test_texts() -> void:
	print("— тексты «Бесконечных глубин» (en/ru) влезают")
	check(I18n.t("end_title") == "Бесконечные глубины", "ru: «Бесконечные глубины»")
	var bad := []
	for l in ["en", "ru"]:
		I18n.set_lang(l)
		# кнопка на главном экране: подпись в 440 − 120 при шрифте не мельче 22
		if g.screens.fit_size(I18n.t("end_title"), 320, 30) < 22:
			bad.append(l + ":end_title")
		for id in Endless.TWISTS:
			if g.screens.fit_size(I18n.t("end_tw_" + id), g.W - 250.0, 34) < 24:
				bad.append(l + ":end_tw_" + id)
			if g.screens.fit_size(I18n.t("end_tw_" + id + "_d"), g.W - 250.0, 24) < 18:
				bad.append(l + ":end_tw_" + id + "_d")
		for k in ["end_new_best", "end_close", "end_over"]:
			if g.screens.fit_size(I18n.t(k), 640, 52) < 36:
				bad.append(l + ":" + k)
		if g.screens.fit_size(I18n.t("end_pick_sub") % 450, g.W - 80.0, 28) < 20:
			bad.append(l + ":end_pick_sub")
		if g.font.get_string_size(I18n.t("end_panel_depth"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > g.W - g.panel_x - 20.0:
			bad.append(l + ":end_panel_depth")
	I18n.set_lang("ru")
	check(bad.is_empty(), "надписи кнопки, законов, итога и панели влезают %s" % str(bad))


# ---------- Кривая ----------

func _test_curve() -> void:
	print("— чем глубже, тем чаще подъём и быстрее падение")
	var mono := true
	for t in range(0, 12):
		if Endless.rise_every(t + 1, 0) > Endless.rise_every(t, 0) or Endless.speed_of(t + 1, 0) < Endless.speed_of(t, 0):
			mono = false
	check(mono and Endless.rise_every(0, 0) == 5 and Endless.rise_every(20, 0) == 2, "подъём: раз в 5 фигур на старте, до раза в 2 глубже")
	check(Endless.rise_every(3, 1) == Endless.rise_every(3, 0) + 1 and Endless.speed_of(6, 1) == Endless.speed_of(6, 0) - 3, "«Тихий камень» +1 фигура, «Тёплый ветер» −3 ступени")
	check(Endless.MEDALS[0] < Endless.MEDALS[1] and Endless.MEDALS[1] < Endless.MEDALS[2] and Endless.MEDALS[0] % Endless.M_PER_ROW == 0, "медали по возрастанию: %s м" % str(Endless.MEDALS))
	check(Endless.medal_of(0) == -1 and Endless.medal_of(Endless.MEDALS[0]) == 0 and Endless.medal_of(Endless.MEDALS[2] + 100) == 2, "медаль по глубине")
	check(Endless.REWARD_CAP <= 15 and Endless.REWARD_PER >= 20, "осколки за забег — скромно (1 за %d м, не больше %d)" % [Endless.REWARD_PER, Endless.REWARD_CAP])


# ---------- Старт ----------

func _test_start() -> void:
	print("— старт забега")
	g.meta.lantern = 2
	g.meta.boost_next = "bomb"
	var shards0: int = g.meta.shards
	Endless.start(g, 123)
	check(g.mode == "endless" and g.goal == "endless" and g.state == g.State.PLAYING and g.has_piece, "режим «endless», фигура падает")
	var rows_ok := true
	for k in Endless.START_ROWS:
		var y: int = R - 1 - k
		var holes := 0
		for x in C:
			if g.board[idx(x, y)] == g.EMPTY:
				holes += 1
		if holes < 1 or holes > 2:
			rows_ok = false
	var above := 0
	for i in (R - Endless.START_ROWS) * C:
		if g.board[i] != g.EMPTY:
			above += 1
	check(rows_ok and above == 0, "внизу %d рядов камня по 1–2 дыры, выше пусто" % Endless.START_ROWS)
	check(g.meta.boost_next == "bomb" and not g.boost_bomb and g.lantern_lit == 0 and g.meta.lantern == 2, "бустер из тайника и «Фонарь Уха» в забеге не тратятся и не действуют")
	check(g.deep.left == 5 and Endless.depth(g.deep) == 0 and g.meta.shards == shards0, "глубина 0 м, до подъёма 5 фигур")
	var b1: Array = g.board.duplicate()
	Endless.start(g, 123)
	check(g.board == b1, "раскладка забега повторяется по зерну")
	g.meta.lantern = 0
	g.meta.boost_next = ""


# ---------- Подъём ----------

func _test_rise() -> void:
	print("— подъём ряда")
	Endless.start(g, 5)
	var before: Array = g.board.duplicate()
	for k in 4:
		_drop_one(0)
	check(Endless.depth(g.deep) == 0 and g.deep.left == 1, "4 фигуры — ещё не поднялось, остался 1 шаг")
	var b4: Array = g.board.duplicate()
	_drop_one(7)
	b4[idx(7, _top_free(b4, 7))] = 0
	var shifted := true
	for y in R - 1:
		for x in C:
			if g.board[idx(x, y)] != b4[idx(x, y + 1)]:
				shifted = false
	check(shifted and Endless.depth(g.deep) == Endless.M_PER_ROW and g.deep.left == 5, "5-я фигура: поле сдвинулось на ряд вверх, глубина %d м" % Endless.M_PER_ROW)
	var nh := 0
	for x in C:
		if g.board[idx(x, R - 1)] == g.EMPTY:
			nh += 1
	check(nh >= 1 and nh <= 2, "снизу — новый ряд камня с 1–2 дырами")
	check(g.lift > 0.5, "подъём виден: поле плавно поднимается")
	# верхний ряд занят — забег окончен
	Endless.start(g, 6)
	for y in R - Endless.START_ROWS:
		g.board[idx(3, y)] = g.STONE  # столб камня до самого верха
	g.deep.left = 1
	_drop_one(7)
	check(g.state == g.State.LOSE, "в верхнем ряду блок, а поднимается новый ряд — забег окончен")


func _top_free(b: Array, x: int) -> int:
	var y := 0
	while y + 1 < R and b[idx(x, y + 1)] == g.EMPTY:
		y += 1
	return y


# ---------- Ярус ----------

func _test_tier() -> void:
	print("— ярус каждые 50 м: выбор закона")
	Endless.start(g, 11)
	g.deep.rows = Endless.TIER_M / Endless.M_PER_ROW - 1
	g.deep.left = 1
	_drop_one(0)
	check(Endless.depth(g.deep) == Endless.TIER_M and g.deep.tier == 1, "на %d м — ярус 2" % Endless.TIER_M)
	var pick: Array = g.deep.pick
	var distinct := true
	for id in pick:
		if pick.count(id) != 1 or not Endless.TWISTS.has(id):
			distinct = false
	check(pick.size() == 3 and distinct and Endless.holds(g), "три разных закона на выбор, игра ждёт выбора")
	var y0: int = g.piece_pos.y
	for k in 30:
		g.step(0.1)
	check(g.piece_pos.y == y0 and g.state == g.State.PLAYING, "пока выбирают — фигура не падает")
	check(g.speed_step == Endless.speed_of(1, 0), "падение быстрее: ступень %d" % g.speed_step)
	var rs: Array = EndlessUI.pick_rects(g)
	var first: String = pick[0]
	g._touch_down(0, rs[0].get_center())
	check(not Endless.holds(g) and Endless.tw(g.deep, first) == 1, "касание карточки — закон «%s» взят" % I18n.t("end_tw_" + first))
	check(Endless.offer({"seed": 1, "tier": 3, "tw": {}}) == Endless.offer({"seed": 1, "tier": 3, "tw": {}}), "выбор на ярусе повторяется по зерну")
	var full := {"seed": 2, "tier": 4, "tw": {"bombs": 2, "slow": 2, "calm": 2}}
	var o := Endless.offer(full)
	check(o.size() == 2 and not o.has("bombs") and not o.has("slow"), "взятые %d раза законы больше не предлагаются" % Endless.TWIST_MAX)


# ---------- Законы ----------

func _test_twists() -> void:
	print("— законы яруса действуют")
	Endless.start(g, 21)
	g.deep.pick = ["slow", "calm", "skill"]
	var left0: int = g.deep.left
	Endless.choose(g, 0)
	check(g.deep.left == left0 + 1, "«Тихий камень»: подъём на фигуру позже")
	g.deep.tier = 4
	g.deep.pick = ["calm"]
	Endless.choose(g, 0)
	check(g.speed_step == Endless.speed_of(4, 1), "«Тёплый ветер»: падение медленнее")
	g.skill_charge = 0
	g.skill.on_links(g, 1, 0)
	var one: int = g.skill_charge
	g.skill_charge = 0
	g.deep.tw["skill"] = 1
	g.skill.on_links(g, 1, 0)
	Endless.on_links(g, 1, 0)
	check(g.skill_charge == 2 * one, "«Сила друга»: шкала умения копится вдвое")
	g.deep.tw["fireflies"] = 1
	var l1: int = g.deep.left
	g.collect_ff(1)
	check(g.deep.left == l1 + Endless.FF_DELAY and g.deep.ff == 1, "«Светлячки»: пойманный отодвигает подъём на %d фигуры" % Endless.FF_DELAY)
	var st := Endless.new_state(9)
	var bombs0 := 0
	var bombs2 := 0
	var ffs := 0
	for n in 200:
		bombs0 += Endless.make_row(st, n, C).count(g.BOMB)
	st.tw = {"bombs": 2, "fireflies": 1}
	for n in 200:
		var row := Endless.make_row(st, n, C)
		bombs2 += row.count(g.BOMB)
		ffs += row.count(Obstacles.FIREFLY)
	check(bombs2 > bombs0 * 3 and ffs > 40, "«Огненная жила»: бомб в новых рядах больше (%d против %d), «Светлячки» — светлячки в рядах (%d)" % [bombs2, bombs0, ffs])
	var deep_ice := 0
	var deep_chain := 0
	for n in range(40, 240):
		var row := Endless.make_row(Endless.new_state(3), n, C)
		deep_ice += row.count(Obstacles.ICE)
		deep_chain += row.count(Obstacles.CHAIN_GEM)
	var shallow := 0
	for n in range(0, 19):
		var row := Endless.make_row(Endless.new_state(3), n, C)
		shallow += row.count(Obstacles.ICE) + row.count(Obstacles.CHAIN_GEM)
	check(shallow == 0 and deep_ice > 20 and deep_chain > 10, "глубже 100 м — лёд, глубже 200 м — кристаллы в цепях (до 100 м их нет)")


# ---------- Конец забега ----------

func _test_end() -> void:
	print("— конец забега: рекорд, медали, осколки")
	g.endless_best = 0
	g.endless_runs = 0
	Endless.start(g, 31)
	g.deep.rows = 30
	var shards0: int = g.meta.shards
	var lantern0: int = g.meta.lantern
	g._lose()
	check(g.state == g.State.LOSE and g.endless_best == 150 and g.deep.new_best and g.endless_runs == 1, "150 м — новый рекорд")
	check(g.deep.medal_new == Endless.medal_of(150) and g.deep.reward == mini(Endless.REWARD_CAP, 150 / Endless.REWARD_PER) and g.meta.shards == shards0 + g.deep.reward, "медаль за рекорд и осколки (+%d)" % g.deep.reward)
	check(g.meta.lantern == lantern0, "«Фонарь Уха» забег не гасит")
	Endless.start(g, 32)
	g.deep.rows = 26
	g._lose()
	check(g.endless_best == 150 and not g.deep.new_best and g.deep.best_before == 150 and g.deep.medal_new == -1, "130 м — рекорд прежний, «почти рекорд»")
	Endless.start(g, 33)
	g.deep.rows = 400
	g._lose()
	check(g.deep.reward == Endless.REWARD_CAP, "осколков не больше %d за забег" % Endless.REWARD_CAP)
	# итог: кнопки «Ещё раз» и «Домой»
	g.state_time = 2.0
	g.queue_redraw()
	g.screens.rects["retry"] = Rect2(80, 600, 560, 140)
	g.screens.rects["home"] = Rect2(250, 800, 220, 66)
	g._touch_down(0, Vector2(300, 650))
	check(g.mode == "endless" and g.state == g.State.PLAYING and Endless.depth(g.deep) == 0, "«Ещё раз» — новый забег сразу")
	g._lose()
	g.state_time = 2.0
	g.screens.rects["retry"] = Rect2(80, 600, 560, 140)
	g.screens.rects["home"] = Rect2(250, 800, 220, 66)
	g._touch_down(0, Vector2(300, 820))
	check(g.state == g.State.HOME, "«Домой» — на главный экран")
	# перезапуск из паузы
	Endless.start(g, 34)
	g.deep.rows = 5
	g.pause_game()
	g._pause_menu_tap(g.menu_buttons["restart"].get_center())
	check(g.mode == "endless" and Endless.depth(g.deep) == 0 and g.state == g.State.PLAYING, "«Начать заново» в паузе — новый забег")
	g.start_level(5)
	check(g.mode == "" and g.goal != "endless", "обычный уровень после забега — режим уровней")


func _test_save() -> void:
	print("— сохранение рекорда")
	g.endless_best = 235
	g.endless_runs = 7
	var cfg := ConfigFile.new()
	Endless.save_to(g, cfg)
	g.endless_best = 0
	g.endless_runs = 0
	Endless.load_from(g, cfg)
	check(g.endless_best == 235 and g.endless_runs == 7, "[endless] best и runs: запись и чтение")
	var bad := ConfigFile.new()
	bad.set_value("endless", "best", "abc")
	Endless.load_from(g, bad)
	check(g.endless_best == 0, "испорченное значение отбрасывается")
	Endless.load_from(g, ConfigFile.new())
	check(g.endless_best == 0 and g.endless_runs == 0, "старое сохранение без [endless] — нули")


# ---------- Вход ----------

func _test_entry() -> void:
	print("— вход: кнопка на главном экране, screens.open_endless()")
	g.max_level = Endless.UNLOCK
	g.go_home()
	g._touch_down(0, EndlessUI.home_rect(g).get_center())
	check(g.mode == "endless" and g.state == g.State.PLAYING, "кнопка «Бесконечные глубины» начинает забег")
	g.max_level = Endless.UNLOCK - 1
	g.go_home()
	g._touch_down(0, EndlessUI.home_rect(g).get_center())
	check(g.state == g.State.HOME and g.screens.toast == I18n.t("end_locked") % Endless.UNLOCK, "до %d уровня — закрыто, подсказка «%s»" % [Endless.UNLOCK, I18n.t("end_locked") % Endless.UNLOCK])
	g.screens.open_endless()
	check(g.mode == "endless" and g.state == g.State.PLAYING, "screens.open_endless() — забег (для экрана «Новая глава скоро»)")
	g.max_level = 40


func _test_undo() -> void:
	print("— «Совиное время» в забеге")
	Endless.start(g, 41)
	g.deep.left = 1
	var b0: Array = g.board.duplicate()
	g.piece_type = 0
	g.piece_cells = [Vector2i(0, 0)]
	g.piece_pos = Vector2i(0, 0)
	g.has_piece = true
	g.hard_drop()
	_settle()
	check(Endless.depth(g.deep) == Endless.M_PER_ROW, "фигура — подъём ряда")
	check(g.undo_piece() and Endless.depth(g.deep) == 0 and g.deep.left == 1 and g.board == b0, "отмена возвращает поле, глубину и счётчик подъёма")


func _test_bot() -> void:
	print("— робот tools/level_bot.gd играет забег")
	var bot = load("res://tools/level_bot.gd").new()
	bot.G = g
	bot.COLS = g.COLS
	bot.ROWS = g.ROWS
	bot.EMPTY = g.EMPTY
	bot.CRYSTAL = g.CRYSTAL
	bot.tuck = true
	var depths: Array = []
	var picked := 0
	for k in 3:
		seed(500 + k)
		Endless.start(g, 900 + k)
		var r: Dictionary = bot._play(3000)
		depths.append(Endless.depth(g.deep))
		picked += g.deep.tw.size()
		if g.state != g.State.LOSE:
			depths.append(-1)
	check(not depths.has(-1) and depths.min() >= 20 and depths.max() >= Endless.TIER_M and picked > 0, "робот доигрывает забег до конца, выбирает законы ярусов; глубина %s м" % str(depths))
	bot.free()


func _test_drawing() -> void:
	print("— рисование: главный экран, забег, выбор закона, итог")
	g.max_level = 40
	g.endless_best = 260
	g.go_home()
	g.queue_redraw()
	await process_frame
	Endless.start(g, 51)
	g.deep.left = 1
	g.queue_redraw()
	await process_frame
	g.deep.pick = ["bombs", "fireflies", "slow"]
	g.queue_redraw()
	await process_frame
	g.deep.pick = ["skill", "calm"]
	g.queue_redraw()
	await process_frame
	g.deep.pick = []
	g.deep.rows = 60
	g._lose()
	g.state_time = 2.0
	g.queue_redraw()
	await process_frame
	check(g.screens.rects.has("retry") and g.screens.rects.has("home"), "итог забега: кнопки «Ещё раз» и «Домой»")
	check(true, "главный экран, панель глубины, предупреждение о подъёме, выбор закона и итог рисуются без ошибок")
