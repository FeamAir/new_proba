extends SceneTree
## Тесты версии 0.21: экран «почти получилось» (scripts/near_miss.gd).
##   сколько не хватило и сколько процентов цели сделано — для кристаллов, кротёнка и тайника;
##   «совсем чуть-чуть» (до 2 кристаллов, один шаг или не больше 20% цели) — заголовок «Почти получилось!»
##   и ободряющая фраза героя; иначе — без фразы;
##   тексты по-русски с числом («2 кристалла», «1 ряд», «1 клетки»), en и ru;
##   кнопка «Ещё раз» крупная и сразу начинает новую попытку того же уровня, «Домой» — мелкая;
##   экран с «Помощью кристалла» (assist_ui.gd) работает как раньше.
## Запуск: godot --headless --path block_game -s tests/test_v021_nearmiss.gd

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
const I18n := preload("res://scripts/i18n.gd")
const Meta := preload("res://scripts/meta.gd")
const Access := preload("res://scripts/access.gd")
const NearMiss := preload("res://scripts/near_miss.gd")
const HeroSay := preload("res://scripts/hero_say.gd")
const Specials := preload("res://scripts/specials.gd")
const SAVE := "user://save.cfg"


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
	g._layout()
	_test_measure()
	_test_texts()
	_test_game_flow()
	_test_phrase()
	await _test_screen()
	await _test_assist()
	_finish()


func _fresh(kind := "owl", n := 3) -> void:
	g.meta = Meta.new()
	g.meta.set_hero(kind)
	g.start_level(n)


func _test_measure() -> void:
	print("— сколько не хватило")
	var m := NearMiss.measure("crystals", 2, 8)
	check(m.left == 2 and m.total == 8 and is_equal_approx(m.done, 0.75) and NearMiss.percent(m) == 75, "кристаллы 6 из 8: не хватило 2, сделано 75%")
	check(m.close, "2 кристалла — «совсем чуть-чуть»")
	check(not NearMiss.measure("crystals", 3, 8).close, "3 из 8 кристаллов — не «чуть-чуть»")
	check(NearMiss.measure("crystals", 3, 20).close, "3 из 20 (15% цели) — «чуть-чуть»")
	check(NearMiss.measure("crystals", 1, 2).close, "1 кристалл — «чуть-чуть»")
	check(NearMiss.measure("pet", 1, 6).close and not NearMiss.measure("pet", 2, 6).close, "кротёнок: 1 ряд из 6 — «чуть-чуть», 2 — нет")
	check(NearMiss.measure("pet", 2, 10).close, "кротёнок: 2 ряда из 10 (20%) — «чуть-чуть»")
	check(NearMiss.measure("chest", 1, 4).close and not NearMiss.measure("chest", 2, 4).close, "тайник: не хватило 1 клетки — «чуть-чуть», 2 — нет")
	check(NearMiss.percent(NearMiss.measure("chest", 2, 4)) == 50 and NearMiss.percent(NearMiss.measure("pet", 6, 6)) == 0, "проценты цели: 50% и 0%")
	check(not NearMiss.measure("crystals", 0, 4).close and NearMiss.measure("crystals", 9, 4).left == 4, "границы: 0 — не «чуть-чуть», больше всего — не бывает")


func _test_texts() -> void:
	print("— тексты")
	I18n.set_lang("ru")
	check(NearMiss.headline(NearMiss.measure("crystals", 2, 8)) == "Осталось освободить 2 кристалла!", "«Осталось освободить 2 кристалла!»")
	check(NearMiss.headline(NearMiss.measure("crystals", 1, 8)) == "Осталось освободить 1 кристалл!", "«Осталось освободить 1 кристалл!»")
	check(NearMiss.headline(NearMiss.measure("crystals", 5, 8)) == "Осталось освободить 5 кристаллов!", "«… 5 кристаллов!»")
	check(NearMiss.headline(NearMiss.measure("pet", 1, 6)) == "Кротёнку оставалось 1 ряд", "«Кротёнку оставалось 1 ряд»")
	check(NearMiss.headline(NearMiss.measure("pet", 3, 6)) == "Кротёнку оставалось 3 ряда", "«Кротёнку оставалось 3 ряда»")
	check(NearMiss.headline(NearMiss.measure("chest", 1, 4)) == "Тайнику не хватило 1 клетки", "«Тайнику не хватило 1 клетки»")
	check(I18n.t("near_done") % 75 == "Цель выполнена на 75%" and I18n.t("near_title") == "Почти получилось!", "ru: «Цель выполнена на 75%», «Почти получилось!»")
	I18n.set_lang("en")
	check(NearMiss.headline(NearMiss.measure("crystals", 1, 8)) == "Just 1 crystal left to free!" and NearMiss.headline(NearMiss.measure("pet", 2, 6)) == "The mole had 2 rows to go", "en: crystal / rows")
	check(I18n.t("near_done") % 40 == "Goal 40% done", "en: «Goal 40% done»")
	I18n.set_lang("ru")
	check(I18n.missing_keys().is_empty(), "все ключи переведены на оба языка")


func _test_game_flow() -> void:
	print("— поражение в игре")
	_fresh("owl", 3)
	g.goal = "crystals"
	g.crystals_total = 6
	g.crystals_left = 2
	g._lose()
	check(g.state == g.State.LOSE and g.near.shown.left == 2 and g.near.shown.total == 6, "итог запомнен при поражении (не хватило 2 из 6)")
	check(g.near.shown.close and g.near.phrase != "", "«чуть-чуть» — у героя есть ободряющая фраза")
	g.crystals_left = 6  # что бы ни случилось с полем потом — на экране итог момента поражения
	check(g.near.current(g).left == 2, "экран показывает итог момента поражения")
	# «Ещё раз» — сразу новая попытка того же уровня
	g.state_time = 1.0
	g.screens.rects = {"retry": Rect2(80, 700, 560, 150), "home": Rect2(250, 890, 220, 66)}
	g.screens.tap_end(Vector2(360, 770))
	check(g.state == g.State.PLAYING and g.level == 3 and g.has_piece and g.pieces_used == 0, "«Ещё раз» — сразу новая попытка того же уровня")
	check(g.near.shown.is_empty() and g.near.phrase == "", "новая попытка — итог сброшен")
	_fresh("owl", 3)
	g.crystals_total = 6
	g.crystals_left = 5
	g._lose()
	check(not g.near.shown.close and g.near.phrase == "", "не хватило много — без фразы")
	# кротёнок: глубина на старте попытки
	_fresh("puppy", 3)
	g.board.fill(g.EMPTY)
	g.board[5 * g.COLS + 3] = g.PET
	g.goal = "pet"
	g.near.start(g)
	check(g.near.pet_start == g.ROWS - 1 - 5, "кротёнок: запомнена глубина на старте (%d)" % g.near.pet_start)
	g.board[5 * g.COLS + 3] = g.EMPTY
	g.board[(g.ROWS - 2) * g.COLS + 3] = g.PET
	g._lose()
	check(g.near.shown.goal == "pet" and g.near.shown.left == 1 and g.near.shown.close, "кротёнку оставался 1 ряд — «чуть-чуть»")
	check(NearMiss.percent(g.near.shown) == 87, "кротёнок: сделано 87%% пути (%d)" % NearMiss.percent(g.near.shown))
	# тайник
	_fresh("kitten", 3)
	g.goal = "chest"
	g.chest_total = 4
	g.chest_left = 1
	g._lose()
	check(g.near.shown.goal == "chest" and g.near.shown.left == 1 and g.near.shown.close, "тайнику не хватило 1 клетки")


func _test_phrase() -> void:
	print("— ободряющая фраза героя")
	var bad := []
	for kind in HeroSay.HEROES:
		var mine := []
		for n in HeroSay.COUNT:
			mine.append(HeroSay.phrase(kind, "boy", "near", n))
		_fresh(kind, 3)
		g.crystals_total = 4
		g.crystals_left = 1
		g._lose()
		if not mine.has(g.near.phrase):
			bad.append(kind)
	check(bad.is_empty(), "у каждого героя своя фраза «почти получилось» %s" % str(bad))


func _test_screen() -> void:
	print("— экран поражения")
	_fresh("axolotl", 3)
	g.crystals_total = 6
	g.crystals_left = 2
	g._lose()
	g.state_time = 1.2
	g.queue_redraw()
	await process_frame
	await process_frame
	var r: Dictionary = g.screens.rects
	check(r.has("retry") and r.has("home"), "кнопки «Ещё раз» и «Домой» нарисованы")
	if r.has("retry") and r.has("home"):
		check(r.retry.get_area() > 3.0 * r.home.get_area() and r.retry.size.y >= 140.0, "«Ещё раз» крупная, «Домой» — мелкая")
		check(r.retry.position.y < r.home.position.y, "«Ещё раз» — выше «Домой»")
		g.state_time = 1.2
		g._touch_down(0, r.home.get_center())
		check(g.state == g.State.HOME or g.state == g.State.PICK_HERO, "«Домой» ведёт домой")
	for kind in ["owl", "kitten"]:
		_fresh(kind, 3)
		g.crystals_total = 8
		g.crystals_left = 7
		g._lose()
		g.state_time = 0.3
		g.queue_redraw()
		await process_frame
		g.state_time = 1.5
		g.queue_redraw()
		await process_frame
	check(true, "экран без фразы и с анимацией полоски — без ошибок")
	g.go_home()
	await process_frame


func _test_assist() -> void:
	print("— экран с «Помощью кристалла» не сломан")
	_fresh("owl", 4)
	g.assist.track = true
	g.assist.streak[4] = 99
	check(g.assist_ui.offers(4), "после многих попыток предлагается помощь")
	g.crystals_total = 5
	g.crystals_left = 1
	g._lose()
	g.state_time = 1.2
	g.queue_redraw()
	await process_frame
	await process_frame
	check(g.assist_ui.rects.has("boost") and g.assist_ui.rects.has("retry"), "карточка помощи и «Ещё раз» на месте")
	if g.assist_ui.rects.has("retry"):
		g._touch_down(0, g.assist_ui.rects.retry.get_center())
		check(g.state == g.State.PLAYING and g.level == 4, "«Ещё раз» без помощи — новая попытка")
	g.assist.track = false
	g.assist.streak.erase(4)
	g.go_home()
	await process_frame
