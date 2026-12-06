extends RefCounted
## 0.25: рисунок препятствий Главы 3 (правила — scripts/obstacles3.gd). Всё кодом, без картинок и шейдеров:
##   уголёк — тёмный угольный блок с пульсирующими оранжевыми трещинами и язычками пламени сверху;
##   гейзер — серый камень с тёмным жерлом, из которого вьются струйки пара; когда до извержения 1 фигура —
##     жерло светится, а над стопкой его колонки — полупрозрачная струя пара со стрелками вверх.
## Под угольками — точки до того, как огонь перекинется; на гейзере — точки до извержения.
## Объект (game.gd ob3_fx) хранит только анимации: огонь перекинулся (клетка разгорается), извержение (струя пара).

const Ob3 := preload("res://scripts/obstacles3.gd")
const I18n := preload("res://scripts/i18n.gd")

const EMBER_GLOW := Color("#FF8A2B")
const EMBER_HOT := Color("#FFD25A")
const COAL := Color("#2B1D1A")
const COAL_LIGHT := Color("#4A332C")
const STEAM := Color("#CFEFFF")
const VENT_ROCK := Color("#6B6F80")
const VENT_DARK := Color("#34374A")
const SPREAD_TIME := 0.5
const ERUPT_TIME := 0.7

var spreads: Array = []   # {"i": клетка, "t": 0..1}
var erupts: Array = []    # {"x": колонка, "top": верхний ряд стопки, "gy": ряд гейзера, "t": 0..1}


func reset() -> void:
	spreads.clear()
	erupts.clear()


func update(delta: float) -> void:
	for s in spreads:
		s.t = minf(1.0, s.t + delta / SPREAD_TIME)
	spreads = spreads.filter(func(s): return s.t < 1.0)
	for e in erupts:
		e.t = minf(1.0, e.t + delta / ERUPT_TIME)
	erupts = erupts.filter(func(e): return e.t < 1.0)


## Итог хода препятствий (Obstacles.turn): огонь перекинулся, гейзеры извергнулись — анимация, звук, надпись.
func on_turn(g, r: Dictionary) -> void:
	var cs: float = g.CELL
	var bp: Vector2 = g.board_pos
	if int(r.get("spread", -1)) >= 0:
		var i: int = r.spread
		spreads.append({"i": i, "t": 0.0})
		var at := bp + Vector2(i % g.COLS + 0.5, i / g.COLS + 0.5) * cs
		g._burst(at, EMBER_GLOW, 12, 260.0)
		g._popup(I18n.t("ember_spread"), at + Vector2(0, -50), EMBER_GLOW, 30)
		g.play("rotate", 0.7, -4.0)
	for l in r.get("lifted", []):
		erupts.append({"x": int(l[0]), "top": int(l[1]), "gy": int(l[2]), "t": 0.0})
		var at := bp + Vector2(int(l[0]) + 0.5, int(l[2]) - 0.5) * cs
		g._burst(at, STEAM, 16, 340.0)
	if not r.get("lifted", []).is_empty():
		g.shake = maxf(g.shake, 5.0)
		g.play("land", 0.7, -2.0)
		var l0: Array = r.lifted[0]
		g._popup(I18n.t("geyser_erupt"), bp + Vector2(int(l0[0]) + 0.5, maxf(1.0, int(l0[1]) - 1.0)) * cs, STEAM, 32)


## Разгорание клетки (0..1, 1 — горит в полную силу).
func spread_k(i: int) -> float:
	for s in spreads:
		if s.i == i:
			return s.t
	return 1.0


# ---------- Клетки ----------

static func draw_cell(g, p: Vector2, s: float, v: int, fx = null, idx := -1) -> void:
	var tt: float = g.t_total
	if v == Ob3.EMBER:
		var k: float = fx.spread_k(idx) if fx != null and fx.has_method("spread_k") and idx >= 0 else 1.0
		draw_ember(g, p, s, tt + p.x * 0.013 + p.y * 0.007, k)
	elif v == Ob3.GEYSER:
		var hot := 0.0
		if not g.ob3.is_empty() and int(g.ob3.get("gey_every", 0)) > 0:
			var left: int = int(g.ob3.gey_every) - int(g.ob3.gey_timer)
			hot = 1.0 if left <= 1 else 0.0
		draw_geyser(g, p, s, tt, hot)


## Уголёк: угольный блок, светящиеся трещины (пульс), язычки пламени. k — разгорание (0..1).
static func draw_ember(g, p: Vector2, s: float, t: float, k := 1.0) -> void:
	var r := Rect2(p + Vector2(3, 3), Vector2(s - 6, s - 6))
	var rad := s * 0.18
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	g._rbox(r, COAL, rad)
	g._rbox(Rect2(r.position, r.size - Vector2(0, 5)), COAL_LIGHT, rad)
	var c := r.get_center()
	var u := s / 60.0
	# жар внутри
	g.draw_circle(c + Vector2(0, 4) * u, s * 0.34, Color(EMBER_GLOW, (0.16 + 0.14 * pulse) * k), true, -1.0, true)
	# трещины
	var cracks := [[Vector2(-18, -4), Vector2(-6, 2), Vector2(2, -6), Vector2(14, -2)],
		[Vector2(-14, 14), Vector2(-4, 8), Vector2(8, 14), Vector2(18, 8)],
		[Vector2(-6, 2), Vector2(-4, 8)], [Vector2(2, -6), Vector2(6, -16)]]
	for cr in cracks:
		var pts := PackedVector2Array()
		for q in cr:
			pts.append(c + q * u)
		g.draw_polyline(pts, Color(EMBER_GLOW, (0.55 + 0.45 * pulse) * k), 4.0 * u, true)
		g.draw_polyline(pts, Color(EMBER_HOT, (0.5 + 0.5 * pulse) * k), 1.6 * u, true)
	# язычки пламени сверху
	if k < 0.15:
		return
	for f in 3:
		var fx: float = (f - 1) * 13.0
		var h: float = maxf(3.0, (10.0 + 5.0 * sin(t * 7.0 + f * 2.1)) * k)
		var base := c + Vector2(fx, -17) * u
		var flame := PackedVector2Array([base + Vector2(-5, 0) * u, base + Vector2(0, -h) * u + Vector2(sin(t * 9.0 + f) * 2.0 * u, 0), base + Vector2(5, 0) * u])
		g.draw_colored_polygon(flame, Color(EMBER_GLOW, 0.9 * k))
		var inner := PackedVector2Array([base + Vector2(-2.5, 0) * u, base + Vector2(0, -h * 0.55) * u, base + Vector2(2.5, 0) * u])
		g.draw_colored_polygon(inner, Color(EMBER_HOT, 0.95 * k))


## Гейзер: серый камень с жерлом и паром; hot (0..1) — скоро извержение: жерло светится, пара больше.
static func draw_geyser(g, p: Vector2, s: float, t: float, hot := 0.0) -> void:
	var r := Rect2(p + Vector2(3, 3), Vector2(s - 6, s - 6))
	var rad := s * 0.18
	g._rbox(r, VENT_DARK, rad)
	g._rbox(Rect2(r.position, r.size - Vector2(0, 5)), VENT_ROCK, rad)
	var c := r.get_center()
	var u := s / 60.0
	# слоистый камень
	for k in 3:
		var yy := c.y + (6 + k * 7) * u
		g.draw_line(Vector2(r.position.x + 6 * u, yy), Vector2(r.end.x - 6 * u, yy + (2 - k) * u), Color(VENT_DARK, 0.55), 2.0 * u, true)
	# жерло — тёмный овал, при скором извержении светится
	var vc := c + Vector2(0, -6) * u
	g.draw_colored_polygon(_ell(vc, 15 * u, 7 * u, 16), Color("#1A1626"))
	if hot > 0.0:
		var pulse := 0.5 + 0.5 * sin(t * 12.0)
		g.draw_colored_polygon(_ell(vc, 12 * u, 5 * u, 16), Color(EMBER_GLOW, (0.5 + 0.4 * pulse) * hot))
	g.draw_arc(vc, 15 * u, PI * 1.05, PI * 1.95, 10, Color(1, 1, 1, 0.25), 2.0 * u, true)
	# струйки пара
	var n := 2 if hot <= 0.0 else 3
	for k in n:
		var ph := fmod(t * (0.8 + 0.5 * hot) + k / float(n), 1.0)
		var pc := vc + Vector2(sin(ph * 6.0 + k) * 5.0, -ph * 26.0) * u
		g.draw_circle(pc, (4.0 + 5.0 * ph) * u, Color(STEAM, 0.55 * (1.0 - ph)), true, -1.0, true)


static func _ell(c: Vector2, rx: float, ry: float, n := 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := TAU * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## Значки для панели, подсказок и экрана перед уровнем (c — центр, s — размер клетки).
static func ember_icon(g, c: Vector2, s: float) -> void:
	draw_ember(g, c - Vector2(s, s) / 2.0, s, g.t_total)


static func geyser_icon(g, c: Vector2, s: float) -> void:
	draw_geyser(g, c - Vector2(s, s) / 2.0, s, g.t_total, 0.0)


## Цвет осколков (частиц) клетки.
static func color_of(v: int) -> Color:
	return EMBER_GLOW if v == Ob3.EMBER else STEAM


# ---------- Поверх поля ----------

## Точки до огня под угольками, точки до извержения на гейзере, струя пара над стопкой перед извержением,
## анимация извержения.
static func draw_board(g) -> void:
	var st: Dictionary = g.ob3
	if st.is_empty():
		return
	var cs: float = g.CELL
	var bp: Vector2 = g.board_pos
	var cols: int = g.COLS
	var fx = g.ob3_fx
	var playing: bool = g.state == g.State.PLAYING
	var ee := int(st.get("ember_every", 0))
	var ge := int(st.get("gey_every", 0))
	var tt: float = g.t_total
	for i in g.board.size():
		var v: int = g.board[i]
		var p := bp + Vector2(i % cols, i / cols) * cs
		if v == Ob3.EMBER and ee > 0 and playing:
			_dots(g, Vector2(p.x + cs / 2.0, p.y + cs - 7.0), cs, ee - int(st.ember_timer), ee, EMBER_HOT)
		elif v == Ob3.GEYSER and ge > 0:
			var left: int = ge - int(st.gey_timer)
			if playing:
				_dots(g, Vector2(p.x + cs / 2.0, p.y + cs - 7.0), cs, left, ge, STEAM)
			if left <= 1 and playing:
				var x: int = i % cols
				var top := Ob3.stack_top(g.board, x, i / cols - 1, cols)
				var pulse := 0.5 + 0.5 * sin(tt * 8.0)
				var y_top := maxi(0, top - 2)
				var r := Rect2(bp.x + x * cs + 6, bp.y + y_top * cs, cs - 12, (i / cols - y_top) * cs)
				g.draw_rect(r, Color(STEAM, 0.08 + 0.08 * pulse))
				for k in 2:
					var ay: float = bp.y + (top - 0.2) * cs - fmod(tt * 50.0 + k * 26.0, 52.0)
					var cx := bp.x + (x + 0.5) * cs
					g.draw_polyline(PackedVector2Array([Vector2(cx - 13, ay + 11), Vector2(cx, ay), Vector2(cx + 13, ay + 11)]), Color(STEAM, 0.85), 4.0, true)
	if fx != null:
		for e in fx.erupts:
			var k: float = e.t
			var x0: float = bp.x + (int(e.x) + 0.5) * cs
			var y_bot: float = bp.y + int(e.gy) * cs
			var y_top: float = bp.y + (int(e.top) - 1.5 - 2.0 * k) * cs
			for q in 7:
				var u := float(q) / 6.0
				var py := lerpf(y_bot, y_top, u)
				g.draw_circle(Vector2(x0 + sin(u * 9.0 + k * 6.0) * 8.0, py), (10.0 + 14.0 * u) * (1.0 - 0.4 * k), Color(STEAM, 0.5 * (1.0 - k)), true, -1.0, true)


static func _dots(g, c: Vector2, s: float, left: int, every: int, col: Color) -> void:
	var n := mini(every, 6)
	var w := s * 0.12
	var x0 := c.x - (n - 1) * w / 2.0
	for i in n:
		var on := i < left
		g.draw_circle(Vector2(x0 + i * w, c.y), 3.0 if on else 2.0, Color(col, 0.95) if on else Color(1, 1, 1, 0.25), true, -1.0, true)


## Панель справа на уровне «потуши угли»: «УГЛИ», значок и сколько осталось.
static func draw_panel(g, y: float, pw: float, lab: int, big: int) -> void:
	var px: float = g.panel_x
	g.draw_string(g.font, Vector2(px, y), I18n.t("panel_embers"), HORIZONTAL_ALIGNMENT_LEFT, pw, lab, g.DIM)
	ember_icon(g, Vector2(px + 22, y + 40), 50)
	var left := Ob3.count(g.board, Ob3.EMBER)
	g.draw_string(g.font, Vector2(px + 56, y + 52), str(left), HORIZONTAL_ALIGNMENT_LEFT, pw - 56, big, EMBER_GLOW)
	g.draw_string(g.font, Vector2(px + 56, y + 76), I18n.t("panel_embers_left"), HORIZONTAL_ALIGNMENT_LEFT, pw - 56, g.access.fs(18), g.DIM)


## «Помощь кристалла» на уровне «потуши угли»: n углей остывают (становятся простым камнем), хотя бы один остаётся.
## Возвращает, сколько остыло.
static func cool_some(g, n: int) -> int:
	var list: Array = []
	for i in g.board.size():
		if g.board[i] == Ob3.EMBER:
			list.append(i)
	var k := mini(n, list.size() - 1)
	for j in maxi(0, k):
		g.board[list[list.size() - 1 - j]] = Ob3.STONE
	return maxi(0, k)
