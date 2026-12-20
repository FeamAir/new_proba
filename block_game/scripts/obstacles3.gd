extends RefCounted
## 0.25: препятствия Главы 3 «Огненные недра» — УГЛИ и ГЕЙЗЕР (docs/chapter3_0_25.md).
## Подключены к общим правилам scripts/obstacles.gd (удар — Obstacles.process, ход — Obstacles.turn, раскладка —
## Obstacles.place), поэтому их одинаково разыгрывают игра (game.gd), робот (tools/level_bot.gd через
## Specials.resolve) и страж Главы 3 (scripts/guardian.gd, «Магмовый голем»). Рисунок — scripts/obstacles3_draw.gd.
##
## EMBER (уголёк) — раскалённый камень. Любой удар (очистка ряда, взрыв, подкоп) его тушит: клетка исчезает
##   (+EMBER_SCORE очков, урон стражу как светлячок, цель «потуши угли»). Раз в ember_every фигур (по умолчанию
##   EMBER_EVERY, 0 — не разгораются) огонь перекидывается: один случайный соседний (по стороне) ПРОСТОЙ КАМЕНЬ
##   рядом с угольком становится угольком. Кристаллы, фигуры, бомбы и другие препятствия не горят.
##   Если в этот ход потушен уголёк или очищена клетка рядом с ним — угли «остыли»: отсчёт заново, огонь не идёт.
## GEYSER (гейзер) — жерло в камне. Любой удар его засыпает: клетка исчезает (+GEY_SCORE очков).
##   Раз в gey_every фигур (по умолчанию GEY_EVERY) каждый гейзер извергается: стопка клеток над ним в его колонке
##   (до первой пустой клетки) поднимается на клетку, а прямо над жерлом встаёт камень. Извержения нет (гейзер ждёт
##   следующего раза), если подниматься некуда (стопка дошла до TOP верхних рядов), если ряд от этого закрылся бы
##   сам, если в стопке кротёнок или тайник, или если после подъёма что-то новое повисло бы в воздухе («липкая» гравитация).
##   Так извержение никогда не стирает клетку (кристаллы только едут вверх) и не требует новой проверки линий.
## Случайность — по зерну уровня и номеру фигуры (как лоза и светлячки): повтор партии и «Совиное время» дают тот же
## исход. Состояние хода — словарь game.gd ob3 (простые значения: его снимает «Совиное время»).

const Gravity := preload("res://scripts/gravity.gd")

const EMPTY := -1
const STONE := 7
const CRYSTAL := 8
const PET := 10
const CHEST := 11
const EMBER := 20
const GEYSER := 21
const ALL := [EMBER, GEYSER]
## Отдельные клетки для «липкой» гравитации — то же, что Specials.LOOSE (тест следит, чтобы списки совпадали)
const LOOSE := [7, 8, 9, 10, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]  # 0.26: и луны, метеорит
const GOAL_EMBERS := "embers"
const EMBER_EVERY := 4    # угли разгораются раз в 4 фигуры
const GEY_EVERY := 4      # гейзеры извергаются раз в 4 фигуры
const TOP := 4            # стопка гейзера не поднимается в 4 верхних ряда (там появляются фигуры)
const EMBER_SCORE := 200
const GEY_SCORE := 150
const MAX_EMBER := 10     # в строке уровня — не больше 10 углей
const MAX_GEYSER := 3
const FIELDS := ["ember", "ember_every", "geyser", "gey_every"]


static func count(board, v: int) -> int:
	var n := 0
	for c in board:
		if c == v:
			n += 1
	return n


## Новое состояние хода для строки уровня p.
static func new_state(p: Dictionary) -> Dictionary:
	return {"ember_every": maxi(0, int(p.get("ember_every", EMBER_EVERY))), "ember_timer": 0, "ember_cool": false,
		"gey_every": maxi(0, int(p.get("gey_every", GEY_EVERY))), "gey_timer": 0, "ember_out": 0, "ember_start": 0}


# ---------- Удар ----------

## Клетка i рядом (по стороне) с угольком?
static func near_ember(board, i: int, cols: int, rows: int) -> bool:
	var x: int = i % cols
	var y: int = i / cols
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx >= 0 and nx < cols and ny >= 0 and ny < rows and board[ny * cols + nx] == EMBER:
			return true
	return false


# ---------- Раскладка ----------

static func seed_of(p: Dictionary) -> int:
	return int(p.get("seed", 0)) * 13 + 250025


static func wanted(p: Dictionary) -> bool:
	for k in FIELDS:
		if p.has(k):
			return true
	return str(p.get("goal", "")) == GOAL_EMBERS


## Расставить угли и гейзеры по строке уровня p (после Obstacles.place — своим генератором, прежние раскладки
## не меняются). ember: N — угли на простом камне, по возможности в разных рядах; geyser: N (≤ 3) — гейзеры
## в простом камне как можно ниже, в разных колонках. Возвращает {"ember", "geyser"} — сколько поставлено.
static func place(board: Array, p: Dictionary, cols: int, rows: int) -> Dictionary:
	var res := {"ember": 0, "geyser": 0}
	if not wanted(p):
		return res
	var sr := RandomNumberGenerator.new()
	sr.seed = seed_of(p)
	var stones: Array = []
	for i in board.size():
		if board[i] == STONE:
			stones.append(i)
	_shuffle(stones, sr)
	# гейзеры — снизу вверх, в разных колонках
	var ng: int = clampi(int(p.get("geyser", 0)), 0, MAX_GEYSER)
	if ng > 0:
		var low := stones.duplicate()
		low.sort_custom(func(a, b): return a / cols > b / cols)
		var used_x := {}
		for i in low:
			if res.geyser >= ng:
				break
			if used_x.has(i % cols) or i / cols < TOP + 2:
				continue
			board[i] = GEYSER
			used_x[i % cols] = true
			stones.erase(i)
			res.geyser += 1
	# угли — сначала по разным рядам
	var ne: int = clampi(int(p.get("ember", 0)), 0, MAX_EMBER)
	if ne > 0:
		var used_rows := {}
		for pass_i in 2:
			for i in stones.duplicate():
				if res.ember >= ne:
					break
				if pass_i == 0 and used_rows.has(i / cols):
					continue
				board[i] = EMBER
				used_rows[i / cols] = true
				stones.erase(i)
				res.ember += 1
	return res


static func _shuffle(a: Array, lr: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := lr.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


# ---------- Ход: угли разгораются, гейзеры извергаются ----------

## Ход после фигуры (зовёт Obstacles.turn). st — словарь состояния (new_state), меняется на месте.
## Возвращает {"spread": индекс нового уголька или -1, "erupt": [индексы гейзеров, что извергнулись],
## "lifted": [[колонка, верхний ряд стопки до подъёма, ряд гейзера], ...] — для анимации}.
static func turn(board, ids, st: Dictionary, cols: int, rows: int, r: RandomNumberGenerator) -> Dictionary:
	var res := {"spread": -1, "erupt": [], "lifted": []}
	var ee := int(st.get("ember_every", 0))
	if ee > 0 and count(board, EMBER) > 0:
		if st.get("ember_cool", false):
			st.ember_timer = 0
		else:
			st.ember_timer = int(st.get("ember_timer", 0)) + 1
			if st.ember_timer >= ee:
				st.ember_timer = 0
				var cand := ember_targets(board, cols, rows)
				if not cand.is_empty():
					var i: int = cand[r.randi_range(0, cand.size() - 1)]
					board[i] = EMBER
					ids[i] = 0
					res.spread = i
	st.ember_cool = false
	var ge := int(st.get("gey_every", 0))
	if ge > 0 and count(board, GEYSER) > 0:
		st.gey_timer = int(st.get("gey_timer", 0)) + 1
		if st.gey_timer >= ge:
			st.gey_timer = 0
			# сверху вниз: подъём над нижним гейзером не сдвигает те, что выше уже извергнулись
			for i in board.size():
				if board[i] != GEYSER:
					continue
				var x: int = i % cols
				var y: int = i / cols
				var top := stack_top(board, x, y - 1, cols)
				if lift(board, ids, x, y - 1, cols, rows):
					res.erupt.append(i)
					res.lifted.append([x, top, y])
	return res


## Куда может перекинуться огонь: простой камень рядом (по стороне) с угольком.
static func ember_targets(board, cols: int, rows: int) -> Array:
	var out: Array = []
	for i in board.size():
		if board[i] != EMBER:
			continue
		var x: int = i % cols
		var y: int = i / cols
		for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or nx >= cols or ny < 0 or ny >= rows:
				continue
			var j := ny * cols + nx
			if board[j] == STONE and not out.has(j):
				out.append(j)
	return out


## Верхний ряд непрерывной стопки клеток над рядом y_base (включая его) в колонке x (y_base + 1, если y_base пуст).
static func stack_top(board, x: int, y_base: int, cols: int) -> int:
	var y := y_base
	while y >= 0 and board[y * cols + x] != EMPTY:
		y -= 1
	return y + 1


## Можно ли поднять колонку x: клетка y_base и стопка над ней уходят на клетку вверх, в y_base встаёт камень.
## Нельзя: некуда (стопка доходит до TOP верхних рядов), ряд закрылся бы сам, в стопке кротёнок/тайник,
## после подъёма что-то повисло бы в воздухе.
static func can_lift(board, ids, x: int, y_base: int, cols: int, rows: int) -> bool:
	return not _lifted(board, ids, x, y_base, cols, rows).is_empty()


## Поднять колонку x (см. can_lift). true — поднята (board и ids изменены на месте).
static func lift(board, ids, x: int, y_base: int, cols: int, rows: int) -> bool:
	var r := _lifted(board, ids, x, y_base, cols, rows)
	if r.is_empty():
		return false
	var b: Array = r[0]
	var d: Array = r[1]
	for i in board.size():
		board[i] = b[i]
		ids[i] = d[i]
	return true


## [поле, номера] после подъёма или [] — подъём невозможен.
static func _lifted(board, ids, x: int, y_base: int, cols: int, rows: int) -> Array:
	if y_base < 0 or y_base >= rows or x < 0 or x >= cols:
		return []
	var ye := y_base
	while ye >= 0 and board[ye * cols + x] != EMPTY:
		var v: int = board[ye * cols + x]
		if v == PET or v == CHEST:
			return []
		ye -= 1
	if ye < TOP:
		return []
	var b: Array = Array(board).duplicate()
	var d: Array = Array(ids).duplicate()
	for y in range(ye, y_base):
		b[y * cols + x] = b[(y + 1) * cols + x]
		d[y * cols + x] = d[(y + 1) * cols + x]
	b[y_base * cols + x] = STONE
	d[y_base * cols + x] = 0
	var holes := 0
	for xx in cols:
		if b[ye * cols + xx] == EMPTY:
			holes += 1
	if holes == 0:
		return []
	# ничего нового не повисло: клеток, что упали бы, не больше, чем до подъёма (островки и висячие блоки
	# уровня висят и до первой очистки — их не считаем)
	if _floating(b, d, cols, rows) > _floating(board, ids, cols, rows):
		return []
	return [b, d]


## Сколько клеток упало бы при полном осыпании поля.
static func _floating(board, ids, cols: int, rows: int) -> int:
	var fall := Gravity.settle(PackedInt32Array(board), PackedInt32Array(ids), cols, rows, EMPTY, LOOSE, -1)
	var n := 0
	for f in fall:
		if f > 0:
			n += 1
	return n
