extends RefCounted
## Самоцветы и короны на экранах Cascado (0.14 — кубки залов; 0.22 — «залы → главы → короны», scripts/chapters.gd):
##   * экран победы после последнего уровня зала (10, 20, …) — «Новый самоцвет!»: камень крупно с лучами,
##     потом он летит в своё гнездо в короне главы; если это 10-й самоцвет — «Корона собрана!» (большие лучи,
##     искры). Через несколько секунд (или по касанию) показ уменьшается в плашку внизу, кнопки доступны;
##   * экран «Дом» — кнопка «Короны» (слева под аватаркой: корона текущей главы и «7/10»): в 3D камера летит к
##     полке славы (ещё раз — обратно), в запасном 2D-доме открывается полка славы с 2D-коронами; подпись,
##     когда камера у короны или у полки (в т. ч. «Ветеран: N уровней»);
##   * «Зал славы» — альбом всех глав (кнопка у полки, когда корон больше, чем мест на полке — 10);
##   * запасной 2D-дом: при возвращении с новым самоцветом полка открывается сама (один раз).
## Рисунки — scripts/trophies.gd; данные (какие самоцветы есть, даты) — scripts/meta.gd, scripts/chapters.gd.
## 0.18: у полки в 3D — обзор от первого лица (scripts/home3d/orbit_camera.gd), тап по короне — её название
##   в подписи; кнопки «Прямо» и «Закрыть». На полке 2D — стрелки в подписи и свайп (тап — при отпускании).

const Meta := preload("res://scripts/meta.gd")
const I18n := preload("res://scripts/i18n.gd")
const Trophies := preload("res://scripts/trophies.gd")
const Chapters := preload("res://scripts/chapters.gd")
const Swipe := preload("res://scripts/swipe.gd")

const GOLD := Color("#FFD36B")
const PANEL := Color(0.09, 0.05, 0.18, 0.92)
const DARK := Color("#2A1A0A")
## Сколько секунд идёт крупный показ на экране победы: самоцвет / самоцвет + собранная корона
const CEREMONY := 2.8
const CEREMONY_CROWN := 4.0
## Фазы показа: камень крупно — до GEM_FLY, летит в гнездо — до GEM_SEAT
const GEM_FLY := 0.9
const GEM_SEAT := 1.7
## «Зал славы»: глав на странице
const ALBUM_PAGE := 5
## Высота короны на полке 2D (пиксели): 5 корон в ряд не касаются друг друга
const PANEL_CROWN := 116.0

var g
## Самоцвет за последнюю победу (сквозной номер зала; 0 — без самоцвета)
var win_trophy := 0
## Этот самоцвет собрал корону главы
var win_crown := false
var rects := {}
## Запасной 2D-дом: открыта ли полка славы, выбранное место, время открытия, новые самоцветы (появляются с блеском)
var panel_open := false
var panel_sel := 0
var panel_t := 0.0
var panel_new: Array = []
## 0.22: «Зал славы» (альбом всех глав) и его страница
var album_open := false
var album_page := 0
var _skip := false
var _auto_done := false
## 0.18: свайп по полке 2D
var strip = Swipe.new()


func _init(game) -> void:
	g = game


# ---------- Экран победы ----------

## После победы: номер самоцвета, если он вручён (Meta.award_gem), иначе 0
func on_win(n: int) -> void:
	win_trophy = n
	win_crown = Chapters.completes_crown(n)
	_skip = false
	if n > 0:
		_auto_done = false  # запасной 2D-дом: полка с новым самоцветом откроется сама
	if n > 0 and g.has_method("play"):
		g.play("crystal", 1.3, -2.0)


func ceremony_len() -> float:
	return CEREMONY_CROWN if win_crown else CEREMONY


## Крупный показ идёт (касания по кнопкам победы пока не проходят — касание пропускает показ)
func ceremony() -> bool:
	return win_trophy > 0 and not _skip and g.state_time < ceremony_len() + 0.5


func tap_win(pos: Vector2) -> bool:
	if ceremony():
		_skip = true
		return true
	return false


## Самоцвет уже в гнезде (для звука и подписи «Корона собрана!»)
func seated(st: float) -> bool:
	return _skip or st >= GEM_SEAT


func draw_win() -> void:
	if win_trophy <= 0:
		return
	var st: float = g.state_time
	var H: float = g.H
	var n := win_trophy
	var ch := Chapters.chapter_of_hall(n)
	var slot := Chapters.hall_in_chapter(n)
	var col := Trophies.glow_color(n)
	# 0..1: крупная карточка уезжает в плашку внизу
	var k := 1.0 if _skip else clampf((st - ceremony_len()) / 0.5, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var big_c := Vector2(g.W / 2.0, H * 0.5 - 60.0)
	var small_c := Vector2(150, minf(H - 116.0, H * 0.5 + 520.0 + 108.0))
	if k < 1.0:
		var a := (1.0 - k)
		g.draw_rect(Rect2(0, 0, g.W, H), Color(0.04, 0.02, 0.09, 0.9 * a))
		var appear := clampf(st / 0.45, 0.0, 1.0)
		var pop := 1.0 - pow(1.0 - appear, 3.0) + 0.12 * sin(appear * PI)
		var shrink := 1.0 - k * 0.6
		var fr := Rect2(big_c - Vector2(300, 300) * pop * shrink, Vector2(600, 660) * pop * shrink)
		var done_crown := win_crown and seated(st)
		_frame(fr, Trophies.crown_glow(ch) if done_crown else col, a)
		var crown_c := big_c.lerp(small_c, k) + Vector2(0, 30) * (1.0 - k)
		var cs := lerpf(300.0, 130.0, k)
		# корона: проявляется, пока камень летит
		var ca := clampf((st - GEM_FLY + 0.4) / 0.5, 0.0, 1.0) * a if not _skip else a
		if done_crown:
			var u := clampf((st - GEM_SEAT) / 0.6, 0.0, 1.0)
			Trophies.draw_rays(g, Trophies.crown_glow(ch), crown_c, cs * (0.6 + 0.5 * u), g.t_total, a)
		if ca > 0.0:
			var hide := [] if seated(st) else [slot]
			var popd := {slot: clampf((st - GEM_SEAT) / 0.35, 0.0, 1.0)} if not _skip else {}
			Trophies.draw_crown(g, ch, slot, crown_c, cs * (0.85 + 0.15 * ca), g.t_total, false, Color(1, 1, 1, 0.16), hide, popd)
		# самоцвет: крупно, потом летит в гнездо
		if not seated(st):
			var fly := clampf((st - GEM_FLY) / (GEM_SEAT - GEM_FLY), 0.0, 1.0)
			fly = fly * fly * (3.0 - 2.0 * fly)
			var gc := (crown_c + Vector2(0, -cs * 0.08)).lerp(Trophies.socket_pos(slot, crown_c, cs), fly)
			var gr := lerpf(80.0 * pop, cs * 0.044, fly)
			if fly < 0.6:
				Trophies.draw_rays(g, col, gc, gr * 2.6, g.t_total, a * (1.0 - fly / 0.6))
			Trophies.draw_gem(g, n, gc, gr, g.t_total)
			_sparkles(gc, gr * 2.2, st, a * (1.0 - fly))
		else:
			_sparkles(crown_c, cs * (0.9 if done_crown else 0.6), st, a)
		if pop > 0.6:
			var ta := a * clampf((pop - 0.6) / 0.3, 0.0, 1.0)
			var title := I18n.t("crown_complete") if done_crown else I18n.t("gem_new")
			_ribbon(Vector2(big_c.x, big_c.y - 300 * pop * shrink + 6), title, ta)
			var nm := Chapters.crown_name(ch) if done_crown else Chapters.gem_name(n)
			_ctext(big_c.x, big_c.y + 250, nm, _fit(nm, 540, 44), Color(GOLD, ta), 560)
			var l2 := Chapters.chapter_name(ch) if done_crown else I18n.t("trophy_for") % Chapters.hall_title(n)
			_ctext(big_c.x, big_c.y + 294, l2, _fit(l2, 540, 26), Color(g.TEXT, ta), 560)
			var l3 := I18n.t("gem_in_crown") % [slot, Chapters.HALLS_PER_CHAPTER]
			_ctext(big_c.x, big_c.y + 334, l3, _fit(l3, 540, 24), Color(g.DIM, ta), 560)
	if k > 0.0:
		# плашка внизу экрана победы
		var r := Rect2(24, small_c.y - 92, g.W - 48, 184)
		var a := k
		g._rbox(r, Color(PANEL, 0.95 * a), 28)
		g.draw_polyline(_rr(r.grow(-3), 25), Color(col.lightened(0.3), 0.8 * a), 3.0, true)
		Trophies.draw_rays(g, Trophies.crown_glow(ch) if win_crown else col, small_c, 110, g.t_total, a * 0.8)
		Trophies.draw_crown(g, ch, slot, small_c, 130, g.t_total)
		var tx := 252.0
		var tw: float = g.W - tx - 40
		var title := I18n.t("crown_complete") if win_crown else I18n.t("gem_new")
		_text(Vector2(tx, r.position.y + 58), title, _fit(title, tw, 30), Color(GOLD, a), tw)
		var nm := Chapters.crown_name(ch) if win_crown else Chapters.gem_name(n)
		_text(Vector2(tx, r.position.y + 104), nm, _fit(nm, tw, 36), Color(g.TEXT, a), tw)
		var l3 := I18n.t("trophy_on_shelf") if win_crown else I18n.t("gem_in_crown") % [slot, Chapters.HALLS_PER_CHAPTER]
		_text(Vector2(tx, r.position.y + 146), l3, _fit(l3, tw, 22), Color(g.DIM, a), tw)


func _frame(r: Rect2, col: Color, a: float) -> void:
	if r.size.x < 20:
		return
	g._rbox(r, Color(0.1, 0.05, 0.2, a), 40)
	g._rbox(r.grow(-14), Color(col.darkened(0.55), 0.35 * a), 30)
	g.draw_polyline(_rr(r.grow(-4), 36), Color(GOLD, 0.95 * a), 4.0, true)
	g.draw_polyline(_rr(r.grow(-14), 28), Color(col.lightened(0.35), 0.6 * a), 2.0, true)
	for cx in [r.position.x + 18, r.end.x - 18]:
		for cy in [r.position.y + 18, r.end.y - 18]:
			_diamond(Vector2(cx, cy), 9, Color(col.lightened(0.2), a))


func _ribbon(c: Vector2, label: String, a: float, max_w := 560.0) -> void:
	var fs := _fit(label, max_w - 90.0, 40)
	var w: float = g.font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 90.0
	var r := Rect2(c.x - w / 2.0, c.y - 34, w, 68)
	for sx in [-1.0, 1.0]:
		var e: float = c.x + sx * w / 2.0
		g.draw_colored_polygon(PackedVector2Array([Vector2(e - sx * 20, c.y - 22), Vector2(e + sx * 34, c.y - 22), Vector2(e + sx * 18, c.y + 8),
			Vector2(e + sx * 34, c.y + 38), Vector2(e - sx * 20, c.y + 38)]), Color("#C9862A", a))
	g._rbox(r, Color(GOLD, a), 18)
	g._rbox(Rect2(r.position + Vector2(6, 5), Vector2(r.size.x - 12, 20)), Color(1, 1, 1, 0.25 * a), 12)
	g.draw_string(g.font, Vector2(r.position.x, c.y + 14), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(DARK, a))


func _sparkles(c: Vector2, s: float, st: float, a: float) -> void:
	if a <= 0.0:
		return
	for i in 12:
		var ph := fposmod(st * 0.6 + i / 12.0, 1.0)
		var ang := i * 2.4 + 0.3
		var p := c + Vector2(cos(ang), sin(ang)) * s * (0.35 + 0.65 * ph)
		var r := 9.0 * sin(ph * PI)
		_star(p, r, Color(1, 0.95, 0.75, a * (1.0 - ph)))


# ---------- Экран «Дом» ----------

func _button_rect() -> Rect2:
	return Rect2(22, 174, 100, 100)


## Глава, чья корона сейчас собирается (на кнопке «Короны»)
func current_chapter() -> int:
	return Chapters.chapter_of(mini(g.max_level, maxi(1, Chapters.last_level())))


func draw_home() -> void:
	rects.clear()
	var h = g.home3d
	var in3d: bool = h != null and h.showing()
	var pend: Array = g.meta.gems_pending(g.max_level)
	# 2D-дом: полка открывается сама, если есть новые самоцветы (один раз за вход)
	if not in3d and not pend.is_empty() and not panel_open and not album_open and not _auto_done and g.state_time > 0.8 \
			and not (g.daily_ui and g.daily_ui.active()):  # 0.27: не поверх открытого окна «День»
		_auto_done = true
		open_panel()
	# кнопка «Короны»: корона текущей главы и сколько в ней самоцветов
	var r := _button_rect()
	rects["trophies"] = r
	var lit: bool = (in3d and (h.shelf_focus or h.trophy_focus > 0)) or panel_open
	if not pend.is_empty() and not in3d:
		var pulse := 0.5 + 0.5 * sin(g.t_total * 5.0)
		g._rbox(r.grow(5 + 3 * pulse), Color(g.ACCENT, 0.3), 32)
	g._rbox(r, Color(0.1, 0.06, 0.2, 0.85) if not lit else Color(0.3, 0.2, 0.05, 0.9), 28)
	g.draw_polyline(_rr(r.grow(-1), 27), Color(GOLD, 0.55), 2.0, true)
	var ch := current_chapter()
	var cnt := Chapters.chapter_gems(ch, g.max_level)
	Trophies.draw_crown(g, ch, cnt, r.get_center() + Vector2(0, -12), 72, g.t_total, cnt == 0, Color(1, 1, 1, 0.3))
	_ctext(r.get_center().x, r.end.y - 9, "%d/%d" % [cnt, Chapters.HALLS_PER_CHAPTER], 20, GOLD if cnt > 0 else g.TEXT, r.size.x)
	if g.meta.veteran_levels > 0:
		Trophies.draw_medal(g, r.end - Vector2(10, 30), 12, g.t_total)
	if in3d:
		_caption_3d(h)
		if h.shelf_focus and not h.revealing():
			_shelf_controls(h)


## 0.27: открытое окно полки / альбома — поверх всех кнопок главного экрана (игра зовёт в конце рисования «Дома»)
func overlay_open() -> bool:
	return panel_open or album_open


func draw_overlay() -> void:
	if panel_open:
		_draw_panel()
	if album_open:
		_draw_album()


## «Ветеран: 1336 уровней» (пусто — не ветеран)
func veteran_text() -> String:
	var v: int = g.meta.veteran_levels
	if v <= 0:
		return ""
	return I18n.t("veteran_badge") % [v, I18n.forms("levels_forms", v)]


## Подпись к короне главы ch: [название, строка ниже, цвет рамки, есть ли корона]
func crown_caption(ch: int) -> Array:
	var cnt := Chapters.chapter_gems(ch, g.max_level)
	if cnt > 0:
		var sub := ""
		if cnt >= Chapters.HALLS_PER_CHAPTER:
			var d: String = g.meta.crown_date(ch)
			sub = I18n.t("crown_done_on") % Meta.format_date(d) if d != "" else I18n.t("crown_done")
		else:
			sub = I18n.t("crown_gems") % [cnt, Chapters.HALLS_PER_CHAPTER]
		return [Chapters.crown_name(ch), Chapters.chapter_name(ch) + " · " + sub, Trophies.crown_glow(ch), true]
	if not Chapters.is_available(ch):
		return [Chapters.chapter_title(ch), I18n.t("chapter_soon_play"), Color(0.6, 0.6, 0.8), false]
	return [Chapters.crown_name(ch), I18n.t("crown_locked"), Color(0.6, 0.6, 0.8), false]


## Подпись у короны / у полки / во время показа новых самоцветов
func _caption_3d(h) -> void:
	var n: int = h.trophy_focus
	var r := Rect2(70, 262, g.W - 140, 112)
	if h.revealing():
		var halls: Array = h.reveal_halls
		var a := clampf(h.reveal_t / 0.4, 0.0, 1.0) * clampf((h.REVEAL_LEN + 0.45 * halls.size() - h.reveal_t) / 0.5, 0.0, 1.0)
		if a <= 0.0:
			return
		var last: int = halls[halls.size() - 1]
		_cap_box(r, a, Trophies.glow_color(last))
		var t1 := ""
		var t2 := ""
		if h.reveal_converted:
			# 0.22: первый вход после обновления — кубки стали самоцветами короны
			t1 = I18n.t("gems_converted")
			t2 = I18n.t("gems_converted_sub") % Chapters.chapter_name(Chapters.chapter_of_hall(last))
		elif halls.size() == 1:
			t1 = I18n.t("crown_complete") if Chapters.completes_crown(last) else I18n.t("gem_new")
			t2 = Chapters.crown_name(Chapters.chapter_of_hall(last)) if Chapters.completes_crown(last) else Chapters.gem_name(last)
		else:
			t1 = I18n.t("trophy_shelf")
			t2 = I18n.t("crown_gems") % [Chapters.chapter_gems(Chapters.chapter_of_hall(last), g.max_level), Chapters.HALLS_PER_CHAPTER]
		_ctext(r.get_center().x, r.position.y + 46, t1, _fit(t1, r.size.x - 30, 32), Color(GOLD, a), r.size.x)
		_ctext(r.get_center().x, r.position.y + 90, t2, _fit(t2, r.size.x - 30, 30), Color(g.TEXT, a), r.size.x)
		return
	r.size.y = 98  # 0.18: в обзоре полки подпись ниже — больше места для полки
	if n > 0 and h.room and h.room.shelf:
		var cap := crown_caption(h.room.shelf.chapter_at(n))
		_cap_box(r, 1.0, cap[2])
		_ctext(r.get_center().x, r.position.y + 42, cap[0], _fit(cap[0], r.size.x - 30, 36), GOLD if cap[3] else Color(0.85, 0.85, 0.95), r.size.x)
		_ctext(r.get_center().x, r.position.y + 80, cap[1], _fit(cap[1], r.size.x - 30, 25), g.TEXT, r.size.x)
	elif h.shelf_focus:
		_cap_box(r, 1.0, GOLD)
		_ctext(r.get_center().x, r.position.y + 42, I18n.t("trophy_shelf"), 36, GOLD, r.size.x)
		var sub := shelf_summary()
		_ctext(r.get_center().x, r.position.y + 80, sub, _fit(sub, r.size.x - 30, 25), g.TEXT, r.size.x)


## «Корон: 1 · Самоцветов: 10 · Нажми на корону» (ветерану — «Ветеран: 1336 уровней · ...»)
func shelf_summary() -> String:
	var parts := []
	var v := veteran_text()
	if v != "":
		parts.append(v)
	else:
		parts.append(count_text())
	parts.append(I18n.t("trophy_tap"))
	return " · ".join(parts)


## «Корон: 1 · Самоцветов: 12»; пока ни одной короны не собрано — «Самоцветов: 5 из 10»
func count_text() -> String:
	if Chapters.crowns_done(g.max_level) > 0:
		return I18n.t("shelf_count") % [Chapters.crowns_done(g.max_level), Chapters.gems_count(g.max_level)]
	return I18n.t("crown_gems") % [Chapters.gems_count(g.max_level), Chapters.HALLS_PER_CHAPTER]


## 0.18: кнопки у полки в 3D под подписью: «Прямо» и «Закрыть»; пока игрок не повернул голову — подсказка.
## 0.22: корон больше, чем мест на полке, — кнопка «Зал славы»
func _shelf_controls(h) -> void:
	var R := shelf_rects()
	rects["sh_center"] = R.sh_center
	_pill_button(R.sh_center, I18n.t("shelf_center"))
	rects["sh_close"] = R.sh_close
	_pill_button(R.sh_close, "✕  " + I18n.t("shelf_close"))
	if Chapters.needs_album(g.max_level):
		rects["sh_album"] = R.sh_album
		_pill_button(R.sh_album, I18n.t("album_button"))
	elif not h.room.cam.look_used:
		var hint := I18n.t("shelf_hint")
		var hfs := _fit(hint, g.W - 120, 23)
		var hw: float = g.font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs).x + 36.0
		g._rbox(Rect2(g.W / 2.0 - hw / 2.0, 432, hw, 30), Color(PANEL, 0.7), 15)
		_ctext(g.W / 2.0, 454, hint, hfs, Color(g.TEXT, 0.9), g.W)


## Где кнопки полки 3D (для рисования, касаний и тестов)
func shelf_rects() -> Dictionary:
	return {
		"sh_center": Rect2(84, 370, 290, 56),
		"sh_close": Rect2(386, 370, 250, 56),
		"sh_album": Rect2(170, 436, 380, 52),
	}


func _pill_button(r: Rect2, label: String) -> void:
	g._rbox(r, Color(0.1, 0.06, 0.2, 0.85), 24)
	g.draw_polyline(_rr(r.grow(-1), 23), Color(GOLD, 0.55), 2.0, true)
	g.draw_string(g.font, Vector2(r.position.x, r.position.y + r.size.y / 2.0 + 10), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, _fit(label, r.size.x - 24, 28), g.TEXT)


## 0.18: касание кнопок полки 3D; true — обработано
func _tap_shelf_3d(pos: Vector2) -> bool:
	var h = g.home3d
	if h == null or not h.showing() or not h.in_shelf() or h.revealing():
		return false
	var R := shelf_rects()
	if R.sh_center.has_point(pos):
		h.look_center()
		return true
	if R.sh_close.has_point(pos):
		h.close_shelf()
		return true
	if Chapters.needs_album(g.max_level) and R.sh_album.has_point(pos):
		open_album()
		return true
	return false


func _cap_box(r: Rect2, a: float, col: Color) -> void:
	g._rbox(r, Color(PANEL, 0.9 * a), 26)
	g.draw_polyline(_rr(r.grow(-2), 24), Color(col.lightened(0.3), 0.75 * a), 2.5, true)


## 0.18: касание на экране «Дом» (от игры): полка 2D открыта — ждём отпускания (тап или свайп)
func press(idx: int, pos: Vector2) -> bool:
	if album_open:
		_tap_album(pos)
		return true
	if not panel_open:
		return false
	strip.press(idx, pos)
	return true


func release(idx: int, pos: Vector2) -> void:
	if not strip.active():
		return
	var res: int = strip.release(idx, pos)
	if not panel_open:
		return
	match res:
		Swipe.TAP:
			tap_home(strip.start)
		Swipe.NEXT:
			step_panel(1)
		Swipe.PREV:
			step_panel(-1)


## Есть ли на месте n полки 2D настоящая корона (не силуэт)
func _have_slot(n: int) -> bool:
	return Chapters.chapter_gems(shelf_chapter(n), g.max_level) > 0


## 0.18: полка 2D: соседнее место (+1 / -1, по кругу 1…10)
func step_panel(dir: int) -> void:
	var n := panel_sel
	if n == 0:
		n = 0 if dir > 0 else 11
	panel_sel = wrapi(n + dir, 1, 11)
	g.play("crystal", 1.2 if _have_slot(panel_sel) else 0.8, -4.0)


func tap_home(pos: Vector2) -> bool:
	if album_open:
		_tap_album(pos)
		return true
	if panel_open:
		_tap_panel(pos)
		return true
	if _tap_shelf_3d(pos):
		return true
	if rects.get("trophies", _button_rect()).has_point(pos):
		var h = g.home3d
		if h != null and h.showing():
			h.focus_shelf()
		else:
			g.play("click")
			open_panel()
		return true
	return false


## Кнопка «Назад» телефона: закрыть «Зал славы» / полку 2D
func back() -> bool:
	if album_open:
		album_open = false
		return true
	if panel_open:
		panel_open = false
		return true
	var h = g.home3d
	if h != null and h.showing() and h.in_shelf():
		h.close_shelf()  # 0.18: у полки 3D — к обзору дома
		return true
	return false


# ---------- Полка славы в запасном 2D-доме ----------

## Глава на месте n полки (полка — последние 10 начатых глав)
func shelf_chapter(n: int) -> int:
	return Chapters.shelf_first(g.max_level) + n - 1


func open_panel() -> void:
	panel_open = true
	panel_t = g.t_total
	panel_new = g.meta.gems_pending(g.max_level)
	panel_sel = 0
	if not panel_new.is_empty():
		var ch := Chapters.chapter_of_hall(panel_new[panel_new.size() - 1])
		panel_sel = clampi(ch - Chapters.shelf_first(g.max_level) + 1, 1, 10)
		g.meta.mark_gems_seen(g.max_level)
		if g.has_method("_save"):
			g._save()
		g.play("levelup", 1.15, -4.0)


func _panel_rect() -> Rect2:
	return Rect2(28, maxf(180.0, g.H * 0.5 - 420.0), g.W - 56, 840)


## Цвета полки по дому героя: [доска, кромка, фон]
func _shelf_cols() -> Array:
	match g.meta.hero:
		"axolotl": return [Color("#8FB9C4"), Color("#5E8F9C"), Color("#0E3A52")]
		"puppy": return [Color("#C88A58"), Color("#E0596F"), Color("#1E2A4A")]
		"kitten": return [Color("#A0694C"), Color("#FFD34D"), Color("#2E1640")]
	return [Color("#8A5A3C"), Color("#5E8F45"), Color("#2A1830")]


func _slot_center(n: int) -> Vector2:
	var pr := _panel_rect()
	var row := 0 if n <= 5 else 1
	var col := (n - 1) % 5
	return Vector2(pr.position.x + 66 + col * ((pr.size.x - 132) / 4.0), pr.position.y + 250 + row * 230)


func _draw_panel() -> void:
	var pr := _panel_rect()
	var cols := _shelf_cols()
	g.draw_rect(Rect2(0, 0, g.W, g.H), Color(0.03, 0.02, 0.07, 0.7))
	g._rbox(pr, Color(cols[2], 0.97), 34)
	g.draw_polyline(_rr(pr.grow(-3), 31), Color(GOLD, 0.8), 3.0, true)
	_ribbon(Vector2(pr.get_center().x, pr.position.y + 10), I18n.t("trophy_shelf"), 1.0)
	var summary := count_text()
	_ctext(pr.get_center().x, pr.position.y + 86, summary, _fit(summary, pr.size.x - 40, 26), g.DIM, pr.size.x)
	# 0.22: значок ветерана
	var vt := veteran_text()
	if vt != "":
		var vfs := _fit(vt, pr.size.x - 140, 26)
		var vw: float = g.font.get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x + 70.0
		var vr := Rect2(pr.get_center().x - vw / 2.0, pr.position.y + 104, vw, 40)
		g._rbox(vr, Color(0.35, 0.22, 0.05, 0.9), 20)
		Trophies.draw_medal(g, vr.position + Vector2(24, 22), 13, g.t_total)
		g.draw_string(g.font, Vector2(vr.position.x + 44, vr.position.y + 29), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, GOLD)
	for row in 2:
		var y := pr.position.y + 250 + row * 230 + 62
		var plank := Rect2(pr.position.x + 18, y, pr.size.x - 36, 26)
		g._rbox(Rect2(plank.position + Vector2(0, 10), plank.size), Color(0, 0, 0, 0.35), 10)
		g._rbox(plank, cols[0], 10)
		g._rbox(Rect2(plank.position, Vector2(plank.size.x, 8)), Color(cols[0].lightened(0.25)), 6)
		g.draw_line(plank.position + Vector2(10, 22), Vector2(plank.end.x - 10, plank.position.y + 22), cols[1], 3.0, true)
	for n in range(1, 11):
		var c := _slot_center(n)
		var ch := shelf_chapter(n)
		var cnt := Chapters.chapter_gems(ch, g.max_level)
		rects["slot_%d" % n] = Rect2(c - Vector2(62, 90), Vector2(124, 180))
		if n == panel_sel:
			g._rbox(Rect2(c - Vector2(60, 88), Vector2(120, 176)), Color(1, 1, 1, 0.08), 18)
		# новые самоцветы этой короны вскакивают в гнёзда по очереди
		var hide := []
		var pop := {}
		for i in panel_new.size():
			var gh: int = panel_new[i]
			if Chapters.chapter_of_hall(gh) != ch:
				continue
			var u: float = (g.t_total - panel_t - 0.3 - i * 0.35) / 0.5
			var kk := Chapters.hall_in_chapter(gh)
			if u <= 0.0:
				hide.append(kk)
			elif u < 1.0:
				pop[kk] = u
			if u > 0.0 and u < 1.6:
				Trophies.draw_rays(g, Trophies.glow_color(gh), Trophies.socket_pos(kk, c, PANEL_CROWN), 70 * clampf(u, 0.0, 1.0), g.t_total, clampf(1.6 - u, 0.0, 1.0))
		if cnt > 0:
			Trophies.draw_crown(g, ch, cnt, c, PANEL_CROWN, g.t_total, false, Color(1, 1, 1, 0.16), hide, pop)
		else:
			Trophies.draw_crown(g, ch, 0, c, PANEL_CROWN, g.t_total, true, Color(0.8, 0.82, 1.0, 0.18))
		# табличка с номером главы («скоро» — глава ещё без уровней)
		var lab := str(ch) if Chapters.is_available(ch) else I18n.t("chapter_soon_short")
		var lw := maxf(48.0, g.font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 16.0)
		var pl := Rect2(c.x - lw / 2.0, c.y + 76, lw, 26)
		g._rbox(pl, Color("#E8B84A") if cnt > 0 else Color(0.5, 0.45, 0.65, 0.8), 8)
		g.draw_string(g.font, Vector2(pl.position.x, pl.position.y + 20), lab, HORIZONTAL_ALIGNMENT_CENTER, pl.size.x, _fit(lab, 112, 20), DARK if cnt > 0 else g.TEXT)
	# подпись выбранной короны
	var cap := Rect2(pr.position.x + 24, pr.end.y - 220, pr.size.x - 48, 110)
	# 0.18: стрелки ◀ ▶ — соседнее место (и свайп по полке)
	for k in 2:
		var name: String = ["p_prev", "p_next"][k]
		var ar := Rect2(cap.position.x - 14 if k == 0 else cap.end.x - 62, cap.position.y + 15, 76, 80)
		rects[name] = ar
		var c := ar.get_center()
		var sx := -1.0 if k == 0 else 1.0
		g.draw_colored_polygon(PackedVector2Array([c + Vector2(sx * 16, 0), c + Vector2(-sx * 10, -18), c + Vector2(-sx * 10, 18)]), Color(GOLD, 0.9))
	cap = cap.grow_individual(-58, 0, -58, 0)
	if panel_sel > 0:
		var cc := crown_caption(shelf_chapter(panel_sel))
		_cap_box(cap, 1.0, cc[2])
		_ctext(cap.get_center().x, cap.position.y + 46, cc[0], _fit(cc[0], cap.size.x - 30, 34), GOLD if cc[3] else Color(0.85, 0.85, 0.95), cap.size.x)
		_ctext(cap.get_center().x, cap.position.y + 88, cc[1], _fit(cc[1], cap.size.x - 30, 24), g.TEXT, cap.size.x)
	else:
		_ctext(cap.get_center().x, cap.position.y + 66, I18n.t("trophy_tap"), _fit(I18n.t("trophy_tap"), cap.size.x - 20, 26), g.DIM, cap.size.x)
	# «Зал славы» (корон больше, чем мест на полке) и «Готово»
	var cl := Rect2(pr.get_center().x - 130, pr.end.y - 86, 260, 60)
	if Chapters.needs_album(g.max_level):
		cl = Rect2(pr.end.x - 24 - 250, pr.end.y - 86, 250, 60)
		var al := Rect2(pr.position.x + 24, pr.end.y - 86, pr.size.x - 48 - 262, 60)
		rects["album"] = al
		g._rbox(al, Color(0.35, 0.22, 0.05, 0.95), 22)
		g.draw_string(g.font, Vector2(al.position.x, al.position.y + 41), I18n.t("album_button"), HORIZONTAL_ALIGNMENT_CENTER, al.size.x, _fit(I18n.t("album_button"), al.size.x - 20, 30), GOLD)
	rects["close"] = cl
	g._rbox(cl, g.BTN, 22)
	g.draw_string(g.font, Vector2(cl.position.x, cl.position.y + 41), I18n.t("name_done"), HORIZONTAL_ALIGNMENT_CENTER, cl.size.x, _fit(I18n.t("name_done"), cl.size.x - 20, 30), g.TEXT)


func _tap_panel(pos: Vector2) -> void:
	if rects.get("album", Rect2()).has_point(pos) and Chapters.needs_album(g.max_level):
		open_album()
		return
	if rects.get("close", Rect2()).has_point(pos) or not _panel_rect().has_point(pos):
		g.play("click")
		panel_open = false
		return
	if rects.get("p_prev", Rect2()).has_point(pos):
		step_panel(-1)
		return
	if rects.get("p_next", Rect2()).has_point(pos):
		step_panel(1)
		return
	for n in range(1, 11):
		if rects.get("slot_%d" % n, Rect2()).has_point(pos):
			panel_sel = n
			g.play("crystal", 1.2 if _have_slot(n) else 0.8, -4.0)
			return


# ---------- 0.22: «Зал славы» — альбом всех глав ----------

## Главы в альбоме: все начатые и следующая (ещё не начатая или «скоро»)
func album_chapters() -> int:
	return Chapters.chapters_started(g.max_level) + 1


func album_pages() -> int:
	return maxi(1, ceili(album_chapters() / float(ALBUM_PAGE)))


func open_album() -> void:
	album_open = true
	album_page = (Chapters.chapters_started(g.max_level) - 1) / ALBUM_PAGE if Chapters.chapters_started(g.max_level) > 0 else 0
	album_page = clampi(album_page, 0, album_pages() - 1)
	g.play("click")


func _album_rect() -> Rect2:
	return Rect2(28, maxf(150.0, g.H * 0.5 - 450.0), g.W - 56, 900)


func _draw_album() -> void:
	var pr := _album_rect()
	g.draw_rect(Rect2(0, 0, g.W, g.H), Color(0.03, 0.02, 0.07, 0.8))
	g._rbox(pr, Color("#1E1236", 0.98), 34)
	g.draw_polyline(_rr(pr.grow(-3), 31), Color(GOLD, 0.8), 3.0, true)
	_ribbon(Vector2(pr.get_center().x, pr.position.y + 10), I18n.t("album_title"), 1.0)
	var summary := count_text()
	_ctext(pr.get_center().x, pr.position.y + 86, summary, _fit(summary, pr.size.x - 40, 26), g.DIM, pr.size.x)
	var total := album_chapters()
	for i in ALBUM_PAGE:
		var ch := album_page * ALBUM_PAGE + i + 1
		if ch > total:
			break
		var row := Rect2(pr.position.x + 20, pr.position.y + 118 + i * 124, pr.size.x - 40, 112)
		rects["album_%d" % ch] = row
		g._rbox(row, Color(1, 1, 1, 0.05), 20)
		var cnt := Chapters.chapter_gems(ch, g.max_level)
		Trophies.draw_crown(g, ch, cnt, row.position + Vector2(74, 56), 100, g.t_total, cnt == 0, Color(0.8, 0.82, 1.0, 0.18))
		var cc := crown_caption(ch)
		var tx := row.position.x + 146
		var tw: float = row.end.x - tx - 16
		var title := Chapters.chapter_title(ch)
		_text(Vector2(tx, row.position.y + 46), title, _fit(title, tw, 30), GOLD if cnt > 0 else Color(0.85, 0.85, 0.95), tw)
		var sub: String = cc[1] if cnt == 0 else String(cc[1]).substr(String(cc[1]).find(" · ") + 3)
		_text(Vector2(tx, row.position.y + 86), sub, _fit(sub, tw, 24), g.TEXT, tw)
	# листание и «Готово»
	var by := pr.end.y - 92
	for k in 2:
		var name: String = ["al_prev", "al_next"][k]
		var ar := Rect2(pr.position.x + 24 if k == 0 else pr.end.x - 24 - 110, by, 110, 64)
		rects[name] = ar
		var on := (album_page > 0) if k == 0 else (album_page < album_pages() - 1)
		g._rbox(ar, Color(g.BTN, 1.0 if on else 0.35), 22)
		var c := ar.get_center()
		var sx := -1.0 if k == 0 else 1.0
		g.draw_colored_polygon(PackedVector2Array([c + Vector2(sx * 16, 0), c + Vector2(-sx * 10, -16), c + Vector2(-sx * 10, 16)]), Color(GOLD, 0.9 if on else 0.3))
	var pg := "%d / %d" % [album_page + 1, album_pages()]
	_ctext(pr.get_center().x, by - 14, pg, 22, g.DIM, 200)
	var cl := Rect2(pr.get_center().x - 120, by + 2, 240, 60)
	rects["al_close"] = cl
	g._rbox(cl, g.BTN, 22)
	g.draw_string(g.font, Vector2(cl.position.x, cl.position.y + 41), I18n.t("name_done"), HORIZONTAL_ALIGNMENT_CENTER, cl.size.x, _fit(I18n.t("name_done"), cl.size.x - 20, 30), g.TEXT)


func _tap_album(pos: Vector2) -> void:
	if rects.get("al_close", Rect2()).has_point(pos) or not _album_rect().has_point(pos):
		g.play("click")
		album_open = false
		return
	if rects.get("al_prev", Rect2()).has_point(pos) and album_page > 0:
		album_page -= 1
		g.play("click")
	elif rects.get("al_next", Rect2()).has_point(pos) and album_page < album_pages() - 1:
		album_page += 1
		g.play("click")


# ---------- Мелочи рисования ----------

func _text(p: Vector2, s: String, size: int, col: Color, w := -1.0) -> void:
	g.draw_string(g.font, p, s, HORIZONTAL_ALIGNMENT_LEFT, w, size, col)


func _ctext(cx: float, y: float, s: String, size: int, col: Color, w := 700.0) -> void:
	g.draw_string(g.font, Vector2(cx - w / 2.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)


func _fit(s: String, w: float, size: int) -> int:
	var fs := size
	while fs > 14 and g.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs


func _rr(r: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var cs := [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad), Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)]
	for q in 4:
		for i in 7:
			var a := -PI / 2.0 + q * PI / 2.0 + i * (PI / 2.0) / 6.0
			pts.append(cs[q] + Vector2(cos(a), sin(a)) * rad)
	pts.append(pts[0])
	return pts


func _diamond(c: Vector2, r: float, col: Color) -> void:
	g.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.7, 0), c + Vector2(0, r), c + Vector2(-r * 0.7, 0)]), col)


func _star(c: Vector2, r: float, col: Color) -> void:
	if r < 0.5:
		return
	g.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.2, -r * 0.2), c + Vector2(r, 0), c + Vector2(r * 0.2, r * 0.2),
		c + Vector2(0, r), c + Vector2(-r * 0.2, r * 0.2), c + Vector2(-r, 0), c + Vector2(-r * 0.2, -r * 0.2)]), col)
