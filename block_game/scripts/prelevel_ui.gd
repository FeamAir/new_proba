extends RefCounted
## Cascado 0.23: экран перед уровнем — цель уровня и бустеры из запаса (scripts/boosters.gd).
## Показывается из game.gd play_level («Играть» на главном экране, уровень на карте, «Дальше» после победы),
## только если бустеры открыты (уровень 11+) и в запасе что-то есть. Повтор после поражения и «Ещё раз»
## экран не показывают — быстрый повтор не замедляется. Выбор по умолчанию пустой: крупная кнопка «Играть»
## сразу начинает уровень без бустеров. «Запомнить выбор» (выключено по умолчанию) — в следующий раз
## включены те же бустеры (если они есть в запасе). Не больше Boosters.SLOTS бустеров на уровень.
## В «Бесконечных глубинах» экрана нет.

const I18n := preload("res://scripts/i18n.gd")
const Boosters := preload("res://scripts/boosters.gd")
const Levels := preload("res://scripts/levels.gd")
const Specials := preload("res://scripts/specials.gd")
const SpecialsDraw := preload("res://scripts/specials_draw.gd")
const ObstaclesDraw := preload("res://scripts/obstacles_draw.gd")
const StarGoal := preload("res://scripts/star_goal.gd")
const Chapters := preload("res://scripts/chapters.gd")
const RiseUI := preload("res://scripts/rise_ui.gd")  # 0.23: значок «Растущего камня»
const Ob3Draw := preload("res://scripts/obstacles3_draw.gd")  # 0.25: значки углей и гейзера
const Ob4Draw := preload("res://scripts/obstacles4_draw.gd")  # 0.26: значки луны и метеорита

const PANEL := Color("#21143F")

var g
var c                    # холст (scripts/boost_canvas.gd)
var open := false
var level := 0
var sel: Array = []      # включённые бустеры
var focus := ""          # последний тронутый бустер (его описание внизу)
var t := 0.0
var toast := ""
var toast_t := 0.0
var rects := {}
var pending: Array = []  # выбранное и списанное — сработает в начале уровня pending_level
var pending_level := 0


func _init(game, canvas) -> void:
	g = game
	c = canvas


func wants(n: int) -> bool:
	return n >= Boosters.UNLOCK and Boosters.total(g.meta) > 0


func open_for(n: int) -> void:
	open = true
	level = n
	t = 0.0
	toast_t = 0.0
	focus = ""
	sel = []
	if g.meta.boost_keep:
		for k in g.meta.boost_last:
			if Boosters.count(g.meta, k) > 0 and sel.size() < Boosters.SLOTS:
				sel.append(k)


func close() -> void:
	open = false
	g.play("click", 0.9)


## «Играть»: выбранные бустеры списываются и запоминаются, уровень начинается.
func start() -> void:
	var used: Array = []
	for k in sel:
		if Boosters.use(g.meta, k):
			used.append(k)
	g.meta.boost_last = used.duplicate()
	pending = used
	pending_level = level
	open = false
	g.play("click")
	g._save()
	g.start_level(level)


## Бустеры для уровня n (один раз).
func take(n: int) -> Array:
	var r: Array = pending if pending_level == n else []
	pending = []
	pending_level = 0
	return r


func toggle(k: String) -> void:
	focus = k
	if sel.has(k):
		sel.erase(k)
		g.play("rotate", 0.9)
	elif Boosters.count(g.meta, k) <= 0:
		_say(I18n.t("pre_none"))
	elif sel.size() >= Boosters.SLOTS:
		_say(I18n.t("pre_max") % Boosters.SLOTS)
	else:
		sel.append(k)
		g.play("crystal", 1.2, -4.0)


func _say(s: String) -> void:
	toast = s
	toast_t = 1.8
	g.play("land", 0.8, -6.0)


func update(delta: float) -> void:
	if not open:
		return
	t += delta
	toast_t = maxf(0.0, toast_t - delta)


# ---------- Рисование ----------

func layout() -> Dictionary:
	var y0: float = g.H * 0.5 - 450.0
	var L := {"panel": Rect2(30, y0, 660, 900), "y0": y0}
	for i in Boosters.KINDS.size():
		L["tile_" + Boosters.KINDS[i]] = Rect2(50 + i * 126, y0 + 372, 116, 156)
	L.keep = Rect2(60, y0 + 600, 600, 52)
	L.play = Rect2(90, y0 + 668, 540, 120)
	L.back = Rect2(200, y0 + 806, 320, 74)
	return L


func goal_text(p: Dictionary) -> String:
	var gl := Specials.goal_of(p)
	if gl == Specials.GOAL_CRYSTALS:
		return I18n.t("pre_goal_crystals") % clampi(int(p.get("c", 1)), 1, 8)
	return I18n.t("goal_" + gl + "_start")


## 0.23: строка «Камень растёт снизу!» для уровня с подъёмом ("" — подъёма нет).
func rise_text(p: Dictionary) -> String:
	return I18n.t("pre_rise") if int(p.get("rise", 0)) > 0 else ""


## 0.25: ключ строки о новом препятствии Главы 3 ("pre_geyser" / "pre_ember"; "" — их нет на уровне).
## 0.26: и Главы 4 — "pre_meteor" / "pre_moon" (они новее, поэтому первыми).
static func obst_key(p: Dictionary) -> String:
	if int(p.get("meteor", 0)) > 0:
		return "pre_meteor"
	if int(p.get("moon", 0)) > 0:
		return "pre_moon"
	if int(p.get("geyser", 0)) > 0:
		return "pre_geyser"
	if int(p.get("ember", 0)) > 0:
		return "pre_ember"
	return ""


func draw() -> void:
	rects.clear()
	var L := layout()
	var a := clampf(t / 0.2, 0.0, 1.0)
	c.draw_rect(Rect2(0, 0, c.W, g.H), Color(0.03, 0.02, 0.07, 0.86 * a))
	var pr: Rect2 = L.panel
	c._rbox(pr.grow(4), Color(0.5, 0.35, 0.9, 0.35), 40)
	c._rbox(pr, PANEL, 36)
	var y0: float = L.y0
	var cx: float = c.W / 2.0
	var title := I18n.t("level_n") % level
	c.shadow_text(cx, y0 + 76, title, c.fit(title, 560, 54), c.TEXT, 600)
	var hall := Chapters.hall_title(Chapters.hall_of(level))
	c.ftext(cx, y0 + 116, hall, 24, c.DIM, 580)
	# цель уровня
	var p: Dictionary = Levels.params(level)
	var gb := Rect2(60, y0 + 140, 600, 160)
	c._rbox(gb, Color(0.1, 0.06, 0.2, 0.95), 26)
	var ic := gb.position + Vector2(78, 80)
	c.draw_circle(ic, 56, Color(0.3, 0.2, 0.55, 0.5), true, -1.0, true)
	match Specials.goal_of(p):
		Specials.GOAL_PET:
			SpecialsDraw.draw_pet(c, ic - Vector2(40, 46), 80, true)
		Specials.GOAL_CHEST:
			SpecialsDraw.chest_icon(c, ic, 74)
		Specials.GOAL_FF:
			ObstaclesDraw.ff_icon(c, ic, 70)
		Specials.GOAL_EMBERS:
			Ob3Draw.ember_icon(c, ic, 70)
		Specials.GOAL_MOONS:
			Ob4Draw.moon_icon(c, ic, 70, true)
		_:
			c.crystal_icon(ic, 64)
	c.text(gb.position + Vector2(156, 44), I18n.t("pre_goal"), 22, c.DIM)
	if rise_text(p) != "":  # 0.23: «Растущий камень» — справа от «Цель», красным, со значком
		var rt := rise_text(p)
		var rfs: int = c.fit(rt, 330, 22)
		var rw: float = c.font.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x
		var rx: float = gb.end.x - 22 - rw
		RiseUI.icon(c, Vector2(rx - 24, gb.position.y + 36), 13.0)
		c.text(Vector2(rx, gb.position.y + 44), rt, rfs, RiseUI.RED)
	elif obst_key(p) != "":  # 0.25: угли / гейзер — справа от «Цель», со значком (подъём важнее — он показан выше)
		var ok := obst_key(p)
		var ot := I18n.t(ok)
		# 0.26: строка со значком не наезжает на «Цель» (ширина — от конца слова «Цель» до края блока)
		var lw: float = c.font.get_string_size(I18n.t("pre_goal"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var ofs: int = c.fit(ot, minf(330.0, gb.size.x - 22.0 - 156.0 - lw - 52.0), 22)
		var ow: float = c.font.get_string_size(ot, HORIZONTAL_ALIGNMENT_LEFT, -1, ofs).x
		var ox: float = gb.end.x - 22 - ow
		var oc := Vector2(ox - 24, gb.position.y + 36)
		var ocol: Color = Ob3Draw.EMBER_GLOW if ok == "pre_ember" else Ob3Draw.STEAM
		match ok:
			"pre_geyser":
				Ob3Draw.geyser_icon(c, oc, 30.0)
			"pre_ember":
				Ob3Draw.ember_icon(c, oc, 30.0)
			"pre_moon":  # 0.26
				Ob4Draw.moon_icon(c, oc, 30.0, true)
				ocol = Ob4Draw.MOON_GLOW
			"pre_meteor":
				Ob4Draw.meteor_icon(c, oc, 30.0)
				ocol = Ob4Draw.STAR_GOLD
		c.text(Vector2(ox, gb.position.y + 44), ot, ofs, ocol)
	var gt := goal_text(p)
	c.draw_multiline_string(c.font, gb.position + Vector2(156, 82), gt, HORIZONTAL_ALIGNMENT_LEFT, 420, c.fit(gt, 820, 30), 2, c.TEXT)
	var lim := StarGoal.limit(int(p.get("par", 10)), 3)
	for i in 3:
		c.star(gb.position + Vector2(170 + i * 30, 136), 13, c.ACCENT)
	c.text(gb.position + Vector2(254, 145), I18n.t("pre_stars") % [lim, I18n.forms("win_pieces_forms", lim)], 24, c.ACCENT)
	# бустеры
	c.text(Vector2(60, y0 + 352), I18n.t("pre_boosters"), 28, c.TEXT)
	var cnt := I18n.t("pre_count") % [sel.size(), Boosters.SLOTS]
	c.text(Vector2(360, y0 + 352), cnt, c.fit(cnt, 300, 24), c.ACCENT if sel.size() > 0 else c.DIM, 300, HORIZONTAL_ALIGNMENT_RIGHT)
	for k in Boosters.KINDS:
		var r: Rect2 = L["tile_" + k]
		rects["tile_" + k] = r
		_tile(r, k)
	# описание тронутого бустера / подсказка
	var d := Boosters.desc_of(focus) if focus != "" else I18n.t("pre_hint")
	if toast_t > 0.0:
		d = toast
	c.ftext(cx, y0 + 572, d, 24, Color("#FF9FB0") if toast_t > 0.0 else c.DIM, 600)
	# «Запомнить выбор»
	var kr: Rect2 = L.keep
	rects.keep = kr
	var on: bool = g.meta.boost_keep
	var bx := Rect2(kr.position + Vector2(80, 10), Vector2(32, 32))
	c._rbox(bx, Color(0.3, 0.2, 0.55) if not on else c.ACCENT, 8)
	if on:
		c.draw_polyline(PackedVector2Array([bx.position + Vector2(7, 16), bx.position + Vector2(14, 24), bx.position + Vector2(26, 8)]), c.DARK_TEXT, 4.0, true)
	var kt := I18n.t("pre_keep")
	c.text(Vector2(bx.end.x + 14, kr.position.y + 36), kt, c.fit(kt, 380, 24), c.TEXT if on else c.DIM)
	# «Играть» и «Назад»
	var pl: Rect2 = L.play
	var pulse := 1.0 + 0.025 * sin(g.t_total * 4.0)
	var pb := Rect2(pl.get_center() - pl.size * pulse / 2.0, pl.size * pulse)
	rects.play = pl
	c.button(pb, "", true, 54)
	c.ftext(cx, pl.position.y + 72, I18n.t("play"), 56, c.DARK_TEXT, pl.size.x - 40)
	var sub := I18n.t("pre_with") % sel.size() if sel.size() > 0 else I18n.t("pre_without")
	c.ftext(cx, pl.end.y - 14, sub, 24, Color("#5A3A10"), pl.size.x - 40)
	rects.back = c.button(L.back, I18n.t("pre_back"), false, 30)


func _tile(r: Rect2, k: String) -> void:
	var n := Boosters.count(g.meta, k)
	var on := sel.has(k)
	var col: Color = Boosters.COLORS[k]
	if on:
		var pulse := 0.5 + 0.5 * sin(g.t_total * 5.0)
		c._rbox(r.grow(5), Color(col, 0.45 + 0.3 * pulse), 26)
	c._rbox(r, Color(0.16, 0.1, 0.32) if n > 0 else Color(0.1, 0.07, 0.18), 22)
	var a := 1.0 if n > 0 else 0.35
	SpecialsDraw.boost_icon(c, r.position + Vector2(r.size.x / 2.0, 62), 84, k, a)
	var nm := I18n.t("bst_" + k + "_s")
	c.text(Vector2(r.position.x, r.end.y - 16), nm, c.fit(nm, r.size.x - 10, 21), Color(c.TEXT, a), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	# сколько в запасе
	var br := Rect2(r.end.x - 46, r.position.y - 8, 52, 32)
	c.pill(br, Color(col.darkened(0.2), a) if n > 0 else Color(0.25, 0.2, 0.35))
	c.text(Vector2(br.position.x, br.position.y + 24), "×%d" % n, 20, Color.WHITE if n > 0 else c.DIM, br.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if on:
		var ck := r.position + Vector2(18, 18)
		c.draw_circle(ck, 15, c.ACCENT, true, -1.0, true)
		c.draw_polyline(PackedVector2Array([ck + Vector2(-7, 0), ck + Vector2(-2, 6), ck + Vector2(8, -6)]), c.DARK_TEXT, 3.5, true)


func tap(pos: Vector2) -> void:
	if t < 0.25:
		return  # защита от двойного касания (кнопка, открывшая экран)
	if rects.get("play", Rect2()).has_point(pos):
		start()
		return
	if rects.get("back", Rect2()).has_point(pos):
		close()
		return
	if rects.get("keep", Rect2()).has_point(pos):
		g.meta.boost_keep = not g.meta.boost_keep
		g.play("click")
		return
	for k in Boosters.KINDS:
		if rects.get("tile_" + k, Rect2()).grow(4).has_point(pos):
			toggle(k)
			return
