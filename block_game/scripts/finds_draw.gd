extends RefCounted
## Cascado 0.23: рисунки находок (scripts/finds.gd) — процедурно, без картинок: окаменелости, ракушки,
## кристаллы, старинные монеты, жучки. draw(ci, id, c, s, sil): c — центр, s — размер (ширина значка),
## sil — силуэт (ещё не найдена: всё одним тёмным цветом, без бликов).

const SIL := Color(0.2, 0.15, 0.34, 1.0)
const SIL_EDGE := Color(0.32, 0.26, 0.5, 1.0)

static var _sil := false
static var _ci: CanvasItem


static func _c(col: Color) -> Color:
	return SIL if _sil else col


static func _hl(a := 0.6) -> Color:
	return Color(1, 1, 1, 0.0 if _sil else a)


static func _oval(c: Vector2, rx: float, ry: float, rot := 0.0, n := 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := i * TAU / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts


static func _poly(pts: PackedVector2Array, col: Color) -> void:
	_ci.draw_colored_polygon(pts, _c(col))


static func _line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	_ci.draw_line(a, b, _c(col) if col.a > 0.0 else col, w, true)


static func _circ(c: Vector2, r: float, col: Color) -> void:
	_ci.draw_circle(c, r, _c(col), true, -1.0, true)


static func _outline(pts: PackedVector2Array, col: Color, w: float) -> void:
	var p := pts.duplicate()
	p.append(pts[0])
	_ci.draw_polyline(p, SIL_EDGE if _sil else col, w, true)


## Нарисовать находку id.
static func draw(ci: CanvasItem, id: String, c: Vector2, s: float, sil := false, t := 0.0) -> void:
	_ci = ci
	_sil = sil
	var u := s * 0.5
	match id:
		"ammonite": _ammonite(c, u)
		"trilobite": _trilobite(c, u)
		"fern": _fern(c, u)
		"tooth": _tooth(c, u)
		"stone_fish": _stone_fish(c, u)
		"amber_fly": _amber_fly(c, u)
		"scallop": _scallop(c, u)
		"snail": _snail(c, u)
		"conch": _conch(c, u)
		"cowrie": _cowrie(c, u)
		"starfish": _starfish(c, u)
		"pearl": _pearl(c, u)
		"quartz": _quartz(c, u)
		"amethyst": _amethyst(c, u)
		"rose": _rose(c, u)
		"geode": _geode(c, u)
		"emerald": _emerald(c, u)
		"moonstone": _moonstone(c, u, t)
		"copper": _coin(c, u, Color("#D07A3C"), "leaf")
		"holed": _coin(c, u, Color("#C9A24A"), "hole")
		"silver_moon": _coin(c, u, Color("#D9E2F0"), "moon")
		"square": _square_coin(c, u)
		"owl_coin": _coin(c, u, Color("#E8C86A"), "owl")
		"sun_gold": _coin(c, u, Color("#FFC93C"), "sun", t)
		"ladybug": _bug(c, u, Color("#FF4D4D"), "dots")
		"stag": _bug(c, u, Color("#8A5230"), "horns")
		"scarab": _bug(c, u, Color("#2FBF71"), "sheen")
		"blue_bug": _bug(c, u, Color("#3F7FFF"), "stripes")
		"glowbug": _bug(c, u, Color("#5A4A3A"), "glow", t)
		"golden_bug": _bug(c, u, Color("#FFC93C"), "gold", t)
	_sil = false


## Значок набора (для заголовков альбома): первая находка набора.
static func draw_set_icon(ci: CanvasItem, set_id: String, c: Vector2, s: float) -> void:
	const F := preload("res://scripts/finds.gd")
	draw(ci, F.ITEMS[set_id][0], c, s)


## Мешочек с «?» — находка-сюрприз (награда ещё впереди).
static func draw_mystery(ci: CanvasItem, c: Vector2, s: float, t := 0.0) -> void:
	_ci = ci
	_sil = false
	var u := s * 0.5
	var bob := sin(t * 3.0) * u * 0.04
	c.y += bob
	_poly(_oval(c + Vector2(0, u * 0.2), u * 0.72, u * 0.66), Color("#B07A48"))
	_poly(PackedVector2Array([c + Vector2(-u * 0.36, -u * 0.5), c + Vector2(u * 0.36, -u * 0.5), c + Vector2(u * 0.18, -u * 0.3), c + Vector2(-u * 0.18, -u * 0.3)]), Color("#B07A48"))
	_poly(_oval(c + Vector2(0, -u * 0.62), u * 0.4, u * 0.14), Color("#C99560"))
	_line(c + Vector2(-u * 0.26, -u * 0.36), c + Vector2(u * 0.26, -u * 0.36), Color("#FF5A7A"), u * 0.1)
	var f: Font = ThemeDB.fallback_font
	var fs := int(u * 0.9)
	var w := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(f, c + Vector2(-w / 2.0, u * 0.5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#FFE9C2"))


# ---------- Окаменелости ----------

static func _ammonite(c: Vector2, u: float) -> void:
	_poly(_oval(c, u * 0.86, u * 0.82), Color("#C98F55"))
	_poly(_oval(c + Vector2(-u * 0.05, -u * 0.04), u * 0.76, u * 0.72), Color("#E0B27A"))
	var pts := PackedVector2Array()
	for i in 60:
		var a := i * 0.3
		var r := u * 0.07 + a * u * 0.038
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	_ci.draw_polyline(pts, _c(Color("#8E5A2E")), maxf(2.0, u * 0.07), true)
	for i in 10:
		var a := i * TAU / 10.0
		_line(c + Vector2(cos(a), sin(a)) * u * 0.5, c + Vector2(cos(a), sin(a)) * u * 0.72, Color("#A86F3E"), maxf(1.5, u * 0.04))
	if not _sil:
		_ci.draw_circle(c + Vector2(-u * 0.38, -u * 0.38), u * 0.1, Color(1, 1, 1, 0.35), true, -1.0, true)


static func _trilobite(c: Vector2, u: float) -> void:
	_poly(_oval(c + Vector2(0, u * 0.08), u * 0.56, u * 0.82), Color("#9C8468"))
	_poly(_oval(c + Vector2(0, -u * 0.52), u * 0.62, u * 0.32), Color("#B49A7C"))
	_poly(_oval(c + Vector2(0, u * 0.1), u * 0.18, u * 0.7), Color("#C9B293"))
	for k in 6:
		var y := c.y - u * 0.2 + k * u * 0.15
		var w := u * (0.5 - k * 0.04)
		_line(Vector2(c.x - w, y), Vector2(c.x + w, y), Color("#6E5A44"), maxf(1.5, u * 0.05))
	if not _sil:
		_circ(c + Vector2(-u * 0.25, -u * 0.55), u * 0.07, Color("#3A2E22"))
		_circ(c + Vector2(u * 0.25, -u * 0.55), u * 0.07, Color("#3A2E22"))


static func _fern(c: Vector2, u: float) -> void:
	_poly(_oval(c, u * 0.9, u * 0.72, -0.2), Color("#8C8378"))
	_poly(_oval(c + Vector2(-u * 0.04, -u * 0.04), u * 0.8, u * 0.62, -0.2), Color("#A99C8C"))
	var a := c + Vector2(-u * 0.5, u * 0.42)
	var b := c + Vector2(u * 0.5, -u * 0.4)
	_line(a, b, Color("#5F574E"), maxf(2.0, u * 0.06))
	for k in 7:
		var p := a.lerp(b, 0.12 + k * 0.12)
		var l := u * (0.32 - k * 0.03)
		_line(p, p + Vector2(-0.45, -0.9).normalized() * l, Color("#6B6258"), maxf(1.5, u * 0.05))
		_line(p, p + Vector2(0.9, 0.45).normalized() * l, Color("#6B6258"), maxf(1.5, u * 0.05))


static func _tooth(c: Vector2, u: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-u * 0.42, u * 0.15), c + Vector2(-u * 0.32, -u * 0.25), c + Vector2(-u * 0.05, -u * 0.62),
		c + Vector2(u * 0.18, -u * 0.86), c + Vector2(u * 0.26, -u * 0.5), c + Vector2(u * 0.4, u * 0.15)])
	_poly(PackedVector2Array([c + Vector2(-u * 0.44, u * 0.1), c + Vector2(u * 0.42, u * 0.1), c + Vector2(u * 0.3, u * 0.82), c + Vector2(-u * 0.28, u * 0.82)]), Color("#B9875A"))
	_poly(pts, Color("#F3E9D2"))
	_outline(pts, Color("#C9B48E"), maxf(1.5, u * 0.05))
	if not _sil:
		_line(c + Vector2(-u * 0.15, -u * 0.1), c + Vector2(u * 0.05, -u * 0.5), Color(1, 1, 1, 0.8), u * 0.07)


static func _stone_fish(c: Vector2, u: float) -> void:
	_poly(_oval(c, u * 0.92, u * 0.66), Color("#7F8A90"))
	_poly(_oval(c + Vector2(-u * 0.03, -u * 0.03), u * 0.84, u * 0.58), Color("#9EA9AE"))
	var col := Color("#4E585E")
	_line(c + Vector2(-u * 0.4, 0), c + Vector2(u * 0.42, 0), col, maxf(2.0, u * 0.06))
	for k in 5:
		var x := c.x - u * 0.25 + k * u * 0.14
		_line(Vector2(x, c.y - u * 0.25), Vector2(x, c.y + u * 0.25), col, maxf(1.5, u * 0.04))
	_poly(_oval(c + Vector2(-u * 0.52, 0), u * 0.16, u * 0.2), col)
	_poly(PackedVector2Array([c + Vector2(u * 0.42, 0), c + Vector2(u * 0.68, -u * 0.24), c + Vector2(u * 0.68, u * 0.24)]), col)
	if not _sil:
		_circ(c + Vector2(-u * 0.55, -u * 0.04), u * 0.05, Color("#C9D2D6"))


static func _amber_fly(c: Vector2, u: float) -> void:
	var drop := PackedVector2Array()
	for i in 28:
		var a := i * TAU / 28.0
		var r := u * 0.72
		var p := Vector2(cos(a) * r * 0.8, sin(a) * r)
		if sin(a) < -0.3:
			p.x *= 0.6 + 0.4 * (1.0 + sin(a))
		drop.append(c + p + Vector2(0, u * 0.1))
	_poly(drop, Color("#E8901E"))
	_poly(_oval(c + Vector2(0, u * 0.12), u * 0.5, u * 0.58), Color("#F5B23A"))
	if not _sil:
		var bc := c + Vector2(0, u * 0.1)
		for sx in [-1.0, 1.0]:
			_ci.draw_colored_polygon(_oval(bc + Vector2(sx * u * 0.22, -u * 0.1), u * 0.22, u * 0.08, sx * 0.3), Color(1, 1, 1, 0.55))
			_ci.draw_colored_polygon(_oval(bc + Vector2(sx * u * 0.2, u * 0.05), u * 0.18, u * 0.07, -sx * 0.3), Color(1, 1, 1, 0.45))
		_ci.draw_line(bc + Vector2(0, -u * 0.25), bc + Vector2(0, u * 0.4), Color("#5A2E0A"), u * 0.07, true)
		_ci.draw_circle(bc + Vector2(0, -u * 0.27), u * 0.07, Color("#5A2E0A"), true, -1.0, true)
		_ci.draw_circle(c + Vector2(-u * 0.25, -u * 0.35), u * 0.09, Color(1, 1, 1, 0.5), true, -1.0, true)


# ---------- Ракушки ----------

static func _scallop(c: Vector2, u: float) -> void:
	var hinge := c + Vector2(0, u * 0.62)
	var pts := PackedVector2Array([hinge])
	for i in 13:
		var a := PI + 0.25 + i * (PI - 0.5) / 12.0
		var r := u * (1.12 + 0.06 * (i % 2))
		pts.append(hinge + Vector2(cos(a), sin(a)) * r)
	_poly(pts, Color("#FF8FB8"))
	for i in 7:
		var a := PI + 0.4 + i * (PI - 0.8) / 6.0
		_line(hinge, hinge + Vector2(cos(a), sin(a)) * u * 1.05, Color("#E0628F"), maxf(1.5, u * 0.05))
	_poly(PackedVector2Array([hinge + Vector2(-u * 0.32, -u * 0.08), hinge + Vector2(u * 0.32, -u * 0.08), hinge + Vector2(u * 0.22, u * 0.18), hinge + Vector2(-u * 0.22, u * 0.18)]), Color("#F06A9A"))
	if not _sil:
		_ci.draw_circle(c + Vector2(-u * 0.3, -u * 0.2), u * 0.1, Color(1, 1, 1, 0.45), true, -1.0, true)


static func _snail(c: Vector2, u: float) -> void:
	_poly(_oval(c, u * 0.82, u * 0.78), Color("#E8A55A"))
	_poly(_oval(c + Vector2(-u * 0.04, -u * 0.04), u * 0.72, u * 0.68), Color("#F5C27A"))
	var pts := PackedVector2Array()
	for i in 50:
		var a := -i * 0.32
		var r := u * 0.04 + i * u * 0.0135
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	_ci.draw_polyline(pts, _c(Color("#B8702E")), maxf(2.0, u * 0.08), true)
	if not _sil:
		_ci.draw_circle(c + Vector2(-u * 0.32, -u * 0.36), u * 0.1, Color(1, 1, 1, 0.5), true, -1.0, true)


static func _conch(c: Vector2, u: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-u * 0.12, -u * 0.92), c + Vector2(u * 0.3, -u * 0.4), c + Vector2(u * 0.62, u * 0.1),
		c + Vector2(u * 0.42, u * 0.72), c + Vector2(-u * 0.1, u * 0.86), c + Vector2(-u * 0.56, u * 0.4), c + Vector2(-u * 0.42, -u * 0.3)])
	_poly(pts, Color("#F7A070"))
	for k in 4:
		var y := c.y - u * 0.55 + k * u * 0.3
		_line(Vector2(c.x - u * (0.2 + k * 0.08), y), Vector2(c.x + u * (0.15 + k * 0.1), y + u * 0.12), Color("#D9734A"), maxf(1.5, u * 0.05))
	_poly(_oval(c + Vector2(u * 0.06, u * 0.36), u * 0.24, u * 0.36, 0.3), Color("#FFC2D0"))
	for p in [Vector2(u * 0.32, -u * 0.3), Vector2(u * 0.55, u * 0.12), Vector2(-u * 0.44, -u * 0.18)]:
		_poly(PackedVector2Array([c + p + Vector2(-u * 0.07, 0), c + p + Vector2(u * 0.07, 0), c + p + Vector2(p.x * 0.35, -u * 0.18)]), Color("#E8875A"))


static func _cowrie(c: Vector2, u: float) -> void:
	_poly(_oval(c, u * 0.62, u * 0.86), Color("#E9D6B4"))
	_poly(_oval(c + Vector2(-u * 0.05, -u * 0.06), u * 0.52, u * 0.74), Color("#F4E6CC"))
	if not _sil:
		for p in [Vector2(-0.25, -0.45), Vector2(0.18, -0.3), Vector2(-0.3, 0.05), Vector2(0.28, 0.15), Vector2(-0.1, 0.45), Vector2(0.05, -0.62)]:
			_ci.draw_circle(c + p * u, u * 0.08, Color("#B9854E"), true, -1.0, true)
	_line(c + Vector2(u * 0.06, -u * 0.7), c + Vector2(u * 0.06, u * 0.7), Color("#8A5E36"), maxf(2.0, u * 0.08))
	for k in 6:
		var y := c.y - u * 0.5 + k * u * 0.2
		_line(Vector2(c.x - u * 0.04, y), Vector2(c.x + u * 0.16, y), Color("#8A5E36"), maxf(1.0, u * 0.03))


static func _starfish(c: Vector2, u: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var r := u * (0.92 if i % 2 == 0 else 0.4)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	_poly(pts, Color("#FF8A5C"))
	_outline(pts, Color("#E0603A"), maxf(1.5, u * 0.05))
	if not _sil:
		for i in 5:
			var a := -PI / 2.0 + i * TAU / 5.0
			for k in 2:
				_ci.draw_circle(c + Vector2(cos(a), sin(a)) * u * (0.3 + k * 0.25), u * 0.05, Color("#FFD0B8"), true, -1.0, true)
		_ci.draw_circle(c + Vector2(-u * 0.12, -u * 0.05), u * 0.05, Color("#3A2020"), true, -1.0, true)
		_ci.draw_circle(c + Vector2(u * 0.12, -u * 0.05), u * 0.05, Color("#3A2020"), true, -1.0, true)


static func _pearl(c: Vector2, u: float) -> void:
	var hinge := c + Vector2(0, u * 0.3)
	var top := PackedVector2Array([hinge])
	for i in 11:
		var a := PI + 0.2 + i * (PI - 0.4) / 10.0
		top.append(hinge + Vector2(cos(a) * u * 0.9, sin(a) * u * 1.0))
	_poly(top, Color("#B9A2E0"))
	_poly(_oval(c + Vector2(0, u * 0.48), u * 0.86, u * 0.36), Color("#9C84C8"))
	_poly(_oval(c + Vector2(0, u * 0.4), u * 0.7, u * 0.24), Color("#E7DCF7"))
	_circ(c + Vector2(0, u * 0.22), u * 0.26, Color("#FFF8F0"))
	if not _sil:
		_ci.draw_circle(c + Vector2(-u * 0.08, u * 0.14), u * 0.08, Color(1, 1, 1, 0.95), true, -1.0, true)
		_ci.draw_circle(c + Vector2(0, u * 0.22), u * 0.36, Color(1, 0.95, 1, 0.15), true, -1.0, true)


# ---------- Кристаллы ----------

static func _prism(base: Vector2, w: float, h: float, tilt: float, col: Color) -> void:
	var up := Vector2(0, -1).rotated(tilt)
	var rt := Vector2(1, 0).rotated(tilt)
	var pts := PackedVector2Array([base - rt * w, base - rt * w + up * h, base + up * (h + w * 1.1), base + rt * w + up * h, base + rt * w])
	_poly(pts, col)
	_poly(PackedVector2Array([base, base + up * h, base + up * (h + w * 1.1), base + rt * w + up * h, base + rt * w]), col.darkened(0.18))
	if not _sil:
		_ci.draw_line(base - rt * w * 0.5 + up * h * 0.15, base - rt * w * 0.5 + up * h * 0.85, Color(1, 1, 1, 0.6), maxf(1.5, w * 0.25), true)


static func _quartz(c: Vector2, u: float) -> void:
	_poly(_oval(c + Vector2(0, u * 0.66), u * 0.8, u * 0.2), Color("#6E6480"))
	_prism(c + Vector2(-u * 0.34, u * 0.62), u * 0.18, u * 0.7, -0.35, Color("#DDEBFF"))
	_prism(c + Vector2(u * 0.36, u * 0.62), u * 0.16, u * 0.6, 0.4, Color("#DDEBFF"))
	_prism(c + Vector2(0, u * 0.66), u * 0.24, u * 1.0, 0.0, Color("#F2F8FF"))


static func _amethyst(c: Vector2, u: float) -> void:
	_poly(_oval(c + Vector2(0, u * 0.42), u * 0.92, u * 0.46), Color("#7A6E86"))
	_poly(_oval(c + Vector2(0, u * 0.3), u * 0.74, u * 0.3), Color("#5A3E8C"))
	for k in 7:
		var x := -0.6 + k * 0.2
		var h := u * (0.45 + 0.35 * (1.0 - absf(x) / 0.7))
		_prism(c + Vector2(x * u, u * 0.36), u * 0.1, h, x * 0.6, Color("#A77BFF") if k % 2 == 0 else Color("#8B5CF0"))


static func _rose(c: Vector2, u: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-u * 0.7, u * 0.1), c + Vector2(-u * 0.45, -u * 0.55), c + Vector2(u * 0.1, -u * 0.78),
		c + Vector2(u * 0.68, -u * 0.35), c + Vector2(u * 0.75, u * 0.3), c + Vector2(u * 0.2, u * 0.75), c + Vector2(-u * 0.45, u * 0.6)])
	_poly(pts, Color("#FF9EBB"))
	_poly(PackedVector2Array([c + Vector2(-u * 0.45, -u * 0.55), c + Vector2(u * 0.1, -u * 0.78), c + Vector2(u * 0.68, -u * 0.35), c + Vector2(u * 0.05, -u * 0.1)]), Color("#FFC2D3"))
	_poly(PackedVector2Array([c + Vector2(u * 0.05, -u * 0.1), c + Vector2(u * 0.75, u * 0.3), c + Vector2(u * 0.2, u * 0.75)]), Color("#F07AA0"))
	if not _sil:
		_ci.draw_circle(c + Vector2(-u * 0.2, -u * 0.4), u * 0.09, Color(1, 1, 1, 0.7), true, -1.0, true)


static func _geode(c: Vector2, u: float) -> void:
	var rough := PackedVector2Array()
	for i in 18:
		var a := i * TAU / 18.0
		rough.append(c + Vector2(cos(a), sin(a)) * u * (0.86 + 0.06 * sin(i * 2.3)))
	_poly(rough, Color("#8A6A4E"))
	_poly(_oval(c, u * 0.68, u * 0.68), Color("#F2EEF8"))
	_poly(_oval(c, u * 0.56, u * 0.56), Color("#4E7BD8"))
	for i in 12:
		var a := i * TAU / 12.0
		var b := c + Vector2(cos(a), sin(a)) * u * 0.56
		var d := Vector2(cos(a), sin(a))
		_poly(PackedVector2Array([b + d.orthogonal() * u * 0.1, b - d.orthogonal() * u * 0.1, b - d * u * 0.3]), Color("#7FB0FF") if i % 2 == 0 else Color("#5E90F0"))
	_circ(c, u * 0.14, Color("#2E4A9A"))


static func _emerald(c: Vector2, u: float) -> void:
	var w := u * 0.62
	var h := u * 0.8
	var k := u * 0.22
	var outer := PackedVector2Array([c + Vector2(-w + k, -h), c + Vector2(w - k, -h), c + Vector2(w, -h + k), c + Vector2(w, h - k),
		c + Vector2(w - k, h), c + Vector2(-w + k, h), c + Vector2(-w, h - k), c + Vector2(-w, -h + k)])
	_poly(outer, Color("#1FA86A"))
	var inner := PackedVector2Array()
	for p in outer:
		inner.append(c + (p - c) * 0.62)
	_poly(inner, Color("#3DDC97"))
	for i in 8:
		_line(outer[i], inner[i], Color("#128A52"), maxf(1.0, u * 0.03))
	if not _sil:
		_ci.draw_line(inner[0] + Vector2(u * 0.05, u * 0.1), inner[7] + Vector2(u * 0.1, u * 0.3), Color(1, 1, 1, 0.6), u * 0.08, true)


static func _moonstone(c: Vector2, u: float, t: float) -> void:
	if not _sil:
		_ci.draw_circle(c, u * 0.95, Color(0.7, 0.8, 1.0, 0.12 + 0.06 * sin(t * 2.0)), true, -1.0, true)
	_poly(_oval(c, u * 0.62, u * 0.82), Color("#C9D4F0"))
	_poly(_oval(c + Vector2(-u * 0.04, -u * 0.05), u * 0.52, u * 0.72), Color("#E6EEFF"))
	if not _sil:
		var sh := 0.5 + 0.5 * sin(t * 1.5)
		_ci.draw_colored_polygon(_oval(c + Vector2(u * 0.1, u * 0.05 - sh * u * 0.1), u * 0.36, u * 0.44, 0.4), Color(0.55, 0.75, 1.0, 0.45))
		_ci.draw_colored_polygon(_oval(c + Vector2(-u * 0.18, -u * 0.32), u * 0.14, u * 0.2, -0.4), Color(1, 1, 1, 0.75))


# ---------- Монеты ----------

static func _coin(c: Vector2, u: float, col: Color, emblem: String, t := 0.0) -> void:
	if emblem == "sun" and not _sil:
		for i in 12:
			var a := i * TAU / 12.0 + t * 0.4
			_ci.draw_line(c + Vector2(cos(a), sin(a)) * u * 0.85, c + Vector2(cos(a), sin(a)) * u * 1.0, Color(1.0, 0.85, 0.3, 0.6), u * 0.06, true)
	_circ(c, u * 0.82, col.darkened(0.3))
	_circ(c + Vector2(-u * 0.02, -u * 0.03), u * 0.76, col)
	_ci.draw_arc(c, u * 0.62, 0, TAU, 36, _c(col.darkened(0.22)), maxf(1.5, u * 0.05), true)
	var d := col.darkened(0.35)
	match emblem:
		"leaf":
			_poly(_oval(c, u * 0.18, u * 0.36, 0.6), d)
			_line(c + Vector2(-u * 0.25, u * 0.3), c + Vector2(u * 0.18, -u * 0.25), col.lightened(0.2), maxf(1.0, u * 0.04))
		"hole":
			_ci.draw_rect(Rect2(c - Vector2(u * 0.16, u * 0.16), Vector2(u * 0.32, u * 0.32)), Color("#1A1030") if not _sil else SIL_EDGE)
			for i in 8:
				var a := i * TAU / 8.0
				_circ(c + Vector2(cos(a), sin(a)) * u * 0.42, u * 0.05, d)
		"moon":
			_circ(c, u * 0.36, d)
			_circ(c + Vector2(u * 0.16, -u * 0.08), u * 0.32, col)
		"owl":
			_poly(PackedVector2Array([c + Vector2(-u * 0.38, -u * 0.3), c + Vector2(-u * 0.2, -u * 0.5), c + Vector2(-u * 0.12, -u * 0.26)]), d)
			_poly(PackedVector2Array([c + Vector2(u * 0.38, -u * 0.3), c + Vector2(u * 0.2, -u * 0.5), c + Vector2(u * 0.12, -u * 0.26)]), d)
			_ci.draw_arc(c + Vector2(-u * 0.18, -u * 0.05), u * 0.16, 0, TAU, 20, _c(d), maxf(1.5, u * 0.06), true)
			_ci.draw_arc(c + Vector2(u * 0.18, -u * 0.05), u * 0.16, 0, TAU, 20, _c(d), maxf(1.5, u * 0.06), true)
			_poly(PackedVector2Array([c + Vector2(-u * 0.07, u * 0.12), c + Vector2(u * 0.07, u * 0.12), c + Vector2(0, u * 0.26)]), d)
		"sun":
			_circ(c, u * 0.22, d)
			for i in 8:
				var a := i * TAU / 8.0
				_line(c + Vector2(cos(a), sin(a)) * u * 0.3, c + Vector2(cos(a), sin(a)) * u * 0.48, d, maxf(1.5, u * 0.06))
	if not _sil:
		_ci.draw_arc(c, u * 0.72, PI * 1.1, PI * 1.55, 12, Color(1, 1, 1, 0.55), maxf(1.5, u * 0.07), true)


static func _square_coin(c: Vector2, u: float) -> void:
	var col := Color("#C48A3A")
	var r := u * 0.72
	var outer := PackedVector2Array([c + Vector2(-r, -r * 0.8), c + Vector2(-r * 0.8, -r), c + Vector2(r * 0.8, -r), c + Vector2(r, -r * 0.8),
		c + Vector2(r, r * 0.8), c + Vector2(r * 0.8, r), c + Vector2(-r * 0.8, r), c + Vector2(-r, r * 0.8)])
	_poly(outer, col.darkened(0.3))
	var inner := PackedVector2Array()
	for p in outer:
		inner.append(c + (p - c) * 0.9 + Vector2(-u * 0.02, -u * 0.03))
	_poly(inner, col)
	_ci.draw_arc(c, u * 0.4, 0, TAU, 32, _c(col.darkened(0.3)), maxf(1.5, u * 0.06), true)
	_circ(c, u * 0.14, Color("#1A1030") if not _sil else SIL_EDGE)
	if not _sil:
		_ci.draw_line(inner[0] + Vector2(u * 0.1, u * 0.05), inner[1] + Vector2(u * 0.3, u * 0.08), Color(1, 1, 1, 0.5), u * 0.06, true)


# ---------- Жучки ----------

static func _bug(c: Vector2, u: float, col: Color, kind: String, t := 0.0) -> void:
	var leg := Color("#2A1E1A")
	for k in 3:
		var y := c.y - u * 0.15 + k * u * 0.28
		_line(Vector2(c.x - u * 0.4, y), Vector2(c.x - u * 0.72, y + u * (0.05 * k - 0.1)), leg, maxf(1.5, u * 0.06))
		_line(Vector2(c.x + u * 0.4, y), Vector2(c.x + u * 0.72, y + u * (0.05 * k - 0.1)), leg, maxf(1.5, u * 0.06))
	if kind == "horns":
		for sx in [-1.0, 1.0]:
			# рожки-клешни: от головы вверх и наружу, кончики загнуты внутрь, зубчик внутрь
			var p0 := Vector2(sx * 0.14, -0.72) * u
			var p1 := Vector2(sx * 0.78, -0.95) * u
			var p2 := Vector2(sx * 0.16, -1.06) * u
			var pts := PackedVector2Array()
			for i in 11:
				var q := i / 10.0
				pts.append(c + p0 * (1.0 - q) * (1.0 - q) + p1 * 2.0 * (1.0 - q) * q + p2 * q * q)
			_ci.draw_polyline(pts, _c(Color("#5A3018")), maxf(2.5, u * 0.11), true)
			var mid := c + p0 * 0.25 + p1 * 0.5 + p2 * 0.25
			_line(mid, mid + Vector2(-sx * 0.16, 0.02) * u, Color("#5A3018"), maxf(2.0, u * 0.07))
	if kind == "glow" and not _sil:
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		_ci.draw_circle(c + Vector2(0, u * 0.42), u * (0.5 + 0.12 * pulse), Color(0.92, 0.95, 0.35, 0.25 + 0.15 * pulse), true, -1.0, true)
	# голова
	_circ(c + Vector2(0, -u * 0.55), u * 0.28, Color("#2A1E1A") if kind != "gold" else Color("#C98E1C"))
	_line(c + Vector2(-u * 0.1, -u * 0.78), c + Vector2(-u * 0.28, -u * 0.98), leg, maxf(1.5, u * 0.05))
	_line(c + Vector2(u * 0.1, -u * 0.78), c + Vector2(u * 0.28, -u * 0.98), leg, maxf(1.5, u * 0.05))
	# тельце
	_poly(_oval(c + Vector2(0, u * 0.12), u * 0.5, u * 0.62), col.darkened(0.25))
	_poly(_oval(c + Vector2(0, u * 0.08), u * 0.46, u * 0.58), col)
	if kind == "glow":
		_poly(_oval(c + Vector2(0, u * 0.42), u * 0.34, u * 0.26), Color("#F2F57A"))
	_line(c + Vector2(0, -u * 0.48), c + Vector2(0, u * 0.66), col.darkened(0.45), maxf(1.5, u * 0.05))
	if not _sil:
		match kind:
			"dots":
				for p in [Vector2(-0.22, -0.15), Vector2(0.22, -0.15), Vector2(-0.26, 0.25), Vector2(0.26, 0.25), Vector2(-0.12, 0.5), Vector2(0.12, 0.5)]:
					_ci.draw_circle(c + p * u, u * 0.09, Color("#2A1E1A"), true, -1.0, true)
			"stripes":
				for k in 3:
					var y := c.y - u * 0.15 + k * u * 0.25
					_ci.draw_line(Vector2(c.x - u * 0.38, y), Vector2(c.x - u * 0.08, y + u * 0.04), Color(1, 1, 1, 0.75), u * 0.07, true)
					_ci.draw_line(Vector2(c.x + u * 0.38, y), Vector2(c.x + u * 0.08, y + u * 0.04), Color(1, 1, 1, 0.75), u * 0.07, true)
			"sheen", "gold":
				_ci.draw_colored_polygon(_oval(c + Vector2(-u * 0.2, -u * 0.12), u * 0.1, u * 0.26, 0.2), Color(1, 1, 1, 0.55))
				if kind == "gold":
					var sp := 0.5 + 0.5 * sin(t * 3.0)
					_ci.draw_circle(c + Vector2(u * 0.3, -u * 0.3), u * 0.06 * (0.5 + sp), Color(1, 1, 0.9, 0.9), true, -1.0, true)
		# глазки
		_ci.draw_circle(c + Vector2(-u * 0.11, -u * 0.6), u * 0.07, Color.WHITE, true, -1.0, true)
		_ci.draw_circle(c + Vector2(u * 0.11, -u * 0.6), u * 0.07, Color.WHITE, true, -1.0, true)
		_ci.draw_circle(c + Vector2(-u * 0.1, -u * 0.59), u * 0.035, Color("#1A1030"), true, -1.0, true)
		_ci.draw_circle(c + Vector2(u * 0.12, -u * 0.59), u * 0.035, Color("#1A1030"), true, -1.0, true)
