extends RefCounted
## Cascado 0.22: окна глав (свой слой CanvasLayer — видно и над 3D-домом), scripts/chapters.gd:
##  • «veteran» — один раз после обновления сохранения, где пройдено больше 100 уровней: добрые слова,
##    собранная корона главы 1, медаль «Ветеран: N уровней» и подарок осколками (meta.notice_veteran,
##    meta.veteran_gift). Показывается на экране «Дом», когда дом построен и нет других окон.
##  • «end» — все готовые уровни пройдены (Chapters.is_content_end): «Новая глава скоро! А пока —
##    Бесконечные глубины». Кнопка «Бесконечные глубины» вызывает game.open_endless() (режим — отдельная
##    работа: game.start_endless_depths(); пока его нет — домой), «Домой» — закрыть.
## Окно забирает касания (game.gd _touch_down), «Назад» телефона закрывает его.

const I18n := preload("res://scripts/i18n.gd")
const Trophies := preload("res://scripts/trophies.gd")
const Chapters := preload("res://scripts/chapters.gd")

const DARK_TEXT := Color("#2A1A0A")
const PANEL := Color("#2E1D58")
const GOLD := Color("#FFD36B")

var g
var layer: CanvasLayer
var node: Node2D
var mode := ""        # "" — окна нет; "veteran" — подарок ветерану; "end" — «Новая глава скоро»
var t := 0.0
var rects := {}
var sb := StyleBoxFlat.new()


func _init(game) -> void:
	g = game
	layer = CanvasLayer.new()
	layer.layer = 21
	node = Node2D.new()
	node.draw.connect(_draw)
	layer.add_child(node)
	g.add_child(layer)
	node.visible = false


func active() -> bool:
	return mode != ""


## Экран «Новая глава скоро» (кнопка «Играть» в конце готовых уровней)
func open_end() -> void:
	mode = "end"
	t = 0.0
	if g.has_method("play"):
		g.play("levelup", 0.9, -6.0)


## Окно ветерана ждёт спокойного экрана: «Дом», дом построен, нет других окон и полки
func _calm() -> bool:
	if g.state != g.State.HOME:
		return false
	if g.home3d and g.home3d.loading():
		return false
	if g.notice_ui and (g.notice_ui.active() or g.notice_ui.hint_showing()):
		return false
	if g.tour and g.tour.active():
		return false
	if g.decor_ui and g.decor_ui.active:
		return false
	return true


func update(delta: float) -> void:
	if mode == "" and g.meta.notice_veteran and _calm():
		mode = "veteran"
		t = 0.0
		if g.has_method("play"):
			g.play("levelup", 1.1, -4.0)
	t += delta
	node.visible = mode != ""
	if node.visible:
		node.queue_redraw()


func tap(pos: Vector2) -> void:
	if t < 0.3:
		return  # защита от случайного двойного касания
	match mode:
		"veteran":
			if rects.get("ok", Rect2()).has_point(pos):
				back()
		"end":
			if rects.get("endless", Rect2()).has_point(pos):
				mode = ""
				g.play("click")
				g.open_endless()
			elif rects.get("home", Rect2()).has_point(pos):
				back()


## «Отлично» / «Домой» / «Назад» на телефоне: закрыть (окно ветерана больше не покажется)
func back() -> void:
	if mode == "veteran":
		g.meta.notice_veteran = false
		g._save()
		g.play("crystal")
	else:
		g.play("click", 0.9)
	mode = ""


# ---------- Рисование ----------

func _box(r: Rect2, col: Color, rad: float) -> void:
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.draw(node.get_canvas_item(), r)


## Текст по центру, ужимается по ширине (fit)
func _text(cx: float, y: float, s: String, size: int, col: Color, width := 600.0) -> void:
	node.draw_string(g.font, Vector2(cx - width / 2.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, width, fit(s, width, size), col)


func fit(s: String, w: float, size: int) -> int:
	var fs := size
	while fs > 14 and g.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs


## Несколько строк по центру: шрифт уменьшается, пока текст не влезет в высоту h (не больше lines строк)
func multiline_size(s: String, w: float, h: float, size: int, lines := 4) -> int:
	var fs := size
	while fs > 16 and (g.font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, lines).y > h \
			or _lines(s, w, fs) > lines):
		fs -= 1
	return fs


func _lines(s: String, w: float, fs: int) -> int:
	var one: float = g.font.get_height(fs)
	return int(round(g.font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, -1).y / maxf(1.0, one)))


func _multiline(r: Rect2, s: String, size: int, col: Color, lines := 4) -> void:
	var fs := multiline_size(s, r.size.x, r.size.y, size, lines)
	var hgt: float = g.font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, lines).y
	node.draw_multiline_string(g.font, Vector2(r.position.x, r.get_center().y - hgt / 2.0 + g.font.get_ascent(fs)), s,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, lines, col)


func _button(name: String, r: Rect2, label: String, primary: bool) -> void:
	rects[name] = r
	if primary:
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		_box(r.grow(3 + 3 * pulse), Color(g.ACCENT, 0.25), 32)
	_box(r, g.ACCENT if primary else g.BTN, 28)
	_box(Rect2(r.position + Vector2(6, 4), Vector2(r.size.x - 12, r.size.y * 0.42)), Color(1, 1, 1, 0.1), 22)
	_text(r.get_center().x, r.get_center().y + 12, label, 34, DARK_TEXT if primary else g.TEXT, r.size.x - 28)


func _shard(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r * 1.25), c + Vector2(r * 0.85, -r * 0.25), c + Vector2(0, r * 1.25), c + Vector2(-r * 0.85, -r * 0.25)])
	node.draw_colored_polygon(pts, g.CRYSTAL_COL)
	node.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c + Vector2(0, -r * 0.1)]), Color(1, 1, 1, 0.7))


func _draw() -> void:
	rects.clear()
	if mode == "":
		return
	var H: float = g.H
	var k := clampf(t / 0.2, 0.0, 1.0)
	node.draw_rect(Rect2(0, 0, g.W, H), Color(0.02, 0.01, 0.06, 0.78 * k))
	if mode == "veteran":
		_draw_veteran(H, k)
	else:
		_draw_end(H, k)


func _panel(r: Rect2) -> void:
	_box(r.grow(6), Color(0.02, 0.01, 0.06, 0.6), 40)
	_box(r, PANEL, 36)
	node.draw_polyline(_outline(r.grow(-2), 34), Color(g.ACCENT, 0.85), 3.0, true)


func _sparks(r: Rect2) -> void:
	for i in 10:
		var ph := fposmod(t * 0.5 + i / 10.0, 1.0)
		var p := Vector2(r.position.x + 40 + fposmod(i * 97.0, r.size.x - 80), r.end.y - 140 - ph * 300.0)
		var a := sin(ph * PI)
		var s := 6.0 * a
		if s < 0.5:
			continue  # слишком мелкая искра — многоугольник вырождается
		node.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.25, -s * 0.25), p + Vector2(s, 0), p + Vector2(s * 0.25, s * 0.25),
			p + Vector2(0, s), p + Vector2(-s * 0.25, s * 0.25), p + Vector2(-s, 0), p + Vector2(-s * 0.25, -s * 0.25)]), Color(1.0, 0.95, 0.7, a))


## Окно ветерана: «Спасибо, что ты с нами!», корона главы 1 собрана, медаль, подарок
func _draw_veteran(H: float, k: float) -> void:
	var r := Rect2(28, H * 0.5 - 520 + (1.0 - k) * 40.0, g.W - 56, 1040)
	rects["panel"] = r
	_panel(r)
	var cx := r.get_center().x
	_text(cx, r.position.y + 76, I18n.t("veteran_title"), 44, GOLD, r.size.x - 50)
	# корона главы 1 — все 10 самоцветов, с лучами
	var cc := Vector2(cx, r.position.y + 250)
	Trophies.draw_rays(node, Trophies.crown_glow(1), cc, 170, g.t_total, 0.9)
	Trophies.draw_crown(node, 1, 10, cc, 240, g.t_total)
	_text(cx, r.position.y + 410, Chapters.crown_name(1), 34, g.TEXT, r.size.x - 60)
	# медаль «Ветеран»
	var v: int = g.meta.veteran_levels
	var vt := I18n.t("veteran_badge") % [v, I18n.forms("levels_forms", v)]
	var vfs := fit(vt, r.size.x - 160, 32)
	var vw: float = g.font.get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x + 86.0
	var vr := Rect2(cx - vw / 2.0, r.position.y + 438, vw, 56)
	_box(vr, Color(0.35, 0.22, 0.05, 0.95), 28)
	Trophies.draw_medal(node, vr.position + Vector2(32, 30), 17, g.t_total)
	node.draw_string(g.font, Vector2(vr.position.x + 60, vr.position.y + 39), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, GOLD)
	# добрые слова
	var body := I18n.t("veteran_text") % [v, I18n.forms("levels_forms", v)]
	_multiline(Rect2(r.position.x + 36, r.position.y + 510, r.size.x - 72, 250), body, 30, g.TEXT, 6)
	# подарок
	var gift: int = g.meta.veteran_gift
	if gift > 0:
		var label := I18n.t("veteran_gift") % [gift, I18n.forms("shards_forms", gift)]
		var fs := fit(label, 500, 34)
		var w: float = g.font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x0: float = cx - (w + 44) / 2.0
		var cy := r.position.y + 810
		_box(Rect2(x0 - 22, cy - 40, w + 88, 60), Color(0.08, 0.04, 0.16, 0.9), 30)
		_shard(Vector2(x0 + 12, cy - 10), 13)
		node.draw_string(g.font, Vector2(x0 + 40, cy + 2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, g.CRYSTAL_COL)
	_button("ok", Rect2(cx - 200, r.end.y - 110, 400, 80), I18n.t("veteran_ok"), true)
	_sparks(r)


## «Новая глава скоро! А пока — Бесконечные глубины»
func _draw_end(H: float, k: float) -> void:
	var r := Rect2(28, H * 0.5 - 470 + (1.0 - k) * 40.0, g.W - 56, 940)
	rects["panel"] = r
	_panel(r)
	var cx := r.get_center().x
	var next_ch := Chapters.chapter_of(Chapters.last_level() + 1)
	var done_ch := maxi(1, next_ch - 1)
	_text(cx, r.position.y + 80, I18n.t("end_title"), 46, GOLD, r.size.x - 50)
	# собранная корона прошлой главы и силуэт следующей
	var c1 := Vector2(cx - 130, r.position.y + 250)
	var c2 := Vector2(cx + 140, r.position.y + 262)
	Trophies.draw_rays(node, Trophies.crown_glow(done_ch), c1, 140, g.t_total, 0.8)
	Trophies.draw_crown(node, done_ch, Chapters.chapter_gems(done_ch, g.max_level), c1, 200, g.t_total)
	Trophies.draw_crown(node, next_ch, 0, c2, 170, g.t_total, true, Color(0.8, 0.78, 1.0, 0.22))
	var q := I18n.t("chapter_soon_short")
	_box(Rect2(c2.x - 70, c2.y + 74, 140, 40), Color(0.5, 0.45, 0.65, 0.85), 14)
	_text(c2.x, c2.y + 102, q, 24, g.TEXT, 130)
	_text(cx, r.position.y + 420, Chapters.chapter_title(next_ch), 32, g.TEXT, r.size.x - 60)
	var body := I18n.t("end_text") % Chapters.chapter_name(done_ch)
	_multiline(Rect2(r.position.x + 36, r.position.y + 450, r.size.x - 72, 230), body, 30, g.TEXT, 5)
	_button("endless", Rect2(cx - 260, r.end.y - 230, 520, 100), I18n.t("end_endless"), true)
	_button("home", Rect2(cx - 180, r.end.y - 112, 360, 80), I18n.t("home"), false)
	_sparks(r)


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
