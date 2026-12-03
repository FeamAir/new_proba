extends Node2D
## Cascado 0.23: холст окон бустеров (экран перед уровнем, карточки-награды, «Лавка Уха») — свой слой
## CanvasLayer (виден и над 3D-домом). Узел подставляется вместо узла игры в общие рисовалки значков
## (scripts/specials_draw.gd boost_icon, chest_icon, draw_pet...): у него есть font, t_total и _rbox,
## как у game.gd. Сам рисует то, что даёт painter (scripts/boost_ui.gd).

const W := 720.0
const TEXT := Color("#F4EEFF")
const DIM := Color("#A79BC9")
const ACCENT := Color("#FFB547")
const CRYSTAL_COL := Color("#9FF6FF")
const DARK_TEXT := Color("#2A1A0A")
const BTN := Color("#2A1A4F")

var g
var font: Font
var t_total := 0.0
var H := 1280.0
var painter: Callable
var sb := StyleBoxFlat.new()


func _draw() -> void:
	if painter.is_valid():
		painter.call()


func _rbox(r: Rect2, col: Color, radius: float) -> void:
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.draw(get_canvas_item(), r)


## Размер шрифта, при котором строка влезает в ширину w (не меньше 14).
func fit(s: String, w: float, size: int) -> int:
	while size > 14 and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
		size -= 1
	return size


func text(pos: Vector2, s: String, size: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos, s, align, width, size, col)


func ctext(cx: float, y: float, s: String, size: int, col: Color, width := 680.0) -> void:
	draw_string(font, Vector2(cx - width / 2.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)


## Строка по центру, ужатая по ширине
func ftext(cx: float, y: float, s: String, size: int, col: Color, width: float) -> void:
	ctext(cx, y, s, fit(s, width, size), col, width)


func shadow_text(cx: float, y: float, s: String, size: int, col: Color, width := 680.0) -> void:
	for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 3)]:
		draw_string(font, Vector2(cx - width / 2.0, y) + o, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(0.05, 0.03, 0.1, 0.8))
	ctext(cx, y, s, size, col, width)


func pill(r: Rect2, col: Color) -> void:
	_rbox(r, col, r.size.y / 2.0)


## Кнопка: primary — янтарная (главная). Возвращает r.
func button(r: Rect2, label: String, primary := false, size := 36, enabled := true) -> Rect2:
	var col: Color = ACCENT if primary else BTN
	if not enabled:
		col = Color(col, 0.45)
	if primary and enabled:
		_rbox(r.grow(5), Color(ACCENT, 0.22), 30)
	_rbox(r, col, minf(26.0, r.size.y / 2.0))
	_rbox(Rect2(r.position + Vector2(6, 4), Vector2(r.size.x - 12, r.size.y * 0.42)), Color(1, 1, 1, 0.08), minf(22.0, r.size.y / 2.0 - 4.0))
	var fs := fit(label, r.size.x - 24.0, size)
	text(Vector2(r.position.x, r.get_center().y + fs * 0.36), label, fs, DARK_TEXT if primary else TEXT, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	return r


## Осколок (как screens.gd shard_icon)
func shard_icon(c: Vector2, r: float, a := 1.0) -> void:
	draw_circle(c, r * 1.3, Color(0.62, 0.96, 1.0, 0.15 * a), true, -1.0, true)
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.62, -r * 0.3), c + Vector2(r * 0.4, r * 0.75),
		c + Vector2(-r * 0.4, r * 0.75), c + Vector2(-r * 0.62, -r * 0.3)])
	draw_colored_polygon(pts, Color(CRYSTAL_COL, a))
	var cl := pts.duplicate()
	cl.append(pts[0])
	draw_polyline(cl, Color(Color("#3A7FA0"), a), maxf(1.5, r * 0.12), true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.62, -r * 0.3), c + Vector2(0, -r * 0.05)]), Color(1, 1, 1, 0.65 * a))


## Счётчик осколков (пилюля) с правым краем right
func shards_pill(right: float, y: float, n: int) -> Rect2:
	var r := Rect2(right - 160, y, 160, 58)
	pill(r, Color(0.1, 0.06, 0.2, 0.9))
	shard_icon(r.position + Vector2(32, 29), 17)
	text(r.position + Vector2(58, 42), str(n), fit(str(n), 96, 34), CRYSTAL_COL)
	return r


## Кнопка «Назад» (стрелка), как screens.gd _back_button
func back_button(r: Rect2) -> Rect2:
	_rbox(r, BTN, 22)
	var c := r.get_center()
	draw_colored_polygon(PackedVector2Array([c + Vector2(-22, 0), c + Vector2(0, -18), c + Vector2(0, 18)]), TEXT)
	draw_rect(Rect2(c + Vector2(-2, -7), Vector2(24, 14)), TEXT)
	return r


func star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)


## Кристалл в камне (значок цели «освободи кристаллы»)
func crystal_icon(c: Vector2, s: float) -> void:
	_rbox(Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), Color("#4A3B6B"), s * 0.18)
	var r := s * 0.34
	var pts := PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(r, -r * 0.2), c + Vector2(0, r * 1.2), c + Vector2(-r, -r * 0.2)])
	draw_colored_polygon(pts, CRYSTAL_COL)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(r, -r * 0.2), c + Vector2(0, -r * 0.1)]), Color(1, 1, 1, 0.6))
