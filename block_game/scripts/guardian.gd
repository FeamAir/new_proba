extends RefCounted
## 0.23: «Страж зала» — бой с хранителем на 10-м уровне каждого зала (10, 20, …, 200). Описание — docs/guardian_0_23.md.
## Правила здесь (общие для игры game.gd и робота tools/level_bot.gd); рисунок и анимации — scripts/guardian_draw.gd.
##
## У каждой главы свой страж: Глава 1 — «Каменный краб» (crab), Глава 2 — «Лозняк» (vine). Он сидит над полем, у него
## полоска здоровья (hp). Цель уровня — довести здоровье стража до нуля (обычная цель уровня заменяется; раскладка
## камня, кристаллов и препятствий — та же строка таблицы levels.gd / levels_ch2.gd).
##
## Урон (damage):
##   звено очистки — рядов × номер звена (простая очистка ряда — 1, каскад ×2 — по 2 за ряд, ×3 — по 3 …);
##   каждый взрыв бомбы — BOMB_DMG; освобождённый кристалл и пойманный светлячок — GEM_DMG;
##   приём героя (любой, hero_skill.gd confirm) — SKILL_DMG.
## Удары стража (after_piece): раз в every фигур. За WARN фигуры до удара страж «готовит» удар — над полем
## подсвечена цель (колонки, нижний ряд или клетки), на страже — отсчёт фигур. Игрок может:
##   сбить удар — нанести за время подготовки не меньше need урона (каскад, двойная линия, бомба, приём героя):
##   удар отменяется, отсчёт начинается заново;
##   убрать цель — клетки «Инея», которые очищены до удара, не замерзают; камень и побег не падают в колонку,
##   если от этого закрылся бы ряд.
## Удары по главам:
##   crab: rocks — «Камнепад»: камни на верх трёх соседних колонок (по pow в колонку); wall — «Толчок»: снизу поднимается
##         pow рядов камня с двумя дырами (всё поле вверх; если верхний ряд занят — поражение, как в «Бесконечных глубинах»);
##   vine: sprouts — «Побеги»: ростки лозы на верх трёх соседних колонок (лоза растёт по правилам obstacles.gd);
##         frost — «Иней»: верхние клетки стопки (3 + 2 × (pow − 1)) становятся льдом (кристалл — кристаллом во льду).
##   golem (0.25, Глава 3 «Огненные недра», «Магмовый голем»):
##         embers — «Искры»: угольки на верх трёх соседних колонок (по pow; дальше разгораются по правилам
##         scripts/obstacles3.gd, потушенный уголёк бьёт голема как светлячок);
##         erupt — «Извержение»: три соседние колонки поднимаются снизу на pow клеток (снизу встаёт камень — как
##         извержение гейзера, Ob3.lift: не закрывает ряд сам, не поднимает в верхние ряды, ничего не повисает).
##   ray (0.26, Глава 4 «Звёздный свод», «Звёздный скат»):
##         eclipse — «Затмение»: верхние клетки стопок (кусочки фигур и простой камень, на опоре; 3 + 2 × (pow − 1))
##         становятся тёмными лунами (scripts/obstacles4.gd: выдерживают очистку, пока не настанет полнолуние).
##         Кристаллы и препятствия не трогаются; клетка, от превращения которой что-то повисло бы, не выбирается;
##         starfall — «Звездопад»: на верх трёх соседних колонок падает по pow камней (как «Камнепад»), первый камень
##         средней колонки — метеорит (дальше притягивает камни по правилам obstacles4.gd).
## Состояние боя — словарь game.gd guard (простые значения), «Совиное время» снимает и возвращает его вместе с полем.
## Старые сохранения: пройденные уровни 10, 20, … остаются пройденными (бой — только при новой игре уровня).

const Obstacles := preload("res://scripts/obstacles.gd")
const Ob3 := preload("res://scripts/obstacles3.gd")  # 0.25: угли и подъём колонки
const Ob4 := preload("res://scripts/obstacles4.gd")  # 0.26: луны и метеориты
const I18n := preload("res://scripts/i18n.gd")

const GOAL := "guardian"
const HALL := 10
## Страж каждой главы (по порядку глав). Новая глава — новый страж здесь и рисунок в guardian_draw.gd.
const BY_CHAPTER := ["crab", "vine", "golem", "ray"]
const ATTACKS := {"crab": ["rocks", "wall"], "vine": ["sprouts", "frost"], "golem": ["embers", "erupt"], "ray": ["eclipse", "starfall"]}
## Удары, цель которых — отдельные клетки (а не колонки): «Иней», «Затмение» (0.26)
const CELL_KINDS := ["frost", "eclipse"]
const WARN := 2            # за сколько фигур до удара видна цель
const BOMB_DMG := 2
const GEM_DMG := 1
const SKILL_DMG := 2
const FROST_N := 3         # клеток «Инея» при силе 1 (+2 за каждую ступень силы)
const DROP_N := 3          # колонок «Камнепада» / «Побегов»
const POP := 32           # размер надписей подготовки удара над полем
const POP_BIG := 40       # «Удар сбит!», «Страж побеждён!» (плашка над полем, guardian_draw.gd)
const ASSIST_PART := 0.15  # «Помощь кристалла»: минус 15% здоровья за каждый «ряд» помощи
## Настройка по уровням: [здоровье, удар раз в N фигур, сбить — урона, par (норма фигур для звёзд), сила удара].
## Сила удара pow: «Камнепад»/«Побеги» — столько камней/ростков в каждую колонку, «Толчок» — столько рядов снизу,
## «Иней» — FROST_N + 2 × (pow − 1) клеток.
## Подобрано роботом tools/level_bot.gd («средний человек»: --tuck=1 --err=0.05 --pace=3, 200 партий на бой):
## побед 72–88% в Главе 1 (уровень 10 — первый страж, легче), 64–76% в Главе 2; par — фигур, которых хватило в 40% побед.
const TUNE := {
	10: [19, 4, 3, 16, 2], 20: [20, 3, 3, 15, 2], 30: [22, 3, 3, 13, 2], 40: [22, 4, 3, 16, 2], 50: [23, 4, 3, 17, 2],
	60: [24, 4, 3, 18, 1], 70: [25, 5, 3, 15, 2], 80: [26, 5, 3, 21, 2], 90: [27, 4, 3, 22, 1], 100: [28, 4, 3, 20, 1],
	110: [26, 3, 3, 22, 2], 120: [31, 3, 3, 25, 2], 130: [30, 3, 3, 25, 2], 140: [28, 3, 3, 18, 2], 150: [25, 5, 3, 27, 1],
	160: [26, 5, 3, 23, 2], 170: [27, 4, 3, 25, 1], 180: [28, 5, 3, 19, 2], 190: [29, 4, 3, 28, 1], 200: [30, 5, 3, 32, 1],
	# 0.25: Глава 3 — «Магмовый голем» (подбор — docs/chapter3_0_25.md)
	210: [32, 3, 3, 15, 2], 220: [36, 3, 3, 16, 2], 230: [29, 3, 3, 17, 2], 240: [30, 3, 3, 17, 2], 250: [34, 3, 3, 16, 2],
	260: [37, 3, 3, 21, 2], 270: [31, 3, 3, 13, 2], 280: [30, 3, 3, 12, 2], 290: [32, 3, 3, 13, 2], 300: [32, 3, 3, 16, 2],
	# 0.26: Глава 4 — «Звёздный скат» (подбор — docs/chapter4_0_26.md)
	310: [32, 3, 3, 18, 2], 320: [33, 3, 3, 16, 2], 330: [33, 3, 3, 20, 2], 340: [34, 3, 3, 23, 2], 350: [34, 3, 3, 22, 2],
	360: [35, 3, 3, 25, 2], 370: [35, 3, 3, 21, 2], 380: [36, 3, 3, 19, 2], 390: [36, 3, 3, 19, 2], 400: [36, 3, 3, 20, 2],
}


## Уровень n — бой со стражем? (10-й уровень зала в главах, у которых есть страж)
static func is_level(n: int) -> bool:
	return n >= HALL and n % HALL == 0 and n <= BY_CHAPTER.size() * 100


static func kind_of(n: int) -> String:
	return BY_CHAPTER[clampi((n - 1) / 100, 0, BY_CHAPTER.size() - 1)]


static func tune(n: int) -> Array:
	if TUNE.has(n):
		return TUNE[n]
	var k := clampi((n - 1) / 100, 0, 9)
	return [24 + 2 * k, maxi(3, 5 - k), 3, 20 + 2 * k, 2]


## Строка уровня p (уже с level_override ov) для уровня n: на уровне стража — цель "guardian" и его поля.
## Вызывается из game.gd start_level до раскладки: кротёнок и тайник-цель тогда не ставятся (Specials.goal_of
## не знает цели "guardian" и раскладывает как обычный уровень). ov["guardian"] = "crab"/"vine" — страж на любом
## уровне (тесты, скриншоты), "off" — без стража; ov["goal"] (без "guardian") — тоже без стража (подбор роботом).
static func prepare(p: Dictionary, n: int, ov: Dictionary) -> void:
	var id := ""
	if ov.has("guardian"):
		id = str(ov.guardian)
		if not ATTACKS.has(id):
			return
	elif is_level(n) and not ov.has("goal"):
		id = kind_of(n)
	else:
		return
	var t := tune(n)
	p.goal = GOAL
	p.guardian = id
	p.g_hp = int(ov.get("g_hp", t[0]))
	p.g_every = int(ov.get("g_every", t[1]))
	p.g_need = int(ov.get("g_need", t[2]))
	p.g_pow = int(ov.get("g_pow", t[4] if t.size() > 4 else 1))
	if not ov.has("par"):
		p.par = t[3]


static func new_state(id: String, hp: int, every: int, need: int, seed_v: int, pw := 1) -> Dictionary:
	return {"id": id, "hp": hp, "max": hp, "every": every, "need": need, "pow": maxi(1, pw), "left": every, "kind": "", "tgt": [],
		"brk": 0, "n": 0, "seed": seed_v, "hits": 0, "broke": 0, "dealt": 0}


## Начало уровня (game.gd start_level, после выбора цели): бой или пустое состояние.
static func start(g, p: Dictionary) -> void:
	if str(p.get("goal", "")) != GOAL or not p.has("guardian"):
		g.guard = {}
		return
	g.goal = GOAL
	g.guard = new_state(str(p.guardian), maxi(1, int(p.g_hp)), maxi(WARN + 1, int(p.g_every)), maxi(1, int(p.g_need)), int(p.seed), int(p.get("g_pow", 1)))
	if g.guard_fx:
		g.guard_fx.reset()


static func on(g) -> bool:
	return str(g.goal) == GOAL and not g.guard.is_empty()


## Урон за звено очистки: lines рядов на звене link (1 — простая очистка), bombs взрывов, gems кристаллов и светлячков.
static func damage(lines: int, link: int, bombs: int, gems: int) -> int:
	return maxi(0, lines) * maxi(1, link) + BOMB_DMG * maxi(0, bombs) + GEM_DMG * maxi(0, gems)


## Звено очистки (game.gd _check_lines, после счёта звеньев): ряды, кристаллы/светлячки; взрывы — on_boom.
## Клетки «Инея», попавшие под очистку или взрыв, больше не цель.
static func on_clear(g, lines: int, gems: int) -> void:
	if not on(g):
		return
	var st: Dictionary = g.guard
	if CELL_KINDS.has(str(st.kind)) and not st.tgt.is_empty():  # 0.26: и «Затмение»
		var gone := {}
		for y in g.clearing_rows:
			for x in g.COLS:
				gone[y * g.COLS + x] = true
		for i in g.blast_cells:
			gone[i] = true
		st.tgt = st.tgt.filter(func(i): return not gone.has(int(i)))
	hit(g, damage(lines, g.chain, 0, gems))


static func on_boom(g, bombs: int) -> void:
	if on(g):
		hit(g, BOMB_DMG * bombs)


static func on_skill(g) -> void:
	if on(g):
		hit(g, SKILL_DMG)


## Нанести d урона. Во время подготовки удара урон копится в «сбить» (brk); набрал need — удар сбит.
static func hit(g, d: int) -> void:
	var st: Dictionary = g.guard
	if d <= 0 or int(st.hp) <= 0:
		return
	st.hp = maxi(0, int(st.hp) - d)
	st.dealt = int(st.dealt) + d
	if g.guard_fx:
		g.guard_fx.on_hit(g, d)
	if int(st.hp) <= 0:
		st.kind = ""
		st.tgt = []
		if g.guard_fx:
			g.guard_fx.on_defeat(g)
		g.play("levelup", 0.8)
		return
	if st.kind != "":
		st.brk = int(st.brk) + d
		if int(st.brk) >= int(st.need):
			st.kind = ""
			st.tgt = []
			st.brk = 0
			st.left = int(st.every)
			st.broke = int(st.broke) + 1
			if g.guard_fx:
				g.guard_fx.on_break(g)
			g._popup(I18n.t("guard_broken"), g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 4 * g.CELL), Color("#7FFFD4"), POP_BIG)
			g.play("crystal", 0.7)


static func defeated(g) -> bool:
	return on(g) and int(g.guard.hp) <= 0


## После каждой фигуры и её каскадов (game.gd _after_chain): отсчёт, подготовка удара, удар.
## true — поражение (game.gd _lose уже вызван).
static func after_piece(g) -> bool:
	if not on(g) or int(g.guard.hp) <= 0:
		return false
	var st: Dictionary = g.guard
	st.left = int(st.left) - 1
	if st.kind == "" and int(st.left) > 0 and int(st.left) <= WARN:
		arm(g)
	if int(st.left) > 0:
		return false
	var lost := false
	if st.kind != "":
		lost = strike(g)
	st.n = int(st.n) + 1
	st.kind = ""
	st.tgt = []
	st.brk = 0
	st.left = int(st.every)
	return lost


static func _rng(st: Dictionary, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(st.seed) * 53 + int(st.n) * 977 + salt * 31 + 11
	return r


## Страж готовит удар: вид — по кругу ATTACKS, цель — по полю сейчас. Нет цели — другой вид; нет и его — пропуск.
static func arm(g) -> void:
	var st: Dictionary = g.guard
	var list: Array = ATTACKS.get(st.id, ["rocks"])
	for k in list.size():
		var kind: String = list[(int(st.n) + k) % list.size()]
		var tgt := targets(g.board, kind, g.COLS, g.ROWS, _rng(st, k), int(st.get("pow", 1)), g.piece_ids)
		if kind != "wall" and tgt.is_empty():
			continue
		st.kind = kind
		st.tgt = tgt
		st.brk = 0
		if g.guard_fx:
			g.guard_fx.on_arm(g)
		g._popup(I18n.t("guard_arm") % I18n.t("guard_atk_" + kind), g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 6 * g.CELL), Color("#FF8A5B"), POP)
		if int(st.n) == 0:  # первый удар боя — как его сбить
			g._popup(I18n.t("guard_arm_hint"), g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 7 * g.CELL), Color("#7FFFD4"), POP)
		g.play("rotate", 0.5, -2.0)
		return


## Клетка, куда упадёт камень / росток в колонке x (над верхней занятой клеткой), или -1:
## колонка заполнена до верха или ряд от этого закрылся бы сам.
static func drop_cell(board, x: int, cols: int, rows: int) -> int:
	var y := rows - 1
	for yy in rows:
		if board[yy * cols + x] != Obstacles.EMPTY:
			y = yy - 1
			break
	if y < 1:
		return -1
	for xx in cols:
		if xx != x and board[y * cols + xx] == Obstacles.EMPTY:
			return y * cols + x
	return -1


## Обычная клетка стопки (кусочек фигуры, камень, кристалл), которую может заморозить «Иней».
static func freezable(v: int) -> bool:
	return (v >= 0 and v <= Obstacles.CRYSTAL) or v == Obstacles.STONE


## Цель удара kind на поле: rocks/sprouts — колонки (DROP_N соседних), wall — [] (нижний ряд), frost — клетки.
static func targets(board, kind: String, cols: int, rows: int, r: RandomNumberGenerator, pw := 1, ids = null) -> Array:
	match kind:
		"erupt":  # 0.25: три соседние колонки, которые можно поднять снизу pw раз
			var ok_x: Array = []
			for x in cols - DROP_N + 1:
				if erupt_ok(board, [x, x + 1, x + 2], pw, cols, rows, ids):
					ok_x.append(x)
			if ok_x.is_empty():
				return []
			var e0: int = ok_x[r.randi_range(0, ok_x.size() - 1)]
			return [e0, e0 + 1, e0 + 2]
		"eclipse":  # 0.26: верхние клетки стопок станут тёмными лунами
			return Ob4.eclipse_targets(board, ids, cols, rows, r, FROST_N + 2 * (maxi(1, pw) - 1))
		"rocks", "sprouts", "embers", "starfall":
			var pairs: Array = []
			for x in cols - DROP_N + 1:
				var ok := true
				for d in DROP_N:
					if drop_cell(board, x + d, cols, rows) < 0:
						ok = false
				if ok:
					pairs.append(x)
			if pairs.is_empty():
				return []
			var x0: int = pairs[r.randi_range(0, pairs.size() - 1)]
			var out: Array = []
			for d in DROP_N:
				out.append(x0 + d)
			return out
		"frost":
			var cand: Array = []
			for x in cols:
				for y in rows:
					var v: int = board[y * cols + x]
					if v == Obstacles.EMPTY:
						continue
					if freezable(v) and y >= 2:
						cand.append(y * cols + x)
					break
			for i in range(cand.size() - 1, 0, -1):
				var j := r.randi_range(0, i)
				var t = cand[i]
				cand[i] = cand[j]
				cand[j] = t
			var res: Array = cand.slice(0, FROST_N + 2 * (maxi(1, pw) - 1))
			res.sort()
			return res
	return []


## Клетки, куда лягут камни / ростки удара по колонкам tgt силы pw (слоями: по одному в каждую колонку за слой).
static func drop_cells(board, tgt: Array, pw: int, cols: int, rows: int) -> Array:
	var b: Array = Array(board).duplicate()
	var out: Array = []
	for k in maxi(1, pw):
		for x in tgt:
			var i := drop_cell(b, int(x), cols, rows)
			if i >= 0:
				b[i] = Obstacles.STONE
				out.append(i)
	return out


## 0.25: «Извержение» по колонкам xs силы pw возможно (каждая колонка поднимается pw раз, Ob3.lift)?
static func erupt_ok(board, xs: Array, pw: int, cols: int, rows: int, ids = null) -> bool:
	var b: Array = Array(board).duplicate()
	var d: Array = []
	if ids != null:
		d = Array(ids).duplicate()
	else:
		d.resize(b.size())
		d.fill(0)
	for k in maxi(1, pw):
		for x in xs:
			if not Ob3.lift(b, d, int(x), rows - 1, cols, rows):
				return false
	return true


## Ряд «Толчка» номер k: камень с двумя дырами.
static func wall_row(st: Dictionary, cols: int, k := 0) -> Array:
	var r := _rng(st, 7 + k)
	var row: Array = []
	row.resize(cols)
	row.fill(Obstacles.STONE)
	var a := r.randi_range(0, cols - 1)
	var b := (a + r.randi_range(1, cols - 1)) % cols
	row[a] = Obstacles.EMPTY
	row[b] = Obstacles.EMPTY
	return row


## Удар. true — поражение (вал поднялся, а в верхнем ряду был блок).
static func strike(g) -> bool:
	var st: Dictionary = g.guard
	var cols: int = g.COLS
	var rows: int = g.ROWS
	var done: Array = []
	match str(st.kind):
		"rocks", "sprouts", "embers", "starfall":
			var mid := -1
			if st.kind == "starfall" and st.tgt.size() > 0:  # 0.26: первый камень средней колонки — метеорит
				mid = int(st.tgt[st.tgt.size() / 2])
			for i in drop_cells(g.board, st.tgt, int(st.get("pow", 1)), cols, rows):
				var v: int = Obstacles.STONE if st.kind in ["rocks", "starfall"] else (Obstacles.VINE if st.kind == "sprouts" else Obstacles.EMBER)
				if int(i) % cols == mid:
					v = Obstacles.METEOR
					mid = -1
				g.board[i] = v
				g.piece_ids[i] = 0
				done.append(i)
		"eclipse":  # 0.26: клетки цели (если ещё кусочек фигуры или камень) — тёмные луны
			for i in st.tgt:
				var v: int = g.board[int(i)]
				if not ((v >= 0 and v <= 6) or v == Obstacles.STONE):
					continue
				g.board[int(i)] = Obstacles.MOON
				g.piece_ids[int(i)] = 0
				done.append(int(i))
		"frost":
			for i in st.tgt:
				var v: int = g.board[int(i)]
				if not freezable(v):
					continue
				g.board[int(i)] = Obstacles.ICE_GEM if v == Obstacles.CRYSTAL else Obstacles.ICE
				g.piece_ids[int(i)] = 0
				done.append(int(i))
		"erupt":  # 0.25: колонки поднимаются снизу; колонку, которую уже нельзя поднять, удар пропускает
			for k in int(st.get("pow", 1)):
				for x in st.tgt:
					if Ob3.lift(g.board, g.piece_ids, int(x), rows - 1, cols, rows):
						done.append((rows - 1) * cols + int(x))
		"wall":
			for k in int(st.get("pow", 1)):
				for x in cols:
					if g.board[x] != g.EMPTY:
						g._lose()
						return true
				for i in range(0, (rows - 1) * cols):
					g.board[i] = g.board[i + cols]
					g.piece_ids[i] = g.piece_ids[i + cols]
				var row := wall_row(st, cols, k)
				for x in cols:
					g.board[(rows - 1) * cols + x] = row[x]
					g.piece_ids[(rows - 1) * cols + x] = 0
				done = done.map(func(i): return int(i) - cols)
				for x in cols:
					done.append((rows - 1) * cols + x)
			g.fall_dist.fill(0)
			g.lift = 1.0
	st.hits = int(st.hits) + 1
	if g.guard_fx:
		g.guard_fx.on_strike(g, str(st.kind), done)
	g.shake = maxf(g.shake, 8.0)
	g.play("land", 0.55, 0.0)
	return false


## «Помощь кристалла» после проигрышей (game.gd _apply_assist): страж слабее — минус ASSIST_PART здоровья за «ряд».
static func assist(g, rows: int) -> int:
	if not on(g) or rows <= 0:
		return 0
	var st: Dictionary = g.guard
	var cut := maxi(1, int(round(int(st.max) * ASSIST_PART * rows)))
	st.max = maxi(1, int(st.max) - cut)
	st.hp = int(st.max)
	return cut
