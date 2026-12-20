extends RefCounted
## 0.22: рисование препятствий (правила — scripts/obstacles.gd). Всё кодом, без картинок:
##   цепи — две стальные цепи крест-накрест и замочек поверх камня/кристалла;
##   лёд — голубая полупрозрачная корка с бликами (треснувший — бледнее, с белыми трещинами);
##   лоза — зелёный блок с листьями и усиком;
##   светлячок — тёмная клетка с жёлто-зелёным светящимся жучком (крылышки машут), под ним — точки до перелёта.
## Объект (game.gd obst_fx) хранит только анимации: перелёт светлячка, рост лозы, осколки льда и звенья цепи.

const Obstacles := preload("res://scripts/obstacles.gd")
const Ob3Draw := preload("res://scripts/obstacles3_draw.gd")  # 0.25: угли и гейзеры
const Ob4Draw := preload("res://scripts/obstacles4_draw.gd")  # 0.26: луны и метеориты
const I18n := preload("res://scripts/i18n.gd")

const STEEL := Color("#C9D3E6")
const STEEL_DARK := Color("#56607A")
const ICE_COL := Color("#A8E6FF")
const ICE_EDGE := Color("#E9FBFF")
const VINE_COL := Color("#3FBF5F")
const VINE_DARK := Color("#1F6B3A")
const LEAF := Color("#7BE07F")
const FF_GLOW := Color("#E8F05A")
const FF_BODY := Color("#FFF7B0")
const FF_BG := Color("#1C2A26")
const FLY_TIME := 0.45
const GROW_TIME := 0.4

var flights: Array = []   # {"from": Vector2 (клетка), "to": Vector2, "t": 0..1}
var grows: Array = []     # {"i": индекс клетки, "t": 0..1}



func reset() -> void:
	flights.clear()
	grows.clear()


func fly(from: Vector2, to: Vector2) -> void:
	flights.append({"from": from, "to": to, "t": 0.0})


func grow(i: int) -> void:
	grows.append({"i": i, "t": 0.0})


func update(delta: float) -> void:
	for f in flights:
		f.t = minf(1.0, f.t + delta / FLY_TIME)
	flights = flights.filter(func(f): return f.t < 1.0)
	for gr in grows:
		gr.t = minf(1.0, gr.t + delta / GROW_TIME)
	grows = grows.filter(func(gr): return gr.t < 1.0)


## Где рисовать светлячка клетки cell (Vector2) — в полёте между клетками.
func ff_at(cell: Vector2) -> Vector2:
	for f in flights:
		if f.to == cell:
			var k: float = f.t * f.t * (3.0 - 2.0 * f.t)
			return f.from.lerp(f.to, k) + Vector2(0, -0.6 * sin(PI * f.t))
	return cell


## Масштаб новой клетки лозы (растёт из 0).
func grow_k(i: int) -> float:
	for gr in grows:
		if gr.i == i:
			return gr.t
	return 1.0


## Клетка препятствия v (p — левый верхний угол, s — размер клетки).
static func draw_cell(g, p: Vector2, s: float, v: int, fx = null, idx := -1) -> void:
	match v:
		Obstacles.CHAIN:
			g._draw_block(p, s, Obstacles.STONE)
			draw_chains(g, p, s)
		Obstacles.CHAIN_GEM:
			g._draw_block(p, s, Obstacles.CRYSTAL)
			draw_chains(g, p, s)
		Obstacles.ICE, Obstacles.ICE_CRACK:
			g._draw_block(p, s, Obstacles.STONE)
			draw_ice(g, p, s, v == Obstacles.ICE_CRACK)
		Obstacles.ICE_GEM, Obstacles.ICE_GEM_CRACK:
			g._draw_block(p, s, Obstacles.CRYSTAL)
			draw_ice(g, p, s, v == Obstacles.ICE_GEM_CRACK)
		Obstacles.VINE:
			var k: float = fx.grow_k(idx) if fx != null and idx >= 0 else 1.0
			draw_vine(g, p, s, k)
		Obstacles.FIREFLY:
			draw_ff_cell(g, p, s)
			var at := p
			if fx != null and idx >= 0:
				var cols: int = g.COLS
				var cell := Vector2(idx % cols, idx / cols)
				at = p + (fx.ff_at(cell) - cell) * s
			draw_firefly(g, at + Vector2(s, s) / 2.0, s, g.t_total + p.x * 0.01)
		Obstacles.EMBER, Obstacles.GEYSER:  # 0.25
			Ob3Draw.draw_cell(g, p, s, v, fx, idx)
		Obstacles.MOON, Obstacles.MOON_FULL, Obstacles.METEOR:  # 0.26
			Ob4Draw.draw_cell(g, p, s, v, fx, idx)


## Две цепи крест-накрест и маленький замочек внизу. Звенья чередуются: «плашмя» (кольцо-овал)
## и «ребром» (толстая черта), как у настоящей цепи; тёмная обводка — чтобы цепь читалась на любом фоне.
static func draw_chains(g, p: Vector2, s: float) -> void:
	var r := Rect2(p + Vector2(3, 3), Vector2(s - 6, s - 6))
	g._rbox(r, Color(0.05, 0.03, 0.1, 0.28), s * 0.18)  # запертая клетка чуть темнее
	var m := s * 0.1
	var w_dark := maxf(3.0, s * 0.1)
	var w_lit := maxf(1.5, s * 0.05)
	for diag in [[Vector2(m, m), Vector2(s - m, s - m)], [Vector2(s - m, m), Vector2(m, s - m)]]:
		var a: Vector2 = p + diag[0]
		var b: Vector2 = p + diag[1]
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var n := 5
		var seg := a.distance_to(b) / n
		for pass_i in 2:
			for i in n:
				var c := a.lerp(b, (i + 0.5) / n)
				var col := STEEL_DARK if pass_i == 0 else (STEEL if i % 2 == 0 else STEEL.darkened(0.15))
				var wd := w_dark if pass_i == 0 else w_lit
				if i % 2 == 0:
					var pts := PackedVector2Array()
					for k in 13:
						var t := TAU * k / 12.0
						pts.append(c + dir * cos(t) * seg * 0.62 + perp * sin(t) * seg * 0.36)
					g.draw_polyline(pts, col, wd, true)
				else:
					g.draw_line(c - dir * seg * 0.55, c + dir * seg * 0.55, col, wd * 1.25, true)
	# замочек внизу посередине
	var c0 := p + Vector2(s * 0.5, s * 0.74)
	var ls := s * 0.16
	g.draw_arc(c0 + Vector2(0, -ls * 0.35), ls * 0.5, PI, TAU, 10, STEEL_DARK, ls * 0.34, true)
	g.draw_arc(c0 + Vector2(0, -ls * 0.35), ls * 0.5, PI, TAU, 10, STEEL, ls * 0.16, true)
	g._rbox(Rect2(c0 + Vector2(-ls * 0.8, -ls * 0.35), Vector2(ls * 1.6, ls * 1.25)), STEEL_DARK, 3)
	g._rbox(Rect2(c0 + Vector2(-ls * 0.62, -ls * 0.22), Vector2(ls * 1.24, ls * 0.98)), Color("#FFC93C"), 3)
	g.draw_circle(c0 + Vector2(0, ls * 0.22), ls * 0.2, STEEL_DARK, true, -1.0, true)


## Ледяная корка поверх клетки; cracked — треснувшая (ещё один удар).
static func draw_ice(g, p: Vector2, s: float, cracked: bool) -> void:
	var r := Rect2(p + Vector2(2, 2), Vector2(s - 4, s - 4))
	var rad := s * 0.2
	g._rbox(r, Color(ICE_COL, 0.32 if cracked else 0.6), rad)
	g.draw_rect(r.grow(-1.5), Color(ICE_EDGE, 0.7 if cracked else 0.95), false, 3.0 if not cracked else 2.0)
	# блики
	var tl := r.position
	g.draw_colored_polygon(PackedVector2Array([tl + Vector2(s * 0.12, s * 0.1), tl + Vector2(s * 0.42, s * 0.1), tl + Vector2(s * 0.12, s * 0.4)]), Color(1, 1, 1, 0.45 if not cracked else 0.25))
	g.draw_line(tl + Vector2(s * 0.55, s * 0.78), tl + Vector2(s * 0.82, s * 0.5), Color(1, 1, 1, 0.55), 3.0, true)
	if cracked:
		var c := r.get_center() + Vector2(s * 0.05, -s * 0.05)
		var col := Color(1, 1, 1, 0.95)
		for d in [[Vector2(-0.42, -0.3), Vector2(-0.15, -0.12)], [Vector2(0.4, -0.4), Vector2(0.12, -0.18)], [Vector2(0.38, 0.42), Vector2(0.2, 0.1)], [Vector2(-0.35, 0.4), Vector2(-0.1, 0.18)]]:
			g.draw_polyline(PackedVector2Array([c, c + d[1] * s, c + d[0] * s]), col, 2.5, true)
	else:
		# снежинка-значок: лёд держит 2 удара
		var c2 := r.position + Vector2(r.size.x - s * 0.2, s * 0.2)
		for k in 3:
			var a := k * PI / 3.0
			var dv := Vector2(cos(a), sin(a)) * s * 0.1
			g.draw_line(c2 - dv, c2 + dv, Color(1, 1, 1, 0.95), 2.0, true)


## Лоза: зелёный блок с листьями и усиком; k — рост (0..1).
static func draw_vine(g, p: Vector2, s: float, k := 1.0) -> void:
	var sz := s * (0.35 + 0.65 * k)
	var q := p + Vector2(s - sz, s - sz) / 2.0 + Vector2(0, (s - sz) / 2.0)
	var r := Rect2(q + Vector2(3, 3) * sz / s, Vector2(sz - 6 * sz / s, sz - 6 * sz / s))
	var rad := sz * 0.22
	g._rbox(r, VINE_DARK, rad)
	g._rbox(Rect2(r.position, r.size - Vector2(0, 5 * sz / s)), VINE_COL.darkened(0.15), rad)
	var c := r.get_center()
	var u := sz / 60.0
	# стебель — изгиб снизу вверх
	var stem := PackedVector2Array()
	for i in 7:
		var t := i / 6.0
		stem.append(c + Vector2(sin(t * 3.2) * 9.0 * u, (24.0 - 48.0 * t) * u))
	g.draw_polyline(stem, VINE_DARK, 5.0 * u, true)
	g.draw_polyline(stem, Color("#9CF09A"), 2.0 * u, true)
	# листья
	for lf in [[Vector2(-4, 10), -1.0], [Vector2(6, -2), 1.0], [Vector2(-3, -14), -1.0]]:
		var b: Vector2 = c + lf[0] * u
		var dir: float = lf[1]
		var tip := b + Vector2(dir * 16.0, -6.0) * u
		var leaf := PackedVector2Array([b, b + Vector2(dir * 8.0, -9.0) * u, tip, b + Vector2(dir * 9.0, 2.0) * u])
		g.draw_colored_polygon(leaf, LEAF)
		g.draw_line(b, tip, Color(VINE_DARK, 0.8), 1.5 * u, true)
	# усик-завиток сверху
	var top := c + Vector2(sin(3.2) * 9.0 * u, -24.0 * u)
	g.draw_arc(top + Vector2(5, 0) * u, 5.0 * u, PI, TAU * 1.25, 10, Color("#9CF09A"), 2.0 * u, true)


## Тёмная клетка «гнезда» светлячка (на ней он сидит; перелетает — клетка остаётся под ним).
static func draw_ff_cell(g, p: Vector2, s: float) -> void:
	var r := Rect2(p + Vector2(3, 3), Vector2(s - 6, s - 6))
	var rad := s * 0.18
	g._rbox(r, FF_BG.darkened(0.3), rad)
	g._rbox(Rect2(r.position, r.size - Vector2(0, 5)), FF_BG, rad)
	var pulse := 0.5 + 0.5 * sin(g.t_total * 3.0 + p.x * 0.05)
	g.draw_circle(r.get_center(), s * 0.46, Color(FF_GLOW, 0.10 + 0.08 * pulse), true, -1.0, true)


## Светлячок (c — центр): ореол, тельце, машущие крылышки.
static func draw_firefly(g, c: Vector2, s: float, t: float) -> void:
	var u := s / 60.0
	var pulse := 0.5 + 0.5 * sin(t * 5.0)
	c += Vector2(sin(t * 2.1) * 3.0, cos(t * 2.7) * 2.5) * u
	g.draw_circle(c, 22.0 * u * (0.85 + 0.15 * pulse), Color(FF_GLOW, 0.16 + 0.12 * pulse), true, -1.0, true)
	g.draw_circle(c + Vector2(0, 4) * u, 12.0 * u, Color(FF_GLOW, 0.35 + 0.25 * pulse), true, -1.0, true)
	# крылышки
	var flap := 0.6 + 0.4 * absf(sin(t * 14.0))
	for sx in [-1.0, 1.0]:
		var wc := c + Vector2(sx * 7.0, -6.0) * u
		g.draw_set_transform(wc, sx * 0.5, Vector2(1.0, flap))
		g.draw_circle(Vector2.ZERO, 7.0 * u, Color(1, 1, 1, 0.55), true, -1.0, true)
		g.draw_set_transform(Vector2.ZERO)
	# тельце: тёмная головка, светящееся брюшко
	g.draw_circle(c + Vector2(0, -5) * u, 4.5 * u, Color("#3A3020"), true, -1.0, true)
	g.draw_circle(c + Vector2(0, 4) * u, 7.0 * u, FF_BODY, true, -1.0, true)
	g.draw_circle(c + Vector2(0, 5) * u, 4.0 * u, Color(1, 1, 1, 0.9), true, -1.0, true)
	g.draw_line(c + Vector2(-2, -9) * u, c + Vector2(-5, -14) * u, Color("#3A3020"), 1.5 * u, true)
	g.draw_line(c + Vector2(2, -9) * u, c + Vector2(5, -14) * u, Color("#3A3020"), 1.5 * u, true)


## Точки под светлячком: сколько фигур до перелёта (left из every).
static func draw_ff_timer(g, p: Vector2, s: float, left: int, every: int) -> void:
	if every <= 0:
		return
	var n := mini(every, 6)
	var w := s * 0.12
	var x0 := p.x + s / 2.0 - (n - 1) * w / 2.0
	for i in n:
		var on := i < left
		g.draw_circle(Vector2(x0 + i * w, p.y + s - 7.0), 3.0 if on else 2.0, Color(FF_GLOW, 0.95) if on else Color(1, 1, 1, 0.25), true, -1.0, true)


## Точки над лозой: сколько фигур до роста.
static func draw_vine_timer(g, p: Vector2, s: float, left: int, every: int) -> void:
	if every <= 0:
		return
	var n := mini(every, 6)
	var w := s * 0.14
	var x0 := p.x + s / 2.0 - (n - 1) * w / 2.0
	for i in n:
		var on := i < left
		g.draw_circle(Vector2(x0 + i * w, p.y + 7.0), 3.5 if on else 2.5, Color(LEAF, 0.95) if on else Color(1, 0.4, 0.4, 0.8), true, -1.0, true)


## Значок светлячка для панели (без клетки).
static func ff_icon(g, c: Vector2, s: float) -> void:
	draw_firefly(g, c, s, g.t_total)


## Ключ подсказки (i18n tip_*) для первого препятствия на поле: цепи, лёд, лоза, светлячки ("" — нет).
## 0.25: угли и гейзеры Главы 3 — первыми (их правила новые для игрока); 0.26: ещё раньше — луны и метеориты Главы 4.
static func tip_of(board) -> String:
	var has := {}
	for v in board:
		has[v] = true
	if has.has(Obstacles.METEOR):
		return "tip_meteor"
	if has.has(Obstacles.MOON) or has.has(Obstacles.MOON_FULL):
		return "tip_moon"
	if has.has(Obstacles.GEYSER):
		return "tip_geyser"
	if has.has(Obstacles.EMBER):
		return "tip_ember"
	if has.has(Obstacles.CHAIN) or has.has(Obstacles.CHAIN_GEM):
		return "tip_chain"
	if has.has(Obstacles.ICE) or has.has(Obstacles.ICE_GEM):
		return "tip_ice"
	if has.has(Obstacles.VINE):
		return "tip_vine"
	if has.has(Obstacles.FIREFLY):
		return "tip_ff"
	return ""


## Плашка-подсказка над полем, пока на уровне поставлены первые 2 фигуры (game.gd obst_tip — ключ, "" — нет).
static func draw_tip(g) -> void:
	var key: String = g.obst_tip
	if key == "" or int(g.pieces_used) >= 2 or g.state != g.State.PLAYING:
		return
	var bp: Vector2 = g.board_pos
	var r := Rect2(bp.x + 10, bp.y + 10, g.COLS * g.CELL - 20, 64)
	var edge: Color = FF_GLOW if key == "tip_ff" else (Ob3Draw.EMBER_GLOW if key == "tip_ember" else ICE_COL)
	if key == "tip_moon" or key == "tip_meteor":  # 0.26
		edge = Ob4Draw.MOON_GLOW if key == "tip_moon" else Ob4Draw.STAR_GOLD
	g._rbox(r.grow(3), Color(edge, 0.35), 20)
	g._rbox(r, Color(0.1, 0.06, 0.2, 0.94), 18)
	var ic := r.position + Vector2(36, 32)
	match key:
		"tip_chain":
			draw_cell(g, ic - Vector2(24, 24), 48, Obstacles.CHAIN_GEM)
		"tip_ice":
			draw_cell(g, ic - Vector2(24, 24), 48, Obstacles.ICE)
		"tip_vine":
			draw_vine(g, ic - Vector2(24, 24), 48)
		"tip_ff":
			draw_firefly(g, ic, 48, g.t_total)
		"tip_ember":
			Ob3Draw.ember_icon(g, ic, 48)
		"tip_geyser":
			Ob3Draw.geyser_icon(g, ic, 48)
		"tip_moon":
			Ob4Draw.moon_icon(g, ic, 48, true)
		"tip_meteor":
			Ob4Draw.meteor_icon(g, ic, 48)
	var txt := I18n.t(key)
	var fs: int = g.screens.fit_size(txt, r.size.x - 84, 26) if g.screens else 22
	g.draw_string(g.font, Vector2(r.position.x + 70, r.get_center().y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 80, fs, g.TEXT)


## Цвет осколков (частиц) клетки препятствия v.
static func color_of(v: int) -> Color:
	match v:
		Obstacles.CHAIN, Obstacles.CHAIN_GEM:
			return STEEL
		Obstacles.ICE, Obstacles.ICE_CRACK, Obstacles.ICE_GEM, Obstacles.ICE_GEM_CRACK:
			return ICE_COL
		Obstacles.VINE:
			return VINE_COL
		Obstacles.FIREFLY:
			return FF_GLOW
		Obstacles.EMBER, Obstacles.GEYSER:
			return Ob3Draw.color_of(v)
		Obstacles.MOON, Obstacles.MOON_FULL, Obstacles.METEOR:
			return Ob4Draw.color_of(v)
	return Color("#4A3B6B")


## Поверх поля: точки до перелёта под каждым светлячком и до роста — над верхней клеткой лозы.
static func draw_timers(g) -> void:
	if g.state != g.State.PLAYING:
		return
	var cols: int = g.COLS
	var top_vine := -1
	for i in g.board.size():
		var v: int = g.board[i]
		if v == Obstacles.FIREFLY and int(g.ff_every) > 0:
			draw_ff_timer(g, g.board_pos + Vector2(i % cols, i / cols) * g.CELL, g.CELL, int(g.ff_every) - int(g.ff_timer), int(g.ff_every))
		elif v == Obstacles.VINE and top_vine < 0:
			top_vine = i
	if top_vine >= 0 and int(g.vine_every) > 0:
		draw_vine_timer(g, g.board_pos + Vector2(top_vine % cols, top_vine / cols) * g.CELL, g.CELL, int(g.vine_every) - int(g.vine_timer), int(g.vine_every))
