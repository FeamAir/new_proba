extends RefCounted
## 0.21: «Кротёнок идёт к норке» — правила шага. Общий код для игры (game.gd) и робота-тестера
## (tools/level_bot.gd); раскладка (островок, норка) — scripts/specials.gd place(), рисунок — specials_draw.gd.
##
## Кротёнок (клетка PET) стоит на островке на высоте 6–8 рядов. В боковой стене поля — норка:
## сторона side (-1 — левая стена, 1 — правая), ряд door (номер ряда сверху, как у поля; на 2–4 ряду снизу).
## После каждой уложенной фигуры (после всех каскадов) кротёнок делает один шаг в сторону dir:
##   - впереди пусто — шагает и падает вниз по гравитации с уступа любой высоты;
##   - впереди ступенька в 1 клетку (над ней пусто и над самим кротёнком пусто) — шагает на неё вверх;
##   - впереди стенка в 2 клетки и выше (или нет места над головой) — разворачивается (шаг потрачен);
##   - впереди край поля: в ряду норки и в её стене — входит в норку (победа), иначе разворачивается.
## Клетка с кротёнком занята для фигур. Очистка ряда его не убирает (specials.gd clear): он падает вместе
## с опорой (как отдельная клетка, Specials.LOOSE). Когда он уходит из-под фигуры или камня, то, что
## держалось только на нём, осыпается (drop_from) — остальное поле не трогается.
## Состояние кротёнка (направление, норка) — простые значения в game.gd: их снимает «Совиное время».

const Specials := preload("res://scripts/specials.gd")
const Gravity := preload("res://scripts/gravity.gd")
const I18n := preload("res://scripts/i18n.gd")

const WALK := "walk"    # шаг по ровному (и, может быть, падение с уступа)
const CLIMB := "climb"  # шаг на ступеньку в 1 клетку
const TURN := "turn"    # разворот (стенка 2+ клетки или край поля без норки)
const HOME := "home"    # вход в норку
const NONE := "none"    # кротёнка нет на поле


## Запас фигур на уровне с кротёнком (поле moves строки уровня, иначе — по par): примерно par × 2, но не
## меньше par + MOVES_TURN — чтобы хватило, если кротёнок развернётся и сходит к дальней стене и обратно.
const MOVES_TURN := 14


static func moves_for(par: int) -> int:
	return maxi(par * 2, par + MOVES_TURN)


## Колонка у стены с норкой.
static func edge_x(side: int, cols: int) -> int:
	return 0 if side < 0 else cols - 1


## Куда шагнёт кротёнок с клетки pet (индекс) в сторону dir. Возвращает {"kind", "to": индекс клетки
## после шага (с падением; -1 — разворот или норка), "land": клетка сразу после шага вбок (до падения)}.
static func target(board, cols: int, rows: int, empty: int, pet: int, dir: int, side: int, door: int) -> Dictionary:
	if pet < 0 or dir == 0:  # нет кротёнка или нет норки (dir 0) — не шагает
		return {"kind": NONE, "to": -1, "land": -1}
	var x := pet % cols
	var y := pet / cols
	var nx := x + dir
	if nx < 0 or nx >= cols:
		if dir == side and y == door:
			return {"kind": HOME, "to": -1, "land": -1}
		return {"kind": TURN, "to": -1, "land": -1}
	if board[y * cols + nx] == empty:
		var ly := y
		while ly + 1 < rows and board[(ly + 1) * cols + nx] == empty:
			ly += 1
		return {"kind": WALK, "to": ly * cols + nx, "land": y * cols + nx}
	if y - 1 >= 0 and board[(y - 1) * cols + nx] == empty and board[(y - 1) * cols + x] == empty:
		return {"kind": CLIMB, "to": (y - 1) * cols + nx, "land": (y - 1) * cols + nx}
	return {"kind": TURN, "to": -1, "land": -1}


## Один шаг. st — {"dir", "side", "door"}; dir меняется в st при развороте. Поле меняется на месте.
## Возвращает {"kind", "from", "to", "fall": PackedInt32Array (на сколько рядов упала каждая клетка,
## по новому месту; кротёнок — тоже), "moved": что-то сдвинулось на поле}.
static func step(board, ids, cols: int, rows: int, empty: int, st: Dictionary) -> Dictionary:
	var pet: int = find(board)
	var pre := 0
	while pet >= 0 and pet + cols < cols * rows and board[pet + cols] == empty:
		board[pet + cols] = Specials.PET  # висел в воздухе (так быть не должно) — сначала падает
		board[pet] = empty
		pet += cols
		pre += 1
	var t := target(board, cols, rows, empty, pet, int(st.dir), int(st.side), int(st.door))
	var res := {"kind": t.kind, "from": pet, "to": t.to, "fall": PackedInt32Array(), "moved": false}
	match t.kind:
		NONE:
			return res
		TURN:
			st.dir = -int(st.dir)
			res.moved = pre > 0
			return res
	board[pet] = empty
	ids[pet] = 0
	if t.kind != HOME:
		board[t.to] = Specials.PET
		ids[t.to] = 0
	res.moved = true
	res.fall = drop_from(board, ids, cols, rows, empty, [pet])
	if t.kind == WALK and t.to != t.land:
		res.fall[t.to] = (int(t.to) - int(t.land)) / cols
	return res


## Шаг кротёнка в игре g (game.gd _after_chain: после фигуры и всех её каскадов). true — дальше ждём:
## что-то осыпается или собрался ряд — SETTLE (после него снова _after_chain, шаг уже сделан);
## вошёл в норку — победа. Плавный шаг и разворот рисует g.boom_fx (specials_draw.gd).
static func game_step(g) -> bool:
	g.pet_moved = true
	var st := {"dir": g.pet_dir, "side": g.pet_side, "door": g.pet_door}
	var r := step(g.board, g.piece_ids, g.COLS, g.ROWS, g.EMPTY, st)
	g.pet_dir = st.dir
	var cols: int = g.COLS
	if r.from >= 0:
		g.boom_fx.pet_step(Vector2(r.from % cols, r.from / cols), r.kind == TURN)
	if r.kind == HOME:
		g.pet_home = true
		var at: Vector2 = g.board_pos + Vector2(r.from % cols + 0.5, r.from / cols + 0.5) * g.CELL
		g._burst(at, Color("#FFD36B"), 30, 520.0)
		g._popup(I18n.t("pet_home"), at + Vector2(0, -60), Color("#FFD36B"), 48)
		g._win()
		return true
	if not r.moved:
		return false
	var any := false
	for i in r.fall.size():
		g.fall_dist[i] = r.fall[i]
		any = any or r.fall[i] > 0
	if any or not Gravity.full_rows(g.board, cols, g.ROWS, g.EMPTY).is_empty():
		g._set_state(g.State.SETTLE)
		g.settle_timer = g.SETTLE_TIME if any else 0.0
		return true
	return false


## Индекс клетки кротёнка (-1 — нет).
static func find(board) -> int:
	for i in board.size():
		if board[i] == Specials.PET:
			return i
	return -1


## Осыпать то, что держалось только на освободившихся клетках opened (и то, что держалось на нём):
## «липкие» группы (фигуры, тайник) падают целиком, камень и кристаллы — поодиночке; остальное поле
## (висячие островки и т.п.) не трогается. Возвращает, на сколько упала каждая клетка (по новому месту).
static func drop_from(board, ids, cols: int, rows: int, empty: int, opened: Array) -> PackedInt32Array:
	var fall := PackedInt32Array()
	fall.resize(cols * rows)
	fall.fill(0)
	var queue: Array = opened.duplicate()
	var guard := 0
	while not queue.is_empty() and guard < 400:
		guard += 1
		var o: int = queue.pop_front()
		if o < cols or board[o] != empty:
			continue
		var a := o - cols
		if board[a] == empty:
			continue
		var cells := _group(board, ids, cols, rows, empty, a)
		var own := {}
		for c in cells:
			own[c] = true
		var d := 0
		while _can_fall(board, cols, rows, empty, cells, own, d + 1):
			d += 1
		if d == 0:
			continue
		var vals: Array = []
		var idv: Array = []
		for c in cells:
			vals.append(board[c])
			idv.append(ids[c])
			board[c] = empty
			ids[c] = 0
		for k in cells.size():
			var nc: int = cells[k] + d * cols
			board[nc] = vals[k]
			ids[nc] = idv[k]
			fall[nc] = fall[cells[k]] + d
		for c in cells:
			if board[c] == empty:
				fall[c] = 0
				queue.append(c)
	return fall


static func _can_fall(board, cols: int, rows: int, empty: int, cells: Array, own: Dictionary, d: int) -> bool:
	for c in cells:
		var nc: int = c + d * cols
		if nc >= cols * rows:
			return false
		if board[nc] != empty and not own.has(nc):
			return false
	return true


## Клетки группы, в которую входит клетка i (как в gravity.gd: одна фигура / тайник — вместе,
## камень, кристалл, бомба, кротёнок и клетки без номера — поодиночке).
static func _group(board, ids, cols: int, rows: int, empty: int, i: int) -> Array:
	var id: int = ids[i]
	if id <= 0 or Specials.LOOSE.has(board[i]):
		return [i]
	var out: Array = [i]
	var seen := {i: true}
	var stack: Array = [i]
	while not stack.is_empty():
		var j: int = stack.pop_back()
		var cx := j % cols
		var cy := j / cols
		for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + dd.x
			var ny: int = cy + dd.y
			if nx < 0 or nx >= cols or ny < 0 or ny >= rows:
				continue
			var k := ny * cols + nx
			if seen.has(k) or board[k] == empty or ids[k] != id or Specials.LOOSE.has(board[k]):
				continue
			seen[k] = true
			out.append(k)
			stack.append(k)
	return out


## Шаг и весь каскад после него (для робота): {"kind", "home": вошёл в норку, "lines", "crystals"}.
static func step_resolve(board, ids, cols: int, rows: int, empty: int, st: Dictionary, all_fall := false) -> Dictionary:
	var r := step(board, ids, cols, rows, empty, st)
	var out := {"kind": r.kind, "home": r.kind == HOME, "lines": 0, "crystals": 0}
	if r.moved:
		var z: Dictionary = Specials.resolve(board, ids, cols, rows, empty, all_fall)
		out.lines = z.lines
		out.crystals = z.crystals
	return out


## Ряд норки: из рядов 2–4 снизу (начиная с door — его выбрала раскладка) первый, до которого кротёнок
## НЕ дойдёт сам, без фигур (иначе уровень проходится без игрока: «спустится сам»). Все доходят —
## тот, до которого дольше идти.
static func pick_door(board, ids, cols: int, rows: int, empty: int, dir: int, side: int, door: int) -> int:
	var order: Array = [door]
	for h in [2, 3, 4]:
		if not order.has(rows - h):
			order.append(rows - h)
	var best := door
	var best_n := -1
	for y in order:
		var fc := forecast(board, ids, cols, rows, empty, {"dir": dir, "side": side, "door": y}, 40)
		if fc.home < 0:
			return y
		if fc.home > best_n:
			best_n = fc.home
			best = y
	return best


## Прогноз (для робота и подсказки): кротёнок шагает steps раз без новых фигур. Возвращает
## {"home": за сколько шагов дойдёт до норки (-1 — не дойдёт), "cost": самое малое «расстояние» до норки
## за прогноз (колонки до стены + 1,5 × ряды до ряда норки), "stuck": ходит по кругу на одном месте}.
## Поле не меняется (считается на копии).
static func forecast(board, ids, cols: int, rows: int, empty: int, st: Dictionary, steps: int) -> Dictionary:
	var b = board.duplicate()
	var d = ids.duplicate()
	var s := st.duplicate()
	var ex := edge_x(int(s.side), cols)
	var best := 999.0
	var seen := {}
	var out := {"home": -1, "cost": 999.0, "stuck": false}
	for k in steps + 1:
		var pet := find(b)
		if pet < 0:
			break
		var c := absf(ex - pet % cols) + 1.5 * absf(pet / cols - int(s.door))
		best = minf(best, c)
		if k == steps:
			break
		var key := pet * 4 + (1 if int(s.dir) > 0 else 0)
		if seen.has(key) and not seen[key]:
			out.stuck = true  # то же место и направление, а поле не менялось — дальше всё повторится
			break
		var r := step(b, d, cols, rows, empty, s)
		var changed := false
		if r.moved:
			var z: Dictionary = Specials.resolve(b, d, cols, rows, empty, false)
			changed = z.lines > 0
		if changed:
			seen.clear()
		else:
			seen[key] = false
		if r.kind == HOME:
			out.home = k + 1
			best = 0.0
			break
	out.cost = best
	return out
