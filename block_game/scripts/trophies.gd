extends RefCounted
## Cascado 0.22: 2D-рисунки самоцветов залов и корон глав (до 0.22 здесь были кубки залов).
## Где рисуются: экран победы «Новый самоцвет!» / «Корона собрана!», кнопка «Короны» на экране «Дом»,
## полка славы в запасном 2D-доме, «Зал славы», окно ветерана и экран «Новая глава скоро» (scripts/trophy_ui.gd,
## scripts/chapter_ui.gd). 3D-короны на полке в доме — scripts/home3d/trophy_art3d.gd (тот же замысел).
## Всё рисуется кодом (без картинок).
##
## Корона главы: бархатная подушка, обруч и 10 зубцов (высокие и низкие через один); в каждом зубце — гнездо
## самоцвета. Самоцвет зала k вставлен в гнездо k (слева направо); пустое гнездо — тёмная лунка с ободком.
## Металл короны — свой у каждой главы (Chapters.crown_metal), цвета камней — Chapters.gem_color().
## Рисунок в своих координатах: высота 100 (y от -50 до 50), ширина ~100, центр (0, 0); draw переносит и масштабирует.

const Chapters := preload("res://scripts/chapters.gd")
const OUT := Color("#1E1236")
const SOCKETS := 10
## Подушка короны по главам (по кругу)
const CUSHIONS := [Color("#9A2488"), Color("#1F5E8C"), Color("#2E7D4F"), Color("#8C2A2A"), Color("#4B3A8C")]

static var _ci: CanvasItem
## Силуэт (глава не начата): всё рисуется одним цветом
static var _ghost := Color(0, 0, 0, 0)


## Цвет свечения самоцвета (лучи, рамка)
static func glow_color(gh: int) -> Color:
	return Chapters.gem_color(gh)


## Цвет свечения короны главы: металл с отблеском первого камня
static func crown_glow(ch: int) -> Color:
	return Chapters.crown_metal(ch).lerp(Chapters.gem_color(Chapters.gem_id(ch, 10)), 0.35)


# ---------- Самоцвет ----------

## Самоцвет gh (сквозной номер зала): c — центр, r — радиус в пикселях, t — время (блеск).
static func draw_gem(ci: CanvasItem, gh: int, c: Vector2, r: float, t: float, ghost := false, ghost_col := Color(1, 1, 1, 0.16)) -> void:
	if r < 1.0:
		return
	_ci = ci
	_ghost = ghost_col if ghost else Color(0, 0, 0, 0)
	_gem(c, r, Chapters.gem_color(gh), t, Chapters.hall_in_chapter(gh))
	_ghost = Color(0, 0, 0, 0)


## Гранёный камень: форма по номеру зала (круглый, овал, капля, сердце, квадрат — по кругу)
static func _gem(c: Vector2, r: float, col: Color, t: float, shape := 1) -> void:
	var pts := PackedVector2Array()
	var n := 8
	match (shape - 1) % 5:
		0:  # круглый бриллиант
			for i in n:
				var a := -PI / 2.0 + i * TAU / n
				pts.append(c + Vector2(cos(a), sin(a)) * r)
		1:  # изумрудная огранка (восьмиугольник-прямоугольник)
			var w := r * 0.82
			var h := r * 1.05
			var k := r * 0.32
			pts = PackedVector2Array([c + Vector2(-w + k, -h), c + Vector2(w - k, -h), c + Vector2(w, -h + k), c + Vector2(w, h - k),
				c + Vector2(w - k, h), c + Vector2(-w + k, h), c + Vector2(-w, h - k), c + Vector2(-w, -h + k)])
		2:  # капля
			for i in 10:
				var a := -PI / 2.0 + i * TAU / 10.0
				var rr := r * (1.0 + 0.32 * maxf(0.0, -sin(a)))
				pts.append(c + Vector2(cos(a) * r * 0.86, sin(a) * rr) + Vector2(0, r * 0.12))
		3:  # сердце
			for i in 16:
				var a := i * TAU / 16.0
				var x := 16.0 * pow(sin(a), 3.0)
				var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
				pts.append(c + Vector2(x, y) * (r / 16.0) + Vector2(0, r * 0.1))
		_:  # ромб-маркиз
			pts = PackedVector2Array([c + Vector2(0, -r * 1.15), c + Vector2(r * 0.55, -r * 0.5), c + Vector2(r * 0.85, 0), c + Vector2(r * 0.55, r * 0.5),
				c + Vector2(0, r * 1.15), c + Vector2(-r * 0.55, r * 0.5), c + Vector2(-r * 0.85, 0), c + Vector2(-r * 0.55, -r * 0.5)])
	_ci.draw_colored_polygon(pts, _c(col.darkened(0.2)))
	# грани: светлые сверху слева, тёмные снизу справа
	var m := pts.size()
	for i in m:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % m]
		var mid := (a + b) * 0.5
		var f := (mid - c).normalized().dot(Vector2(-0.6, -0.8))
		var fc := col.lightened(0.45 * maxf(f, 0.0)) if f > 0.0 else col.darkened(0.35 * -f)
		_ci.draw_colored_polygon(PackedVector2Array([a, b, c + (mid - c) * 0.45]), _c(fc))
	# площадка
	var tab := PackedVector2Array()
	for p in pts:
		tab.append(c + (p - c) * 0.45)
	_ci.draw_colored_polygon(tab, _c(col.lightened(0.18)))
	if _ghost.a > 0.0:
		_ci.draw_polyline(_closed(pts), _c(OUT), maxf(1.0, r * 0.08), true)
		return
	_ci.draw_polyline(_closed(pts), Color(OUT, 0.85), maxf(1.0, r * 0.1), true)
	# блик и искра
	_ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.55), c + Vector2(-r * 0.12, -r * 0.62), c + Vector2(-r * 0.35, -r * 0.2)]), Color(1, 1, 1, 0.75))
	var tw := pow(maxf(0.0, sin(t * 2.3 + float(shape) * 1.7)), 12.0)
	if tw > 0.02:
		_star(c + Vector2(r * 0.42, -r * 0.42), r * 0.55 * tw, Color(1, 1, 1, 0.9 * tw))


# ---------- Корона ----------

## Где гнездо k (1..10) короны с центром c и высотой s (пиксели) — для полёта самоцвета в корону
static func socket_pos(k: int, c: Vector2, s: float) -> Vector2:
	var u := s / 100.0
	return c + _socket(clampi(k, 1, SOCKETS)) * u


## Гнездо k в координатах рисунка
static func _socket(k: int) -> Vector2:
	var x := -36.0 + (k - 1) * 8.0
	var tall := k % 2 == 0
	return Vector2(x, (-17.0 if tall else -5.0) + _band_curve(x))


static func _socket_r() -> float:
	return 4.4


## Изгиб обруча (вид чуть сверху: середина передней кромки ниже краёв)
static func _band_curve(x: float) -> float:
	return 5.0 * (1.0 - pow(x / 42.0, 2.0))


## Корона главы ch: filled — сколько самоцветов вставлено (гнёзда 1..filled), c — центр, s — высота (пиксели),
## t — время. hide — номера гнёзд, которые пока пустые (самоцвет ещё летит); ghost — силуэт (глава не начата).
## pop — гнездо -> 0..1 (самоцвет «вскакивает» в гнездо: растёт с перелётом).
static func draw_crown(ci: CanvasItem, ch: int, filled: int, c: Vector2, s: float, t: float, ghost := false,
		ghost_col := Color(1, 1, 1, 0.16), hide := [], pop := {}) -> void:
	if s < 4.0:
		return
	_ci = ci
	_ghost = ghost_col if ghost else Color(0, 0, 0, 0)
	var u := s / 100.0
	ci.draw_set_transform(c, 0.0, Vector2(u, u))
	var metal := Chapters.crown_metal(ch)
	var cush: Color = CUSHIONS[(maxi(1, ch) - 1) % CUSHIONS.size()]
	# подушка с кисточками
	_poly(_ell(Vector2(0, 36), 49, 13, 30), cush)
	_poly(_ell(Vector2(-6, 32), 34, 6, 20), cush.lightened(0.15), false)
	for sx in [-1.0, 1.0]:
		var tp := Vector2(sx * 45, 40)
		_poly(_ell(tp, 3.2, 3.2, 10), metal)
		_poly(PackedVector2Array([tp + Vector2(-2, 2), tp + Vector2(2, 2), tp + Vector2(3.5, 11), tp + Vector2(-3.5, 11)]), metal.darkened(0.15))
	# задняя часть обруча (видна внутри)
	var back := PackedVector2Array()
	for i in 21:
		var x := lerpf(-42.0, 42.0, i / 20.0)
		back.append(Vector2(x, 8.0 - _band_curve(x) * 0.6))
	for i in range(20, -1, -1):
		var x := lerpf(-42.0, 42.0, i / 20.0)
		back.append(Vector2(x, 14.0 + _band_curve(x)))
	_poly(back, _metal(metal, 0.2).darkened(0.35), false)
	# зубцы (за обручем) с гнёздами
	for k in range(1, SOCKETS + 1):
		var sp := _socket(k)
		var tall := k % 2 == 0
		var top := sp.y - (13.0 if tall else 10.0)
		var base_y := 10.0 + _band_curve(sp.x)
		var tooth := PackedVector2Array([Vector2(sp.x - 4.6, base_y), Vector2(sp.x - 4.6, sp.y + 1.0), Vector2(sp.x - 2.0, top + 3.0),
			Vector2(sp.x, top), Vector2(sp.x + 2.0, top + 3.0), Vector2(sp.x + 4.6, sp.y + 1.0), Vector2(sp.x + 4.6, base_y)])
		_poly(tooth, _metal(metal, 0.45 + 0.1 * sin(k * 1.3)))
		# жемчужина на кончике
		_poly(_ell(Vector2(sp.x, top - 1.6), 2.0, 2.0, 10), Color("#FFF6E8") if not tall else metal.lightened(0.4))
	# обруч спереди
	var band := PackedVector2Array()
	for i in 25:
		var x := lerpf(-43.0, 43.0, i / 24.0)
		band.append(Vector2(x, 9.0 + _band_curve(x)))
	for i in range(24, -1, -1):
		var x := lerpf(-43.0, 43.0, i / 24.0)
		band.append(Vector2(x, 24.0 + _band_curve(x)))
	_poly(band, _metal(metal, 0.5))
	# блик и узор на обруче
	var hl := PackedVector2Array()
	for i in 25:
		var x := lerpf(-40.0, 40.0, i / 24.0)
		hl.append(Vector2(x, 12.0 + _band_curve(x)))
	if _ghost.a <= 0.0:
		ci.draw_polyline(hl, Color(1, 1, 1, 0.45), 1.6, true)
	for i in 9:
		var x := -32.0 + i * 8.0
		_poly(PackedVector2Array([Vector2(x, 17.5 + _band_curve(x) - 2.6), Vector2(x + 1.8, 17.5 + _band_curve(x)), Vector2(x, 17.5 + _band_curve(x) + 2.6),
			Vector2(x - 1.8, 17.5 + _band_curve(x))]), metal.lightened(0.35) if i % 2 == 0 else cush.lightened(0.2), false)
	# гнёзда и самоцветы
	var rr := _socket_r()
	for k in range(1, SOCKETS + 1):
		var sp := _socket(k)
		_poly(_ell(sp, rr + 1.3, rr + 1.3, 14), metal.darkened(0.25))
		var have := k <= filled and not hide.has(k)
		if have and _ghost.a <= 0.0:
			var e := 1.0
			if pop.has(k):
				var q: float = clampf(pop[k], 0.0, 1.0)
				e = 1.0 - pow(1.0 - q, 3.0) + sin(q * PI) * 0.35
			if e > 0.02:
				_gem(sp, rr * e, Chapters.gem_color(Chapters.gem_id(ch, k)), t, k)
		else:
			_poly(_ell(sp, rr, rr, 14), Color("#1A0F2E") if _ghost.a <= 0.0 else _ghost, false)
			if _ghost.a <= 0.0:
				ci.draw_arc(sp + Vector2(0, 0.6), rr - 0.8, PI * 1.1, PI * 1.9, 8, Color(1, 1, 1, 0.12), 0.9, true)
	ci.draw_set_transform(Vector2.ZERO)
	# корона собрана — искры
	if filled >= SOCKETS and _ghost.a <= 0.0 and hide.is_empty():
		for i in 4:
			var ph := fposmod(t * 0.5 + i * 0.25, 1.0)
			var p := c + Vector2((-30.0 + i * 20.0) * u, (-36.0 - ph * 14.0) * u)
			_star(p, 4.0 * u * sin(ph * PI), Color(1, 0.97, 0.8, sin(ph * PI)))
	_ghost = Color(0, 0, 0, 0)


## Лучи и сияние (экран победы, новый самоцвет / корона)
static func draw_rays(ci: CanvasItem, col: Color, c: Vector2, r: float, t: float, a := 1.0) -> void:
	if r < 4.0 or a <= 0.0:
		return
	for i in 14:
		var ang := t * 0.35 + i * TAU / 14.0
		var w := 0.11 if i % 2 == 0 else 0.07
		var rr := r * (1.0 if i % 2 == 0 else 0.8)
		var pts := PackedVector2Array([c, c + Vector2(cos(ang - w), sin(ang - w)) * rr, c + Vector2(cos(ang + w), sin(ang + w)) * rr])
		ci.draw_polygon(pts, PackedColorArray([Color(col.lightened(0.4), 0.5 * a), Color(col, 0.0), Color(col, 0.0)]))
	for i in 6:
		ci.draw_circle(c, r * (0.62 - i * 0.08), Color(col, 0.07 * a), true, -1.0, true)
	ci.draw_circle(c, r * 0.2, Color(1, 1, 1, 0.12 * a), true, -1.0, true)


## Медаль «Ветеран»: золотой круг со звездой на ленте; r — радиус (пиксели)
static func draw_medal(ci: CanvasItem, c: Vector2, r: float, t: float) -> void:
	_ci = ci
	_ghost = Color(0, 0, 0, 0)
	for sx in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(sx * r * 0.15, -r * 0.6), c + Vector2(sx * r * 0.85, -r * 1.75),
			c + Vector2(sx * r * 0.35, -r * 1.85), c + Vector2(-sx * r * 0.3, -r * 0.7)]), Color("#C0392B") if sx < 0 else Color("#2E86DE"))
	ci.draw_circle(c, r, Color("#B8862E"), true, -1.0, true)
	ci.draw_circle(c, r * 0.86, Color("#FFD36B"), true, -1.0, true)
	ci.draw_circle(c + Vector2(-r * 0.15, -r * 0.18), r * 0.5, Color(1, 1, 1, 0.18), true, -1.0, true)
	var st := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * TAU / 10.0
		st.append(c + Vector2(cos(a), sin(a)) * r * (0.62 if i % 2 == 0 else 0.27))
	ci.draw_colored_polygon(st, Color("#B8862E"))
	ci.draw_arc(c, r, 0, TAU, 32, OUT, maxf(1.0, r * 0.08), true)
	var tw := pow(maxf(0.0, sin(t * 1.7)), 10.0)
	if tw > 0.02:
		_star(c + Vector2(r * 0.55, -r * 0.55), r * 0.5 * tw, Color(1, 1, 1, tw))


# ---------- Общие приёмы ----------

static func _c(col: Color) -> Color:
	if _ghost.a > 0.0:
		return _ghost
	return col


## Металл с «наклоном» u (0 — тень, 1 — блик)
static func _metal(base: Color, u: float) -> Color:
	return base.darkened(0.25).lerp(base.lightened(0.25), clampf(u, 0.0, 1.0))


static func _ell(c: Vector2, rx: float, ry: float, n := 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := i * TAU / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


static func _poly(pts: PackedVector2Array, col: Color, outline := true) -> void:
	_ci.draw_colored_polygon(pts, _c(col))
	if outline:
		_ci.draw_polyline(_closed(pts), OUT if _ghost.a <= 0.0 else Color(_ghost, minf(1.0, _ghost.a * 2.0)), 1.1, true)


static func _star(c: Vector2, r: float, col: Color) -> void:
	if r < 0.5:
		return
	_ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.2, -r * 0.2), c + Vector2(r, 0), c + Vector2(r * 0.2, r * 0.2),
		c + Vector2(0, r), c + Vector2(-r * 0.2, r * 0.2), c + Vector2(-r, 0), c + Vector2(-r * 0.2, -r * 0.2)]), col)
