extends RefCounted
## Cascado 0.23: рисунок «Растущего камня» (правила — scripts/rise.gd).
##   warn_bar — красная полоска с треугольниками внизу поля (общая с «Бесконечными глубинами», endless_ui.gd);
##   draw — на уровне: полоска и отсчёт фигур, когда до подъёма Rise.WARN фигуры или меньше; плашка
##          «Камень растёт снизу!» над полем, пока поставлены первые 2 фигуры; кристалл в поднявшемся ряду —
##          искры вокруг клетки и огонёк, который летит к счётчику кристаллов;
##   draw_counter — у счётчика на панели: кольцо и «+1», когда огонёк долетел (счётчик «x/N» прибавляет N по прилёту).
## Объект хранит только анимации (game.gd rise_fx) — «Совиное время» его не трогает.

const Rise := preload("res://scripts/rise.gd")
const I18n := preload("res://scripts/i18n.gd")

const RED := Color(1, 0.42, 0.54)
const GEM := Color("#9FF6FF")
const FLY_TIME := 0.7
const RING_TIME := 1.2
const TIP_KEY := "rise_tip"

var flyers: Array = []     # {"from": Vector2, "t": float, "n": int}
var ring := 99.0           # секунд с прилёта последнего огонька
var ring_n := 1


func reset() -> void:
	flyers = []
	ring = 99.0


## Кристалл поднялся в нижнем ряду, в колонке x (n штук).
func on_gem(g, x: int, n: int) -> void:
	var at: Vector2 = g.board_pos + Vector2(x + 0.5, g.ROWS - 0.5) * g.CELL
	flyers.append({"from": at, "t": -0.35, "n": n})
	g._burst(at, GEM, 18, 360.0)
	g._popup(I18n.t("rise_gem"), at + Vector2(0, -70), GEM, 34)
	g.play("crystal", 0.8, -3.0)


## Кристаллов ещё в пути к счётчику (счётчик прибавляет их к «из N» по прилёту).
func in_flight() -> int:
	var k := 0
	for f in flyers:
		k += int(f.n)
	return k


func update(delta: float) -> void:
	ring += delta
	for f in flyers:
		f.t = float(f.t) + delta
	for i in range(flyers.size() - 1, -1, -1):
		if float(flyers[i].t) >= FLY_TIME:
			ring = 0.0
			ring_n = int(flyers[i].n)
			flyers.remove_at(i)


static func counter_pos(g) -> Vector2:
	return Vector2(g.panel_x - 6 + 28, g.board_pos.y + 4.0 + 220.0 + 10.0 + 28.0)


## Красная мигающая полоска с треугольниками внизу поля (k — сила 0..1).
static func warn_bar(g, k := 1.0) -> void:
	var bp: Vector2 = g.board_pos
	var bw: float = g.COLS * g.CELL
	var by: float = bp.y + g.ROWS * g.CELL
	var a := (0.45 + 0.35 * sin(g.t_total * 8.0)) * k
	g.draw_rect(Rect2(bp.x, by - 8, bw, 8), Color(RED, a))
	for i in 4:
		var c := Vector2(bp.x + bw * (i + 0.5) / 4.0, by - 22)
		g.draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 8), c + Vector2(12, 8), c + Vector2(0, -6)]), Color(RED, a))


## Видна полоска-предупреждение и отсчёт (до подъёма Rise.WARN фигуры или меньше, идёт игра).
static func warning(g) -> bool:
	return Rise.on(g) and g.state == g.State.PLAYING and int(g.rise_left) <= Rise.WARN


## Видна плашка «Камень растёт снизу!» (первые 2 фигуры уровня с подъёмом).
static func tip_on(g) -> bool:
	return Rise.on(g) and g.state == g.State.PLAYING and int(g.pieces_used) < 2


## Поверх поля на уровне с подъёмом.
func draw(g) -> void:
	if not Rise.on(g):
		return
	if warning(g):
		var left := int(g.rise_left)
		warn_bar(g, 1.0 if left <= 1 else 0.8)
		_countdown(g, left)
	if tip_on(g):
		_tip(g)
	_draw_flyers(g)


## Отсчёт: плашка под полем по центру (не закрывает клетки) — стрелка вверх и число фигур до подъёма.
static func _countdown(g, left: int) -> void:
	var bp: Vector2 = g.board_pos
	var bw: float = g.COLS * g.CELL
	var by: float = bp.y + g.ROWS * g.CELL
	var r := Rect2(bp.x + bw / 2.0 - 46, by + 14, 92, 44)
	var pulse := 0.5 + 0.5 * sin(g.t_total * 8.0)
	g._rbox(r.grow(2), Color(RED, 0.5 + 0.3 * pulse), 16)
	g._rbox(r, Color(0.12, 0.04, 0.12, 0.95), 14)
	var ac := r.position + Vector2(26, 22)
	g.draw_colored_polygon(PackedVector2Array([ac + Vector2(-11, 6), ac + Vector2(11, 6), ac + Vector2(0, -10)]), RED)
	g.draw_rect(Rect2(ac.x - 4, ac.y + 5, 8, 9), RED)
	g.draw_string(g.font, Vector2(r.position.x + 46, r.position.y + 35), str(maxi(1, left)), HORIZONTAL_ALIGNMENT_CENTER, 40, 32, g.TEXT)


## Плашка «Камень растёт снизу!» над полем (под подсказкой о препятствии, если она есть).
static func _tip(g) -> void:
	var bp: Vector2 = g.board_pos
	var y: float = bp.y + 10 + (74.0 if str(g.obst_tip) != "" else 0.0)
	var r := Rect2(bp.x + 10, y, g.COLS * g.CELL - 20, 64)
	g._rbox(r.grow(3), Color(RED, 0.4), 20)
	g._rbox(r, Color(0.1, 0.06, 0.2, 0.94), 18)
	icon(g, r.position + Vector2(36, 32), 22.0)
	var txt := I18n.t(TIP_KEY)
	var fs: int = g.screens.fit_size(txt, r.size.x - 84, 26) if g.screens else 22
	g.draw_string(g.font, Vector2(r.position.x + 70, r.get_center().y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 80, fs, g.TEXT)


## Значок: слои камня и стрелка вверх (s — полуразмер).
static func icon(cv: CanvasItem, c: Vector2, s: float, a := 1.0) -> void:
	for i in 2:
		var y := c.y + s * 0.15 + i * s * 0.48
		cv.draw_rect(Rect2(c.x - s, y, s * 2.0, s * 0.38), Color(Color("#5B4A80").lightened(0.12 * i), a))
	cv.draw_rect(Rect2(c.x - s * 0.55, c.y + s * 0.15, s * 0.3, s * 0.38), Color(0.05, 0.03, 0.1, a))
	cv.draw_line(c + Vector2(0, s * 0.05), c + Vector2(0, -s * 0.6), Color(RED, a), s * 0.24, true)
	cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.42, -s * 0.45), c + Vector2(s * 0.42, -s * 0.45), c + Vector2(0, -s * 1.0)]), Color(RED, a))


func _draw_flyers(g) -> void:
	var to := counter_pos(g)
	for f in flyers:
		var from: Vector2 = f.from
		var t := float(f.t)
		if t < 0.0:  # сначала кристалл светится на месте
			var k := 1.0 + t / 0.35
			g.draw_arc(from, 22.0 + 14.0 * k, 0, TAU, 28, Color(GEM, 0.9 - 0.5 * k), 4.0, true)
			continue
		var k2 := clampf(t / FLY_TIME, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k2, 3.0)
		var mid := (from + to) / 2.0 + Vector2(0, -160)
		var p := from.lerp(mid, e).lerp(mid.lerp(to, e), e)
		g.draw_circle(p, 13.0, Color(GEM, 0.35), true, -1.0, true)
		g.draw_circle(p, 7.0, Color(1, 1, 1, 0.95), true, -1.0, true)


## У счётчика кристаллов на панели: кольцо и «+1» после прилёта огонька.
func draw_counter(g) -> void:
	if ring >= RING_TIME:
		return
	var k := ring / RING_TIME
	var c := counter_pos(g)
	g.draw_arc(c, 30.0 + 26.0 * k, 0, TAU, 32, Color(GEM, 1.0 - k), 4.0, true)
	var txt := "+%d" % ring_n  # под числом «x/N» (над строкой «СЧЁТ»), гаснет
	g.draw_string(g.font, c + Vector2(34, 44), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(GEM, 1.0 - k * k))
