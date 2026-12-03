extends RefCounted
## 0.22: режим «Бесконечные глубины» (docs/plan_0_21_hook.md) — отдельно от уровней, без кубков и вещей.
## Рисунок и касания — scripts/endless_ui.gd. Вход — кнопка на главном экране (EndlessUI.draw_home_button)
## и screens.gd open_endless() (её же зовёт экран «Новая глава скоро»).
##
## Правила:
##   на старте внизу START_ROWS рядов камня; каждые K фигур (rise_every) снизу поднимается новый ряд камня
##   (1–2 дыры, кристалл, иногда бомба; с 100 м — лёд, с 200 м — кристаллы в цепях, правила — obstacles.gd),
##   всё поле сдвигается на ряд вверх. Ряд = M_PER_ROW метров глубины. Если в верхнем ряду есть блок,
##   когда поднимается новый ряд, или фигуре негде появиться — забег окончен;
##   чем глубже, тем чаще подъём (K: 5 → 2 фигуры) и быстрее падение (ступень скорости — от яруса);
##   каждые TIER_M метров — новый ярус: выбор одного из 3 «законов яруса» (TWISTS), они складываются (до TWIST_MAX раз):
##     bombs     — «Огненная жила»: в новых рядах чаще бомбы;
##     fireflies — «Светлячки»: в новых рядах светлячки, пойманный отодвигает подъём на FF_DELAY фигуры;
##     slow      — «Тихий ход»: подъём на 1 фигуру реже;
##     skill     — «Сила друга»: шкала умения героя заряжается вдвое быстрее;
##     calm      — «Тёплый ветер»: падение на 3 ступени медленнее.
## Итог забега: глубина, рекорд (game.gd endless_best, [endless] в save.cfg), медали по рекорду (MEDALS — бронза,
## серебро, золото; подобраны роботом tools/level_bot.gd --endless=1), осколки: 1 за каждые REWARD_PER м, не больше REWARD_CAP.
## Состояние забега — словарь game.gd deep (простые значения): «Совиное время» снимает и возвращает его вместе с полем.

const Obstacles := preload("res://scripts/obstacles.gd")
const I18n := preload("res://scripts/i18n.gd")

const MODE := "endless"
const GOAL := "endless"
const M_PER_ROW := 5
const TIER_M := 50
const START_ROWS := 4
const UNLOCK := 21          # кнопка работает, когда открыт 21-й уровень (пройдены первые два зала)
const MEDALS := [100, 250, 450]   # бронза, серебро, золото (метры)
const REWARD_PER := 25
const REWARD_CAP := 12
const FF_DELAY := 2
const TWISTS := ["bombs", "fireflies", "slow", "skill", "calm"]
const TWIST_MAX := 2
const PICK_N := 3
const TWIST_COL := {"bombs": Color("#FF7A2F"), "fireflies": Color("#E8F05A"), "slow": Color("#3DDC97"), "skill": Color("#B46CFF"), "calm": Color("#3FD0FF")}
const MEDAL_COL := [Color("#D8894A"), Color("#D9E2F0"), Color("#FFC93C")]


static func new_state(seed_v: int) -> Dictionary:
	return {"seed": seed_v, "rows": 0, "left": rise_every(0, 0), "tier": 0, "tw": {}, "pick": [], "ff": 0,
		"best_before": 0, "reward": 0, "new_best": false, "medal_new": -1}


## Фигур между подъёмами на ярусе tier (slow — сколько раз взят «Тихий ход»).
static func rise_every(tier: int, slow: int) -> int:
	return clampi(5 - (tier + 1) / 2, 2, 5) + slow


## Ступень скорости падения на ярусе tier (calm — сколько раз взят «Тёплый ветер»).
static func speed_of(tier: int, calm: int) -> int:
	return clampi(1 + tier - 3 * calm, 1, 14)


static func tw(st: Dictionary, id: String) -> int:
	return int(st.get("tw", {}).get(id, 0))


static func depth(st: Dictionary) -> int:
	return int(st.get("rows", 0)) * M_PER_ROW


## Медаль за глубину m: -1 — нет, 0 — бронза, 1 — серебро, 2 — золото.
static func medal_of(m: int) -> int:
	var out := -1
	for i in MEDALS.size():
		if m >= MEDALS[i]:
			out = i
	return out


## Идёт забег. 0.23b: и цель "endless", и состояние забега есть — подъём рядов и его полоска-предупреждение
## не могут сработать в обычном уровне, даже если mode остался от прошлого забега (уровень подъёмов не знает).
static func is_on(g) -> bool:
	return str(g.mode) == MODE and str(g.goal) == GOAL and not g.deep.is_empty()


static func unlocked(g) -> bool:
	return int(g.max_level) >= UNLOCK


## Ряд камня номер n (0 — первый поднявшийся; стартовые — отрицательные). Возвращает массив cols значений.
static func make_row(st: Dictionary, n: int, cols: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = int(st.seed) * 977 + n * 131 + 5
	var m := maxi(0, n) * M_PER_ROW
	var row: Array = []
	row.resize(cols)
	row.fill(Obstacles.STONE)
	var holes := 2 if r.randf() < (0.35 if m < 200 else 0.45) else 1
	var free: Array = range(cols)
	_shuffle(free, r)
	for i in holes:
		row[free.pop_back()] = Obstacles.EMPTY
	if r.randf() < 0.45:
		row[free.pop_back()] = Obstacles.CHAIN_GEM if (m >= 200 and r.randf() < 0.3) else Obstacles.CRYSTAL
	if r.randf() < 0.08 + 0.3 * tw(st, "bombs"):
		row[free.pop_back()] = Obstacles.BOMB
	if r.randf() < minf(0.7, 0.4 * tw(st, "fireflies")):
		row[free.pop_back()] = Obstacles.FIREFLY
	if m >= 100 and r.randf() < 0.3:
		row[free.pop_back()] = Obstacles.ICE
	return row


static func _shuffle(a: Array, lr: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := lr.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## Новый забег в игре g (как game.gd start_level, но без уровня: без помощи, фонаря, бустеров и обучения).
static func start(g, seed_v := -1) -> void:
	g.mode = MODE
	g.goal = GOAL
	g.guard = {}  # 0.23b: состояние боя со стражем из прошлого уровня в забег не переходит
	g.level = g.max_level
	var n: int = g.COLS * g.ROWS
	g.board.resize(n)
	g.board.fill(g.EMPTY)
	g.fall_dist.resize(n)
	g.fall_dist.fill(0)
	g.piece_ids.resize(n)
	g.piece_ids.fill(0)
	g.deep = new_state(seed_v if seed_v >= 0 else randi() % 1000000)
	g.deep.best_before = int(g.endless_best)
	for k in START_ROWS:
		var row := make_row(g.deep, k - START_ROWS, g.COLS)
		var y: int = g.ROWS - START_ROWS + k
		for x in g.COLS:
			g.board[y * g.COLS + x] = row[x]
	g.crystals_total = 0
	g.crystals_left = 0
	g.speed_base = speed_of(0, 0)
	g.speed_ramp = 9999.0
	g.level_time = 0.0
	g.speed_step = g.speed_base
	g.bombs_total = 0
	g.bombs_blown = 0
	g.chest_total = 0
	g.chest_left = 0
	g.chest_open = false
	g.chest_shards = 0
	g.chest_boost = -1
	g.chest_frozen = false
	g.blast_cells = []
	g.blast_bombs = []
	g.pet_side = 0
	g.pet_dir = 0
	g.pet_door = -1
	g.pet_perch = []
	g.pet_moved = false
	g.pet_home = false
	g.pet_moves = 0
	g.boost_bomb = false
	g.boost_sticks = 0
	g.boost_calm = 0.0
	g.boost_offer = []
	g.ff_total = 0
	g.ff_need = 0
	g.ff_got = 0
	g.ff_every = 0
	g.ff_timer = 0
	g.vine_every = 0
	g.vine_timer = 0
	g.vine_cut = false
	g.obst_ticked = false
	g.obst_seed = int(g.deep.seed)
	g.clear_keep = {}
	g.obst_tip = ""
	g.next_piece_id = 0
	g.par = 0
	g.pieces_used = 0
	g.score = 0
	g.shown_score = 0.0
	g.chain = 0
	g.big_chains = 0
	g.last_reward = {}
	g.lift = 0.0
	g.clearing_rows.clear()
	g.particles.clear()
	g.popups.clear()
	g.rng.seed = randi()
	g.next_type = g._pick_type(-1)
	g.boom_fx.reset()
	g.obst_fx.reset()
	g.skill.reset(g)
	g.lantern_lit = 0
	g.play_hero.reset()
	g.juice.reset()
	g.say.reset()
	g.owl.reset()
	g.near.start(g)
	g._snapped = false
	g.paused_from = g.State.PLAYING
	g._popup(I18n.t("end_start"), g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 5 * g.CELL), g.ACCENT, 38)
	g._set_state(g.State.PLAYING)
	g._spawn()


## После каждой фигуры и её каскадов (game.gd _after_chain). Подъём ряда, ярус, выбор закона.
## true — забег окончен (game.gd _lose уже вызван).
static func after_piece(g) -> bool:
	if not is_on(g):
		return false
	var st: Dictionary = g.deep
	st.left = int(st.left) - 1
	if int(st.left) > 0:
		return false
	return rise(g)


## Поднять снизу новый ряд камня: всё поле (и кристаллы) сдвигается на ряд вверх, ничего не стирается.
## true — забег окончен (верхний ряд был занят; поле тогда не трогается).
static func rise(g) -> bool:
	var st: Dictionary = g.deep
	var cols: int = g.COLS
	var rows: int = g.ROWS
	for x in cols:
		if g.board[x] != g.EMPTY:
			g._lose()
			return true
	for i in range(0, (rows - 1) * cols):
		g.board[i] = g.board[i + cols]
		g.piece_ids[i] = g.piece_ids[i + cols]
	var row := make_row(st, int(st.rows), cols)
	for x in cols:
		g.board[(rows - 1) * cols + x] = row[x]
		g.piece_ids[(rows - 1) * cols + x] = 0
	g.fall_dist.fill(0)
	st.rows = int(st.rows) + 1
	g.lift = 1.0
	g.play("land", 0.6, -2.0)
	g.shake = maxf(g.shake, 3.0)
	var t := depth(st) / TIER_M
	if t > int(st.tier):
		st.tier = t
		st.pick = offer(st)
		g.play("levelup", 0.9, -3.0)
		g._popup(I18n.t("end_tier") % (t + 1), g.board_pos + Vector2(cols * g.CELL / 2.0, 4 * g.CELL), g.ACCENT, 44)
	st.left = rise_every(int(st.tier), tw(st, "slow"))
	g.speed_step = speed_of(int(st.tier), tw(st, "calm"))
	return false


## Три закона на выбор для нового яруса (по зерну забега и ярусу; без взятых TWIST_MAX раз).
static func offer(st: Dictionary) -> Array:
	var pool: Array = []
	for id in TWISTS:
		if tw(st, id) < TWIST_MAX:
			pool.append(id)
	var r := RandomNumberGenerator.new()
	r.seed = int(st.seed) * 31 + int(st.tier) * 17 + 3
	_shuffle(pool, r)
	return pool.slice(0, PICK_N)


## Ждём выбора закона (фигура стоит).
static func holds(g) -> bool:
	return is_on(g) and not g.deep.get("pick", []).is_empty()


## Выбрать закон номер i из предложенных. true — выбран.
static func choose(g, i: int) -> bool:
	var st: Dictionary = g.deep
	var pick: Array = st.get("pick", [])
	if i < 0 or i >= pick.size():
		return false
	var id: String = pick[i]
	var t: Dictionary = st.get("tw", {})
	t[id] = int(t.get(id, 0)) + 1
	st.tw = t
	st.pick = []
	match id:
		"slow":
			st.left = int(st.left) + 1
		"calm":
			g.speed_step = speed_of(int(st.tier), tw(st, "calm"))
	g._popup(I18n.t("end_tw_" + id), g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 6 * g.CELL), TWIST_COL[id], 40)
	g.play("levelup", 1.4, -3.0)
	g.fall_timer = 0.0
	return true


## Пойман светлячок (n штук): закон «Светлячки» отодвигает подъём.
static func on_ff(g, n: int) -> void:
	var k := tw(g.deep, "fireflies")
	if k <= 0 or n <= 0:
		return
	g.deep.ff = int(g.deep.get("ff", 0)) + n
	g.deep.left = mini(int(g.deep.left) + FF_DELAY * n, 9)


## Звено очистки: закон «Сила друга» — шкала умения заряжается ещё раз столько же.
static func on_links(g, chain: int, bombs: int) -> void:
	for k in tw(g.deep, "skill"):
		g.skill.on_links(g, chain, bombs)


## Конец забега (game.gd _lose): рекорд, медаль, осколки, сохранение.
static func on_lose(g) -> void:
	var st: Dictionary = g.deep
	var m := depth(st)
	var before := int(g.endless_best)
	st.best_before = before
	st.new_best = m > before and m > 0
	st.medal_new = -1
	if medal_of(m) > medal_of(before):
		st.medal_new = medal_of(m)
	if m > before:
		g.endless_best = m
	g.endless_runs = int(g.endless_runs) + 1
	st.reward = mini(REWARD_CAP, m / REWARD_PER)
	g.meta.shards += int(st.reward)
	st.pick = []
	g._save()


static func save_to(g, cfg: ConfigFile) -> void:
	cfg.set_value("endless", "best", int(g.endless_best))
	cfg.set_value("endless", "runs", int(g.endless_runs))


static func load_from(g, cfg: ConfigFile) -> void:
	var b = cfg.get_value("endless", "best", 0)
	var r = cfg.get_value("endless", "runs", 0)
	g.endless_best = maxi(0, int(b)) if (b is int or b is float) else 0
	g.endless_runs = maxi(0, int(r)) if (r is int or r is float) else 0
