extends RefCounted
## Cascado 0.23: «Растущий камень» на обычных уровнях (одобрено владельцем: понравились ряды снизу в «Бесконечных глубинах»).
## Рисунок (полоска-предупреждение, отсчёт, плашка в начале уровня, «+1» у счётчика) — scripts/rise_ui.gd.
##
## Поле строки уровня "rise": N — каждые N фигур снизу поднимается ряд камня (1–2 дыры). Всё поле (и кристаллы,
## бомбы, лёд, цепи, лоза, светлячки, кротёнок, тайник — все клетки и номера фигур) сдвигается на ряд вверх,
## ничего не стирается (общий помощник push_up, его же зовёт подъём «Бесконечных глубин» Endless.rise).
## Верхний ряд занят, когда пора подниматься, — уровень проигран (обычное поражение и «почти получилось»).
## На уровне с целью «кристаллы» ряды GEM_ROWS (2-й, 4-й, 7-й, 9-й… — через 2 и 3 ряда) несут кристалл: он
## прибавляется к цели (crystals_total и crystals_left), у счётчика — «+1». С другими целями ряды — простой камень.
## Предупреждение — когда до подъёма WARN фигуры или меньше (та же красная полоска, что в забеге, и отсчёт).
## Подъём не работает в забеге (свой подъём), в бою со стражем (свой «Толчок») и в уровне дня (поля нет).
## Состояние — простые переменные game.gd (rise_every, rise_left, rise_n): «Совиное время» снимает их вместе с полем.
##
## Где стоит "rise" (тест tests/test_v023_rise.gd следит): примерно на каждом 5-м уровне с 15-го (не в первом зале),
## только с целью «кристаллы», не на уровнях стража (10, 20, …), не на «отдыхе» и не два уровня подряд.
## N подобран роботом tools/level_bot.gd («средний человек» --tuck=1 --err=0.05 --pace=3) — см. levels.gd.

const Obstacles := preload("res://scripts/obstacles.gd")
const I18n := preload("res://scripts/i18n.gd")

const FIELD := "rise"
const WARN := 2           # за сколько фигур до подъёма видна полоска и отсчёт
const MIN_EVERY := 3      # реже, чем раз в 3 фигуры, — иначе уровень не пройти
const GEM_CYCLE := 5      # ряды с кристаллом: номер % 5 == 1 или 3 (через 2 и 3 ряда)
const TWO_HOLES := 0.2    # доля рядов с двумя дырами (остальные — с одной)
const FROM_LEVEL := 15    # раньше — нет (первый зал — без подъёма)


## Подъём на этом уровне включён?
static func on(g) -> bool:
	return int(g.rise_every) > 0 and str(g.mode) == "" and str(g.goal) != "guardian" and str(g.goal) != "endless"


## Начало уровня (game.gd start_level): N из строки уровня p (или 0 — подъёма нет).
static func start(g, p: Dictionary) -> void:
	var n := int(p.get(FIELD, 0))
	g.rise_every = maxi(MIN_EVERY, n) if n > 0 else 0
	g.rise_left = g.rise_every
	g.rise_n = 0
	g.rise_seed = int(p.get("seed", 0))
	g.rise_gem = int(p.get("rise_gem", 1)) != 0  # "rise_gem": 0 — ряды без кристаллов (для подбора роботом)
	if not on(g):
		g.rise_every = 0
		g.rise_left = 0
	if g.rise_fx:
		g.rise_fx.reset()


## Ряд номер k (0 — первый поднявшийся) несёт кристалл?
static func gem_row(k: int) -> bool:
	return k % GEM_CYCLE == 1 or k % GEM_CYCLE == 3


## Ряд номер k для уровня с зерном seed_v: камень, 1–2 дыры; with_gem — один кристалл в камне.
static func make_row(seed_v: int, k: int, cols: int, with_gem: bool) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v * 613 + k * 389 + 17
	var row: Array = []
	row.resize(cols)
	row.fill(Obstacles.STONE)
	var free: Array = range(cols)
	for i in range(free.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = free[i]
		free[i] = free[j]
		free[j] = t
	var holes := 2 if r.randf() < TWO_HOLES else 1
	for i in holes:
		row[free.pop_back()] = Obstacles.EMPTY
	if with_gem:
		row[free.pop_back()] = Obstacles.CRYSTAL
	return row


## Ряд, который поднимется следующим на уровне g.
static func next_row(g) -> Array:
	return make_row(int(g.rise_seed), int(g.rise_n), g.COLS, bool(g.rise_gem) and str(g.goal) == "crystals" and gem_row(int(g.rise_n)))


## После каждой фигуры и её каскадов (game.gd _after_chain). true — уровень проигран (game.gd _lose уже вызван).
static func after_piece(g) -> bool:
	if not on(g):
		return false
	g.rise_left = int(g.rise_left) - 1
	if int(g.rise_left) > 0:
		return false
	g.rise_left = int(g.rise_every)
	return rise(g)


## Поднять ряд сейчас. true — уровень проигран (верхний ряд был занят; поле тогда не трогается).
static func rise(g) -> bool:
	var row := next_row(g)
	if push_up(g, row):
		return true
	var gems := Obstacles.gems(row)
	g.rise_n = int(g.rise_n) + 1
	if gems > 0:
		g.crystals_total = int(g.crystals_total) + gems
		g.crystals_left = int(g.crystals_left) + gems
		var x := 0
		for i in row.size():
			if Obstacles.GEMS.has(row[i]):
				x = i
		if g.rise_fx:
			g.rise_fx.on_gem(g, x, gems)
	g.play("land", 0.6, -2.0)
	g.shake = maxf(g.shake, 3.0)
	return false


## Общий подъём (уровни и «Бесконечные глубины»): если верхний ряд занят — g._lose() и true (поле не трогается);
## иначе всё поле и номера фигур сдвигаются на ряд вверх, снизу встаёт row. Вместе с полем сдвигаются
## и «привязанные к клеткам» значения: норка кротёнка, клетки «Инея» стража, место «Совиной подсказки».
static func push_up(g, row: Array) -> bool:
	var cols: int = g.COLS
	var rows: int = g.ROWS
	for x in cols:
		if g.board[x] != g.EMPTY:
			g._lose()
			return true
	for i in range(0, (rows - 1) * cols):
		g.board[i] = g.board[i + cols]
		g.piece_ids[i] = g.piece_ids[i + cols]
	for x in cols:
		g.board[(rows - 1) * cols + x] = row[x]
		g.piece_ids[(rows - 1) * cols + x] = 0
	g.fall_dist.fill(0)
	if int(g.pet_door) > 0:
		g.pet_door = int(g.pet_door) - 1  # норка в стене — вместе с землёй
	if not g.guard.is_empty() and str(g.guard.get("kind", "")) in ["frost", "eclipse"]:  # 0.26: и «Затмение»
		var t: Array = []
		for i in g.guard.tgt:
			if int(i) >= cols:
				t.append(int(i) - cols)
		g.guard.tgt = t
	g.hint_key = -1  # «Совиная подсказка» пересчитает место
	g.lift = 1.0
	return false
