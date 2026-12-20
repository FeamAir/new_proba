extends RefCounted
## 0.22: препятствия Главы 2 — цепи, лёд, лоза, светлячки (docs/obstacles_0_22.md).
## Общий код для игры (game.gd), робота-тестера (tools/level_bot.gd через Specials.resolve) и режима
## «Бесконечные глубины» (scripts/endless.gd); рисование — scripts/obstacles_draw.gd.
##
## Препятствия — особые значения клеток поля (как камень, кристалл, бомба). Все они — отдельные клетки
## (падают поодиночке, Specials.LOOSE) и заняты для фигур (ряд с ними может быть полным).
##
## «Удар» по клетке — очистка её ряда или взрыв (бомба, «бомба в руку», «Подкоп» щенка). После удара:
##   CHAIN (камень в цепях)      — простая очистка: цепь рвётся, остаётся простой камень; звено каскада (×2 и выше),
##                                 взрыв или подкоп: исчезает сразу;
##   CHAIN_GEM (кристалл в цепях) — так же: простая очистка — остаётся простой кристалл; каскад/взрыв — освобождается;
##   ICE / ICE_GEM (лёд)        — любой удар раскалывает лёд (ICE_CRACK / ICE_GEM_CRACK), клетка остаётся;
##   ICE_CRACK / ICE_GEM_CRACK  — второй удар: исчезает (кристалл освобождается);
##   VINE (лоза)                 — исчезает от любого удара;
##   FIREFLY (светлячок)         — исчезает от любого удара — пойман (цель "fireflies").
## Звено каскада: очистка не первая после фигуры (game.gd chain уже ≥ 1 до этой очистки).
##
## Ход (после каждой фигуры и всех её каскадов, turn()):
##   лоза растёт раз в vine_every фигур (поле строки уровня, по умолчанию VINE_EVERY) в соседнюю пустую клетку
##   (вверх, или вбок на опору), но не выше ряда VINE_TOP и не так, чтобы ряд закрылся сам. Если в этот ход
##   очищена клетка лозы или клетка рядом с ней (по стороне), счётчик сбрасывается — роста нет;
##   светлячки раз в ff_every фигур (по умолчанию FF_EVERY, 0 — не летают) перелетают на соседнюю клетку
##   простого камня (меняются с ней местами).
## Случайность хода — по зерну уровня и номеру фигуры: повтор партии даёт тот же рост и полёт.
## 0.25: угли (EMBER) и гейзеры (GEYSER) Главы 3 — правила в scripts/obstacles3.gd; удар, ход и раскладка — отсюда.
## 0.26: лунный камень (MOON тёмная / MOON_FULL полная) и метеорит (METEOR) Главы 4 — правила в scripts/obstacles4.gd.

const EMPTY := -1
const STONE := 7
const CRYSTAL := 8
const BOMB := 9
const PET := 10
const CHEST := 11
const CHAIN := 12
const CHAIN_GEM := 13
const ICE := 14
const ICE_CRACK := 15
const ICE_GEM := 16
const ICE_GEM_CRACK := 17
const VINE := 18
const FIREFLY := 19
const EMBER := 20         # 0.25: уголёк (scripts/obstacles3.gd)
const GEYSER := 21        # 0.25: гейзер
const MOON := 22          # 0.26: тёмная луна (scripts/obstacles4.gd)
const MOON_FULL := 23     # 0.26: полная луна
const METEOR := 24        # 0.26: метеорит
const ALL := [CHAIN, CHAIN_GEM, ICE, ICE_CRACK, ICE_GEM, ICE_GEM_CRACK, VINE, FIREFLY, EMBER, GEYSER, MOON, MOON_FULL, METEOR]
const Ob3 := preload("res://scripts/obstacles3.gd")
const Ob4 := preload("res://scripts/obstacles4.gd")
## Кристаллы в зачёт цели «освободи кристаллы» (простые и под цепью / во льду)
const GEMS := [CRYSTAL, CHAIN_GEM, ICE_GEM, ICE_GEM_CRACK]
const GOAL_FF := "fireflies"
const VINE_EVERY := 3     # лоза растёт раз в 3 фигуры
const FF_EVERY := 4       # светлячки перелетают раз в 4 фигуры
const VINE_TOP := 4       # лоза не растёт выше 4-го ряда сверху (там появляются фигуры)
const FF_SCORE := 250     # очков за светлячка
## Поля строки уровня (для раскладки и документации)
const FIELDS := ["chain", "chain_s", "ice", "ice_gem", "vine", "vine_every", "ff", "ff_every", "ff_need", "put",
	"ember", "ember_every", "geyser", "gey_every", "moon", "moon_every", "meteor", "met_every"]


static func is_gem(v: int) -> bool:
	return GEMS.has(v)


## Есть ли в строке уровня препятствия.
static func wanted(p: Dictionary) -> bool:
	for k in FIELDS:
		if p.has(k):
			return true
	var gl := str(p.get("goal", ""))
	return gl == GOAL_FF or gl == Ob3.GOAL_EMBERS or gl == Ob4.GOAL_MOONS


## Что станет с клеткой v после удара: новое значение (клетка остаётся) или EMPTY (исчезает).
## cascade — звено каскада ×2 и выше; blast — взрыв или подкоп.
static func after_hit(v: int, cascade: bool, blast: bool) -> int:
	match v:
		CHAIN:
			return EMPTY if cascade or blast else STONE
		CHAIN_GEM:
			return EMPTY if cascade or blast else CRYSTAL
		ICE:
			return ICE_CRACK
		ICE_GEM:
			return ICE_GEM_CRACK
		MOON, MOON_FULL, METEOR:  # 0.26: тёмную луну берёт только взрыв
			return Ob4.after_hit(v, blast)
	return EMPTY


## Клетки в квадратах 3×3 вокруг центров bombs (Vector2i) — там цепи рвутся сразу и в очищаемом ряду.
static func zone(bombs: Array, cols: int, rows: int) -> Dictionary:
	var out := {}
	for c in bombs:
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var x: int = c.x + dx
				var y: int = c.y + dy
				if x >= 0 and x < cols and y >= 0 and y < rows:
					out[y * cols + x] = true
	return out


## Удар по очищаемым рядам rows_list и клеткам взрыва blast_cells (до Specials.clear).
## bombs — центры взрывов этой очистки, cascade — это звено каскада.
## Возвращает {"keep": {индекс: новое значение} — клетки, что останутся после очистки (Obstacles.restore),
## "gems": освобождено кристаллов под цепью / во льду (простые кристаллы считает Specials.tally),
## "ff": поймано светлячков, "vine_cut": задета лоза (удар по ней или рядом), "cracked": расколото льда,
## "broken": порвано цепей; 0.25: "ember": потушено углей, "ember_cool": задет уголёк (удар по нему или рядом —
## огонь в этот ход не пойдёт), "geyser": засыпано гейзеров; 0.26: "moon": разбито лун, "moon_held": тёмных лун
## выдержало удар, "meteor": разбито метеоритов}.
static func process(board, rows_list: Array, blast_cells: Array, bombs: Array, cascade: bool, cols: int, rows: int) -> Dictionary:
	var res := {"keep": {}, "gems": 0, "ff": 0, "vine_cut": false, "cracked": 0, "broken": 0, "ember": 0, "ember_cool": false, "geyser": 0,
		"moon": 0, "moon_held": 0, "meteor": 0}
	var hit: Array = []
	for y in rows_list:
		for x in cols:
			hit.append(y * cols + x)
	var blasted := {}
	for i in blast_cells:
		hit.append(i)
		blasted[i] = true
	var z := zone(bombs, cols, rows) if not bombs.is_empty() else {}
	for i in hit:
		var v: int = board[i]
		if v == VINE or (not res.vine_cut and _near_vine(board, i, cols, rows)):
			res.vine_cut = true
		if v == EMBER or (not res.ember_cool and Ob3.near_ember(board, i, cols, rows)):
			res.ember_cool = true
		if not ALL.has(v):
			continue
		var nv := after_hit(v, cascade, blasted.has(i) or z.has(i))
		if nv != EMPTY:
			res.keep[i] = nv
			if v == ICE or v == ICE_GEM:
				res.cracked += 1
			elif v == CHAIN or v == CHAIN_GEM:
				res.broken += 1
			elif v == MOON:
				res.moon_held += 1
			continue
		if v == CHAIN_GEM or v == ICE_GEM_CRACK:
			res.gems += 1
		elif v == FIREFLY:
			res.ff += 1
		elif v == EMBER:
			res.ember += 1
		elif v == GEYSER:
			res.geyser += 1
		elif v == MOON or v == MOON_FULL:
			res.moon += 1
		elif v == METEOR:
			res.meteor += 1
		if v == CHAIN or v == CHAIN_GEM:
			res.broken += 1
	# 0.26: ряд из одних уцелевших клеток (тёмные луны) очищался бы бесконечно — тёмные луны в нём разбиваются
	var stuck := Ob4.unstick(board, res.keep, rows_list, cols)
	res.moon += stuck.size()
	res.moon_held -= stuck.size()
	return res


static func _near_vine(board, i: int, cols: int, rows: int) -> bool:
	var x: int = i % cols
	var y: int = i / cols
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx >= 0 and nx < cols and ny >= 0 and ny < rows and board[ny * cols + nx] == VINE:
			return true
	return false


## После очистки (Specials.clear): вернуть уцелевшие клетки с новым значением.
static func restore(board, keep: Dictionary) -> void:
	for i in keep:
		board[i] = keep[i]


## Удар «как взрыв» по отдельным клеткам (подкоп щенка, «бомба в руку»): то же, что process с blast.
static func hit_cells(board, cells: Array, cols: int, rows: int) -> Dictionary:
	return process(board, [], cells, [], false, cols, rows)


static func count(board, v: int) -> int:
	var n := 0
	for c in board:
		if c == v:
			n += 1
	return n


## Кристаллов на поле (простые и под цепью / во льду).
static func gems(board) -> int:
	var n := 0
	for c in board:
		if GEMS.has(c):
			n += 1
	return n


# ---------- Раскладка уровня ----------

## Зерно отдельного потока случайных чисел препятствий (не трогает прежнюю раскладку и Specials.place).
static func seed_of(p: Dictionary) -> int:
	return int(p.seed) * 11 + 220022


## Расставить препятствия по строке уровня p (после levels.gd add_hang и Specials.place).
## Поля строки (все необязательные):
##   chain — кристаллов в цепях, chain_s — камней в цепях, ice — камней во льду, ice_gem — кристаллов во льду,
##   vine — ростков лозы (на верхнем ряду камня), vine_every — раз в сколько фигур растёт (по умолчанию 3),
##   ff — светлячков (в камне, по разным рядам), ff_every — раз в сколько фигур перелетают (4; 0 — сидят),
##   ff_need — сколько поймать (цель "fireflies"; по умолчанию все),
##   put — точная расстановка: [[вид, колонка x (0..7), ряд снизу h (1 — нижний)], ...], вид:
##         "chain", "ice" (на камне — камень, на кристалле — кристалл), "vine", "ff", "stone", "gem".
## Возвращает {"chain", "ice", "vine", "ff"} — сколько поставлено.
static func place(board: Array, p: Dictionary, cols: int, rows: int) -> Dictionary:
	var res := {"chain": 0, "ice": 0, "vine": 0, "ff": 0, "ember": 0, "geyser": 0, "moon": 0, "meteor": 0}
	if not wanted(p):
		return res
	var sr := RandomNumberGenerator.new()
	sr.seed = seed_of(p)
	var stone_rows: int = clampi(int(p.get("rows", 3)), 1, 7)
	var y0 := rows - stone_rows
	var stones: Array = []
	var crystals: Array = []
	for i in range(y0 * cols, rows * cols):
		if board[i] == STONE:
			stones.append(i)
		elif board[i] == CRYSTAL:
			crystals.append(i)
	_shuffle(stones, sr)
	_shuffle(crystals, sr)
	# светлячки — сначала по разным рядам, снизу вверх по случайному порядку
	var nf: int = clampi(int(p.get("ff", 0)), 0, 8)
	if nf > 0:
		var used_rows := {}
		for pass_i in 2:
			for i in stones.duplicate():
				if res.ff >= nf:
					break
				if pass_i == 0 and used_rows.has(i / cols):
					continue
				board[i] = FIREFLY
				used_rows[i / cols] = true
				stones.erase(i)
				res.ff += 1
	# лоза — ростки на камне верхнего ряда (над ним пусто)
	var nv: int = clampi(int(p.get("vine", 0)), 0, 3)
	for i in stones.duplicate():
		if res.vine >= nv:
			break
		if i >= cols and board[i - cols] == EMPTY:
			board[i] = VINE
			stones.erase(i)
			res.vine += 1
	for n in mini(clampi(int(p.get("chain", 0)), 0, 8), crystals.size()):
		board[crystals.pop_back()] = CHAIN_GEM
		res.chain += 1
	for n in mini(clampi(int(p.get("ice_gem", 0)), 0, 8), crystals.size()):
		board[crystals.pop_back()] = ICE_GEM
		res.ice += 1
	for n in mini(clampi(int(p.get("chain_s", 0)), 0, 16), stones.size()):
		board[stones.pop_back()] = CHAIN
		res.chain += 1
	for n in mini(clampi(int(p.get("ice", 0)), 0, 16), stones.size()):
		board[stones.pop_back()] = ICE
		res.ice += 1
	# 0.25: угли и гейзеры — своим генератором (scripts/obstacles3.gd) после прежней раскладки; на уровнях без
	# них ничего не делает (раскладки Глав 1–2 прежние). Точные клетки put — как и раньше, в самом конце.
	var r3 := Ob3.place(board, p, cols, rows)
	res.ember = r3.ember
	res.geyser = r3.geyser
	# 0.26: луны и метеориты Главы 4 — своим генератором после углей и гейзеров (scripts/obstacles4.gd)
	var r4 := Ob4.place(board, p, cols, rows)
	res.moon = r4.moon
	res.meteor = r4.meteor
	for e in p.get("put", []):
		if not (e is Array) or e.size() < 3:
			continue
		var x: int = int(e[1])
		var y: int = rows - int(e[2])
		if x < 0 or x >= cols or y < 0 or y >= rows:
			continue
		var i := y * cols + x
		var v: int = board[i]
		match str(e[0]):
			"chain":
				board[i] = CHAIN_GEM if is_gem(v) else CHAIN
				res.chain += 1
			"ice":
				board[i] = ICE_GEM if is_gem(v) else ICE
				res.ice += 1
			"vine":
				board[i] = VINE
				res.vine += 1
			"ff":
				board[i] = FIREFLY
				res.ff += 1
			"stone":
				board[i] = STONE
			"gem":
				board[i] = CRYSTAL
			"ember":
				board[i] = EMBER
				res.ember += 1
			"geyser":
				board[i] = GEYSER
				res.geyser += 1
			"moon":  # 0.26: тёмная луна; "moon_full" — полная
				board[i] = MOON
				res.moon += 1
			"moon_full":
				board[i] = MOON_FULL
				res.moon += 1
			"meteor":
				board[i] = METEOR
				res.meteor += 1
	return res


static func _shuffle(a: Array, lr: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := lr.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


# ---------- Ход: лоза и светлячки ----------

## Ход препятствий после фигуры номер turn_no. st — {"vine_every", "vine_timer", "vine_cut", "ff_every", "ff_timer"}
## (меняется на месте: таймеры; 0.25: и поля Ob3.new_state — угли и гейзеры). Поле меняется на месте.
## Возвращает {"grew": индекс новой клетки лозы или -1, "flew": [[откуда, куда], ...] — перелёты светлячков;
## 0.25: "spread", "erupt", "lifted" — см. Ob3.turn; 0.26: "phase", "dust" — см. Ob4.turn (поля st — и Ob4.new_state)}.
static func turn(board, ids, st: Dictionary, cols: int, rows: int, seed_v: int, turn_no: int) -> Dictionary:
	var res := {"grew": -1, "flew": []}
	var r := RandomNumberGenerator.new()
	r.seed = seed_v * 131 + turn_no * 7919 + 22
	var ve := int(st.get("vine_every", 0))
	if ve > 0 and count(board, VINE) > 0:
		if st.get("vine_cut", false):
			st.vine_timer = 0
		else:
			st.vine_timer = int(st.get("vine_timer", 0)) + 1
			if st.vine_timer >= ve:
				st.vine_timer = 0
				var cand := vine_targets(board, cols, rows)
				if not cand.is_empty():
					var i: int = cand[r.randi_range(0, cand.size() - 1)]
					board[i] = VINE
					ids[i] = 0
					res.grew = i
	st.vine_cut = false
	var fe := int(st.get("ff_every", 0))
	if fe > 0 and count(board, FIREFLY) > 0:
		st.ff_timer = int(st.get("ff_timer", 0)) + 1
		if st.ff_timer >= fe:
			st.ff_timer = 0
			var moved := {}
			for i in board.size():
				if board[i] != FIREFLY or moved.has(i):
					continue
				var opts := ff_targets(board, i, cols, rows)
				if opts.is_empty():
					continue
				var j: int = opts[r.randi_range(0, opts.size() - 1)]
				board[j] = FIREFLY
				board[i] = STONE
				moved[j] = true
				res.flew.append([i, j])
	# 0.25: угли разгораются, гейзеры извергаются (scripts/obstacles3.gd; поля st — Ob3.new_state)
	var r3 := Ob3.turn(board, ids, st, cols, rows, r)
	res.merge(r3)
	# 0.26: луны меняют фазу, метеориты притягивают камень (scripts/obstacles4.gd; поля st — Ob4.new_state)
	var r4 := Ob4.turn(board, ids, st, cols, rows)
	res.merge(r4)
	return res


## Куда может вырасти лоза: пустые клетки рядом с лозой — над ней или сбоку (на опоре), не выше VINE_TOP,
## и не последняя пустая клетка своего ряда (лоза сама ряд не закрывает).
static func vine_targets(board, cols: int, rows: int) -> Array:
	var out: Array = []
	for i in board.size():
		if board[i] != VINE:
			continue
		var x: int = i % cols
		var y: int = i / cols
		for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or nx >= cols or ny < VINE_TOP or ny >= rows:
				continue
			var j := ny * cols + nx
			if board[j] != EMPTY or out.has(j):
				continue
			if d.y == 0 and ny + 1 < rows and board[j + cols] == EMPTY:
				continue  # сбоку — только на опору
			var holes := 0
			for xx in cols:
				if board[ny * cols + xx] == EMPTY:
					holes += 1
			if holes <= 1:
				continue
			out.append(j)
	return out


## Куда может перелететь светлячок с клетки i: соседние клетки простого камня.
static func ff_targets(board, i: int, cols: int, rows: int) -> Array:
	var out: Array = []
	var x: int = i % cols
	var y: int = i / cols
	for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx < 0 or nx >= cols or ny < 0 or ny >= rows:
			continue
		if board[ny * cols + nx] == STONE:
			out.append(ny * cols + nx)
	return out
