extends RefCounted
## 0.23: рисунок «Стража зала» (правила — scripts/guardian.gd). Всё кодом, без картинок: многоугольники и линии,
## без шейдеров и текстур — дёшево для слабых телефонов.
##   Каменный краб (crab) — круглый фиолетово-каменный панцирь с тремя кристаллами на спине, глаза на стебельках,
##     большие клешни, румяные щёки и улыбка; готовит удар — клешни подняты и дрожат, брови сердитые.
##   Лозняк (vine) — зелёный пушистый кустик с листьями-хохолком и розовым цветком, руки-лозы с усиками.
##   0.25: Магмовый голем (golem) — круглый валун из тёмного базальта с пульсирующими лавовыми трещинами,
##     язычки пламени на макушке, каменные кулаки (готовит удар — кулаки подняты и светятся), светящееся «сердце».
##   0.26: Звёздный скат (ray) — ночной скат с широкими крыльями-плавниками, усыпанными звёздами, хвост с искрой,
##     лунный серп на лбу; готовит удар — крылья взмахивают чаще, звёзды и серп ярче.
## Шапка уровня (вместо названия игры): страж слева, справа — имя, полоска здоровья, следующий удар и отсчёт,
## во время подготовки — «Сбей:» и точки урона. На поле — цель удара (колонки, нижний ряд или клетки).
## Объект (game.gd guard_fx) хранит только анимации: вспышку урона, всплывающие числа, подготовку,
## удар, «сбит», поражение стража. В снимок «Совиного времени» не входит.

const Guardian := preload("res://scripts/guardian.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const ObstaclesDraw := preload("res://scripts/obstacles_draw.gd")
const Ob3 := preload("res://scripts/obstacles3.gd")  # 0.25
const Ob3Draw := preload("res://scripts/obstacles3_draw.gd")
const Ob4Draw := preload("res://scripts/obstacles4_draw.gd")  # 0.26
const I18n := preload("res://scripts/i18n.gd")

const DEFEAT_TIME := 1.8    # анимация поражения стража (окно победы — после неё)
const HP_COL := Color("#FF4D6D")
const WARN_COL := Color("#FF8A3D")
const BREAK_COL := Color("#7FFFD4")
const ATK_COL := {"rocks": Color("#FF8A3D"), "wall": Color("#FF5E5E"), "sprouts": Color("#5BE07A"), "frost": Color("#8FE3FF"),
	"embers": Color("#FFB03A"), "erupt": Color("#FF5A3C"), "eclipse": Color("#9FA8FF"), "starfall": Color("#FFD66B")}
const CRAB := {"body": Color("#7A64A8"), "dark": Color("#4A3B6B"), "light": Color("#A792D6"), "gem": Color("#9FF6FF")}
const VINE := {"body": Color("#3FAE5A"), "dark": Color("#1F6B3A"), "light": Color("#7BE07F"), "petal": Color("#FF8FB8")}
const RAY := {"body": Color("#3B4BA8"), "dark": Color("#232C6E"), "light": Color("#6F86E8"), "belly": Color("#A9B8FF"), "star": Color("#FFF1B8")}
const GOLEM := {"body": Color("#5C3D3A"), "dark": Color("#3A2624"), "light": Color("#86605A"), "lava": Color("#FF8A2B"), "hot": Color("#FFD25A")}

var t := 0.0
var hurt := 0.0             # 1 → 0: вспышка после урона
var ghost := -1.0           # здоровье «призрачной» полоски (догоняет настоящее)
var nums: Array = []        # всплывающие числа урона {"d", "t"}
var arm_t := 99.0           # секунд с начала подготовки удара
var strike_t := 99.0        # секунд с удара
var break_t := 99.0         # секунд со «сбит»
var dead_t := -1.0          # секунд с поражения (-1 — жив)
var flashes: Array = []     # клетки удара {"i", "t"}
var blink := 0.0


func reset() -> void:
	hurt = 0.0
	ghost = -1.0
	nums.clear()
	arm_t = 99.0
	strike_t = 99.0
	break_t = 99.0
	dead_t = -1.0
	flashes.clear()


func update(delta: float) -> void:
	t += delta
	hurt = maxf(0.0, hurt - delta * 3.0)
	arm_t += delta
	strike_t += delta
	break_t += delta
	if dead_t >= 0.0:
		dead_t += delta
	for n in nums:
		n.t += delta
	nums = nums.filter(func(n): return n.t < 1.0)
	for f in flashes:
		f.t += delta
	flashes = flashes.filter(func(f): return f.t < 0.5)
	blink -= delta
	if blink < -0.15:
		blink = randf_range(2.0, 4.5)


func on_hit(g, d: int) -> void:
	hurt = 1.0
	nums.append({"d": d, "t": 0.0})


func on_arm(_g) -> void:
	arm_t = 0.0


func on_strike(g, _kind: String, cells: Array) -> void:
	strike_t = 0.0
	for i in cells:
		flashes.append({"i": i, "t": 0.0})
		g._burst(g.board_pos + Vector2(int(i) % g.COLS + 0.5, int(i) / g.COLS + 0.5) * g.CELL, ATK_COL.get(_kind, WARN_COL), 8, 260.0)


func on_break(_g) -> void:
	break_t = 0.0


func on_defeat(_g) -> void:
	dead_t = 0.0


## Идёт анимация поражения (окно победы ждёт её конца).
func defeat_left() -> float:
	return maxf(0.0, DEFEAT_TIME - dead_t) if dead_t >= 0.0 else 0.0


# ---------- Геометрия шапки ----------

## Центр стража и масштаб в шапке уровня.
static func center(g) -> Vector2:
	return Vector2(132, clampf(g.board_pos.y - 98.0, 96.0, 140.0))


static func col_x() -> float:
	return 262.0


static func col_w() -> float:
	return 256.0


static func fit(g, text: String, w: float, size: int) -> int:
	while size > 14 and g.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
		size -= 1
	return size


static func name_of(id: String) -> String:
	return I18n.t("guard_name_" + id)


# ---------- Шапка: страж, имя, здоровье, следующий удар ----------

static func draw_header(g) -> void:
	var st: Dictionary = g.guard
	if st.is_empty():
		return
	var fx = g.guard_fx
	var c := center(g)
	var y0: float = c.y - 96.0
	draw_creature(g, str(st.id), c, 0.86, fx, st)
	# имя
	var x0 := col_x()
	var w := col_w()
	var nm := name_of(str(st.id))
	g.draw_string(g.font, Vector2(x0, y0 + 44), nm, HORIZONTAL_ALIGNMENT_LEFT, w, fit(g, nm, w, 28), g.TEXT)
	# здоровье: полоска с «призраком» урона и сердечком
	var bar := Rect2(x0 + 18, y0 + 56, w - 18, 34)
	var mx := maxf(1.0, float(st.max))
	var hp := float(st.hp)
	if fx.ghost < 0.0 or fx.ghost < hp:
		fx.ghost = hp
	fx.ghost = move_toward(fx.ghost, hp, maxf(0.05, (fx.ghost - hp) * 0.08))
	g._rbox(bar.grow(3), Color(0, 0, 0, 0.45), 20)
	g._rbox(bar, Color(0.16, 0.08, 0.2, 1.0), 17)
	if fx.ghost > hp:
		g._rbox(Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * fx.ghost / mx), bar.size.y)), Color(1, 1, 1, 0.75), 17)
	if hp > 0.0:
		var fill := Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * hp / mx), bar.size.y))
		g._rbox(fill, HP_COL.lerp(Color.WHITE, fx.hurt * 0.5), 17)
		g._rbox(Rect2(fill.position + Vector2(8, 5), Vector2(maxf(4.0, fill.size.x - 16), 8)), Color(1, 1, 1, 0.3), 4)
	heart(g, Vector2(x0 + 14, bar.get_center().y), 22.0 * (1.0 + 0.25 * fx.hurt))
	var ht := "%d / %d" % [int(hp), int(mx)]
	for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, 2)]:
		g.draw_string(g.font, Vector2(bar.position.x, bar.get_center().y + 8) + o, ht, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 24, Color(0.1, 0.03, 0.08, 0.8))
	g.draw_string(g.font, Vector2(bar.position.x, bar.get_center().y + 8), ht, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 24, Color.WHITE)
	# всплывающий урон
	for n in fx.nums:
		var a: float = clampf((1.0 - n.t) / 0.4, 0.0, 1.0)
		var at := Vector2(bar.end.x - 40, bar.position.y - 6 - 34.0 * n.t)
		g.draw_string(g.font, at + Vector2(2, 2), "−%d" % n.d, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0, 0, 0, 0.5 * a))
		g.draw_string(g.font, at, "−%d" % n.d, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(Color("#FFE08A"), a))
	if int(st.hp) <= 0:
		var dn := I18n.t("guard_defeat_short")
		var pr := Rect2(x0, y0 + 100, w, 44)
		g._rbox(pr, Color(g.ACCENT, 0.25), 16)
		g.draw_string(g.font, Vector2(pr.position.x, pr.get_center().y + 9), dn, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, fit(g, dn, pr.size.x - 16, 26), g.ACCENT)
		return
	# следующий удар
	var kind: String = str(st.kind)
	var armed := kind != ""
	var next_kind: String = kind if armed else _next_kind(st)
	var pr := Rect2(x0, y0 + 100, w, 46)
	var pulse := 0.5 + 0.5 * sin(fx.t * 9.0)
	if armed:
		g._rbox(pr.grow(3 + 2 * pulse), Color(ATK_COL.get(kind, WARN_COL), 0.35 + 0.25 * pulse), 22)
		g._rbox(pr, Color(0.28, 0.07, 0.1, 0.97), 20)
	else:
		g._rbox(pr, Color(g.BTN, 0.9), 20)
	attack_icon(g, next_kind, pr.position + Vector2(26, 23), 34.0)
	var txt := I18n.t("guard_in") % [I18n.t("guard_atk_" + next_kind), int(st.left)]
	g.draw_string(g.font, Vector2(pr.position.x + 50, pr.get_center().y + 9), txt, HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 58,
		fit(g, txt, pr.size.x - 58, 25), Color.WHITE if armed else g.DIM)
	if armed:  # «Сбей:» и точки накопленного урона
		var bt := I18n.t("guard_break")
		var by := pr.end.y + 30.0
		var fs := fit(g, bt, 120.0, 22)
		g.draw_string(g.font, Vector2(x0 + 4, by), bt, HORIZONTAL_ALIGNMENT_LEFT, 124, fs, BREAK_COL)
		var tw: float = g.font.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var need := int(st.need)
		var step := minf(30.0, (w - tw - 24.0) / maxf(1.0, need))
		for k in need:
			var pc := Vector2(x0 + tw + 22 + k * step, by - 8)
			var on: bool = k < int(st.brk)
			g.draw_circle(pc, 10.0, Color(BREAK_COL, 0.25), true, -1.0, true)
			if on:
				g.draw_circle(pc, 7.5, BREAK_COL, true, -1.0, true)
			else:
				g.draw_circle(pc, 6.0, Color(BREAK_COL, 0.35), false, 2.0, true)


static func _next_kind(st: Dictionary) -> String:
	var list: Array = Guardian.ATTACKS.get(str(st.id), ["rocks"])
	return list[int(st.n) % list.size()]


## Сердечко (здоровье) — центр c, размер s.
static func heart(g, c: Vector2, s: float) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0
		var x := 16.0 * pow(sin(a), 3)
		var y := -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))
		pts.append(c + Vector2(x, y) * s / 34.0)
	g.draw_colored_polygon(pts, HP_COL)
	g.draw_circle(c + Vector2(-s * 0.2, -s * 0.18), s * 0.1, Color(1, 1, 1, 0.6), true, -1.0, true)


## Значок удара kind в точке c (размер s).
static func attack_icon(g, kind: String, c: Vector2, s: float) -> void:
	var col: Color = ATK_COL.get(kind, WARN_COL)
	g.draw_circle(c, s * 0.55, Color(col, 0.22), true, -1.0, true)
	match kind:
		"rocks":
			for k in 2:
				var p := c + Vector2((k - 0.5) * s * 0.42, (k - 0.5) * s * 0.18)
				g.draw_colored_polygon(_ell(p, s * 0.2, s * 0.16, 8, 0.4), Color("#8D7BB8"))
				g.draw_colored_polygon(_ell(p + Vector2(-s * 0.05, -s * 0.05), s * 0.08, s * 0.05, 6), Color(1, 1, 1, 0.35))
			g.draw_line(c + Vector2(-s * 0.25, -s * 0.42), c + Vector2(-s * 0.25, -s * 0.22), col, 3.0, true)
			g.draw_line(c + Vector2(s * 0.2, -s * 0.46), c + Vector2(s * 0.2, -s * 0.26), col, 3.0, true)
		"wall":
			for k in 3:
				g._rbox(Rect2(c + Vector2(-s * 0.42 + k * s * 0.29, s * 0.08), Vector2(s * 0.26, s * 0.22)), Color("#8D7BB8"), 3)
			g.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.48), c + Vector2(s * 0.22, -s * 0.18), c + Vector2(-s * 0.22, -s * 0.18)]), col)
			g.draw_rect(Rect2(c + Vector2(-s * 0.07, -s * 0.2), Vector2(s * 0.14, s * 0.22)), col)
		"sprouts":
			g.draw_line(c + Vector2(0, s * 0.42), c + Vector2(0, -s * 0.1), VINE.dark, 4.0, true)
			g.draw_colored_polygon(_leaf(c + Vector2(0, -s * 0.05), s * 0.42, -0.7), VINE.light)
			g.draw_colored_polygon(_leaf(c + Vector2(0, s * 0.1), s * 0.36, PI + 0.7), VINE.body)
		"frost":
			snowflake(g, c, s * 0.42, ATK_COL.frost, 3.0)
		"embers":
			Ob3Draw.draw_ember(g, c - Vector2(s * 0.3, s * 0.3), s * 0.6, g.t_total)
		"erupt":
			for k in 3:
				g._rbox(Rect2(c + Vector2(-s * 0.42 + k * s * 0.29, s * 0.02 - (k % 2) * s * 0.14), Vector2(s * 0.26, s * 0.3)), Color("#86605A"), 3)
			for k in 2:
				var ax: float = c.x + (k - 0.5) * s * 0.5
				g.draw_polyline(PackedVector2Array([Vector2(ax - s * 0.12, c.y - s * 0.22), Vector2(ax, c.y - s * 0.4), Vector2(ax + s * 0.12, c.y - s * 0.22)]), col, 3.0, true)
		"eclipse":  # 0.26: тёмная луна, наполовину закрытая
			g.draw_circle(c, s * 0.34, Ob4Draw.MOON_FACE, true, -1.0, true)
			g.draw_circle(c + Vector2(s * 0.14, -s * 0.06), s * 0.32, Ob4Draw.MOON_DARK, true, -1.0, true)
			g.draw_arc(c, s * 0.34, 0, TAU, 24, col, 2.0, true)
		"starfall":  # 0.26: падающая звезда с хвостом
			for k in 3:
				g.draw_line(c + Vector2(-s * 0.05 - k * s * 0.1, -s * 0.05 - k * s * 0.12), c + Vector2(-s * 0.4 + k * s * 0.05, -s * 0.42 + k * s * 0.02), Color(col, 0.5 - k * 0.12), 3.0, true)
			Ob4Draw.star(g, c + Vector2(s * 0.08, s * 0.08), s * 0.3, col)


static func snowflake(g, c: Vector2, r: float, col: Color, w: float) -> void:
	for k in 3:
		var a := PI * k / 3.0 + PI / 6.0
		var d := Vector2(cos(a), sin(a)) * r
		g.draw_line(c - d, c + d, col, w, true)
		for sgn in [-1.0, 1.0]:
			var b: Vector2 = c + d * sgn * 0.6
			for turn in [-0.8, 0.8]:
				g.draw_line(b, b + d.rotated(turn) * 0.32 * sgn, col, w * 0.7, true)


# ---------- Стражи ----------

## Нарисовать стража id в точке c масштабом s. fx — анимации (или null), st — состояние боя (или {}).
static func draw_creature(g, id: String, c: Vector2, s: float, fx = null, st: Dictionary = {}) -> void:
	var tt: float = fx.t if fx != null else g.t_total
	var hurt: float = fx.hurt if fx != null else 0.0
	var dead: float = fx.dead_t if fx != null else -1.0
	var armed: bool = str(st.get("kind", "")) != ""
	var mood := {"t": tt, "hurt": hurt, "armed": armed, "dizzy": false, "blink": fx != null and fx.blink < 0.0, "open": 0.0, "look": Vector2.ZERO}
	var scale := s
	var alpha := 1.0
	var off := Vector2(0, sin(tt * 2.2) * 3.0)
	var rot := 0.0
	if armed:
		off.x += sin(tt * 26.0) * 1.5
		mood.open = 0.5 + 0.5 * sin(tt * 10.0)
		mood.look = _look_dir(g, st, c)
	if fx != null and fx.strike_t < 0.45:
		var k: float = fx.strike_t / 0.45
		off.y += 16.0 * sin(PI * k)
		mood.open = 1.0
	if fx != null and fx.break_t < 1.2:
		mood.dizzy = true
		rot = sin(tt * 9.0) * 0.08
	if hurt > 0.0:
		off.x += sin(tt * 70.0) * 6.0 * hurt
	if dead >= 0.0:
		mood.dizzy = true
		rot = sin(tt * 8.0) * 0.18
		var k2 := clampf((dead - 1.1) / 0.7, 0.0, 1.0)
		scale = s * (1.0 - 0.85 * k2)
		alpha = 1.0 - k2
		off.y += 30.0 * k2
		if dead > 1.1:  # облачко искорок
			var pk := clampf((dead - 1.1) / 0.7, 0.0, 1.0)
			for k in 10:
				var a := TAU * k / 10.0 + dead
				g.draw_circle(c + Vector2(cos(a), sin(a)) * (30.0 + 90.0 * pk) * s, (7.0 - 5.0 * pk) * s, Color(g.GEMS[k % g.GEMS.size()], 1.0 - pk), true, -1.0, true)
		if alpha <= 0.01:
			return
	mood.alpha = alpha
	g.draw_set_transform(g.draw_off + c + off * s, rot, Vector2(scale, scale))
	if id == "vine":
		_vine(g, mood)
	elif id == "golem":
		_golem(g, mood)
	elif id == "ray":
		_ray(g, mood)
	else:
		_crab(g, mood)
	if mood.dizzy:  # звёздочки над головой
		for k in 3:
			var a := tt * 4.0 + TAU * k / 3.0
			_star(g, Vector2(cos(a) * 46.0, -96.0 + sin(a) * 10.0), 9.0, Color(Color("#FFE08A"), alpha))
	g.draw_set_transform(g.draw_off)
	# отсчёт на страже: сколько фигур до удара
	if armed and dead < 0.0:
		var bc := c + Vector2(88, -70) * s
		var pulse := 0.5 + 0.5 * sin(tt * 9.0)
		g.draw_circle(bc, 25.0 + 3.0 * pulse, Color(ATK_COL.get(st.kind, WARN_COL), 0.4), true, -1.0, true)
		g.draw_circle(bc, 21.0, Color("#3A0E14"), true, -1.0, true)
		g.draw_arc(bc, 21.0, 0, TAU, 28, ATK_COL.get(st.kind, WARN_COL), 3.0, true)
		g.draw_string(g.font, bc + Vector2(-21, 11), str(int(st.left)), HORIZONTAL_ALIGNMENT_CENTER, 42, 30, Color.WHITE)


## Куда смотрят глаза: к цели удара (колонки — по горизонтали, нижний ряд — вниз).
static func _look_dir(g, st: Dictionary, c: Vector2) -> Vector2:
	var tg: Array = st.get("tgt", [])
	if str(st.get("kind", "")) == "wall" or tg.is_empty():
		return Vector2(0, 1)
	var x := 0.0
	for v in tg:
		x += float(int(v) % g.COLS) if Guardian.CELL_KINDS.has(str(st.kind)) else float(v)
	x = g.board_pos.x + (x / tg.size() + 0.5) * g.CELL
	return Vector2(clampf((x - c.x) / 250.0, -1.0, 1.0), 0.6).normalized()


static func _col(m: Dictionary, col: Color) -> Color:
	var c := col.lerp(Color.WHITE, 0.55 * float(m.hurt))
	c.a *= float(m.get("alpha", 1.0))
	return c


static func _ell(c: Vector2, rx: float, ry: float, n := 20, ang := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := TAU * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(ang))
	return pts


static func _leaf(base: Vector2, l: float, ang: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 9:
		var u := float(k) / 8.0
		pts.append(base + Vector2(u * l, -sin(PI * u) * l * 0.28).rotated(ang))
	for k in range(7, 0, -1):
		var u := float(k) / 8.0
		pts.append(base + Vector2(u * l, sin(PI * u) * l * 0.28).rotated(ang))
	return pts


static func _star(g, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI / 2.0 + PI * k / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	g.draw_colored_polygon(pts, col)


## Глаз: белок, зрачок (смотрит в look), блик; моргание, сердитая бровь, «спиральки» (оглушён).
static func _eye(g, m: Dictionary, c: Vector2, r: float, side: float) -> void:
	var dark := _col(m, Color("#1A1030"))
	if m.blink and not m.dizzy:
		g.draw_arc(c, r * 0.8, 0.2, PI - 0.2, 10, dark, 4.0, true)
		return
	g.draw_circle(c, r + 2.5, _col(m, Color("#2A1A40")), true, -1.0, true)
	g.draw_circle(c, r, _col(m, Color.WHITE), true, -1.0, true)
	if m.dizzy:
		var pts := PackedVector2Array()
		for k in 18:
			var a := float(k) * 0.75 + float(m.t) * 6.0
			pts.append(c + Vector2(cos(a), sin(a)) * r * 0.75 * k / 18.0)
		g.draw_polyline(pts, dark, 2.5, true)
		return
	var lk: Vector2 = m.look
	var pc := c + lk * r * 0.35
	g.draw_circle(pc, r * 0.5, dark, true, -1.0, true)
	g.draw_circle(pc + Vector2(-r * 0.18, -r * 0.2), r * 0.17, _col(m, Color.WHITE), true, -1.0, true)
	if m.armed:  # сердитая бровь
		g.draw_line(c + Vector2(-r * 1.0 * side, -r * 1.25), c + Vector2(r * 0.7 * side, -r * 0.85), dark, 5.0, true)


static func _face(g, m: Dictionary, y: float, spread: float) -> void:
	g.draw_circle(Vector2(-spread - 16, y + 18), 9.0, _col(m, Color(1.0, 0.5, 0.65, 0.45)), true, -1.0, true)
	g.draw_circle(Vector2(spread + 16, y + 18), 9.0, _col(m, Color(1.0, 0.5, 0.65, 0.45)), true, -1.0, true)
	var dark := _col(m, Color("#2A1A40"))
	if float(m.open) > 0.6 or m.dizzy:
		g.draw_colored_polygon(_ell(Vector2(0, y + 18), 10, 7 + 4 * float(m.open), 14), dark)
	else:
		g.draw_arc(Vector2(0, y + 10), 12.0, 0.35, PI - 0.35, 12, dark, 4.0, true)


## Каменный краб (центр панциря в 0,0; ширина ±130, высота -90..60).
static func _crab(g, m: Dictionary) -> void:
	var body := _col(m, CRAB.body)
	var dark := _col(m, CRAB.dark)
	var light := _col(m, CRAB.light)
	var tt: float = m.t
	g.draw_colored_polygon(_ell(Vector2(0, 56), 104, 12, 18), Color(0, 0, 0, 0.25 * float(m.get("alpha", 1.0))))
	# ножки
	for side in [-1.0, 1.0]:
		for k in 3:
			var p0 := Vector2(side * (34 + k * 16), 24)
			var p1 := Vector2(side * (72 + k * 12), 14 + 5.0 * sin(tt * 5.0 + k * 1.3))
			var p2 := Vector2(side * (86 + k * 12), 52)
			g.draw_polyline(PackedVector2Array([p0, p1, p2]), dark, 9.0, true)
	# кристаллы на спине (позади панциря)
	for k in 3:
		var x := (k - 1) * 34.0
		var h := 52.0 if k == 1 else 40.0
		var base := Vector2(x, -30)
		var gem := PackedVector2Array([base + Vector2(-13, 0), base + Vector2(0, -h), base + Vector2(13, 0), base + Vector2(0, 10)])
		g.draw_colored_polygon(gem, _col(m, CRAB.gem))
		g.draw_colored_polygon(PackedVector2Array([base + Vector2(-13, 0), base + Vector2(0, -h), base + Vector2(0, 10)]), _col(m, Color("#5FC7E0")))
		g.draw_line(base + Vector2(4, -h * 0.75), base + Vector2(8, -h * 0.25), _col(m, Color(1, 1, 1, 0.8)), 3.0, true)
	# клешни
	var raise := -24.0 + 3.0 * sin(tt * 16.0) if m.armed else 0.0
	for side in [-1.0, 1.0]:
		var cc := Vector2(side * 112, -6 + raise)
		g.draw_line(Vector2(side * 60, 4), cc + Vector2(-side * 18, 10), dark, 13.0, true)
		var open: float = 0.25 + 0.45 * float(m.open) + 0.08 * sin(tt * 3.0)
		g.draw_colored_polygon(_ell(cc, 26, 22, 18), body)
		# верхний и нижний «пальцы» клешни раскрываются на угол open
		var up := _ell(cc + Vector2(side * 16, -10).rotated(-side * open), 24, 11, 14, -side * open)
		var lo := _ell(cc + Vector2(side * 14, 9).rotated(side * open * 0.6), 20, 9, 14, side * open * 0.6)
		g.draw_colored_polygon(lo, dark)
		g.draw_colored_polygon(up, light)
		g.draw_circle(cc + Vector2(-side * 6, -6), 5.0, _col(m, Color(1, 1, 1, 0.35)), true, -1.0, true)
	# панцирь
	g.draw_colored_polygon(_ell(Vector2(0, 0), 80, 52, 28), body)
	g.draw_colored_polygon(_ell(Vector2(0, 22), 70, 26, 22), _col(m, Color(CRAB.dark, 0.45)))
	g.draw_colored_polygon(_ell(Vector2(-14, -22), 46, 15, 18), _col(m, Color(CRAB.light, 0.7)))
	for k in 4:  # каменные «пятнышки»
		g.draw_circle(Vector2(-48 + k * 30, 6 + (k % 2) * 10), 4.5, _col(m, Color(CRAB.dark, 0.6)), true, -1.0, true)
	# глаза на стебельках
	for side in [-1.0, 1.0]:
		g.draw_line(Vector2(side * 20, -34), Vector2(side * 27, -62), dark, 7.0, true)
		_eye(g, m, Vector2(side * 28, -70), 15.0, side)
	_face(g, m, -10.0, 26.0)


## Лозняк (центр в 0,0; ширина ±130, высота -95..60).
static func _vine(g, m: Dictionary) -> void:
	var body := _col(m, VINE.body)
	var dark := _col(m, VINE.dark)
	var light := _col(m, VINE.light)
	var tt: float = m.t
	g.draw_colored_polygon(_ell(Vector2(0, 58), 90, 11, 18), Color(0, 0, 0, 0.25 * float(m.get("alpha", 1.0))))
	# руки-лозы с усиком на конце
	var raise := 26.0 + 4.0 * sin(tt * 14.0) if m.armed else 0.0
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		var n := 14
		for k in n + 1:
			var u := float(k) / n
			var x: float = side * (46.0 + u * 70.0)
			var y := 12.0 - u * (8.0 + raise) + sin(tt * 3.0 + u * 5.0) * 7.0 * u
			pts.append(Vector2(x, y))
		var tip: Vector2 = pts[n]
		for k in 10:  # усик-спиралька
			var a := float(k) * 0.6
			pts.append(tip + Vector2(side * cos(a - PI / 2.0) * (10.0 - k * 0.8), sin(a - PI / 2.0) * (10.0 - k * 0.8) - 10.0))
		g.draw_polyline(pts, dark, 9.0, true)
		g.draw_polyline(pts, body, 5.0, true)
		for k in [5, 10]:
			g.draw_colored_polygon(_leaf(pts[k], 22.0, -PI / 2.0 + side * 0.6), light)
	# корешки-ножки
	for side in [-1.0, 1.0]:
		g.draw_colored_polygon(_ell(Vector2(side * 26, 50), 18, 9, 12), _col(m, Color("#7A5230")))
	# листья-хохолок
	for k in 5:
		var a := -PI / 2.0 + (k - 2) * 0.42 + sin(tt * 2.0 + k) * 0.06
		g.draw_colored_polygon(_leaf(Vector2(0, -30) + Vector2(cos(a), sin(a)) * 20.0, 48.0, a), light if k % 2 == 0 else body)
	# тело
	g.draw_colored_polygon(_ell(Vector2(0, 0), 62, 56, 28), body)
	g.draw_colored_polygon(_ell(Vector2(0, 24), 54, 26, 22), _col(m, Color(VINE.dark, 0.4)))
	g.draw_colored_polygon(_ell(Vector2(-16, -26), 30, 12, 16, -0.3), _col(m, Color(VINE.light, 0.6)))
	for k in 5:  # листочки на шёрстке
		g.draw_colored_polygon(_leaf(Vector2(-40 + k * 20, 30 - (k % 2) * 8), 14.0, -PI / 2.0 - 0.4 + k * 0.2), _col(m, Color(VINE.light, 0.7)))
	# цветок
	var fc := Vector2(34, -50)
	for k in 5:
		var a := TAU * k / 5.0 + tt * 0.5
		g.draw_circle(fc + Vector2(cos(a), sin(a)) * 9.0, 8.0, _col(m, VINE.petal), true, -1.0, true)
	g.draw_circle(fc, 6.5, _col(m, Color("#FFD24A")), true, -1.0, true)
	for side in [-1.0, 1.0]:
		_eye(g, m, Vector2(side * 22, -10), 16.0, side)
	_face(g, m, 4.0, 22.0)


## 0.25: Магмовый голем (центр в 0,0; ширина ±130, высота -100..60).
static func _golem(g, m: Dictionary) -> void:
	var body := _col(m, GOLEM.body)
	var dark := _col(m, GOLEM.dark)
	var light := _col(m, GOLEM.light)
	var tt: float = m.t
	var glow := 0.6 + 0.4 * sin(tt * 3.0)
	if m.armed:
		glow = 0.8 + 0.2 * sin(tt * 14.0)
	var lava := _col(m, Color(GOLEM.lava, glow))
	var hot := _col(m, Color(GOLEM.hot, glow))
	g.draw_colored_polygon(_ell(Vector2(0, 58), 96, 11, 18), Color(0, 0, 0, 0.25 * float(m.get("alpha", 1.0))))
	# ножки-валуны
	for side in [-1.0, 1.0]:
		g.draw_colored_polygon(_ell(Vector2(side * 34, 46), 24, 14, 12), dark)
		g.draw_colored_polygon(_ell(Vector2(side * 30, 40), 14, 6, 10), light)
	# руки и кулаки (готовит удар — подняты и светятся)
	var raise := -30.0 + 3.0 * sin(tt * 16.0) if m.armed else 6.0 * sin(tt * 2.0)
	for side in [-1.0, 1.0]:
		var sh := Vector2(side * 66, -4)
		var fist := Vector2(side * 112, 10 + raise)
		g.draw_line(sh, fist, dark, 22.0, true)
		g.draw_line(sh, fist, body, 14.0, true)
		var fp := PackedVector2Array([fist + Vector2(-22, -14), fist + Vector2(-6, -24), fist + Vector2(18, -18), fist + Vector2(24, 4),
			fist + Vector2(10, 22), fist + Vector2(-16, 20), fist + Vector2(-26, 2)])
		g.draw_colored_polygon(fp, body)
		g.draw_polyline(PackedVector2Array([fist + Vector2(-12, -6), fist + Vector2(0, 2), fist + Vector2(12, -4)]), lava, 4.0, true)
		if m.armed:
			g.draw_circle(fist, 30.0, _col(m, Color(GOLEM.lava, 0.25 * glow)), true, -1.0, true)
	# пламя на макушке
	for k in 5:
		var fx := (k - 2) * 17.0
		var h := 34.0 + 10.0 * sin(tt * 6.0 + k * 1.7) - absf(k - 2) * 7.0
		var base := Vector2(fx, -58 + absf(k - 2) * 6.0)
		var fl := PackedVector2Array([base + Vector2(-11, 6), base + Vector2(sin(tt * 8.0 + k) * 4.0, -h), base + Vector2(11, 6)])
		g.draw_colored_polygon(fl, lava)
		var fi := PackedVector2Array([base + Vector2(-5, 6), base + Vector2(sin(tt * 8.0 + k) * 2.0, -h * 0.55), base + Vector2(5, 6)])
		g.draw_colored_polygon(fi, hot)
	# тело-валун (неровный многоугольник)
	var pts := PackedVector2Array()
	for k in 18:
		var a := TAU * k / 18.0
		var rr := 1.0 + 0.06 * sin(k * 2.7) + 0.04 * cos(k * 4.1)
		pts.append(Vector2(cos(a) * 74.0 * rr, sin(a) * 62.0 * rr))
	g.draw_colored_polygon(pts, body)
	g.draw_colored_polygon(_ell(Vector2(0, 26), 62, 28, 20), _col(m, Color(GOLEM.dark, 0.5)))
	g.draw_colored_polygon(_ell(Vector2(-20, -32), 36, 13, 16, -0.2), _col(m, Color(GOLEM.light, 0.6)))
	# лавовые трещины
	for cr in [[Vector2(-58, -8), Vector2(-40, 2), Vector2(-46, 20)], [Vector2(56, -14), Vector2(40, -2), Vector2(50, 16)],
			[Vector2(-20, 44), Vector2(-6, 34), Vector2(10, 46)]]:
		var cp := PackedVector2Array(cr)
		g.draw_polyline(cp, lava, 6.0, true)
		g.draw_polyline(cp, hot, 2.0, true)
	# светящееся сердце
	g.draw_circle(Vector2(0, 30), 12.0 + 2.0 * glow, lava, true, -1.0, true)
	g.draw_circle(Vector2(0, 30), 6.0, hot, true, -1.0, true)
	for side in [-1.0, 1.0]:
		_eye(g, m, Vector2(side * 24, -14), 15.0, side)
	_face(g, m, 0.0, 24.0)


## 0.26: Звёздный скат (центр в 0,0; ширина ±130, высота -100..60).
static func _ray(g, m: Dictionary) -> void:
	var body := _col(m, RAY.body)
	var dark := _col(m, RAY.dark)
	var light := _col(m, RAY.light)
	var belly := _col(m, RAY.belly)
	var tt: float = m.t
	var flap := sin(tt * (9.0 if m.armed else 2.4)) * (14.0 if m.armed else 8.0)
	var glow := 0.6 + 0.4 * sin(tt * 3.0)
	if m.armed:
		glow = 0.85 + 0.15 * sin(tt * 14.0)
	g.draw_colored_polygon(_ell(Vector2(0, 58), 100, 10, 18), Color(0, 0, 0, 0.22 * float(m.get("alpha", 1.0))))
	# хвост с искрой
	var tail := PackedVector2Array()
	for k in 9:
		var u := float(k) / 8.0
		tail.append(Vector2(sin(tt * 3.0 + u * 3.0) * 10.0 * u, 30.0 + u * 30.0))
	g.draw_polyline(tail, dark, 6.0, true)
	_star(g, tail[tail.size() - 1], 8.0 + 2.0 * glow, _col(m, Color(RAY.star, glow)))
	# крылья-плавники (ромб тела с волной по краю)
	var wing := PackedVector2Array([Vector2(0, -60), Vector2(46, -40), Vector2(96, -14 + flap), Vector2(128, 4 + flap * 1.3),
		Vector2(92, 22 + flap * 0.6), Vector2(40, 34), Vector2(0, 40), Vector2(-40, 34), Vector2(-92, 22 + flap * 0.6),
		Vector2(-128, 4 + flap * 1.3), Vector2(-96, -14 + flap), Vector2(-46, -40)])
	g.draw_colored_polygon(wing, dark)
	var inner := PackedVector2Array()
	for q in wing:
		inner.append(q * 0.9 + Vector2(0, -3))
	g.draw_colored_polygon(inner, body)
	g.draw_colored_polygon(_ell(Vector2(0, 8), 44, 24, 18), belly.darkened(0.35))
	g.draw_colored_polygon(_ell(Vector2(-18, -30), 30, 9, 14, -0.15), _col(m, Color(RAY.light, 0.55)))
	# звёзды на крыльях
	for q in [Vector2(-84, -2), Vector2(-62, 14), Vector2(-104, 8), Vector2(84, -2), Vector2(62, 14), Vector2(104, 8), Vector2(-48, -20), Vector2(48, -20)]:
		var tw := 0.5 + 0.5 * sin(tt * 4.0 + q.x * 0.1)
		var qq: Vector2 = q + Vector2(0, flap * absf(q.x) / 128.0)
		_star(g, qq, 4.0 + 2.5 * tw * glow, _col(m, Color(RAY.star, 0.6 + 0.4 * tw)))
	# лунный серп на лбу
	g.draw_circle(Vector2(0, -38), 10.0, _col(m, Color(Ob4Draw.MOON_FACE, glow)), true, -1.0, true)
	g.draw_circle(Vector2(5, -41), 9.0, body, true, -1.0, true)
	# рожки-плавники у головы
	for side in [-1.0, 1.0]:
		g.draw_colored_polygon(PackedVector2Array([Vector2(side * 14, -44), Vector2(side * 30, -70), Vector2(side * 28, -42)]), light)
	for side in [-1.0, 1.0]:
		_eye(g, m, Vector2(side * 24, -12), 14.0, side)
	_face(g, m, 0.0, 22.0)


# ---------- Поле: цель удара, вспышки удара, подсказка ----------

static func draw_board(g) -> void:
	var st: Dictionary = g.guard
	if st.is_empty():
		return
	var fx = g.guard_fx
	var cs: float = g.CELL
	var bp: Vector2 = g.board_pos
	var kind: String = str(st.kind)
	var tt: float = fx.t
	var pulse := 0.5 + 0.5 * sin(tt * 8.0)
	var col: Color = ATK_COL.get(kind, WARN_COL)
	if kind != "" and g.state in [g.State.PLAYING, g.State.CLEARING, g.State.SETTLE]:
		match kind:
			"erupt":  # 0.25: колонки поднимутся снизу — подсветка колонки и стрелки вверх под полем
				for x in st.tgt:
					var cx: float = bp.x + int(x) * cs
					g.draw_rect(Rect2(cx + 3, bp.y + 4 * cs, cs - 6, (g.ROWS - 4) * cs), Color(col, 0.07 + 0.08 * pulse))
					g._rbox(Rect2(cx + 4, bp.y + (g.ROWS - 1) * cs + 4, cs - 8, cs - 8), Color(col, 0.2 + 0.2 * pulse), 10)
					var by: float = bp.y + g.ROWS * cs + 30.0 - fmod(tt * 30.0, 18.0)
					g.draw_polyline(PackedVector2Array([Vector2(cx + 14, by), Vector2(cx + cs / 2.0, by - 13), Vector2(cx + cs - 14, by)]), Color(col, 0.9), 5.0, true)
					attack_icon(g, kind, Vector2(cx + cs / 2.0, bp.y + (g.ROWS - 0.5) * cs), cs * 0.7)
			"rocks", "sprouts", "embers", "starfall":
				var land: Array = Guardian.drop_cells(g.board, st.tgt, int(st.get("pow", 1)), g.COLS, g.ROWS)
				for x in st.tgt:
					var top_y: int = g.ROWS
					for i in land:
						if int(i) % g.COLS == int(x):
							top_y = mini(top_y, int(i) / g.COLS)
					var cx: float = bp.x + int(x) * cs
					g.draw_rect(Rect2(cx + 3, bp.y, cs - 6, mini(top_y, g.ROWS) * cs), Color(col, 0.08 + 0.08 * pulse))
					for k in 2:  # стрелки вниз
						var ay := bp.y + 10.0 + fmod(tt * 40.0 + k * 22.0, 44.0)
						g.draw_polyline(PackedVector2Array([Vector2(cx + 16, ay), Vector2(cx + cs / 2.0, ay + 12), Vector2(cx + cs - 16, ay)]), Color(col, 0.85), 5.0, true)
				for i in land:
					var r := Rect2(bp + Vector2(int(i) % g.COLS, int(i) / g.COLS) * cs, Vector2(cs, cs)).grow(-4)
					g._rbox(r, Color(col, 0.22 + 0.2 * pulse), 10)
					g.draw_rect(r, Color(col, 0.9), false, 3.0)
					attack_icon(g, kind, r.get_center(), cs * 0.7)
			"wall":
				var nr := int(st.get("pow", 1))
				var r := Rect2(bp + Vector2(0, (g.ROWS - nr) * cs), Vector2(g.COLS * cs, nr * cs))
				g._rbox(r, Color(col, 0.12 + 0.12 * pulse), 10)
				g.draw_rect(r.grow(-2), Color(col, 0.8), false, 3.0)
				var by: float = bp.y + g.ROWS * cs + 30.0 - fmod(tt * 30.0, 18.0)
				for x in g.COLS:
					var cx: float = bp.x + (x + 0.5) * cs
					g.draw_polyline(PackedVector2Array([Vector2(cx - 14, by), Vector2(cx, by - 13), Vector2(cx + 14, by)]), Color(col, 0.9), 5.0, true)
			"frost":
				for i in st.tgt:
					var r := Rect2(bp + Vector2(int(i) % g.COLS, int(i) / g.COLS) * cs, Vector2(cs, cs)).grow(-3)
					g._rbox(r, Color(col, 0.2 + 0.2 * pulse), 10)
					g.draw_rect(r, Color(ObstaclesDraw.ICE_EDGE, 0.95), false, 3.0)
					snowflake(g, r.get_center(), cs * 0.3, Color(Color.WHITE, 0.9), 3.0)
			"eclipse":  # 0.26: клетки станут тёмными лунами
				for i in st.tgt:
					var r := Rect2(bp + Vector2(int(i) % g.COLS, int(i) / g.COLS) * cs, Vector2(cs, cs)).grow(-3)
					g._rbox(r, Color(Ob4Draw.NIGHT, 0.35 + 0.25 * pulse), 10)
					g.draw_rect(r, Color(col, 0.95), false, 3.0)
					attack_icon(g, kind, r.get_center(), cs * 0.62)
	for f in fx.flashes:
		var i: int = f.i
		var a: float = 1.0 - f.t / 0.5
		g._rbox(Rect2(bp + Vector2(i % g.COLS, i / g.COLS) * cs, Vector2(cs, cs)).grow(2.0 + 6.0 * f.t), Color(1, 1, 1, 0.6 * a), 12)
	_draw_tip(g)
	if fx.dead_t >= 0.0 and fx.dead_t < DEFEAT_TIME + 0.4:  # «Страж побеждён!» над полем
		var k: float = clampf(fx.dead_t / 0.25, 0.0, 1.0)
		var a: float = clampf((DEFEAT_TIME + 0.4 - fx.dead_t) / 0.3, 0.0, 1.0)
		var r := Rect2(bp.x + 20, bp.y + 4.2 * cs, g.COLS * cs - 40, 1.6 * cs)
		var c := r.get_center()
		r = Rect2(c - r.size * (0.4 + 0.6 * k) / 2.0, r.size * (0.4 + 0.6 * k))
		g._rbox(r.grow(4), Color(g.ACCENT, 0.5 * a), 26)
		g._rbox(r, Color(0.14, 0.07, 0.26, 0.95 * a), 22)
		for q in 5:
			var ang: float = fx.t * 2.0 + TAU * q / 5.0
			_star(g, c + Vector2(cos(ang) * (r.size.x * 0.5 + 6), sin(ang) * (r.size.y * 0.5 + 6)), 11.0, Color(Color("#FFE08A"), a))
		var txt := I18n.t("guard_defeat")
		var fs := fit(g, txt, r.size.x - 30, Guardian.POP_BIG)
		g.draw_string(g.font, Vector2(r.position.x, c.y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(g.ACCENT, a))


## Подсказка о бое на первых фигурах (если на уровне есть подсказка о препятствии — после неё).
static func _draw_tip(g) -> void:
	var n: int = int(g.pieces_used)
	var from := 0 if str(g.obst_tip) == "" else 2
	if n < from or n >= from + 2 or g.state != g.State.PLAYING or g.guard.is_empty():
		return
	var bp: Vector2 = g.board_pos
	var r := Rect2(bp.x + 10, bp.y + 10, g.COLS * g.CELL - 20, 64)
	g._rbox(r.grow(3), Color(HP_COL, 0.4), 20)
	g._rbox(r, Color(0.1, 0.06, 0.2, 0.94), 18)
	heart(g, r.position + Vector2(34, 32), 30.0)
	var txt := I18n.t("guard_tip")
	g.draw_string(g.font, Vector2(r.position.x + 64, r.get_center().y + 9), txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 72, fit(g, txt, r.size.x - 76, 26), g.TEXT)


# ---------- Панель справа и карта ----------

## Цель на панели: «СТРАЖ», сердечко и здоровье.
static func draw_panel(g, y: float, pw: float, lab: int) -> void:
	var st: Dictionary = g.guard
	if st.is_empty():
		return
	var px: float = g.panel_x
	g.draw_string(g.font, Vector2(px, y), I18n.t("panel_guard"), HORIZONTAL_ALIGNMENT_LEFT, pw, lab, g.DIM)
	heart(g, Vector2(px + 22, y + 38), 44.0 * (1.0 + 0.2 * g.guard_fx.hurt))
	var big: int = g.access.fs(38)
	var txt := "%d/%d" % [int(st.hp), int(st.max)]
	g.draw_string(g.font, Vector2(px + 52, y + 52), txt, HORIZONTAL_ALIGNMENT_LEFT, pw - 52, fit(g, txt, pw - 56, big), HP_COL)


## Значок стража на карте (на 10-м уровне зала).
static func map_badge(g, c: Vector2, n: int) -> void:
	var at := c + Vector2(40, -40)
	var id := Guardian.kind_of(n)
	g.draw_circle(at, 25, Color(0.06, 0.035, 0.13, 0.92), true, -1.0, true)
	g.draw_arc(at, 25, 0, TAU, 32, Color(HP_COL, 0.9), 3.0, true)
	var body: Color = VINE.body if id == "vine" else (GOLEM.body if id == "golem" else (RAY.body if id == "ray" else CRAB.body))
	if id == "ray":  # 0.26: крылья-плавники и звёздочка
		g.draw_colored_polygon(PackedVector2Array([at + Vector2(-22, 6), at + Vector2(0, -10), at + Vector2(22, 6), at + Vector2(0, 14)]), RAY.dark)
		_star(g, at + Vector2(0, -15), 6.0, RAY.star)
	elif id == "golem":  # 0.25: язычки пламени на макушке
		for k in 3:
			var fx := at + Vector2((k - 1) * 8.0, -8)
			g.draw_colored_polygon(PackedVector2Array([fx + Vector2(-5, 2), fx + Vector2(0, -14 + absf(k - 1) * 4.0), fx + Vector2(5, 2)]), GOLEM.lava)
	elif id == "vine":
		for k in 3:
			g.draw_colored_polygon(_leaf(at + Vector2(0, -6), 16.0, -PI / 2.0 + (k - 1) * 0.5), VINE.light)
	else:
		for side in [-1.0, 1.0]:
			g.draw_circle(at + Vector2(side * 14, -6), 6.0, CRAB.light, true, -1.0, true)
	g.draw_colored_polygon(_ell(at + Vector2(0, 4), 13, 11, 16), body)
	for side in [-1.0, 1.0]:
		g.draw_circle(at + Vector2(side * 5, 1), 3.6, Color.WHITE, true, -1.0, true)
		g.draw_circle(at + Vector2(side * 5, 2), 1.8, Color("#1A1030"), true, -1.0, true)
