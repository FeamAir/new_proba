extends RefCounted
## 0.26: препятствия Главы 4 «Звёздный свод» — ЛУННЫЙ КАМЕНЬ и МЕТЕОРИТ (docs/chapter4_0_26.md).
## Подключены к общим правилам scripts/obstacles.gd (удар — Obstacles.process / after_hit, ход — Obstacles.turn,
## раскладка — Obstacles.place), поэтому их одинаково разыгрывают игра (game.gd), робот (tools/level_bot.gd через
## Specials.resolve) и страж Главы 4 (scripts/guardian.gd, «Звёздный скат»). Рисунок — scripts/obstacles4_draw.gd.
##
## MOON / MOON_FULL (лунный камень) — у луны две фазы: тёмная (новолуние, MOON) и полная (MOON_FULL). Раз в moon_every
##   фигур (по умолчанию MOON_EVERY) все луны поля разом меняют фазу. ПОЛНАЯ луна разбивается любым ударом (+MOON_SCORE,
##   урон стражу как кристалл, цель «Разбей все луны»). ТЁМНАЯ луна простую очистку и каскад выдерживает — клетка
##   остаётся (ряд вокруг неё очищается); её берёт только взрыв (бомба, «бомба в руку», «Подкоп»). Защита: если ряд
##   целиком состоит из уцелевших клеток (например, восемь тёмных лун), тёмные луны в нём разбиваются — иначе ряд
##   очищался бы бесконечно. На старте уровня фазы чередуются (первая — полная), поэтому всегда есть что разбить.
## METEOR (метеорит) — тёмный камень со звёздным ядром. Любой удар разбивает его (+METEOR_SCORE). Раз в met_every фигур
##   (по умолчанию MET_EVERY) каждый метеорит притягивает звёздную пыль: на верх стопки его колонки падает камень.
##   Камня нет (метеорит ждёт следующего раза), если стопка колонки дошла бы до TOP верхних рядов или ряд от камня
##   закрылся бы сам. Камень ложится только в пустую клетку на опору — ничего не стирается, кристаллы не трогаются.
## Случайности нет: фазы и звездопад идут по отсчёту фигур, «Совиное время» возвращает и их (словарь game.gd ob4).

const Gravity := preload("res://scripts/gravity.gd")

const EMPTY := -1
const STONE := 7
const CRYSTAL := 8
const PET := 10
const CHEST := 11
const MOON := 22          # тёмная луна (новолуние): выдерживает очистку
const MOON_FULL := 23     # полная луна: разбивается любым ударом
const METEOR := 24        # метеорит
const ALL := [MOON, MOON_FULL, METEOR]
const MOONS := [MOON, MOON_FULL]
const GOAL_MOONS := "moons"
const MOON_EVERY := 3     # фаза меняется раз в 3 фигуры
const MET_EVERY := 4      # метеорит притягивает камень раз в 4 фигуры
const TOP := 4            # камень метеорита не ложится в 4 верхних ряда (там появляются фигуры)
const MOON_SCORE := 200
const METEOR_SCORE := 150
const MAX_MOON := 10      # в строке уровня — не больше 10 лун
const MAX_METEOR := 3
const FIELDS := ["moon", "moon_every", "meteor", "met_every"]


static func count(board, v: int) -> int:
	var n := 0
	for c in board:
		if c == v:
			n += 1
	return n


## Лун на поле (тёмных и полных).
static func moons(board) -> int:
	var n := 0
	for c in board:
		if c == MOON or c == MOON_FULL:
			n += 1
	return n


static func is_moon(v: int) -> bool:
	return v == MOON or v == MOON_FULL


## Новое состояние хода для строки уровня p.
static func new_state(p: Dictionary) -> Dictionary:
	return {"moon_every": maxi(0, int(p.get("moon_every", MOON_EVERY))), "moon_timer": 0,
		"met_every": maxi(0, int(p.get("met_every", MET_EVERY))), "met_timer": 0, "moon_out": 0}


# ---------- Удар ----------

## Что станет с клеткой Главы 4 после удара (EMPTY — исчезает). blast — взрыв или подкоп.
static func after_hit(v: int, blast: bool) -> int:
	if v == MOON and not blast:
		return MOON
	return EMPTY


## Защита от бесконечной очистки: ряды rows_list, где после удара не исчезнет ни одна клетка, — тёмные луны в них
## разбиваются. keep — {индекс: новое значение} из Obstacles.process (меняется на месте). Возвращает индексы
## разбитых так тёмных лун.
static func unstick(board, keep: Dictionary, rows_list: Array, cols: int) -> Array:
	var out: Array = []
	for y in rows_list:
		var all_kept := true
		var has_moon := false
		for x in cols:
			var i: int = y * cols + x
			if not keep.has(i) and board[i] != PET:
				all_kept = false
				break
			if keep.has(i) and keep[i] == MOON:
				has_moon = true
		if not all_kept or not has_moon:
			continue
		for x in cols:
			var i: int = y * cols + x
			if keep.has(i) and keep[i] == MOON:
				keep.erase(i)
				out.append(i)
	return out


# ---------- Раскладка ----------

static func seed_of(p: Dictionary) -> int:
	return int(p.get("seed", 0)) * 17 + 260026


static func wanted(p: Dictionary) -> bool:
	for k in FIELDS:
		if p.has(k):
			return true
	return str(p.get("goal", "")) == GOAL_MOONS


## Расставить луны и метеориты по строке уровня p (после Obstacles.place и Ob3.place — своим генератором, прежние
## раскладки не меняются). moon: N — луны на простом камне, по возможности в разных рядах, фазы чередуются (первая —
## полная); meteor: N (≤ 3) — метеориты в простом камне в разных колонках, не выше середины поля.
## Возвращает {"moon", "meteor"} — сколько поставлено.
static func place(board: Array, p: Dictionary, cols: int, rows: int) -> Dictionary:
	var res := {"moon": 0, "meteor": 0}
	if not wanted(p):
		return res
	var sr := RandomNumberGenerator.new()
	sr.seed = seed_of(p)
	var stones: Array = []
	for i in board.size():
		if board[i] == STONE:
			stones.append(i)
	_shuffle(stones, sr)
	var nm: int = clampi(int(p.get("meteor", 0)), 0, MAX_METEOR)
	if nm > 0:
		var used_x := {}
		for i in stones.duplicate():
			if res.meteor >= nm:
				break
			if used_x.has(i % cols) or i / cols < TOP + 3:
				continue
			board[i] = METEOR
			used_x[i % cols] = true
			stones.erase(i)
			res.meteor += 1
	var nn: int = clampi(int(p.get("moon", 0)), 0, MAX_MOON)
	if nn > 0:
		var used_rows := {}
		for pass_i in 2:
			for i in stones.duplicate():
				if res.moon >= nn:
					break
				if pass_i == 0 and used_rows.has(i / cols):
					continue
				board[i] = MOON_FULL if res.moon % 2 == 0 else MOON
				used_rows[i / cols] = true
				stones.erase(i)
				res.moon += 1
	return res


static func _shuffle(a: Array, lr: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := lr.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


# ---------- Ход: фазы луны, звездопад метеоритов ----------

## Ход после фигуры (зовёт Obstacles.turn). st — словарь состояния (new_state), меняется на месте.
## Возвращает {"phase": [индексы лун, что сменили фазу], "dust": [[метеорит, клетка камня], ...]}.
static func turn(board, ids, st: Dictionary, cols: int, rows: int) -> Dictionary:
	var res := {"phase": [], "dust": []}
	var me := int(st.get("moon_every", 0))
	if me > 0 and moons(board) > 0:
		st.moon_timer = int(st.get("moon_timer", 0)) + 1
		if st.moon_timer >= me:
			st.moon_timer = 0
			for i in board.size():
				if board[i] == MOON:
					board[i] = MOON_FULL
					res.phase.append(i)
				elif board[i] == MOON_FULL:
					board[i] = MOON
					res.phase.append(i)
	var te := int(st.get("met_every", 0))
	if te > 0 and count(board, METEOR) > 0:
		st.met_timer = int(st.get("met_timer", 0)) + 1
		if st.met_timer >= te:
			st.met_timer = 0
			for i in board.size():
				if board[i] != METEOR:
					continue
				var j := dust_cell(board, i % cols, cols, rows)
				if j >= 0:
					board[j] = STONE
					ids[j] = 0
					res.dust.append([i, j])
	return res


## Куда в колонке x упадёт камень метеорита: пустая клетка над верхней занятой (на опору), или -1 —
## колонка дошла до TOP верхних рядов, ряд от камня закрылся бы сам или наверху стопки кротёнок.
static func dust_cell(board, x: int, cols: int, rows: int) -> int:
	var y := rows - 1
	for yy in rows:
		if board[yy * cols + x] != EMPTY:
			y = yy - 1
			break
	if y < TOP:
		return -1
	if y + 1 < rows and board[(y + 1) * cols + x] == PET:
		return -1  # кротёнку на голову камень не падает
	for xx in cols:
		if xx != x and board[y * cols + xx] == EMPTY:
			return y * cols + x
	return -1


## Клетки-цели «Затмения» стража (scripts/guardian.gd): верхние клетки стопок — кусочки фигур и простой камень
## (не кристаллы, не препятствия), стоящие на опоре, не в 2 верхних рядах; n штук. Каждая проверена: если она
## станет луной (отдельной клеткой), ничего не повиснет. r — генератор (порядок выбора).
static func eclipse_targets(board, ids, cols: int, rows: int, r: RandomNumberGenerator, n: int) -> Array:
	var cand: Array = []
	for x in cols:
		for y in rows:
			var v: int = board[y * cols + x]
			if v == EMPTY:
				continue
			if ((v >= 0 and v <= 6) or v == STONE) and y >= 2 and (y == rows - 1 or board[(y + 1) * cols + x] != EMPTY):
				cand.append(y * cols + x)
			break
	for i in range(cand.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = cand[i]
		cand[i] = cand[j]
		cand[j] = t
	var b: Array = Array(board).duplicate()
	var d: Array = []
	if ids != null:
		d = Array(ids).duplicate()
	else:
		d.resize(b.size())
		d.fill(0)
	var base := _floating(b, d, cols, rows)
	var out: Array = []
	for i in cand:
		if out.size() >= n:
			break
		var ov: int = b[i]
		var oid: int = d[i]
		b[i] = MOON
		d[i] = 0
		if _floating(b, d, cols, rows) > base:
			b[i] = ov
			d[i] = oid
			continue
		out.append(i)
	out.sort()
	return out


## Отдельные клетки для «липкой» гравитации — то же, что Specials.LOOSE (тест следит, чтобы списки совпадали).
const LOOSE := [7, 8, 9, 10, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]


## Сколько клеток упало бы при полном осыпании поля.
static func _floating(board, ids, cols: int, rows: int) -> int:
	var fall := Gravity.settle(PackedInt32Array(board), PackedInt32Array(ids), cols, rows, EMPTY, LOOSE, -1)
	var n := 0
	for f in fall:
		if f > 0:
			n += 1
	return n
