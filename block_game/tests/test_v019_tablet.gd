extends SceneTree
## Тесты 0.19: «чёрный 3D-дом» (жалоба закрытого теста: планшет Samsung, после возврата с уровня вместо дома
## чёрный экран, кнопки поверх работают, помог только перезапуск игры).
##   автовыбор качества: долгий кадр после сворачивания приложения не считается «медленным телефоном»;
##   сторож 3D-дома (scripts/home3d/home3d_watch.gd): проверка при каждом показе дома, после возврата
##   приложения и смены размера окна; беда -> дом тихо пересоздаётся через экран загрузки, потом — простое
##   качество, потом — 2D-дом до перезапуска (в сохранение не пишется); оценка картинки; размеры для планшетов.
## Запуск: godot --headless --path block_game -s tests/test_v019_tablet.gd

var failed := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
const Home3D := preload("res://scripts/home3d/home3d.gd")
const HomeWatch := preload("res://scripts/home3d/home3d_watch.gd")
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
	if had_save:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	Home3D.force = true
	Home3D.stage_load = 1  # как на телефоне: дом строится по частям, с экраном загрузки
	g = load("res://scripts/game.gd").new()
	root.add_child(g)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Дом на экране и спокоен: загрузка кончилась, затемнения погасли (не дольше max кадров)
func _until_calm(max_frames := 900) -> int:
	var h = g.home3d
	var n := 0
	while (h.loader != null or h.room == null or h.fade > 0.0 or h.load_fade > 0.0) and n < max_frames:
		await process_frame
		n += 1
	return n


## Дождаться, пока сторож проверит (pending пуст), не дольше max кадров
func _until_checked(max_frames := 900) -> void:
	var n := 0
	while g.home3d.watch.pending != "" and n < max_frames:
		await process_frame
		n += 1


func _run() -> void:
	await _frames(3)
	g.tut.enabled = false
	g.assist.track = false
	g.tour.done = true
	g.meta.hero = "owl"
	g.max_level = 5
	_test_picture()
	_test_sizes()
	await _test_fps_after_resume()
	await _test_show_checks()
	await _test_level_returns()
	await _test_resume()
	await _test_resize()
	await _test_black_once()
	await _test_black_escalation()
	await _test_faults()
	await _test_stalled()
	_finish()


func _test_picture() -> void:
	print("— оценка картинки дома")
	var flat := Image.create(72, 128, false, Image.FORMAT_RGBA8)
	flat.fill(Color(0.07, 0.04, 0.14))
	check(HomeWatch.picture_state(flat) == 0, "картинка одного цвета (только фон) — 3D не рисуется")
	var black := Image.create(72, 128, false, Image.FORMAT_RGBA8)
	black.fill(Color(0, 0, 0))
	check(HomeWatch.picture_state(black) == 0, "чёрная картинка — 3D не рисуется")
	var dark := Image.create(72, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in 128:
		for x in 72:
			var v := rng.randf() * 0.03
			dark.set_pixel(x, y, Color(v, v, v))
	check(HomeWatch.picture_state(dark) == 0, "почти чёрная с шумом — тоже беда")
	var room := Image.create(72, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 72:
			room.set_pixel(x, y, Color(0.2 + 0.5 * float(x) / 72.0, 0.15 + 0.3 * float(y) / 128.0, 0.3))
	check(HomeWatch.picture_state(room) == 1, "картинка с рисунком — хорошо")
	var night := Image.create(72, 128, false, Image.FORMAT_RGB8)
	night.fill(Color(0.03, 0.02, 0.06))
	for y in range(40, 60):
		for x in range(20, 40):
			night.set_pixel(x, y, Color(1.0, 0.85, 0.4))  # тёмная комната и светильник
	check(HomeWatch.picture_state(night) == 1, "тёмная комната со светильником — хорошо (не путается с чёрной)")
	check(HomeWatch.picture_state(Image.new()) == -1, "нет картинки — «неизвестно» (проверка пропускается)")
	check(HomeWatch.picture_state(null) == -1, "null — «неизвестно»")


func _test_sizes() -> void:
	print("— размер картинки 3D на планшетах")
	var h = g.home3d
	var H0: float = g.H
	# окно планшета (canvas_items, keep_width): ширина игры всегда 720, высота — 1280 или больше
	for hh in [1280.0, 1422.0, 1600.0, 2400.0, 99999.0]:
		g.H = hh
		for q in ["high", "simple"]:
			h.quality = q
			var s: Vector2i = h.wanted_size()
			check(s.x >= 64 and s.y >= 64 and s.x <= HomeWatch.MAX_SIDE and s.y <= HomeWatch.MAX_SIDE,
				"H=%d, %s: картинка %s — в пределах 64..4096" % [hh, q, s])
	g.H = H0
	h.quality = "high"
	check(h.wanted_size() == Vector2i(720, int(g.H)), "высокое качество — во весь экран игры")
	h.quality = "simple"
	check(h.wanted_size() == Vector2i(540, int(g.H * 0.75)), "простое — 0,75")
	h.quality = "high"


func _test_fps_after_resume() -> void:
	print("— автовыбор качества: возврат приложения — не «медленный телефон»")
	var h = g.home3d
	g.go_home()
	await _until_calm()
	h.quality = "high"
	h.quality_manual = false
	h._auto_done = false
	h._reset_fps()
	h._home_time = 1.5
	for i in 60:
		h._watch_fps(1.0 / 60.0)
	# свернули на минуту: движок шлёт PAUSED, потом RESUMED, первый кадр — длиной в минуту
	h._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(h._fps_frames == 0 and h._fps_time == 0.0, "свернули — замер FPS начат заново")
	h._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	h._watch_fps(60.0)
	for i in 30:
		h._watch_fps(1.0 / 60.0)
	check(h.quality == "high", "кадр в минуту после возврата не переключил качество на простое")
	for i in 200:
		h._watch_fps(1.0 / 60.0)
	check(h._auto_done and h.quality == "high", "замер закончился: 60 кадров/с — высокое качество осталось")
	# по-настоящему медленный телефон (5 кадров/с) — переключение есть, хоть кадры и долгие
	h._auto_done = false
	h._reset_fps()
	h._home_time = 1.5
	for i in 20:
		h._watch_fps(0.2)
	check(h.quality == "simple", "5 кадров/с — простое качество (замер не сломан)")
	h.set_quality("high", true)
	await _until_calm()
	h.quality_manual = false
	h._auto_done = true


func _test_show_checks() -> void:
	print("— сторож: проверка при показе дома")
	var h = g.home3d
	var w = h.watch
	await _until_checked()
	var c0: int = w.checks
	g.state = g.State.MAP
	await _frames(3)
	check(h.mode == "idle", "карта — дом на паузе")
	check(h.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "на карте картинка дома не обновляется")
	g.go_home()
	await process_frame
	check(w.pending == "show", "вернулись с карты — проверка запрошена")
	await _until_checked()
	check(w.checks == c0 + 1 and w.repairs == 0, "проверка прошла, чинить не пришлось")
	check(h.vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "картинка снова обновляется каждый кадр")
	check(w.diagnose() == "", "дом цел: картинка нужного размера, камера, комната построена")
	for st in [g.State.WARDROBE, g.State.FORGE, g.State.PICK_HERO]:
		g.state = st
		await _frames(3)
		g.go_home()
		await process_frame
		await _until_calm()
		await _until_checked()
		check(h.showing() and w.diagnose() == "" and w.repairs == 0, "после экрана %d дом снова показан и цел (%s, %s, %d)" % [st, h.showing(), w.diagnose(), w.repairs])


func _test_level_returns() -> void:
	print("— уровень -> домой (победа, поражение, «Домой» из паузы), несколько подряд")
	var h = g.home3d
	var w = h.watch
	var b0: int = h.builds
	for i in 6:
		g.start_level(g.max_level)
		await _frames(3)
		check(h.room == null and h.vp == null, "уровень %d: 3D освобождено" % i)
		match i % 3:
			0:
				g._win()
			1:
				g._lose()
			2:
				g.pause_game()
		await _frames(3)
		g.go_home()
		await process_frame
		check(h.loading(), "домой — экран загрузки (дом строится заново)")
		await _until_calm()
		await _until_checked()
		check(h.showing() and h.room.built and w.diagnose() == "", "дом показан и цел (%s)" % ["победа", "поражение", "пауза"][i % 3])
	check(h.builds == b0 + 6 and w.repairs == 0, "6 возвратов — 6 построек, починок не было")
	check(h.quality == "high", "качество не менялось")


func _test_resume() -> void:
	print("— свернуть и вернуть приложение на экране «Дом»")
	var h = g.home3d
	var w = h.watch
	var c0: int = w.checks
	for i in 3:
		h.room.card._sig = "x"
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		await _frames(2)
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		check(w.pending == "resume", "вернули приложение — проверка запрошена")
		await _until_checked()
		check(w.checks == c0 + i + 1 and w.repairs == 0 and h.showing(), "цикл %d: проверка прошла, дом на экране" % i)
	check(h.room.card.renders > 0 and h.room.card._sig != "x", "картонка героя перерисована после возврата")
	# свернули во время уровня — проверка ждёт показа дома
	g.start_level(1)
	await _frames(2)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(g.state == g.State.PAUSED, "свернули на уровне — пауза")
	await _frames(5)
	check(w.pending != "", "на уровне проверка не идёт (дома нет), ждёт")
	g.go_home()
	await _until_calm()
	await _until_checked()
	check(w.pending == "" and w.repairs == 0 and h.showing(), "дома — проверено, всё хорошо")


func _test_resize() -> void:
	print("— смена размера окна (многооконный режим, поворот)")
	var h = g.home3d
	var w = h.watch
	root.size_changed.emit()
	check(w.pending == "resize", "окно изменилось — проверка запрошена")
	await _until_checked()
	check(w.repairs == 0 and h.vp.size == h.wanted_size(), "картинка нужного размера")


func _test_black_once() -> void:
	print("— картинка дома чёрная один раз: дом пересоздаётся через экран загрузки")
	var h = g.home3d
	var w = h.watch
	var bad := [true]
	w.probe_override = func(_vp): return 0 if bad[0] else 1
	var b0: int = h.builds
	var r0: int = w.repairs
	w.request("show")
	var saw_loading := false
	var n := 0
	while w.repairs == r0 and n < 200:
		await process_frame
		n += 1
	check(w.repairs == r0 + 1 and w.last_reason == "black_picture", "сторож увидел чёрную картинку")
	bad[0] = false
	n = 0
	while h.loader == null and n < 5:
		await process_frame
		n += 1
	saw_loading = h.loading()
	check(saw_loading, "дом строится заново — экран загрузки 0.19")
	await _until_calm()
	await _until_checked()
	check(h.builds == b0 + 1 and h.showing(), "новый дом на экране")
	check(w.fails == 0 and w.repairs == r0 + 1, "повторная проверка прошла, счёт бед обнулён")
	check(h.quality == "high" and not h.safe_2d, "качество прежнее")
	w.probe_override = Callable()


func _test_black_escalation() -> void:
	print("— картинка чёрная всё время: пересоздать -> простое качество -> 2D-дом до перезапуска")
	var h = g.home3d
	var w = h.watch
	w.probe_override = func(_vp): return 0
	var r0: int = w.repairs
	w.request("show")
	var n := 0
	while w.repairs < r0 + 1 and n < 300:
		await process_frame
		n += 1
	check(w.fails == 1 and h.quality == "high", "1-я беда — пересоздать в том же качестве")
	n = 0
	while w.repairs < r0 + 2 and n < 900:
		await process_frame
		n += 1
	check(w.fails == 2 and h.quality == "simple" and not h.quality_manual, "2-я подряд — простое качество")
	n = 0
	while w.repairs < r0 + 3 and n < 900:
		await process_frame
		n += 1
	check(w.fails == 3 and h.safe_2d, "3-я подряд — запасной 2D-дом")
	await _frames(3)
	check(not h.showing() and not h.loading() and h.room == null, "3D выключено, 2D-дом рисуется (не чёрный)")
	check(g.state == g.State.HOME and g.screens.rects.has("play"), "кнопки главного экрана на месте")
	g._save()
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	check(cfg.get_value("settings", "graphics", "") != "2d", "2D до перезапуска — в сохранение не записано")
	w.probe_override = Callable()
	g.start_level(1)
	await _frames(2)
	g.go_home()
	await _frames(3)
	check(not h.showing() and h.room == null, "и после уровня — 2D (до перезапуска)")
	h.cycle_quality()
	check(not h.safe_2d and w.fails == 0, "игрок сам сменил качество в паузе — 3D снова пробуем")
	h.set_quality("high", true)
	h.quality_manual = false
	await _until_calm()
	await _until_checked()
	check(h.showing() and h.quality == "high", "3D снова на экране")


func _test_faults() -> void:
	print("— поломки устройства 3D-вида: камера, NaN")
	var h = g.home3d
	var w = h.watch
	var b0: int = h.builds
	h.room.cam.current = false
	check(w.diagnose() == "no_camera", "камера дома не главная — беда")
	w.request("show")
	w.check_now()
	await _until_calm()
	await _until_checked()
	check(h.builds == b0 + 1 and h.room.cam.current and w.diagnose() == "", "дом пересоздан, камера на месте")
	b0 = h.builds
	h.room.cam.pivot = Vector3(NAN, 0, 0)
	h.room.cam.goal_pivot = Vector3(NAN, 0, 0)
	await process_frame
	check(w.diagnose() == "camera_nan", "положение камеры — не число — беда")
	w.request("show")
	w.check_now()
	await _until_calm()
	await _until_checked()
	check(h.builds == b0 + 1 and w.diagnose() == "", "дом пересоздан")
	b0 = h.builds
	h.vp.size = Vector2i(16, 16)
	check(w.diagnose().begins_with("size"), "картинка не того размера — беда")
	await process_frame
	check(h.vp.size == h.wanted_size(), "(а сам дом размер чинит каждый кадр)")
	check(w.fails == 0, "удачные проверки обнулили счёт")


func _test_stalled() -> void:
	print("— шаг дома не доходит до конца (ошибка каждый кадр — дом под тёмным затемнением)")
	var h = g.home3d
	var w = h.watch
	var b0: int = h.builds
	var r0: int = w.repairs
	for i in HomeWatch.STALL_FRAMES + 1:
		w.begin_frame()  # как будто _process обрывается ошибкой
	check(w.repairs == r0 + 1 and w.last_reason == "stalled", "сторож заметил")
	await _until_calm()
	await _until_checked()
	check(h.builds == b0 + 1 and h.showing() and w.fails == 0, "дом пересоздан и показан")
	await _frames(40)
	check(w.repairs == r0 + 1, "в обычной работе «зависание» не мерещится")


func _finish() -> void:
	Home3D.stage_load = -1
	if had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(save_bytes)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Итог: ", "ВСЁ ОК" if failed == 0 else "%d ошибок" % failed)
	quit(1 if failed else 0)
