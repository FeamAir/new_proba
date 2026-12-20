extends RefCounted
## 0.26: рисунок препятствий Главы 4 (правила — scripts/obstacles4.gd). Всё кодом, без картинок и шейдеров:
##   лунный камень — тёмно-синяя ночная плитка с луной: ПОЛНАЯ — яркий кремовый диск с кратерами и сиянием,
##     ТЁМНАЯ (новолуние) — тёмный диск с тонким серпом по краю (видно сразу: светлая — бьётся, тёмная — нет);
##   метеорит — тёмный неровный камень со звёздным ядром и искрами вокруг; когда до звездопада 1 фигура — ядро
##     пульсирует, а на верху его колонки мерцает контур камня, куда упадёт звёздная пыль.
## Под лунами — точки до смены фазы; под метеоритом — точки до звездопада.
## Объект (game.gd ob4_fx) хранит только анимации: вспышку смены фазы и падение камня (звёздный след).

const Ob4 := preload("res://scripts/obstacles4.gd")
const I18n := preload("res://scripts/i18n.gd")

const NIGHT := Color("#1B2350")
const NIGHT_LIGHT := Color("#2B3670")
const MOON_GLOW := Color("#FFF1B8")
const MOON_FACE := Color("#FFF7DC")
const CRATER := Color("#E6D49A")
const MOON_DIM := Color("#59629A")
const MOON_DARK := Color("#262C55")
const ROCK := Color("#3D3656")
const ROCK_LIGHT := Color("#5B5280")
const STAR_GOLD := Color("#FFD66B")
const STAR_HOT := Color("#FFF6C8")
const PHASE_TIME := 0.5
const DUST_TIME := 0.55

var phases: Array = []   # {"i": клетка, "t": 0..1}
var dusts: Array = []    # {"j": клетка камня, "t": 0..1}


func reset() -> void:
	phases.clear()
	dusts.clear()


func update(delta: float) -> void:
	for s in phases:
		s.t = minf(1.0, s.t + delta / PHASE_TIME)
	phases = phases.filter(func(s): return s.t < 1.0)
	for d in dusts:
		d.t = minf(1.0, d.t + delta / DUST_TIME)
	dusts = dusts.filter(func(d): return d.t < 1.0)


## Итог хода препятствий (Obstacles.turn): луны сменили фазу, метеориты притянули камень — анимация, звук, надпись.
func on_turn(g, r: Dictionary) -> void:
	var cs: float = g.CELL
	var bp: Vector2 = g.board_pos
	var ph: Array = r.get("phase", [])
	if not ph.is_empty():
		var full := 0
		for i in ph:
			phases.append({"i": int(i), "t": 0.0})
			if int(i) < g.board.size() and g.board[int(i)] == Ob4.MOON_FULL:
				full += 1
		var i0: int = ph[0]
		var at := bp + Vector2(i0 % g.COLS + 0.5, i0 / g.COLS + 0.5) * cs
		if full > 0:  # полнолуние — луны можно разбить (о новолунии говорят точки и сам рисунок)
			g._popup(I18n.t("moon_rise"), at + Vector2(0, -50), MOON_GLOW, 30)
		g.play("rotate", 1.3 if full > 0 else 0.8, -6.0)
	for d in r.get("dust", []):
		var j: int = int(d[1])
		dusts.append({"j": j, "t": 0.0})
		g._burst(bp + Vector2(j % g.COLS + 0.5, j / g.COLS + 0.5) * cs, STAR_GOLD, 12, 260.0)
	if not r.get("dust", []).is_empty():
		var j0: int = int(r.dust[0][1])
		g.shake = maxf(g.shake, 3.0)
		g.play("land", 0.9, -3.0)
		g._popup(I18n.t("meteor_dust"), bp + Vector2(j0 % g.COLS + 0.5, maxf(1.0, j0 / g.COLS - 1.0)) * cs, STAR_GOLD, 30)


## Вспышка смены фазы клетки i (0..1, 1 — нет анимации).
func phase_k(i: int) -> float:
	for s in phases:
		if s.i == i:
			return s.t
	return 1.0


# ---------- Клетки ----------

static func draw_cell(g, p: Vector2, s: float, v: int, fx = null, idx := -1) -> void:
	var tt: float = g.t_total
	if v == Ob4.MOON or v == Ob4.MOON_FULL:
		var k: float = fx.phase_k(idx) if fx != null and fx.has_method("phase_k") and idx >= 0 else 1.0
		draw_moon(g, p, s, tt + p.x * 0.011 + p.y * 0.005, v == Ob4.MOON_FULL, k)
	elif v == Ob4.METEOR:
		var hot := 0.0
		if not g.ob4.is_empty() and int(g.ob4.get("met_every", 0)) > 0:
			hot = 1.0 if int(g.ob4.met_every) - int(g.ob4.met_timer) <= 1 else 0.0
		draw_meteor(g, p, s, tt + p.x * 0.017, hot)


## Лунный камень: ночная плитка, полная луна (full) или тёмная с серпом. k — вспышка смены фазы (0..1).
static func draw_moon(g, p: Vector2, s: float, t: float, full: bool, k := 1.0) -> void:
	var r := Rect2(p + Vector2(3, 3), Vector2(s - 6, s - 6))
	var rad := s * 0.18
	g._rbox(r, Color("#10153A"), rad)
	g._rbox(Rect2(r.position, r.size - Vector2(0, 5)), NIGHT_LIGHT if full else NIGHT, rad)
	var c := r.get_center() + Vector2(0, -2)
	var u := s / 60.0
	# звёздочки на фоне
	for q in 3:
		var sp := c + Vector2([-19, 17, 14][q], [-16, -15, 15][q]) * u
		var tw := 0.5 + 0.5 * sin(t * 3.0 + q * 2.1)
		g.draw_circle(sp, (1.2 + 0.8 * tw) * u, Color(1, 1, 1, 0.35 + 0.4 * tw), true, -1.0, true)
	var mr := s * 0.29
	if full:
		var pulse := 0.5 + 0.5 * sin(t * 2.5)
		g.draw_circle(c, mr * (1.35 + 0.08 * pulse), Color(MOON_GLOW, 0.18 + 0.1 * pulse), true, -1.0, true)
		g.draw_circle(c, mr, MOON_FACE, true, -1.0, true)
		g.draw_circle(c + Vector2(-0.32, -0.2) * mr, mr * 0.22, CRATER, true, -1.0, true)
		g.draw_circle(c + Vector2(0.3, 0.28) * mr, mr * 0.16, CRATER, true, -1.0, true)
		g.draw_circle(c + Vector2(0.12, -0.42) * mr, mr * 0.1, CRATER, true, -1.0, true)
		g.draw_arc(c, mr, 0, TAU, 28, Color(1, 1, 1, 0.8), 1.6 * u, true)
	else:
		g.draw_circle(c, mr, MOON_DARK, true, -1.0, true)
		# серп по краю — новолуние
		g.draw_arc(c, mr - 1.5 * u, PI * 0.15, PI * 0.85, 14, Color(MOON_DIM.lightened(0.35), 0.9), 3.0 * u, true)
		g.draw_arc(c, mr, 0, TAU, 28, Color(MOON_DIM, 0.9), 1.6 * u, true)
		g.draw_circle(c + Vector2(-0.3, -0.25) * mr, mr * 0.16, Color(MOON_DIM, 0.45), true, -1.0, true)
	if k < 1.0:  # смена фазы: кольцо расходится
		g.draw_arc(c, mr * (1.0 + 0.9 * k), 0, TAU, 28, Color(MOON_GLOW, 0.8 * (1.0 - k)), 3.0 * u, true)


## Метеорит: тёмный неровный камень, звёздное ядро и искры. hot (0..1) — скоро звездопад: ядро ярче, искр больше.
static func draw_meteor(g, p: Vector2, s: float, t: float, hot := 0.0) -> void:
	var c := p + Vector2(s, s) / 2.0
	var u := s / 60.0
	var pts := PackedVector2Array()
	for q in 11:
		var a := TAU * q / 11.0
		var rr := 25.0 + 3.0 * sin(q * 2.3) + 2.0 * cos(q * 3.7)
		pts.append(c + Vector2(cos(a), sin(a)) * rr * u + Vector2(0, 1) * u)
	g.draw_colored_polygon(pts, ROCK)
	var top := PackedVector2Array()
	for q in pts.size():
		top.append(c + (pts[q] - c) * 0.86 + Vector2(-1.5, -2.5) * u)
	g.draw_colored_polygon(top, ROCK_LIGHT)
	# вмятины
	g.draw_circle(c + Vector2(-13, 10) * u, 4.0 * u, Color(ROCK, 0.9), true, -1.0, true)
	g.draw_circle(c + Vector2(14, -11) * u, 3.0 * u, Color(ROCK, 0.9), true, -1.0, true)
	# звёздное ядро
	var pulse := 0.5 + 0.5 * sin(t * (4.0 + 8.0 * hot))
	g.draw_circle(c, (11.0 + 3.0 * pulse + 4.0 * hot) * u, Color(STAR_GOLD, 0.25 + 0.2 * pulse), true, -1.0, true)
	star(g, c, (10.0 + 2.0 * hot) * u, STAR_GOLD)
	star(g, c, 4.5 * u, STAR_HOT)
	# искры вокруг
	var n := 2 if hot <= 0.0 else 4
	for q in n:
		var a := t * 1.6 + TAU * q / n
		g.draw_circle(c + Vector2(cos(a), sin(a)) * 22.0 * u, (1.6 + 1.2 * pulse) * u, Color(STAR_HOT, 0.85), true, -1.0, true)


static func star(g, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI / 2.0 + PI * k / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	g.draw_colored_polygon(pts, col)


## Значки для панели, подсказок и экрана перед уровнем (c — центр, s — размер клетки).
static func moon_icon(g, c: Vector2, s: float, full := true) -> void:
	draw_moon(g, c - Vector2(s, s) / 2.0, s, g.t_total, full)


static func meteor_icon(g, c: Vector2, s: float) -> void:
	draw_meteor(g, c - Vector2(s, s) / 2.0, s, g.t_total, 0.0)


## Цвет осколков (частиц) клетки.
static func color_of(v: int) -> Color:
	if v == Ob4.MOON_FULL:
		return MOON_GLOW
	if v == Ob4.MOON:
		return MOON_DIM
	return STAR_GOLD


# ---------- Поверх поля ----------

## Точки до смены фазы под лунами, до звездопада под метеоритом; перед звездопадом — контур камня на верху
## колонки метеорита и звёздный след; анимация падения камня.
static func draw_board(g) -> void:
	var st: Dictionary = g.ob4
	if st.is_empty():
		return
	var cs: float = g.CELL
	var bp: Vector2 = g.board_pos
	var cols: int = g.COLS
	var fx = g.ob4_fx
	var playing: bool = g.state == g.State.PLAYING
	var me := int(st.get("moon_every", 0))
	var te := int(st.get("met_every", 0))
	var tt: float = g.t_total
	for i in g.board.size():
		var v: int = g.board[i]
		if not playing or (v != Ob4.MOON and v != Ob4.MOON_FULL and v != Ob4.METEOR):
			continue
		var p := bp + Vector2(i % cols, i / cols) * cs
		if v != Ob4.METEOR and me > 0:
			_dots(g, Vector2(p.x + cs / 2.0, p.y + cs - 7.0), cs, me - int(st.moon_timer), me, MOON_GLOW if v == Ob4.MOON else MOON_DIM.lightened(0.5))
		elif v == Ob4.METEOR and te > 0:
			var left: int = te - int(st.met_timer)
			_dots(g, Vector2(p.x + cs / 2.0, p.y + cs - 6.0), cs, left, te, STAR_GOLD)
			if left <= 1:
				var j := Ob4.dust_cell(g.board, i % cols, cols, g.ROWS)
				if j >= 0:
					var pulse := 0.5 + 0.5 * sin(tt * 8.0)
					var r := Rect2(bp + Vector2(j % cols, j / cols) * cs, Vector2(cs, cs)).grow(-5)
					g._rbox(r, Color(STAR_GOLD, 0.12 + 0.12 * pulse), 10)
					g.draw_rect(r, Color(STAR_GOLD, 0.75), false, 2.5)
					var cx := bp.x + (j % cols + 0.5) * cs
					for q in 3:
						var y := bp.y + fmod(tt * 120.0 + q * 40.0, maxf(cs, (j / cols) * cs))
						star(g, Vector2(cx + sin(tt * 3.0 + q) * 6.0, y), 6.0, Color(STAR_HOT, 0.8))
	if fx != null:
		for d in fx.dusts:
			var k: float = d.t
			var j: int = d.j
			var cx := bp.x + (j % cols + 0.5) * cs
			var y_end := bp.y + (j / cols + 0.5) * cs
			var y_now := lerpf(bp.y, y_end, minf(1.0, k * 1.6))
			g.draw_line(Vector2(cx, maxf(bp.y, y_now - 2.5 * cs)), Vector2(cx, y_now), Color(STAR_GOLD, 0.55 * (1.0 - k)), 6.0, true)
			star(g, Vector2(cx, y_now), 9.0 * (1.0 - 0.5 * k), Color(STAR_HOT, 1.0 - k))


static func _dots(g, c: Vector2, s: float, left: int, every: int, col: Color) -> void:
	var n := mini(every, 6)
	var w := s * 0.12
	var x0 := c.x - (n - 1) * w / 2.0
	for i in n:
		var on := i < left
		g.draw_circle(Vector2(x0 + i * w, c.y), 3.0 if on else 2.0, Color(col, 0.95) if on else Color(1, 1, 1, 0.25), true, -1.0, true)


## Панель справа на уровне «Разбей все луны»: «ЛУНЫ», значок и сколько осталось.
static func draw_panel(g, y: float, pw: float, lab: int, big: int) -> void:
	var px: float = g.panel_x
	g.draw_string(g.font, Vector2(px, y), I18n.t("panel_moons"), HORIZONTAL_ALIGNMENT_LEFT, pw, lab, g.DIM)
	moon_icon(g, Vector2(px + 22, y + 40), 50)
	var left := Ob4.moons(g.board)
	g.draw_string(g.font, Vector2(px + 56, y + 52), str(left), HORIZONTAL_ALIGNMENT_LEFT, pw - 56, big, MOON_GLOW)
	g.draw_string(g.font, Vector2(px + 56, y + 76), I18n.t("panel_moons_left"), HORIZONTAL_ALIGNMENT_LEFT, pw - 56, g.access.fs(18), g.DIM)


## «Помощь кристалла» на уровне «Разбей все луны»: n лун гаснут (становятся простым камнем), хотя бы одна остаётся.
## Возвращает, сколько погасло.
static func calm_some(g, n: int) -> int:
	var list: Array = []
	for i in g.board.size():
		if Ob4.is_moon(g.board[i]):
			list.append(i)
	var k := mini(n, list.size() - 1)
	for j in maxi(0, k):
		g.board[list[list.size() - 1 - j]] = Ob4.STONE
	return maxi(0, k)
