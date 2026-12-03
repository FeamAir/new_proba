extends RefCounted
## Cascado 0.23: альбом «Коллекция находок» (scripts/finds.gd): 5 наборов по 6 находок, найденные — в цвете,
## ненайденные — силуэтами; под набором — «Собери все 6: +40» или «Набор собран!». Касание находки — её название
## внизу экрана. Открывается кнопкой «Находки» на главном экране и из окна «Сегодня» (scripts/daily_ui.gd).
## Рисует на узле игры g; касания приходят из daily_ui.tap.

const Finds := preload("res://scripts/finds.gd")
const FindsDraw := preload("res://scripts/finds_draw.gd")
const I18n := preload("res://scripts/i18n.gd")

var g
var ui                  # scripts/daily_ui.gd (общие кнопки и рисование)
var from := ""          # куда вернуться: "" — главный экран, "day" — окно «Сегодня»
var sel := ""           # выбранная находка (название внизу)
var fresh: Array = []   # новые с прошлого открытия (блестят)
var rects := {}


func _init(game, owner) -> void:
	g = game
	ui = owner


func open(back_to: String) -> void:
	from = back_to
	sel = ""
	fresh = g.finds.fresh.duplicate()
	g.finds.mark_seen()
	g._save()


## Прямоугольник ячейки находки: набор si (0..4), место j (0..5).
func cell_rect(si: int, j: int) -> Rect2:
	var y0: float = (g.H - 1280.0) * 0.5
	var cw := 104.0
	var x0: float = (g.W - 6 * cw - 5 * 8.0) / 2.0
	return Rect2(x0 + j * (cw + 8.0), y0 + 236 + si * 196, cw, cw)


func draw() -> void:
	rects.clear()
	ui.rects.clear()
	var H: float = g.H
	var y0: float = (H - 1280.0) * 0.5
	var k := clampf(ui.t / 0.2, 0.0, 1.0)
	g.draw_rect(Rect2(0, 0, g.W, H), Color(0.03, 0.02, 0.07, 0.94 * k))
	var cx: float = g.W / 2.0
	ui._center(cx, y0 + 82, I18n.t("finds_title"), 44, ui.GOLD, g.W - 220)
	var n: int = g.finds.found_count()
	ui._center(cx, y0 + 128, I18n.t("finds_count") % [n, Finds.count_all()], 28, g.TEXT, g.W - 220)
	# полоса прогресса коллекции
	var bar := Rect2(140, y0 + 146, g.W - 280, 16)
	g._rbox(bar, Color(1, 1, 1, 0.1), 8)
	if n > 0:
		g._rbox(Rect2(bar.position, Vector2(maxf(16.0, bar.size.x * n / float(Finds.count_all())), bar.size.y)), ui.GOLD, 8)
	ui.close_btn(Rect2(g.W - 96, y0 + 30, 72, 72))
	for si in Finds.SETS.size():
		var sid: String = Finds.SETS[si]
		var col: Color = Finds.SET_COL[sid]
		var r0 := cell_rect(si, 0)
		var ty := r0.position.y - 18
		var done: bool = g.finds.set_complete(sid)
		var head := I18n.t("set_" + sid) + "  %d/6" % g.finds.set_count(sid)
		ui._left(Vector2(r0.position.x, ty), head, 30, col, 360)
		var rt := I18n.t("set_done") if done else I18n.t("set_reward") % Finds.SET_SHARDS
		var rw := 280.0
		var rx: float = cell_rect(si, 5).end.x
		var fs: int = ui._fit(rt, rw, 22)
		var tw: float = g.font.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if not done:
			g.screens.shard_icon(Vector2(rx - tw - 20, ty - 8), 10)
		g.draw_string(g.font, Vector2(rx - tw, ty), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ui.OK_COL if done else g.DIM)
		for j in 6:
			var id: String = Finds.ITEMS[sid][j]
			var r := cell_rect(si, j)
			rects[id] = r
			var have: bool = g.finds.owned(id)
			var on_sel := sel == id
			g._rbox(r, Color(col, 0.16) if have else Color(0.1, 0.07, 0.18, 0.9), 22)
			if done:
				ui.outline(r.grow(-1), Color(col, 0.7), 21, 2.0)
			elif Finds.is_rare(id):
				ui.outline(r.grow(-1), Color(ui.GOLD, 0.45), 21, 2.0)
			if on_sel:
				ui.outline(r.grow(2), g.ACCENT, 24, 3.0)
			FindsDraw.draw(g, id, r.get_center(), r.size.x * 0.76, not have, g.t_total)
			var cnt := int(g.finds.have.get(id, 0))
			if cnt > 1:
				var chip := Rect2(r.end.x - 34, r.end.y - 26, 32, 24)
				g._rbox(chip, Color(0.05, 0.03, 0.1, 0.85), 10)
				ui._center(chip.get_center().x, chip.end.y - 6, "×%d" % cnt, 16, g.TEXT, chip.size.x)
			if fresh.has(id):
				var p := 0.5 + 0.5 * sin(g.t_total * 5.0 + j)
				g.draw_circle(r.position + Vector2(12, 12), 7 + 2 * p, ui.RED, true, -1.0, true)
	# внизу: выбранная находка или подсказка
	var info := Rect2(30, y0 + 1170, g.W - 60, 84)
	g._rbox(info, Color(0.12, 0.08, 0.24, 0.95), 26)
	if sel != "":
		var have: bool = g.finds.owned(sel)
		var nm := I18n.t("find_" + sel) if have else I18n.t("find_unknown")
		FindsDraw.draw(g, sel, info.position + Vector2(48, info.size.y / 2.0), 60, not have, g.t_total)
		ui._left(Vector2(info.position.x + 94, info.position.y + 38), nm, 30, g.TEXT, info.size.x - 120)
		var sub := I18n.t("set_" + Finds.set_of(sel))
		if Finds.is_rare(sel):
			sub += " · " + I18n.t("find_rare")
		ui._left(Vector2(info.position.x + 94, info.position.y + 70), sub, 22, Finds.SET_COL[Finds.set_of(sel)], info.size.x - 120)
	else:
		ui._center(cx, info.position.y + 38, I18n.t("finds_hint"), 24, g.DIM, info.size.x - 30)
		ui._center(cx, info.position.y + 70, I18n.t("finds_dup_hint"), 22, g.DIM, info.size.x - 30)


func tap(pos: Vector2) -> void:
	if ui.t < 0.2:
		return
	if ui.rects.get("close", Rect2()).has_point(pos):
		g.play("click", 0.9)
		ui.back()
		return
	for id in rects:
		if rects[id].has_point(pos):
			sel = id
			g.play("move", 1.3, -4.0)
			return
