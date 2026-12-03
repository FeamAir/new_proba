extends RefCounted
## Cascado 0.23: бустер «Совиная подсказка» (scripts/boosters.gd, вид "hint").
## Пока он действует (g.boost_hint — номер фигуры, до которой включительно-не: pieces_used < boost_hint),
## над полем светится контур лучшего места для текущей фигуры. Место ищется один раз на фигуру:
## все повороты и колонки, фигура падает прямо вниз; оценка — собранные ряды (и кристаллы, тайник,
## светлячки в них), новые дыры, высота. Простые значения game.gd (boost_hint, hint_key, hint_cells)
## «Совиное время» возвращает вместе с полем.

const COL := Color("#FFD36B")


static func active(g) -> bool:
	return g.mode == "" and g.boost_hint > g.pieces_used and g.has_piece and g.state == g.State.PLAYING


## Клетки лучшего места для текущей фигуры (Vector2i); пусто — места нет.
static func best(g) -> Array:
	var base: Array = g.SHAPES[g.piece_type].cells
	var nbox: int = g.SHAPES[g.piece_type].box
	var cells: Array = base.duplicate()
	var best_s := -1e18
	var out: Array = []
	var seen := {}
	for r in (1 if nbox == 0 else 4):
		var key := str(_norm(cells))
		if not seen.has(key):
			seen[key] = true
			for x in range(-3, g.COLS + 1):
				var pos := Vector2i(x, 0)
				if not g.fits(cells, pos):
					continue
				while g.fits(cells, pos + Vector2i(0, 1)):
					pos.y += 1
				var placed: Array = []
				for c in cells:
					placed.append(Vector2i(c.x + pos.x, c.y + pos.y))
				var s := score(g, placed)
				if s > best_s:
					best_s = s
					out = placed
		var rot: Array = []
		for c in cells:
			rot.append(Vector2i(nbox - 1 - c.y, c.x))
		cells = rot
	return out


static func _norm(cells: Array) -> Array:
	var mx := 99
	var my := 99
	for c in cells:
		mx = mini(mx, c.x)
		my = mini(my, c.y)
	var o: Array = []
	for c in cells:
		o.append(Vector2i(c.x - mx, c.y - my))
	o.sort()
	return o


## Оценка места: ряды и то, что в них освобождается, минус новые дыры и высота.
static func score(g, placed: Array) -> float:
	var cols: int = g.COLS
	var rows: int = g.ROWS
	var b: Array = g.board.duplicate()
	for c in placed:
		if c.y < 0:
			return -1e9
		b[c.y * cols + c.x] = 0
	var s := 0.0
	var full := {}
	for y in rows:
		var ok := true
		for x in cols:
			if b[y * cols + x] == g.EMPTY:
				ok = false
				break
		if ok:
			full[y] = true
			s += 120.0
			for x in cols:
				var v: int = b[y * cols + x]
				if v == g.CRYSTAL or v == g.CHEST or v == g.BOMB:
					s += 70.0
	var holes := 0
	var high := rows
	for x in cols:
		var seen := false
		for y in rows:
			if full.has(y):
				continue
			if b[y * cols + x] != g.EMPTY:
				if not seen:
					high = mini(high, y)
				seen = true
			elif seen:
				holes += 1
	s -= holes * 45.0
	for c in placed:
		s += c.y * 4.0  # ниже — лучше
	s += high * 2.0
	return s


## Пересчитать место, если фигура новая (раз на фигуру).
static func update(g) -> void:
	if not active(g):
		return
	var key: int = g.pieces_used * 16 + g.piece_type
	if g.hint_key == key:
		return
	g.hint_key = key
	g.hint_cells = best(g)


## Контур подсказки поверх поля (после поля, до фигуры).
static func draw(g) -> void:
	if not active(g) or g.hint_cells.is_empty():
		return
	var pulse := 0.55 + 0.45 * sin(g.t_total * 5.0)
	var on := {}
	for c in g.hint_cells:
		on[c] = true
	for c in g.hint_cells:
		var r := Rect2(g.board_pos + Vector2(c) * g.CELL, Vector2(g.CELL, g.CELL))
		g.draw_rect(r.grow(-3), Color(COL, 0.16 + 0.12 * pulse))
		# внешние края контура
		var w := 4.0
		if not on.has(c + Vector2i(0, -1)):
			g.draw_rect(Rect2(r.position, Vector2(r.size.x, w)), Color(COL, 0.6 + 0.4 * pulse))
		if not on.has(c + Vector2i(0, 1)):
			g.draw_rect(Rect2(r.position + Vector2(0, r.size.y - w), Vector2(r.size.x, w)), Color(COL, 0.6 + 0.4 * pulse))
		if not on.has(c + Vector2i(-1, 0)):
			g.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), Color(COL, 0.6 + 0.4 * pulse))
		if not on.has(c + Vector2i(1, 0)):
			g.draw_rect(Rect2(r.position + Vector2(r.size.x - w, 0), Vector2(w, r.size.y)), Color(COL, 0.6 + 0.4 * pulse))
	# сколько подсказок осталось — маленький значок у верхней клетки
	var top: Vector2i = g.hint_cells[0]
	for c in g.hint_cells:
		if c.y < top.y:
			top = c
	var ic: Vector2 = g.board_pos + (Vector2(top) + Vector2(0.5, -0.1)) * g.CELL
	g.draw_circle(ic, 15, Color(0.1, 0.06, 0.2, 0.9), true, -1.0, true)
	g.draw_string(g.font, ic + Vector2(-15, 8), str(g.boost_hint - g.pieces_used), HORIZONTAL_ALIGNMENT_CENTER, 30, 22, COL)
