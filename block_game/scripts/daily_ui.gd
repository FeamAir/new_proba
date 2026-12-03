extends RefCounted
## Cascado 0.23: экраны «Дня» (правила — scripts/daily.gd, находки — scripts/finds.gd, docs/daily_0_23.md):
##  • кнопки на главном экране: «День» (справа, под Кузницей: календарик с числом, точка — есть что забрать или
##    уровень дня не пройден) и «Находки» (слева, под Коронами: альбом находок, scripts/album_ui.gd);
##  • окно «Сегодня»: уровень дня (тема, сложность, награда, «Играть»), три задания с полосками и «Забрать»,
##    бонус за все три (осколки и находка), кнопка «Коллекция находок», «Новый день через …»;
##  • окно победы в уровне дня (game.gd _draw_overlay при mode == Daily.MODE) и касания итога (победа и проигрыш);
##  • карточка «Находка!» — показ итогов Finds.grant (очередь finds.reveals): на экране «Дом» и поверх победы.
## Всё рисуется на узле игры g (как screens.gd), окна забирают касания (game.gd _touch_down → tap).

const Daily := preload("res://scripts/daily.gd")
const Finds := preload("res://scripts/finds.gd")
const FindsDraw := preload("res://scripts/finds_draw.gd")
const AlbumUI := preload("res://scripts/album_ui.gd")
const I18n := preload("res://scripts/i18n.gd")
const ObstaclesDraw := preload("res://scripts/obstacles_draw.gd")
const SpecialsDraw := preload("res://scripts/specials_draw.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const EndlessUI := preload("res://scripts/endless_ui.gd")

const PANEL := Color("#2E1D58")
const CARD := Color(0.16, 0.1, 0.3, 0.96)
const GOLD := Color("#FFD36B")
const OK_COL := Color("#3DDC97")
const RED := Color("#FF5A7A")
const DARK_TEXT := Color("#2A1A0A")
const REPLAY := Color("#8F7BFF")

var g
var album
var mode := ""          # "" — окна нет, "day" — «Сегодня», "album" — коллекция находок
var t := 0.0
var rects := {}         # кнопки окна
var home_rects := {}    # кнопки главного экрана
var reveal := {}        # показываемая находка (итог Finds.add / grant)
var reveal_t := 0.0
var claim_fx := {}      # номер задания -> секунд с «Забрать» (летящее «+N»)
var sync_t := 0.0


func _init(game) -> void:
	g = game
	album = AlbumUI.new(game, self)


func active() -> bool:
	return mode != "" or reveal_showing()


func reveal_showing() -> bool:
	if reveal.is_empty():
		return false
	if g.state == g.State.HOME:
		return not (g.home3d and g.home3d.loading())
	return g.state == g.State.WIN and g.state_time > 1.6


func open_day() -> void:
	if g.daily.sync(g):
		g._save()
	mode = "day"
	t = 0.0
	claim_fx = {}


func close() -> void:
	mode = ""


func update(delta: float) -> void:
	t += delta
	for k in claim_fx.keys():
		claim_fx[k] += delta
	if reveal.is_empty() and not g.finds.reveals.is_empty():
		reveal = g.finds.reveals.pop_front()
		reveal_t = 0.0
	if reveal_showing():
		if reveal_t == 0.0:
			g.play("levelup", 1.2, -4.0)
		reveal_t += delta
	if g.state != g.State.HOME:
		mode = ""  # ушли с главного экрана (уровень, гардероб…) — окна закрыты
	else:
		sync_t -= delta
		if sync_t <= 0.0:
			sync_t = 1.0
			if g.daily.sync(g):
				g._save()  # наступил новый день
	if not g.daily.just_done.is_empty():
		if g.state in [g.State.PLAYING, g.State.CLEARING, g.State.SETTLE]:
			g._popup(I18n.t("task_done_popup"), g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 2 * g.CELL), OK_COL, 34)
			g.play("crystal", 1.5, -4.0)
		g.daily.just_done.clear()


## «Назад» на телефоне. true — что-то закрыто.
func back() -> bool:
	if reveal_showing():
		_dismiss_reveal()
		return true
	if mode == "album":
		mode = album.from
		t = 1.0
		return true
	if mode == "day":
		mode = ""
		g.play("click", 0.9)
		return true
	return false


func _dismiss_reveal() -> void:
	reveal = {}
	g.play("click")


## Касание поверх всего (game.gd _touch_down). true — забрано.
func tap(pos: Vector2) -> bool:
	if reveal_showing():
		if reveal_t > 0.4:
			_dismiss_reveal()
		return true
	if mode == "day":
		_tap_day(pos)
		return true
	if mode == "album":
		album.tap(pos)
		return true
	return false


# ---------- Общее ----------

func _fit(s: String, w: float, size: int) -> int:
	return g.screens.fit_size(s, w, size)


func _left(pos: Vector2, s: String, size: int, col: Color, w: float) -> void:
	g.draw_string(g.font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, w, _fit(s, w, size), col)


func _center(cx: float, y: float, s: String, size: int, col: Color, w: float) -> void:
	g.draw_string(g.font, Vector2(cx - w / 2.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, w, _fit(s, w, size), col)


func btn(name: String, r: Rect2, label: String, primary := false, size := 34, col := Color(0, 0, 0, 0)) -> void:
	rects[name] = r
	var c: Color = col if col.a > 0.0 else (g.ACCENT if primary else g.BTN)
	if primary:
		g._rbox(r.grow(3 + 3 * (0.5 + 0.5 * sin(t * 4.0))), Color(c, 0.25), 30)
	g._rbox(r, c, 24)
	g._rbox(Rect2(r.position + Vector2(6, 4), Vector2(r.size.x - 12, r.size.y * 0.4)), Color(1, 1, 1, 0.1), 20)
	var fs := _fit(label, r.size.x - 20, size)
	g.draw_string(g.font, Vector2(r.position.x, r.get_center().y + fs * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, DARK_TEXT if (primary or col.a > 0.0) else g.TEXT)


func close_btn(r: Rect2) -> void:
	rects["close"] = r
	g._rbox(r, g.BTN, 22)
	var c := r.get_center()
	var s := r.size.x * 0.2
	g.draw_line(c + Vector2(-s, -s), c + Vector2(s, s), g.TEXT, 5.0, true)
	g.draw_line(c + Vector2(-s, s), c + Vector2(s, -s), g.TEXT, 5.0, true)


func outline(r: Rect2, col: Color, rad: float, w := 2.0) -> void:
	g.draw_polyline(g.screens._rr_outline(r, rad), col, w, true)


func shards_word(n: int) -> String:
	return I18n.forms("shards_forms", n)


## Календарик с числом дня.
func calendar_icon(c: Vector2, s: float, day_n: int) -> void:
	var r := Rect2(c - Vector2(s * 0.5, s * 0.45), Vector2(s, s * 0.95))
	g._rbox(r, Color("#F4EEFF"), int(s * 0.14))
	g._rbox(Rect2(r.position, Vector2(r.size.x, s * 0.28)), RED, int(s * 0.14))
	g.draw_rect(Rect2(r.position + Vector2(0, s * 0.16), Vector2(r.size.x, s * 0.12)), RED)
	for k in [-1.0, 1.0]:
		g.draw_line(c + Vector2(k * s * 0.24, -s * 0.56), c + Vector2(k * s * 0.24, -s * 0.36), Color("#5A4A80"), maxf(2.0, s * 0.07), true)
	var txt := str(day_n)
	var fs := int(s * 0.5)
	var w: float = g.font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	g.draw_string(g.font, Vector2(c.x - w / 2.0, r.end.y - s * 0.14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#2A1A4F"))


## Значок задания id в круге (c — центр, s — диаметр).
func task_icon(id: String, c: Vector2, s: float) -> void:
	var col: Color = Daily.TASK_COL.get(id, g.ACCENT)
	g.draw_circle(c, s * 0.5, Color(col, 0.2), true, -1.0, true)
	var cs := s * 0.6
	var p := c - Vector2(cs, cs) / 2.0
	match id:
		"lines":
			for k in 3:
				g._rbox(Rect2(c.x - cs * 0.5, c.y - cs * 0.42 + k * cs * 0.32, cs, cs * 0.22), g.STONE_COL.lightened(0.15 + 0.1 * k), 4)
		"crystals":
			g._draw_block(p, cs, g.CRYSTAL)
		"x3":
			var fs := int(s * 0.42)
			var w: float = g.font.get_string_size("×3", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			g.draw_string(g.font, Vector2(c.x - w / 2.0, c.y + fs * 0.36), "×3", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		"wins", "daily":
			if id == "daily":
				calendar_icon(c, cs, Daily.date_of(g.daily.day).day if g.daily.day > 0 else 1)
			else:
				g._draw_star(c, s * 0.3, true)
		"stars3":
			for k in 3:
				g._draw_star(c + Vector2((k - 1) * s * 0.22, (0.06 if k == 1 else 0.0) * s - s * 0.02), s * 0.14, true)
		"skill":
			for k in 8:
				var a: float = k * TAU / 8.0 + g.t_total
				g.draw_line(c, c + Vector2(cos(a), sin(a)) * s * (0.34 if k % 2 == 0 else 0.2), col.lightened(0.3), 3.0, true)
			g.draw_circle(c, s * 0.13, Color("#FFE08A"), true, -1.0, true)
		"bombs":
			SpecialsDraw.draw_bomb(g, p, cs)
		"ff":
			ObstaclesDraw.draw_firefly(g, c, cs, g.t_total)
		"ice":
			ObstaclesDraw.draw_cell(g, p, cs, Obstacles.ICE)
		"chain":
			ObstaclesDraw.draw_cell(g, p, cs, Obstacles.CHAIN)
		"vine":
			ObstaclesDraw.draw_cell(g, p, cs, Obstacles.VINE)
		"deep":
			EndlessUI.depth_icon(g, c, s * 0.28)


## Значок темы уровня дня (главное препятствие / цель).
func theme_icon(theme: String, c: Vector2, s: float) -> void:
	g.draw_circle(c, s * 0.55, Color(g.ACCENT, 0.16), true, -1.0, true)
	var cs := s * 0.62
	var p := c - Vector2(cs, cs) / 2.0
	match theme:
		"pet":
			SpecialsDraw.draw_pet(g, p, cs)
		"chest":
			SpecialsDraw.chest_icon(g, c, cs, false)
		"fireflies", "ff":
			ObstaclesDraw.draw_firefly(g, c, cs, g.t_total)
		"bomb":
			SpecialsDraw.draw_bomb(g, p, cs)
		"chain":
			ObstaclesDraw.draw_cell(g, p, cs, Obstacles.CHAIN_GEM)
		"ice":
			ObstaclesDraw.draw_cell(g, p, cs, Obstacles.ICE_GEM)
		"vine":
			ObstaclesDraw.draw_cell(g, p, cs, Obstacles.VINE)
		_:
			g._draw_block(p, cs, g.CRYSTAL)


# ---------- Главный экран ----------

func day_rect() -> Rect2:
	return Rect2(g.W - 128, 368, 108, 108)  # под Кузницей и «Лавкой Уха» (часть B, y 240)


func finds_rect() -> Rect2:
	return Rect2(22, 292, 100, 100)


## Кнопки на главном экране и окна поверх (рисуется последним на экране «Дом», до экскурсии).
func draw_home() -> void:
	home_rects.clear()
	if Daily.unlocked(g):
		_draw_day_button()
		_draw_finds_button()
	if mode == "day":
		_draw_day()
	elif mode == "album":
		album.draw()
	_draw_reveal()


## Поверх экрана победы (обычная победа — редкая находка).
func draw_top() -> void:
	_draw_reveal()


func _draw_day_button() -> void:
	var r := day_rect()
	home_rects["day"] = r
	var news: bool = g.daily.has_news()
	if news:
		var pulse := 0.5 + 0.5 * sin(g.t_total * 4.0)
		g._rbox(r.grow(4 + 3 * pulse), Color(g.ACCENT, 0.3), 34)
	g._rbox(r, Color(0.1, 0.06, 0.2, 0.85), 30)
	outline(r.grow(-1), Color(GOLD, 0.5), 29)
	var dn: int = Daily.date_of(g.daily.day).day if g.daily.day > 0 else Daily.date_of(Daily.clock_today()).day
	calendar_icon(r.get_center() + Vector2(0, -12), 46, dn)
	var lbl := I18n.t("daily_button")
	_center(r.get_center().x, r.end.y - 12, lbl, 20, g.TEXT, r.size.x - 8)
	# задания: n/3
	var done: int = g.daily.done_count()
	var chip := Rect2(r.end.x - 40, r.position.y - 8, 48, 28)
	g._rbox(chip, OK_COL if done >= 3 else Color(0.08, 0.04, 0.16, 0.95), 14)
	_center(chip.get_center().x, chip.end.y - 7, "%d/3" % done, 18, DARK_TEXT if done >= 3 else g.TEXT, chip.size.x)
	if news:
		g.draw_circle(r.position + Vector2(8, 8), 9, RED, true, -1.0, true)


func _draw_finds_button() -> void:
	var r := finds_rect()
	home_rects["finds"] = r
	var fresh: bool = not g.finds.fresh.is_empty()
	g._rbox(r, Color(0.1, 0.06, 0.2, 0.85), 30)
	outline(r.grow(-1), Color("#E0B27A", 0.55), 29)
	FindsDraw.draw(g, "ammonite", r.get_center() + Vector2(0, -12), 50)
	var n: int = g.finds.found_count()
	_center(r.get_center().x, r.end.y - 12, "%d/%d" % [n, Finds.count_all()], 20, g.TEXT, r.size.x - 8)
	if fresh:
		g.draw_circle(r.end - Vector2(8, r.size.y - 8), 9, RED, true, -1.0, true)


## Касание кнопок главного экрана. true — забрано.
func tap_home(pos: Vector2) -> bool:
	if home_rects.get("day", Rect2()).has_point(pos):
		g.play("click")
		open_day()
		return true
	if home_rects.get("finds", Rect2()).has_point(pos):
		g.play("click")
		album.open("")
		mode = "album"
		t = 0.0
		return true
	return false


# ---------- Окно «Сегодня» ----------

func _panel_rect() -> Rect2:
	var y0: float = (g.H - 1280.0) * 0.5
	return Rect2(20, y0 + 30, g.W - 40, 1220)


func _draw_day() -> void:
	rects.clear()
	var H: float = g.H
	var k := clampf(t / 0.2, 0.0, 1.0)
	g.draw_rect(Rect2(0, 0, g.W, H), Color(0.02, 0.01, 0.06, 0.8 * k))
	var P := _panel_rect()
	P.position.y += (1.0 - k) * 30.0
	rects["panel"] = P
	g._rbox(P.grow(6), Color(0.02, 0.01, 0.06, 0.6), 40)
	g._rbox(P, PANEL, 36)
	outline(P.grow(-2), Color(g.ACCENT, 0.8), 34, 3.0)
	var d = g.daily
	var cx := P.get_center().x
	var title := I18n.t("daily_title") % Daily.date_text(d.day)
	_center(cx, P.position.y + 62, title, 40, GOLD, P.size.x - 160)
	close_btn(Rect2(P.end.x - 84, P.position.y + 16, 68, 68))
	# --- уровень дня ---
	var lv: Dictionary = d.level_today()
	var L := Rect2(P.position.x + 24, P.position.y + 100, P.size.x - 48, 300)
	g._rbox(L, CARD, 28)
	outline(L.grow(-1), Color(GOLD, 0.35), 27)
	theme_icon(str(lv.get("theme", "crystals")), L.position + Vector2(84, 96), 120)
	var tx := L.position.x + 168
	var tw := L.end.x - tx - 20
	_left(Vector2(tx, L.position.y + 52), I18n.t("daily_level"), 32, GOLD, tw)
	_left(Vector2(tx, L.position.y + 94), I18n.t("theme_" + str(lv.get("theme", "crystals"))), 30, g.TEXT, tw)
	_left(Vector2(tx, L.position.y + 132), I18n.t("daily_like") % int(d.ref), 24, g.DIM, tw)
	if d.level_paid():
		g.draw_circle(Vector2(tx + 14, L.position.y + 166), 13, OK_COL, true, -1.0, true)
		_check(Vector2(tx + 14, L.position.y + 166), 8, DARK_TEXT)
		_left(Vector2(tx + 36, L.position.y + 175), I18n.t("daily_done"), 22, OK_COL, tw - 36)
	else:
		g.screens.shard_icon(Vector2(tx + 14, L.position.y + 166), 13)
		_left(Vector2(tx + 36, L.position.y + 177), I18n.t("daily_reward") % Daily.LEVEL_SHARDS, 26, g.CRYSTAL_COL, tw - 90)
		FindsDraw.draw_mystery(g, Vector2(L.end.x - 50, L.position.y + 160), 50, t)
	btn("play", Rect2(L.get_center().x - 170, L.end.y - 98, 340, 80), I18n.t("daily_replay") if d.level_paid() else I18n.t("daily_play"), not d.level_paid(), 36, Color(0, 0, 0, 0) if not d.level_paid() else REPLAY)
	# --- задания ---
	var ty := L.end.y + 50
	_left(Vector2(P.position.x + 30, ty), I18n.t("tasks_title"), 32, GOLD, 400)
	_center(P.end.x - 80, ty, "%d/3" % d.done_count(), 30, g.TEXT, 100)
	for i in d.tasks.size():
		_draw_task(i, Rect2(P.position.x + 24, ty + 20 + i * 130, P.size.x - 48, 116))
	# --- бонус за все три ---
	var B := Rect2(P.position.x + 24, ty + 20 + 3 * 130 + 6, P.size.x - 48, 116)
	_draw_bonus(B)
	# --- коллекция находок ---
	var A := Rect2(P.position.x + 24, B.end.y + 20, P.size.x - 48, 96)
	rects["album"] = A
	g._rbox(A, Color(0.22, 0.14, 0.38, 0.96), 26)
	outline(A.grow(-1), Color("#E0B27A", 0.5), 25)
	for j in 3:
		FindsDraw.draw(g, ["ammonite", "scallop", "ladybug"][j], A.position + Vector2(50 + j * 34, A.size.y / 2.0), 46)
	var at := I18n.t("album_open")
	_left(Vector2(A.position.x + 160, A.position.y + 44), at, 30, g.TEXT, A.size.x - 280)
	_left(Vector2(A.position.x + 160, A.position.y + 76), I18n.t("finds_count") % [g.finds.found_count(), Finds.count_all()], 22, g.DIM, A.size.x - 280)
	var ac := Vector2(A.end.x - 40, A.get_center().y)
	g.draw_colored_polygon(PackedVector2Array([ac + Vector2(-10, -16), ac + Vector2(10, 0), ac + Vector2(-10, 16)]), g.TEXT)
	if not g.finds.fresh.is_empty():
		g.draw_circle(A.position + Vector2(10, 10), 9, RED, true, -1.0, true)
	# --- до нового дня ---
	var sec := Daily.secs_to_midnight()
	_center(cx, P.end.y - 26, I18n.t("daily_new_day") % [sec / 3600, (sec % 3600) / 60], 24, g.DIM, P.size.x - 60)


func _check(c: Vector2, s: float, col: Color) -> void:
	g.draw_polyline(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(-s * 0.3, s * 0.7), c + Vector2(s, -s * 0.7)]), col, maxf(2.5, s * 0.35), true)


func _draw_task(i: int, r: Rect2) -> void:
	var d = g.daily
	var tk: Dictionary = d.tasks[i]
	var done: bool = d.task_done(i)
	var claimed: bool = d.task_claimed(i)
	g._rbox(r, CARD if not claimed else Color(0.12, 0.2, 0.2, 0.9), 24)
	if d.can_claim(i):
		outline(r.grow(-1), Color(OK_COL, 0.4 + 0.3 * sin(t * 4.0)), 23, 3.0)
	task_icon(str(tk.id), r.position + Vector2(52, r.size.y / 2.0), 76)
	var tx := r.position.x + 104
	var tw := r.size.x - 104 - 186
	_left(Vector2(tx, r.position.y + 44), Daily.task_text(tk), 27, g.TEXT if not claimed else g.DIM, tw)
	# полоска
	var bar := Rect2(tx, r.position.y + 62, tw - 70, 24)
	var part := clampf(float(tk.got) / maxf(1.0, float(tk.need)), 0.0, 1.0)
	g._rbox(bar, Color(0.08, 0.05, 0.16, 1.0), 12)
	if part > 0.0:
		g._rbox(Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * part), bar.size.y)), OK_COL if done else Daily.TASK_COL.get(str(tk.id), g.ACCENT), 12)
	_left(Vector2(bar.end.x + 10, bar.end.y - 3), "%d/%d" % [int(tk.got), int(tk.need)], 22, g.TEXT, 66)
	var s := Daily.task_shards(str(tk.id))
	var br := Rect2(r.end.x - 172, r.position.y + 18, 156, r.size.y - 36)
	if claimed:
		g.draw_circle(br.get_center(), 24, OK_COL, true, -1.0, true)
		_check(br.get_center(), 13, DARK_TEXT)
	elif done:
		btn("claim%d" % i, br, I18n.t("task_claim") + " +%d" % s, false, 26, OK_COL)
	else:
		g.screens.shard_icon(Vector2(br.position.x + 50, br.get_center().y), 14)
		_left(Vector2(br.position.x + 72, br.get_center().y + 11), "+%d" % s, 30, Color(g.CRYSTAL_COL, 0.8), 80)
	if claim_fx.has(i) and claim_fx[i] < 1.0:
		var a: float = 1.0 - claim_fx[i]
		_center(br.get_center().x, br.position.y - 10 - 40.0 * claim_fx[i], "+%d" % s, 34, Color(g.CRYSTAL_COL, a), 160)


func _draw_bonus(r: Rect2) -> void:
	var d = g.daily
	var ready: bool = d.bonus_ready()
	var paid: bool = d.bonus_paid()
	g._rbox(r, Color(0.3, 0.18, 0.08, 0.92) if not paid else Color(0.12, 0.2, 0.2, 0.9), 26)
	outline(r.grow(-1), Color(GOLD, 0.4 + (0.3 * sin(t * 4.0) if ready else 0.0)), 25, 3.0 if ready else 2.0)
	FindsDraw.draw_mystery(g, r.position + Vector2(56, r.size.y / 2.0), 74, t)
	var tx := r.position.x + 108
	var tw := r.size.x - 108 - 186
	_left(Vector2(tx, r.position.y + 46), I18n.t("tasks_bonus"), 28, GOLD, tw)
	g.screens.shard_icon(Vector2(tx + 12, r.position.y + 78), 12)
	_left(Vector2(tx + 30, r.position.y + 88), I18n.t("daily_reward") % Daily.BONUS_SHARDS, 24, g.CRYSTAL_COL, tw - 30)
	var br := Rect2(r.end.x - 172, r.position.y + 18, 156, r.size.y - 36)
	if paid:
		g.draw_circle(br.get_center(), 24, OK_COL, true, -1.0, true)
		_check(br.get_center(), 13, DARK_TEXT)
	elif ready:
		btn("bonus", br, I18n.t("task_claim"), true, 28)
	else:
		g.screens._lock_icon(br.get_center(), 22.0, Color(g.DIM, 0.7))
		_center(br.get_center().x + 50, br.get_center().y + 10, "%d/3" % _claimed_n(), 24, g.DIM, 60)


func _claimed_n() -> int:
	var n := 0
	for i in g.daily.tasks.size():
		if g.daily.task_claimed(i):
			n += 1
	return n


func _tap_day(pos: Vector2) -> void:
	if t < 0.2:
		return
	var d = g.daily
	if rects.get("close", Rect2()).has_point(pos) or not rects.get("panel", Rect2()).has_point(pos):
		mode = ""
		g.play("click", 0.9)
		return
	if rects.get("play", Rect2()).has_point(pos):
		g.play("click")
		mode = ""
		g.start_daily()
		return
	for i in d.tasks.size():
		if rects.get("claim%d" % i, Rect2()).has_point(pos):
			if d.claim(g, i) > 0:
				claim_fx[i] = 0.0
				g.play("crystal", 1.2)
			return
	if rects.get("bonus", Rect2()).has_point(pos):
		var f: Dictionary = d.claim_bonus(g)
		if not f.is_empty():
			reveal = f
			reveal_t = 0.0
		return
	if rects.get("album", Rect2()).has_point(pos):
		g.play("click")
		album.open("day")
		mode = "album"
		t = 0.0


# ---------- Карточка «Находка!» ----------

func _draw_reveal() -> void:
	if not reveal_showing():
		return
	var H: float = g.H
	var k := clampf(reveal_t / 0.25, 0.0, 1.0)
	g.draw_rect(Rect2(0, 0, g.W, H), Color(0.02, 0.01, 0.06, 0.72 * k))
	var r := Rect2(60, H * 0.5 - 300, g.W - 120, 600)
	var sc := 0.85 + 0.15 * k
	r = Rect2(r.get_center() - r.size * sc / 2.0, r.size * sc)
	g._rbox(r.grow(6), Color(0.02, 0.01, 0.06, 0.6), 40)
	g._rbox(r, PANEL, 36)
	var sid: String = reveal.get("set", "")
	var scol: Color = Finds.SET_COL.get(sid, GOLD)
	outline(r.grow(-2), Color(scol, 0.9), 34, 3.0)
	var cx := r.get_center().x
	_center(cx, r.position.y + 70, I18n.t("find_title"), 46, GOLD, r.size.x - 40)
	var ic := Vector2(cx, r.position.y + 230)
	for i in 12:
		var a: float = i * TAU / 12.0 + g.t_total * 0.3
		g.draw_line(ic + Vector2(cos(a), sin(a)) * 80.0, ic + Vector2(cos(a), sin(a)) * (118.0 + 10.0 * sin(g.t_total * 3.0 + i)), Color(scol, 0.35), 6.0, true)
	g.draw_circle(ic, 92, Color(scol, 0.18), true, -1.0, true)
	var pop := 1.0 + 0.2 * maxf(0.0, 1.0 - absf(reveal_t - 0.35) / 0.2)
	FindsDraw.draw(g, str(reveal.id), ic, 150 * pop, false, g.t_total)
	var id := str(reveal.id)
	_center(cx, r.position.y + 380, I18n.t("find_" + id), 36, g.TEXT, r.size.x - 40)
	var sline := I18n.t("set_" + sid) + " · %d/6" % g.finds.set_count(sid)
	_center(cx, r.position.y + 420, sline, 26, scol, r.size.x - 40)
	var line := I18n.t("find_new") if reveal.get("new", false) else I18n.t("find_dup") % [int(reveal.dup_shards), shards_word(int(reveal.dup_shards))]
	_center(cx, r.position.y + 466, line, 28, OK_COL if reveal.get("new", false) else g.CRYSTAL_COL, r.size.x - 40)
	if reveal.get("set_done", false):
		var sd := I18n.t("set_done_reward") % [int(reveal.set_shards), shards_word(int(reveal.set_shards))]
		var sr := Rect2(cx - 220, r.position.y + 486, 440, 44)
		g._rbox(sr, GOLD, 22)
		_center(cx, sr.end.y - 12, sd, 26, DARK_TEXT, sr.size.x - 20)
	if reveal_t > 0.4:
		_center(cx, r.end.y - 22, I18n.t("find_ok"), 30, Color(g.ACCENT, 0.6 + 0.4 * sin(g.t_total * 4.0)), r.size.x - 40)


# ---------- Победа и проигрыш в уровне дня ----------

func draw_win() -> void:
	var sc = g.screens
	sc.rects.clear()
	rects.clear()
	var H: float = g.H
	var st: float = g.state_time
	g.draw_rect(Rect2(0, 0, g.W, H), Color(0.05, 0.03, 0.1, 0.8))
	var y0 := H * 0.5 - 520.0
	var cx: float = g.W / 2.0
	var hop := absf(sin(st * 5.0)) * 10.0 * clampf(2.0 - st, 0.0, 1.0)
	sc.avatar(Vector2(cx, y0 + 110 - hop), 78, g.ACCENT)
	var title := I18n.t("daily_win_title")
	sc._shadow_text(cx, y0 + 250, title, _fit(title, 660, 50), GOLD)
	var lv: Dictionary = g.daily.level_of(g.daily.playing_day) if g.daily.playing_day > 0 else {}
	var sub := Daily.date_text(g.daily.playing_day)
	if not lv.is_empty():
		sub = I18n.t("theme_" + str(lv.get("theme", "crystals"))) + " · " + sub
	_center(cx, y0 + 300, sub, 28, g.DIM, 640)
	var rw: Dictionary = g.last_reward
	if rw.get("first", false):
		var box := Rect2(80, y0 + 330, g.W - 160, 340)
		g._rbox(box, CARD, 30)
		var kk := clampf((st - 0.3) / 0.6, 0.0, 1.0)
		var shown := int(round(int(rw.daily) * kk))
		sc.shard_icon(Vector2(box.position.x + 70, box.position.y + 58), 26)
		_left(Vector2(box.position.x + 110, box.position.y + 76), "+%d %s" % [shown, shards_word(shown)], 42, g.CRYSTAL_COL, box.size.x - 130)
		var f: Dictionary = rw.get("find", {})
		if not f.is_empty() and st > 0.9:
			var sid: String = f.get("set", "")
			var scol: Color = Finds.SET_COL.get(sid, GOLD)
			var ic := Vector2(box.position.x + 110, box.position.y + 210)
			var pop := 1.0 + 0.25 * maxf(0.0, 1.0 - absf(st - 1.15) / 0.25)
			for i in 10:
				var a: float = i * TAU / 10.0 + g.t_total * 0.3
				g.draw_line(ic + Vector2(cos(a), sin(a)) * 62.0, ic + Vector2(cos(a), sin(a)) * 84.0, Color(scol, 0.35), 5.0, true)
			g.draw_circle(ic, 66, Color(scol, 0.2), true, -1.0, true)
			FindsDraw.draw(g, str(f.id), ic, 112 * pop, false, g.t_total)
			var fx := box.position.x + 200
			var fw := box.end.x - fx - 20
			_left(Vector2(fx, box.position.y + 150), I18n.t("find_title"), 26, GOLD, fw)
			_left(Vector2(fx, box.position.y + 192), I18n.t("find_" + str(f.id)), 32, g.TEXT, fw)
			_left(Vector2(fx, box.position.y + 228), I18n.t("set_" + sid) + " · %d/6" % g.finds.set_count(sid), 24, scol, fw)
			var line := I18n.t("find_new") if f.get("new", false) else I18n.t("find_dup") % [int(f.dup_shards), shards_word(int(f.dup_shards))]
			_left(Vector2(fx, box.position.y + 266), line, 24, OK_COL if f.get("new", false) else g.CRYSTAL_COL, fw)
			if f.get("set_done", false):
				var sd := I18n.t("set_done_reward") % [int(f.set_shards), shards_word(int(f.set_shards))]
				var sr := Rect2(box.get_center().x - 230, box.end.y - 50, 460, 40)
				g._rbox(sr, GOLD, 20)
				_center(sr.get_center().x, sr.end.y - 11, sd, 24, DARK_TEXT, sr.size.x - 20)
	else:
		var box := Rect2(80, y0 + 350, g.W - 160, 250)
		g._rbox(box, CARD, 30)
		g.draw_circle(Vector2(cx, box.position.y + 70), 34, OK_COL, true, -1.0, true)
		_check(Vector2(cx, box.position.y + 70), 18, DARK_TEXT)
		_center(cx, box.position.y + 150, I18n.t("daily_win_again"), 32, g.TEXT, box.size.x - 40)
		_center(cx, box.position.y + 200, I18n.t("daily_win_tomorrow"), 28, GOLD, box.size.x - 40)
	if st > 0.8:
		btn("ok", Rect2(110, y0 + 700, 500, 120), I18n.t("daily_ok"), true, 46)
		btn("again", Rect2(110, y0 + 840, 500, 96), I18n.t("daily_replay"), false, 36)


## Касание итога уровня дня (победа — своё окно, проигрыш — «почти получилось» screens/near_miss.gd). true — забрано.
func tap_end(pos: Vector2) -> bool:
	if g.state_time <= 0.8:
		return true
	if g.state == g.State.WIN:
		if rects.get("ok", Rect2()).has_point(pos):
			g.play("click")
			_home_to_day()
		elif rects.get("again", Rect2()).has_point(pos):
			g.play("click")
			g.start_daily()
		return true
	var sr: Dictionary = g.screens.rects
	if sr.get("retry", Rect2()).has_point(pos):
		g.play("click")
		g.start_daily()
	elif sr.get("home", Rect2()).has_point(pos):
		g.play("click")
		_home_to_day()
	return true


func _home_to_day() -> void:
	g.mode = ""
	g.go_home()
	open_day()
