extends SceneTree
## Тест 0.24: «Вышло обновление!» (scripts/app_update.gd, Google Play In-App Updates):
##   без синглтона Play — ничего не происходит; «Позже» — 3 дня тишины для той же версии;
##   окно появляется / прячется по ответам подделки синглтона; срочное обновление (приоритет >= 4)
##   — без своего окна; окно ждёт спокойного главного экрана; тексты en/ru влезают; версия 0.24.
## Запуск: godot --headless --path block_game -s tests/test_v024_update.gd

var failed := 0
var frame := 0
var g
var had_save := false
var save_bytes := PackedByteArray()
const I18n := preload("res://scripts/i18n.gd")
const AppUpdate := preload("res://scripts/app_update.gd")
const SAVE := "user://save.cfg"
const DAY := 24 * 3600


## Подделка синглтона CascadoInAppUpdate: те же сигналы и методы, считает вызовы.
class FakePlay:
	extends RefCounted
	signal update_info(avail: int, code: int, priority: int, stale: int, flex: bool, imm: bool, status: int)
	signal update_check_failed(msg: String)
	signal install_state(status: int, percent: int)
	signal update_downloaded
	signal update_flow_result(kind: String, code: int)
	signal update_failed(msg: String)
	var calls := {}

	func _n(m: String) -> void:
		calls[m] = int(calls.get(m, 0)) + 1

	func n(m: String) -> int:
		return int(calls.get(m, 0))

	func checkForUpdate() -> void:
		_n("checkForUpdate")

	func startFlexible() -> void:
		_n("startFlexible")

	func startImmediate() -> void:
		_n("startImmediate")

	func completeUpdate() -> void:
		_n("completeUpdate")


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
	g = load("res://scripts/game.gd").new()
	root.add_child(g)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 3:
		_run()
		_finish()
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


## Главный экран без экскурсии и других окон (там окно обновления может появиться).
func _home() -> void:
	g.meta.hero = "owl" if g.meta.hero == "" else g.meta.hero
	g.tour.step = -1
	g.state = g.State.HOME


func _tick(u, sec := 0.3) -> void:
	u.update(sec)
	u.update(sec)  # окно появилось — защита от двойного касания (0.25 с) прошла


func _info(f: FakePlay, code: int, priority := 0, avail := AppUpdate.AVAIL_UPDATE, status := 0, flex := true, imm := true) -> void:
	f.update_info.emit(avail, code, priority, 0, flex, imm, status)


func _run() -> void:
	# 0.25–0.27: версия поднята (Главы 3–4, исправления 0.27) — проверка версии здесь следует за текущей
	check(str(ProjectSettings.get_setting("application/config/version")) == "0.27", "версия проекта 0.27")
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(presets.count("version/code=27") == 2 and presets.count("version/name=\"0.27\"") == 2, "оба пресета: versionCode 27, versionName 0.27")
	check(presets.count("addons/inapp_update/*") == 2, "скрипты редактора плагина не попадают в игру")
	check(FileAccess.file_exists("res://addons/inapp_update/bin/CascadoInAppUpdate.aar"), "собранный Android-плагин лежит в addons/inapp_update/bin")
	check(I18n.missing_keys().is_empty(), "все ключи переведены")

	_no_play()
	_snooze_rules()
	_window_flow()
	_urgent()
	_waits_for_calm()
	_fits()


## Без синглтона Play (компьютер, тесты, APK без плагина) — ничего не происходит.
func _no_play() -> void:
	var u = g.app_update
	check(u != null and not Engine.has_singleton(AppUpdate.SINGLETON), "синглтона Play нет — модуль создан")
	check(not u.available() and u.plugin == null, "без Play модуль молчит")
	_home()
	for i in 5:
		g._process(0.1)
	check(not u.checked and not u.active() and not u.node.visible, "главный экран без Play: ни запроса, ни окна")
	check(g.state == g.State.HOME, "игра продолжает работать")


## «Позже»: та же версия — 3 дня тишины; другая версия, истёкший срок, часы назад — снова можно.
func _snooze_rules() -> void:
	var t0 := 1_800_000_000
	check(AppUpdate.is_snoozed(25, 25, t0, t0 + 10), "«Позже»: сразу после — не спрашиваем")
	check(AppUpdate.is_snoozed(25, 25, t0, t0 + 3 * DAY - 1), "«Позже»: почти 3 дня — не спрашиваем")
	check(not AppUpdate.is_snoozed(25, 25, t0, t0 + 3 * DAY), "через 3 дня — снова спрашиваем")
	check(not AppUpdate.is_snoozed(26, 25, t0, t0 + 10), "вышла другая версия — спрашиваем сразу")
	check(not AppUpdate.is_snoozed(25, 0, 0, t0), "«Позже» не нажимали — спрашиваем")
	check(not AppUpdate.is_snoozed(25, 25, t0, t0 - 100), "часы переведены назад — спрашиваем")


func _fresh(f: FakePlay):
	var u = AppUpdate.new(g, f)
	g.app_update.node.visible = false
	g.app_update = u
	return u


## Окно «Вышло обновление!» с подделкой синглтона: показ, «Позже», «Обновить», «скачано — перезапустить».
func _window_flow() -> void:
	var f := FakePlay.new()
	var u = _fresh(f)
	u.clock = 1_800_000_000
	check(u.available(), "подделка Play подключена")
	g.state = g.State.MAP
	g._process(0.1)
	check(f.n("checkForUpdate") == 0, "не на главном экране — Play не спрашиваем")
	_home()
	g._process(0.1)
	g._process(0.1)
	check(f.n("checkForUpdate") == 1, "на главном экране — один запрос к Play за запуск")
	f.update_check_failed.emit("no play store")
	check(not u.active(), "ошибка Play — окна нет")
	_info(f, 25, 0, 1)
	check(not u.active(), "обновлений нет — окна нет")
	_info(f, 25)
	_tick(u)
	check(u.mode == "ask" and u.node.visible and u.offer_code == 25, "обновление есть — окно «Вышло обновление!»")
	# касания забирает окно
	var st = g.state
	g._touch_down(0, Vector2(30, 30))
	check(u.mode == "ask" and g.state == st, "касание мимо кнопок окно не закрывает и игре не достаётся")
	var r: Dictionary = u.layout()
	g._touch_down(0, r["later"].get_center())
	check(u.mode == "" and not u.active() and u.later_code == 25 and u.later_time == u.clock, "«Позже» — окно закрыто, версия 25 отложена")
	var cfg := ConfigFile.new()
	check(cfg.load(SAVE) == OK and int(cfg.get_value("update", "later_code", 0)) == 25, "«Позже» записано в save.cfg [update]")
	_tick(u)
	check(not u.node.visible, "окно спрятано")
	# та же версия в этот запуск и в следующие 3 дня — не спрашиваем
	u.asked = false
	_info(f, 25)
	_tick(u)
	check(not u.active(), "версия 25 отложена — не спрашиваем")
	# загрузка сохранения: «Позже» помнится
	var u2 = AppUpdate.new(g, null)
	u2.load_from(cfg)
	u2.clock = u.clock
	check(u2.later_code == 25 and u2.later_time == u.clock and u2.snoozed(25), "«Позже» читается из сохранения")
	u2.layer.queue_free()
	u.clock += 3 * DAY + 5
	_info(f, 25)
	_tick(u)
	check(u.mode == "ask", "через 3 дня — снова окно")
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not u.active() and u.later_time == u.clock, "«Назад» на телефоне = «Позже»")
	_info(f, 25)
	check(not u.active(), "в этом запуске окно второй раз не показываем")
	# новая версия — «Обновить»
	u.asked = false
	_info(f, 26)
	_tick(u)
	check(u.mode == "ask" and u.offer_code == 26, "другая версия — окно сразу")
	g._touch_down(0, u.layout()["now"].get_center())
	check(not u.active() and f.n("startFlexible") == 1 and u.started == "flexible", "«Обновить» — гибкое обновление Google Play")
	f.install_state.emit(AppUpdate.ST_DOWNLOADING, 40)
	check(u.progress == 40 and not u.active(), "загрузка в фоне — игра идёт, окна нет")
	f.update_downloaded.emit()
	_tick(u)
	check(u.mode == "ready" and u.node.visible, "скачано — окно «Обновление скачано — перезапустить?»")
	g._touch_down(0, u.layout()["later"].get_center())
	check(not u.active() and f.n("completeUpdate") == 0, "«Позже» в окне «скачано» — просто закрыть")
	# вернулись в игру: Play сообщает, что обновление скачано
	_info(f, 26, 0, AppUpdate.AVAIL_IN_PROGRESS, AppUpdate.ST_DOWNLOADED)
	_tick(u)
	check(u.mode == "ready", "после возврата в игру — снова «перезапустить?»")
	g._touch_down(0, u.layout()["restart"].get_center())
	check(not u.active() and f.n("completeUpdate") == 1, "«Перезапустить» — completeUpdate")
	# отказ в окне Google Play: больше не предлагаем в этом запуске
	u.started = "flexible"
	f.update_flow_result.emit("flexible", 0)
	check(u.started == "" and u.asked, "отказ в окне Play — до следующего запуска не спрашиваем")
	f.update_failed.emit("flow not started")
	check(not u.active(), "ошибка запуска обновления — тихо")
	# без флага FLEXIBLE в ответе — своё окно не показываем
	var f2 := FakePlay.new()
	var u3 = _fresh(f2)
	_info(f2, 30, 0, AppUpdate.AVAIL_UPDATE, 0, false, false)
	_tick(u3)
	check(not u3.active() and f2.n("startImmediate") == 0, "Play не разрешает обновление — ничего")


## Срочное обновление (приоритет >= 4): сразу IMMEDIATE, своего окна нет; отказ — игру не запираем.
func _urgent() -> void:
	var f := FakePlay.new()
	var u = _fresh(f)
	_home()
	_info(f, 40, 4)
	_tick(u)
	check(f.n("startImmediate") == 1 and not u.active() and not u.node.visible and u.pending == "", "приоритет 4 — срочное обновление Play без своего окна")
	_info(f, 40, 5)
	check(f.n("startImmediate") == 1, "второй раз не запускаем, пока идёт")
	f.update_flow_result.emit("immediate", 0)
	_info(f, 40, 5)
	check(f.n("startImmediate") == 1 and u.declined and not u.active(), "отказались — в этом запуске больше не запираем игру")
	var f2 := FakePlay.new()
	var u2 = _fresh(f2)
	_info(f2, 41, 3)
	_tick(u2)
	check(f2.n("startImmediate") == 0 and u2.mode == "ask", "приоритет 3 — обычное окно")
	u2.back()
	var f3 := FakePlay.new()
	var u3 = _fresh(f3)
	_info(f3, 42, 5, AppUpdate.AVAIL_UPDATE, 0, true, false)
	_tick(u3)
	check(f3.n("startImmediate") == 0 and u3.mode == "ask", "срочное не разрешено Play — обычное окно")
	u3.back()
	var f4 := FakePlay.new()
	var _u4 = _fresh(f4)
	_info(f4, 43, 5, AppUpdate.AVAIL_IN_PROGRESS, 0)
	check(f4.n("startImmediate") == 1, "прерванное срочное обновление продолжается")


## Окно ждёт спокойного главного экрана (не посреди уровня и не поверх других окон).
func _waits_for_calm() -> void:
	var f := FakePlay.new()
	var u = _fresh(f)
	g.state = g.State.PLAYING
	_info(f, 50)
	_tick(u)
	check(not u.active() and u.pending == "ask", "во время уровня окно ждёт")
	_home()
	g.tour.step = 0
	_tick(u)
	check(not u.active(), "идёт экскурсия по главному экрану — ждёт")
	g.tour.step = -1
	_tick(u)
	check(u.mode == "ask", "спокойный главный экран — окно")
	u.back()


## Тексты en/ru влезают в окно на экране 720×1280, окно и кнопки — в пределах экрана.
func _fits() -> void:
	var f := FakePlay.new()
	var u = _fresh(f)
	_home()
	var screen := Rect2(0, 0, g.W, 1280)
	for l in ["ru", "en"]:
		I18n.set_lang(l)
		for m in ["ask", "ready"]:
			u.mode = m
			var r: Dictionary = u.layout()
			check(screen.encloses(r["panel"]) and r["panel"].encloses(r["later"]) and r["panel"].encloses(r["now" if m == "ask" else "restart"]), "%s/%s: окно и кнопки на экране" % [l, m])
			check(not r["later"].intersects(r["now" if m == "ask" else "restart"]) and r["later"].size.y >= 80, "%s/%s: кнопки не слиплись, удобно нажимать" % [l, m])
			var tk := "upd_title" if m == "ask" else "upd_ready_title"
			var tr: Rect2 = r["title"]
			var tfs: int = u.fit_line(I18n.t(tk), 48, tr.size.x) if m == "ask" else u.fit_para(I18n.t(tk), 40, tr, 2)
			var title_ok: bool = tfs >= 34
			if m == "ready":
				title_ok = title_ok and g.font.get_multiline_string_size(I18n.t(tk), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, tfs).y <= tr.size.y
			check(title_ok, "%s/%s: заголовок крупный (%d) и целиком" % [l, m, tfs])
			var xr: Rect2 = r["text"]
			var xk := "upd_text" if m == "ask" else "upd_ready_text"
			var xfs: int = u.fit_para(I18n.t(xk), 30 if m == "ask" else 26, xr, 3 if m == "ask" else 2)
			var full: float = g.font.get_multiline_string_size(I18n.t(xk), HORIZONTAL_ALIGNMENT_CENTER, xr.size.x, xfs).y
			check(xfs >= 22 and full <= xr.size.y, "%s/%s: текст целиком (%d)" % [l, m, xfs])
			for bk in ["upd_later", "upd_now" if m == "ask" else "upd_restart"]:
				var bw: float = r["later"].size.x - 24
				check(u.fit_line(I18n.t(bk), 34, bw) >= 28, "%s/%s: кнопка «%s» без сильного сжатия" % [l, m, I18n.t(bk)])
	u.mode = ""
	I18n.set_lang("ru")
	check(I18n.t("upd_title") == "Вышло обновление!" and I18n.t("upd_now") == "Обновить" and I18n.t("upd_later") == "Позже", "ru: «Вышло обновление!», «Обновить», «Позже»")
	I18n.set_lang("en")
	check(I18n.t("upd_title") == "Update available!" and I18n.t("upd_now") == "Update" and I18n.t("upd_later") == "Later", "en: Update available!, Update, Later")
	I18n.set_lang("ru")
