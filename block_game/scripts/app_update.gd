extends RefCounted
## Cascado 0.24: «Вышло обновление!» — Google Play In-App Updates.
##
## На главном экране игра один раз за запуск спрашивает Google Play, нет ли новой версии
## (Android-плагин addons/inapp_update, синглтон CascadoInAppUpdate). Если есть:
##  • приоритет обновления >= URGENT (задаётся при выкладке в Play) — сразу полноэкранное
##    обновление Google Play (IMMEDIATE), своего окна нет;
##  • иначе — своё окно «Вышло обновление!» с кнопками «Обновить» / «Позже».
##    «Обновить» — гибкое обновление (FLEXIBLE): Play скачивает новую версию в фоне, игра идёт;
##    когда скачано — маленькое окно «Обновление скачано — перезапустить?» (completeUpdate).
##    «Позже» — про эту же версию (versionCode) не спрашиваем SNOOZE_SEC (3 дня; [update] в save.cfg).
## Нет синглтона (APK не из Play-сборки, компьютер, тесты) или Play ответил ошибкой (нет сети,
## старые сервисы Play, приложение установлено не из Play) — ничего не происходит.
## Окно — свой слой CanvasLayer (видно и над 3D-домом); пока оно открыто, касания забирает оно.

const I18n := preload("res://scripts/i18n.gd")

const SINGLETON := "CascadoInAppUpdate"
const SNOOZE_SEC := 3 * 24 * 3600
const URGENT := 4                  # приоритет обновления в Play (0..5), с которого — срочное обновление

# Значения Google Play (com.google.android.play.core.install.model)
const AVAIL_UPDATE := 2            # UpdateAvailability.UPDATE_AVAILABLE
const AVAIL_IN_PROGRESS := 3       # UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS
const ST_PENDING := 1              # InstallStatus
const ST_DOWNLOADING := 2
const ST_INSTALLING := 3
const ST_DOWNLOADED := 11

const DARK_TEXT := Color("#2A1A0A")
const PANEL := Color("#2E1D58")

var g
var plugin: Object = null          # синглтон Play (или подделка в тестах); null — всё молчит
var layer: CanvasLayer
var node: Node2D
var mode := ""                     # "" — окна нет; "ask" — «Вышло обновление!»; "ready" — «скачано, перезапустить?»
var pending := ""                  # окно ждёт спокойного экрана (главный экран без других окон)
var offer_code := 0                # versionCode новой версии из ответа Play
var checked := false               # Play уже спрашивали в этом запуске
var asked := false                 # окно «Вышло обновление!» уже показывали в этом запуске
var started := ""                  # какое обновление запустили: "", "flexible", "immediate"
var declined := false              # срочное обновление отклонили в окне Play — в этом запуске больше не запускаем
var progress := -1                 # скачано, % (гибкое обновление), -1 — не качается
var later_code := 0                # «Позже»: для какой версии
var later_time := 0                # «Позже»: когда (секунды Unix)
var clock := -1                    # для тестов: подменённое «сейчас» (секунды Unix), -1 — настоящее
var t := 0.0
var rects := {}
var sb := StyleBoxFlat.new()


func _init(game, p: Object = null) -> void:
	g = game
	layer = CanvasLayer.new()
	layer.layer = 21  # над окнами notice_ui (20)
	node = Node2D.new()
	node.draw.connect(_draw)
	node.visible = false
	layer.add_child(node)
	g.add_child(layer)
	if p == null and Engine.has_singleton(SINGLETON):
		p = Engine.get_singleton(SINGLETON)
	attach(p)


## Подключить синглтон Play (в тестах — подделку с теми же сигналами и методами).
func attach(p: Object) -> void:
	plugin = p
	if p == null:
		return
	var links := {
		"update_info": _on_info,
		"update_downloaded": _on_downloaded,
		"install_state": _on_install_state,
		"update_check_failed": _on_failed,
		"update_failed": _on_failed,
		"update_flow_result": _on_flow_result,
	}
	for s in links:
		if p.has_signal(s) and not p.is_connected(s, links[s]):
			p.connect(s, links[s])


func available() -> bool:
	return plugin != null


func active() -> bool:
	return mode != ""


func now() -> int:
	return clock if clock >= 0 else int(Time.get_unix_time_from_system())


## «Позже» для версии code ещё действует (3 дня с later_time; часы назад — не действует).
static func is_snoozed(code: int, l_code: int, l_time: int, at: int) -> bool:
	return l_code > 0 and code == l_code and at >= l_time and at - l_time < SNOOZE_SEC


func snoozed(code: int) -> bool:
	return is_snoozed(code, later_code, later_time, now())


# ---------- Сохранение: [update] в user://save.cfg ----------

func load_from(cfg: ConfigFile) -> void:
	later_code = int(cfg.get_value("update", "later_code", 0))
	later_time = int(cfg.get_value("update", "later_time", 0))


func save_to(cfg: ConfigFile) -> void:
	if later_code > 0:
		cfg.set_value("update", "later_code", later_code)
		cfg.set_value("update", "later_time", later_time)


# ---------- Ответы Google Play ----------

func _call(method: String) -> void:
	if plugin != null and plugin.has_method(method):
		plugin.call(method)


func _on_info(avail: int, code: int, priority: int, _stale_days: int, flex_ok: bool, imm_ok: bool, status: int) -> void:
	if status == ST_DOWNLOADED:
		_want("ready")  # гибкое обновление уже скачано (и после перезапуска игры)
		return
	var urgent := priority >= URGENT and imm_ok
	if avail == AVAIL_IN_PROGRESS:
		if urgent and not status in [ST_PENDING, ST_DOWNLOADING, ST_INSTALLING]:
			_start_immediate()  # срочное обновление прервали — продолжить
		return
	if avail != AVAIL_UPDATE:
		return
	if urgent:
		_start_immediate()
		return
	if not flex_ok or asked or started != "" or snoozed(code):
		return
	offer_code = code
	_want("ask")


func _on_downloaded() -> void:
	progress = 100
	_want("ready")


func _on_install_state(status: int, percent: int) -> void:
	progress = percent if status in [ST_PENDING, ST_DOWNLOADING] else -1
	if status == ST_DOWNLOADED:
		_on_downloaded()


func _on_failed(_msg: String) -> void:
	pass  # Play недоступен — молча ничего не делаем


## Итог окна Google Play: -1 — согласились (RESULT_OK), иначе отказ или ошибка.
func _on_flow_result(kind: String, code: int) -> void:
	if code == -1 or kind != started:
		return
	started = ""  # «Обновить» в нашем окне больше не предлагаем до следующего запуска (asked)
	progress = -1
	if kind == "immediate":
		declined = true  # не запираем игру: срочное — снова при следующем запуске


func _start_immediate() -> void:
	if started == "immediate" or declined:
		return
	started = "immediate"
	pending = ""
	mode = ""
	_call("startImmediate")


# ---------- Окно ----------

## Спокойный момент: главный экран, дом построен, других окон и экскурсии нет.
func calm() -> bool:
	if g.state != g.State.HOME:
		return false
	if g.home3d and g.home3d.loading():
		return false
	for u in [g.notice_ui, g.chapter_ui, g.boost_ui, g.daily_ui]:
		if u and u.active():
			return false
	if g.tour.active() or (g.decor_ui and g.decor_ui.active):
		return false
	if g.trophy_ui and (g.trophy_ui.panel_open or g.trophy_ui.album_open):
		return false
	return true


func _want(m: String) -> void:
	if mode == m:
		return
	if m == "ready" or pending == "":
		pending = m  # «скачано» важнее «вышло»
	if mode == "":
		_show_pending()


func _show_pending() -> void:
	if pending == "" or not calm():
		return
	mode = pending
	pending = ""
	t = 0.0
	if mode == "ask":
		asked = true
	g.play("crystal", 1.3)


func update(delta: float) -> void:
	t += delta
	if plugin != null and not checked and g.state == g.State.HOME:
		checked = true
		_call("checkForUpdate")
	if mode == "" and pending != "":
		_show_pending()
	node.visible = mode != ""
	if node.visible:
		node.queue_redraw()


func tap(pos: Vector2) -> void:
	if t < 0.25:
		return  # защита от случайного двойного касания
	layout()
	if rects.get("now", Rect2()).has_point(pos):
		g.play("click")
		mode = ""
		if started == "":
			started = "flexible"
			progress = 0
			_call("startFlexible")
	elif rects.get("restart", Rect2()).has_point(pos):
		g.play("click")
		mode = ""
		g._save()
		_call("completeUpdate")
	elif rects.get("later", Rect2()).has_point(pos):
		back()


## «Позже» / «Назад» на телефоне.
func back() -> void:
	if mode == "ask":
		later_code = offer_code
		later_time = now()
		g._save()
	g.play("click", 0.9)
	mode = ""


# ---------- Рисование ----------

func _box(r: Rect2, col: Color, rad: float) -> void:
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.draw(node.get_canvas_item(), r)


## Размер шрифта, при котором строка s влезает в ширину width (не больше size).
func fit_line(s: String, size: int, width: float) -> int:
	var fs := size
	while fs > 14 and g.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


## Размер шрифта, при котором текст s в lines строк влезает в прямоугольник r.
func fit_para(s: String, size: int, r: Rect2, lines := 3) -> int:
	var fs := size
	while fs > 16 and g.font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, lines).y > r.size.y:
		fs -= 1
	return fs


func _text(cx: float, y: float, s: String, size: int, col: Color, width: float) -> void:
	var fs := fit_line(s, size, width)
	node.draw_string(g.font, Vector2(cx - width / 2.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, width, fs, col)


## Текст в несколько строк по центру прямоугольника r (шрифт уменьшается, пока не влезет).
func _para(r: Rect2, s: String, size: int, col: Color, lines := 3) -> void:
	var fs := fit_para(s, size, r, lines)
	var h: float = g.font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, lines).y
	node.draw_multiline_string(g.font, Vector2(r.position.x, r.get_center().y - h / 2.0 + g.font.get_ascent(fs)), s,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, lines, col)


func _button(name: String, label: String, primary: bool) -> void:
	var r: Rect2 = rects[name]
	if primary:
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		_box(r.grow(3 + 3 * pulse), Color(g.ACCENT, 0.25), 32)
	_box(r, g.ACCENT if primary else g.BTN, 28)
	_box(Rect2(r.position + Vector2(6, 4), Vector2(r.size.x - 12, r.size.y * 0.42)), Color(1, 1, 1, 0.1), 22)
	_text(r.get_center().x, r.get_center().y + 12, label, 34, DARK_TEXT if primary else g.TEXT, r.size.x - 24)


func _outline(r: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cs := [r.position + Vector2(r.size.x - rad, rad), r.position + r.size - Vector2(rad, rad),
		r.position + Vector2(rad, r.size.y - rad), r.position + Vector2(rad, rad)]
	for q in 4:
		for i in 7:
			var ang := -PI / 2.0 + q * PI / 2.0 + i * (PI / 2.0) / 6.0
			pts.append(cs[q] + Vector2(cos(ang), sin(ang)) * rad)
	pts.append(pts[0])
	return pts


## Кристалл со стрелкой «скачать» (знак обновления)
func _icon(c: Vector2, r: float) -> void:
	var bob := sin(t * 3.0) * 4.0
	c.y += bob
	node.draw_circle(c, r * 1.35, Color(g.ACCENT, 0.16))
	var pts := PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(r * 0.9, -r * 0.2), c + Vector2(0, r * 1.2), c + Vector2(-r * 0.9, -r * 0.2)])
	node.draw_colored_polygon(pts, g.CRYSTAL_COL)
	node.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c + Vector2(0, -r * 0.1)]), Color(1, 1, 1, 0.7))
	node.draw_colored_polygon(PackedVector2Array([pts[3], c + Vector2(0, -r * 0.1), pts[2]]), g.CRYSTAL_COL.darkened(0.25))
	var a := c + Vector2(r * 0.95, r * 0.75)
	node.draw_circle(a, r * 0.52, g.ACCENT)
	node.draw_line(a + Vector2(0, -r * 0.28), a + Vector2(0, r * 0.2), DARK_TEXT, 5.0)
	node.draw_colored_polygon(PackedVector2Array([a + Vector2(-r * 0.24, r * 0.06), a + Vector2(r * 0.24, r * 0.06), a + Vector2(0, r * 0.32)]), DARK_TEXT)


## Где окно и кнопки (без анимации появления): panel, later, now / restart, а также места текстов.
func layout() -> Dictionary:
	rects.clear()
	if mode == "":
		return rects
	var tall := 520.0 if mode == "ask" else 430.0
	var r := Rect2(28, g.H * 0.5 - tall * 0.5, g.W - 56, tall)
	rects["panel"] = r
	var bw := (r.size.x - 72) / 2.0
	var by := r.end.y - 112
	rects["later"] = Rect2(r.position.x + 24, by, bw, 84)
	rects[("now" if mode == "ask" else "restart")] = Rect2(r.position.x + 48 + bw, by, bw, 84)
	if mode == "ask":
		rects["title"] = Rect2(r.position.x + 30, r.position.y + 160, r.size.x - 60, 64)
		rects["text"] = Rect2(r.position.x + 36, r.position.y + 240, r.size.x - 72, 140)
	else:
		rects["title"] = Rect2(r.position.x + 30, r.position.y + 124, r.size.x - 60, 100)
		rects["text"] = Rect2(r.position.x + 36, r.position.y + 232, r.size.x - 72, 76)
	return rects


func _draw() -> void:
	layout()
	if mode == "":
		return
	var k := clampf(t / 0.2, 0.0, 1.0)
	node.draw_rect(Rect2(0, 0, g.W, g.H), Color(0.02, 0.01, 0.06, 0.72 * k))
	node.draw_set_transform(Vector2(0, (1.0 - k) * 40.0))  # окно чуть всплывает
	var r: Rect2 = rects["panel"]
	_box(r.grow(6), Color(0.02, 0.01, 0.06, 0.6), 40)
	_box(r, PANEL, 36)
	node.draw_polyline(_outline(r.grow(-2), 34), Color(g.ACCENT, 0.85), 3.0, true)
	var tr: Rect2 = rects["title"]
	if mode == "ask":
		_icon(Vector2(r.get_center().x, r.position.y + 92), 44)
		_text(tr.get_center().x, tr.end.y - 14, I18n.t("upd_title"), 48, g.TEXT, tr.size.x)
		_para(rects["text"], I18n.t("upd_text"), 30, g.DIM)
		_button("now", I18n.t("upd_now"), true)
	else:
		_icon(Vector2(r.get_center().x, r.position.y + 78), 34)
		_para(tr, I18n.t("upd_ready_title"), 40, g.TEXT, 2)
		_para(rects["text"], I18n.t("upd_ready_text"), 26, g.DIM, 2)
		_button("restart", I18n.t("upd_restart"), true)
	_button("later", I18n.t("upd_later"), false)
	node.draw_set_transform(Vector2.ZERO)
