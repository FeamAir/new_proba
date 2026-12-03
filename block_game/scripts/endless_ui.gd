extends RefCounted
## 0.22: экраны режима «Бесконечные глубины» (правила — scripts/endless.gd): кнопка на главном экране,
## панель глубины у поля, предупреждение о подъёме, выбор закона яруса, итог забега (в стиле near_miss.gd:
## глубина против рекорда, полоска, медали, крупное «Ещё раз»). Все функции статические, рисуют на узле игры g.

const Endless := preload("res://scripts/endless.gd")
const I18n := preload("res://scripts/i18n.gd")
const ObstaclesDraw := preload("res://scripts/obstacles_draw.gd")
const RiseUI := preload("res://scripts/rise_ui.gd")

const DEEP := Color("#3FD0FF")
const WARM := Color("#FFD27A")


# ---------- Главный экран ----------

## Кнопка «Бесконечные глубины» над строкой зала (над кнопкой «Играть»).
static func home_rect(g) -> Rect2:
	return Rect2((g.W - 440.0) / 2.0, g.H - 488.0, 440.0, 64.0)


static func draw_home_button(g) -> void:
	var r := home_rect(g)
	var on := Endless.unlocked(g)
	var pulse := 0.5 + 0.5 * sin(g.t_total * 2.5)
	if on:
		g._rbox(r.grow(3), Color(DEEP, 0.25 + 0.2 * pulse), 34)
	g._rbox(r, Color(0.05, 0.08, 0.18, 0.92) if on else Color(0.06, 0.04, 0.12, 0.8), 32)
	var ic := r.position + Vector2(40, r.size.y / 2.0)
	depth_icon(g, ic, 26.0, 1.0 if on else 0.45)
	var txt := I18n.t("end_title")
	var sc = g.screens
	var fs: int = sc.fit_size(txt, r.size.x - 120.0, 30)
	g.draw_string(g.font, Vector2(r.position.x + 70, r.get_center().y + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 120.0, fs, g.TEXT if on else g.DIM)
	if on and int(g.endless_best) > 0:
		var med := Endless.medal_of(int(g.endless_best))
		if med >= 0:
			medal(g, r.end - Vector2(34, r.size.y / 2.0), 16.0, med, true)
	elif not on:
		sc._lock_icon(r.end - Vector2(34, r.size.y / 2.0), 16.0, g.DIM)


## Касание на главном экране. true — забрано.
static func tap_home(g, pos: Vector2) -> bool:
	if not home_rect(g).has_point(pos):
		return false
	g.play("click")
	if Endless.unlocked(g):
		g.start_endless()
	else:
		g.screens.say(I18n.t("end_locked") % Endless.UNLOCK)
	return true


## Значок: стрелка вниз сквозь слои камня.
static func depth_icon(g, c: Vector2, s: float, a := 1.0) -> void:
	for i in 3:
		var y := c.y - s * 0.55 + i * s * 0.5
		g._rbox(Rect2(c.x - s, y, s * 2.0, s * 0.36), Color(Color("#4A3B6B").lightened(0.1 * i), a), 4)
	g.draw_line(c + Vector2(0, -s * 0.9), c + Vector2(0, s * 0.55), Color(DEEP, a), s * 0.22, true)
	g.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.45, s * 0.35), c + Vector2(s * 0.45, s * 0.35), c + Vector2(0, s * 0.95)]), Color(DEEP, a))


## Медаль: кружок цвета i (бронза/серебро/золото), on — получена.
static func medal(g, c: Vector2, r: float, i: int, on: bool) -> void:
	var col: Color = Endless.MEDAL_COL[i]
	if not on:
		g.draw_circle(c, r, Color(1, 1, 1, 0.08), true, -1.0, true)
		g.draw_arc(c, r, 0, TAU, 24, Color(col, 0.35), 2.0, true)
		return
	g.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.7, -r * 0.5), c + Vector2(-r * 0.2, -r * 1.6), c + Vector2(r * 0.1, -r * 1.6), c + Vector2(-r * 0.2, -r * 0.6)]), Color("#3F7FD0"))
	g.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.7, -r * 0.5), c + Vector2(r * 0.2, -r * 1.6), c + Vector2(-r * 0.1, -r * 1.6), c + Vector2(r * 0.2, -r * 0.6)]), Color("#FF5A7A"))
	g.draw_circle(c, r, col.darkened(0.3), true, -1.0, true)
	g.draw_circle(c, r * 0.82, col, true, -1.0, true)
	var st := PackedVector2Array()
	for k in 10:
		var ang := -PI / 2.0 + k * PI / 5.0
		st.append(c + Vector2(cos(ang), sin(ang)) * (r * 0.5 if k % 2 == 0 else r * 0.22))
	g.draw_colored_polygon(st, Color(1, 1, 1, 0.75))


# ---------- Уровень ----------

## 0.23: шапка забега — название режима «Бесконечные глубины» (вместо названия игры), чтобы режим было не спутать.
## Слева от кнопки «Совиное время» (owl.rect); размер шрифта ужимается по ширине.
static func draw_header(g) -> void:
	var txt := I18n.t("end_header")
	var left := 24.0
	var right: float = g.owl.rect.position.x - 14.0
	depth_icon(g, Vector2(left + 24, 84), 20.0)
	var x := left + 58.0
	var fs: int = g.screens.fit_size(txt, right - x, 44) if g.screens else 36
	g.draw_string(g.font, Vector2(x + 2, 100 + 3), txt, HORIZONTAL_ALIGNMENT_LEFT, right - x, fs, Color(0, 0, 0, 0.35))
	g.draw_string(g.font, Vector2(x, 100), txt, HORIZONTAL_ALIGNMENT_LEFT, right - x, fs, DEEP)

## Панель вместо счётчика кристаллов: глубина, ярус, через сколько фигур подъём.
static func draw_panel(g, y: float, pw: float, lab: int) -> void:
	var st: Dictionary = g.deep
	g.draw_string(g.font, Vector2(g.panel_x, y), I18n.t("end_panel_depth"), HORIZONTAL_ALIGNMENT_LEFT, pw, lab, g.DIM)
	var big: int = g.access.fs(38)
	var txt := I18n.t("end_m") % Endless.depth(st)
	var fs: int = g.screens.fit_size(txt, pw, big)
	g.draw_string(g.font, Vector2(g.panel_x, y + 48), txt, HORIZONTAL_ALIGNMENT_LEFT, pw, fs, DEEP)
	# подъём: точки — сколько фигур осталось
	var left := int(st.get("left", 0))
	var every := Endless.rise_every(int(st.get("tier", 0)), Endless.tw(st, "slow"))
	var n := mini(maxi(every, left), 9)
	var dw := minf(18.0, (pw - 34.0) / maxf(1.0, n))
	for i in n:
		var on := i < left
		var c := Vector2(g.panel_x + 30.0 + i * dw, y + 74)
		g.draw_circle(c, 6.0 if on else 4.0, (Color("#FF6B8A") if left <= 1 else WARM) if on else Color(1, 1, 1, 0.2), true, -1.0, true)
	var ac := Vector2(g.panel_x + 10.0, y + 74)
	g.draw_colored_polygon(PackedVector2Array([ac + Vector2(-7, 5), ac + Vector2(7, 5), ac + Vector2(0, -7)]), WARM)


## Поверх поля: предупреждение о подъёме (последняя фигура до подъёма) и окно выбора закона яруса.
static func draw(g) -> void:
	var st: Dictionary = g.deep
	if int(st.get("left", 9)) <= 1 and g.state == g.State.PLAYING and not Endless.holds(g):
		RiseUI.warn_bar(g)  # 0.23: та же полоска — и на уровнях с «Растущим камнем»
	if Endless.holds(g):
		_draw_pick(g)


static func pick_rects(g) -> Array:
	var out: Array = []
	var n: int = g.deep.pick.size()
	var y: float = g.H * 0.5 - 160.0
	for i in n:
		out.append(Rect2(50, y + i * 150.0, g.W - 100.0, 132.0))
	return out


static func _draw_pick(g) -> void:
	var st: Dictionary = g.deep
	g.draw_rect(Rect2(0, 0, g.W, g.H), Color(0.03, 0.02, 0.07, 0.86))
	var y0: float = g.H * 0.5 - 300.0
	var sc = g.screens
	var title := I18n.t("end_tier") % (int(st.tier) + 1)
	sc._shadow_text(g.W / 2.0, y0, title, sc.fit_size(title, g.W - 80.0, 52), g.ACCENT)
	var sub := I18n.t("end_pick_sub") % Endless.depth(st)
	sc._ctext(g.W / 2.0, y0 + 56, sub, sc.fit_size(sub, g.W - 80.0, 28), g.TEXT)
	var rs := pick_rects(g)
	for i in rs.size():
		var id: String = st.pick[i]
		var r: Rect2 = rs[i]
		var col: Color = Endless.TWIST_COL[id]
		var pulse := 0.5 + 0.5 * sin(g.t_total * 3.0 + i * 1.3)
		g._rbox(r.grow(4), Color(col, 0.25 + 0.25 * pulse), 30)
		g._rbox(r, Color(0.14, 0.08, 0.28, 0.98), 26)
		twist_icon(g, r.position + Vector2(70, r.size.y / 2.0), 44.0, id)
		var name := I18n.t("end_tw_" + id)
		var have := Endless.tw(st, id)
		if have > 0:
			name += "  ×%d" % (have + 1)
		var tw := r.size.x - 150.0
		g.draw_string(g.font, Vector2(r.position.x + 130, r.position.y + 54), name, HORIZONTAL_ALIGNMENT_LEFT, tw, sc.fit_size(name, tw, 34), col.lightened(0.3))
		var d := I18n.t("end_tw_" + id + "_d")
		g.draw_string(g.font, Vector2(r.position.x + 130, r.position.y + 98), d, HORIZONTAL_ALIGNMENT_LEFT, tw, sc.fit_size(d, tw, 24), g.DIM)


## Значки законов яруса.
static func twist_icon(g, c: Vector2, s: float, id: String) -> void:
	var col: Color = Endless.TWIST_COL[id]
	g.draw_circle(c, s, Color(col, 0.18), true, -1.0, true)
	match id:
		"bombs":
			const SD := preload("res://scripts/specials_draw.gd")
			SD.draw_bomb(g, c - Vector2(s, s) * 0.7, s * 1.4)
		"fireflies":
			ObstaclesDraw.draw_firefly(g, c, s * 1.5, g.t_total)
		"slow":
			# черепашка-панцирь: полукруг с шестиугольниками
			g.draw_circle(c + Vector2(0, s * 0.15), s * 0.6, col.darkened(0.3), true, -1.0, true)
			g.draw_circle(c + Vector2(0, s * 0.1), s * 0.5, col, true, -1.0, true)
			g.draw_circle(c + Vector2(s * 0.62, -s * 0.05), s * 0.2, col.lightened(0.2), true, -1.0, true)
			g.draw_rect(Rect2(c + Vector2(-s * 0.7, s * 0.2), Vector2(s * 1.4, s * 0.5)), Color(0.14, 0.08, 0.28, 1.0))
			for x in [-0.35, 0.35]:
				g.draw_circle(c + Vector2(x * s, s * 0.25), s * 0.14, col.darkened(0.2), true, -1.0, true)
		"skill":
			for k in 8:
				var a: float = k * TAU / 8.0 + g.t_total
				g.draw_line(c, c + Vector2(cos(a), sin(a)) * s * (0.75 if k % 2 == 0 else 0.45), col.lightened(0.3), 4.0, true)
			g.draw_circle(c, s * 0.3, Color("#FFE08A"), true, -1.0, true)
		"calm":
			for k in 3:
				var y := c.y - s * 0.4 + k * s * 0.4
				var pts := PackedVector2Array()
				for q in 9:
					var t := q / 8.0
					pts.append(Vector2(c.x - s * 0.7 + t * s * 1.4, y + sin(t * TAU + k) * s * 0.12))
				g.draw_polyline(pts, col.lightened(0.2), 5.0, true)


## Касание в забеге (выбор закона). true — забрано.
static func tap(g, pos: Vector2) -> bool:
	if not Endless.holds(g):
		return false
	var rs := pick_rects(g)
	for i in rs.size():
		if rs[i].has_point(pos):
			Endless.choose(g, i)
			return true
	return true


# ---------- Итог забега ----------

static func draw_lose(g) -> void:
	var sc = g.screens
	sc.rects.clear()
	var st: Dictionary = g.deep
	var H: float = g.H
	var t: float = g.state_time
	var m := Endless.depth(st)
	var best_before := int(st.get("best_before", 0))
	var record := maxi(best_before, m)
	g.draw_rect(Rect2(0, 0, g.W, H), Color(0.05, 0.03, 0.1, 0.84))
	var y0 := H * 0.5 - 450.0
	var cx: float = g.W / 2.0
	sc.avatar(Vector2(cx, y0 + 80), 64)
	var close: bool = not st.get("new_best", false) and best_before > 0 and m >= int(best_before * 0.8)
	var title := I18n.t("end_new_best") if st.get("new_best", false) else (I18n.t("end_close") if close else I18n.t("end_over"))
	sc._shadow_text(cx, y0 + 206, title, sc.fit_size(title, 640, 52), g.ACCENT if (st.get("new_best", false) or close) else g.TEXT)
	var head := I18n.t("end_depth_line") % m
	sc._shadow_text(cx, y0 + 282, head, sc.fit_size(head, 650, 46), DEEP)
	# полоска: глубина против рекорда
	var k := clampf((t + 0.2) / 0.6, 0.0, 1.0)
	var part := float(m) / maxf(1.0, record)
	var done: float = part * (k * k * (3.0 - 2.0 * k))
	var bar := Rect2(90, y0 + 314, g.W - 180, 46)
	g._rbox(bar.grow(4), Color(1, 1, 1, 0.12), 26)
	g._rbox(bar, Color(0.12, 0.07, 0.24, 1.0), 23)
	if done > 0.01:
		var fr := Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * done), bar.size.y))
		g._rbox(fr, DEEP.lerp(WARM, done), 23)
		g._rbox(Rect2(fr.position + Vector2(6, 4), Vector2(fr.size.x - 12, fr.size.y * 0.35)), Color(1, 1, 1, 0.25), 12)
	var rec := I18n.t("end_record") % record
	sc._ctext(cx, bar.end.y + 42, rec, sc.fit_size(rec, 620, 30), g.TEXT)
	# медали по рекорду: получена / следующая
	var my := bar.end.y + 104
	var rmed := Endless.medal_of(record)
	for i in 3:
		var c := Vector2(cx + (i - 1) * 150.0, my)
		var pop := 1.0
		if int(st.get("medal_new", -1)) == i:
			pop = 1.0 + 0.3 * maxf(0.0, 1.0 - absf(t - 0.9) / 0.3)
		medal(g, c, 30.0 * pop, i, i <= rmed)
		var lbl := I18n.t("end_m") % Endless.MEDALS[i]
		sc._ctext(c.x, my + 64, lbl, 24, Endless.MEDAL_COL[i] if i <= rmed else g.DIM, 150)
	var nxt := rmed + 1
	var line := I18n.t("end_to_medal_" + str(nxt)) % (Endless.MEDALS[nxt] - record) if nxt < 3 else I18n.t("end_all_medals")
	sc._ctext(cx, my + 108, line, sc.fit_size(line, 620, 26), WARM)
	# осколки
	var rw := int(st.get("reward", 0))
	if rw > 0:
		var rt := "+%d %s" % [rw, sc.shards_word(rw)]
		sc.shard_icon(Vector2(cx - 90, my + 150), 16)
		sc._text(Vector2(cx - 64, my + 162), rt, 30, g.CRYSTAL_COL)
	if t > 0.8:
		sc._button("retry", Rect2(80, y0 + 650, g.W - 160, 140), I18n.t("retry"), true, 56)
		sc._button("home", Rect2(cx - 110, y0 + 820, 220, 66), I18n.t("home"), false, 28)


## Касание итога забега. true — забрано.
static func tap_end(g, pos: Vector2) -> bool:
	if g.state_time <= 0.8:
		return true
	var rects: Dictionary = g.screens.rects
	if rects.get("retry", Rect2()).has_point(pos):
		g.play("click")
		g.start_endless()
	elif rects.get("home", Rect2()).has_point(pos):
		g.play("click")
		g.mode = ""
		g.go_home()
	return true
