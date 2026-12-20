extends RefCounted
## 0.21: умение героя — шкала у героя на панели и особый приём у каждого героя.
##
## Шкала (game.gd skill_charge, 0..MAX делений) заряжается от очистки, каскадов и взрывов (gain, GAINS):
##   простая очистка (звено ×1) — 2 деления, звено каскада ×2 — 2, ×3 и выше — 4, каждый взрыв бомбы — 3.
##   Каскад ценится больше простой очистки (решение руководителя): ряд с каскадом ×2 даёт 2 + 2 = 4 деления,
##   каскад ×3 — 8, ряд с бомбой (звено ×2 и взрыв) — 5. По прошлому замеру робота tools/level_bot.gd
##   («человек»: --tuck=1 --err=0.05 --pace=3 --slack=2) это около 1,2 приёма за уровень.
##   Прежняя таблица 2/1/3/2 давала 0,96–0,99 приёма за партию на уровнях 51–400, а только каскады и бомбы
##   (без делений за простую очистку) — 0,01–0,02.
## Шкалу заряжают и бонусы (add_charge, доля шкалы): бустер тайника «+50% умения» и «Фонарь Уха» (25% на старте).
## Когда шкала полная, герой светится; касание героя (или шкалы) включает прицел приёма:
##   Совёнок «Ночное зрение» (sight) — видны 3 следующие фигуры, выбранная становится текущей,
##     остальные две остаются в очереди (game.gd skill_queue) в прежнем порядке;
##   Аксолотль «Волна» (wave) — ряд, где 1–2 дыры: дыры заливаются водой (обычный голубой блок),
##     ряд закрывается, дальше обычная очистка и каскады; дыру, куда кротёнок шагнёт следующим шагом
##     (клетка шага и клетка, куда он с неё упадёт), волна не заливает — ряд с такой дырой не цель;
##   Щенок «Подкоп» (dig) — колонка: окно 1×3 сверху вниз от верхней занятой клетки, убираются
##     камень и блоки (кристаллы освобождаются), затем осыпание (gravity.gd); бомба, кротёнок и тайник
##     не копаются — подкоп на них останавливается; на уровне с кротёнком не копается и порог норки —
##     клетка под входом в норку (иначе кротёнку не на чем стоять у норки);
##   Котик «Искра» (spark) — клетка простого камня становится кристалл-бомбой (specials.gd).
## Прицел одной рукой: допустимые цели подсвечены, касание — выбор, второе касание той же цели или
## кнопка «✓» — приём, «✕» (или касание героя) — отмена, шкала не тратится. Пока идёт прицел,
## фигура не падает (game.gd step). Приём — не фигура: счётчик и запас фигур не тратятся, кротёнок
## после приёма не шагает, таймер тайника не идёт (game.gd _after_chain → resume_piece).
## «Совиное время»: шкала, очередь фигур, всё поле, кротёнок и тайник — простые переменные game.gd, они
## входят в снимок отмены (owl_time.gd; снимок — перед фиксацией фигуры). Приём во время падения следующей
## фигуры откатывается вместе с прошлой фигурой, шагом кротёнка после неё и таймером тайника.
## Состояние прицела здесь — не в снимке: отмена фигуры сбрасывает прицел (game.gd undo_piece).
## Обучение: один раз при первом заполнении шкалы — облачко «Шкала полна! Коснись героя…»
## (ключ HINT в списке показанного обучения, tutorial.gd SKILL_HINT); пока оно на экране, фигура стоит.
## Робот-тестер (tools/level_bot.gd) приёмом не пользуется: par считается без него.

const I18n := preload("res://scripts/i18n.gd")
const Gravity := preload("res://scripts/gravity.gd")
const Specials := preload("res://scripts/specials.gd")
const Tutorial := preload("res://scripts/tutorial.gd")
const PetWalk := preload("res://scripts/pet_walk.gd")
const Obstacles := preload("res://scripts/obstacles.gd")  # 0.22: подкоп и препятствия
const Guardian := preload("res://scripts/guardian.gd")  # 0.23: приём бьёт стража зала

const MAX := 10             # делений в шкале
## Делений за звено очистки: line — простая очистка (звено ×1), x2 — звено каскада ×2,
## x3 — звено ×3 и выше, bomb — каждый взрыв кристалла-бомбы.
const GAINS := {"line": 2, "x2": 2, "x3": 4, "bomb": 3}
const SIGHT_N := 3          # «Ночное зрение»: сколько фигур видно
const WAVE_HOLES := 2       # «Волна»: сколько дыр в ряду можно залить
const DIG_N := 3            # «Подкоп»: окно 1×3
const WATER := 4            # вода — блок голубого цвета (game.gd GEMS[4])
const HINT := "skill"
const HINT_TIME := 7.0
const KIND_OF := {"owl": "sight", "axolotl": "wave", "puppy": "dig", "kitten": "spark"}
const COL := {"sight": Color("#B46CFF"), "wave": Color("#3FD0FF"), "dig": Color("#FFB547"), "spark": Color("#FF6A3C")}

var aiming := false
var kind := ""              # sight / wave / dig / spark (на время прицела)
var targets: Array = []     # допустимые цели: sight — 0..2, wave — ряды, dig — колонки, spark — клетки
var pick = null             # выбранная цель (из targets) или null
var options: Array = []     # sight: 3 фигуры на выбор
var rects := {}             # "ok", "cancel", "opt0".., "bar" — для касаний
var full_t := 99.0          # секунд с заполнения шкалы
var aim_t := 0.0            # секунд прицела
var hint_on := false
var hint_t := 0.0
var used := 0               # приёмов за попытку (для тестов)
var table := GAINS          # деления за звенья (робот-тестер может подменить: --skill=…)


static func gain(chain: int, bombs: int, t: Dictionary = GAINS) -> int:
	var v: int = t.bomb * maxi(bombs, 0)
	if chain >= 3:
		v += t.x3
	elif chain == 2:
		v += t.x2
	elif chain == 1:
		v += t.line
	return v


static func kind_of(hero: String) -> String:
	return KIND_OF.get(hero, "sight")


func hero_kind(g) -> String:
	return kind_of(g.meta.hero if g.meta.hero != "" else "owl")


## Новая попытка уровня.
func reset(g) -> void:
	g.skill_charge = 0
	g.skill_earned = 0
	g.skill_queue = []
	aiming = false
	pick = null
	targets = []
	options = []
	full_t = 99.0
	hint_on = false
	used = 0


func full(g) -> bool:
	return g.skill_charge >= MAX


## Пока прицел или подсказка на экране — фигура не падает.
func holds() -> bool:
	return aiming or hint_on


func update(g, delta: float) -> void:
	full_t += delta
	aim_t += delta
	if hint_on:
		if g.state == g.State.PLAYING:
			hint_t += delta
		if hint_t > HINT_TIME or g.state in [g.State.WIN, g.State.LOSE, g.State.HOME]:
			_hint_done(g)


## Звено очистки (game.gd _check_lines): chain — номер звена, bombs — взрывов в нём.
func on_links(g, chain: int, bombs: int) -> void:
	var add := gain(chain, bombs, table)
	if add <= 0:
		return
	g.skill_earned += add
	var was_full := full(g)
	g.skill_charge = mini(MAX, g.skill_charge + add)
	if not was_full and full(g):
		full_t = 0.0
		g.play("levelup", 1.5, -8.0)
		if g.tut.enabled and not g.tut.seen.has(HINT):
			hint_on = true
			hint_t = 0.0


## Бонус к шкале: доля k (0..1) шкалы, округлённая вверх до деления (25% → 3 из 10, 50% → 5).
## Шкала заполнилась — как от очистки: свечение, звук, подсказка. Возвращает прибавку в делениях.
func add_charge(g, k: float) -> int:
	var add := mini(ceili(clampf(k, 0.0, 1.0) * MAX - 0.0001), MAX - int(g.skill_charge))
	if add <= 0:
		return 0
	var was_full := full(g)
	g.skill_charge = int(g.skill_charge) + add
	if not was_full and full(g):
		full_t = 0.0
		g.play("levelup", 1.5, -8.0)
		if g.tut.enabled and not g.tut.seen.has(HINT):
			hint_on = true
			hint_t = 0.0
	return add


func _hint_done(g) -> void:
	if not hint_on:
		return
	hint_on = false
	if g.tut.enabled and not g.tut.seen.has(HINT):
		g.tut.seen[HINT] = true
		g._save()


func can_start(g) -> bool:
	return full(g) and not aiming and g.state == g.State.PLAYING and g.has_piece and not g.tut.active()


# ---------- Цели ----------

## Ряды для «Волны»: 1..WAVE_HOLES пустых клеток, и ни одна не под падающей фигурой.
static func wave_rows(board: Array, cols: int, rows: int, busy: Array) -> Array:
	var out: Array = []
	for y in rows:
		var holes := wave_holes(board, cols, y)
		if holes.is_empty() or holes.size() > WAVE_HOLES:
			continue
		var ok := true
		for i in holes:
			if busy.has(i):
				ok = false
		if ok:
			out.append(y)
	return out


static func wave_holes(board: Array, cols: int, y: int) -> Array:
	var out: Array = []
	for x in cols:
		if board[y * cols + x] == -1:
			out.append(y * cols + x)
	return out


## Клетки, которые убирает «Подкоп» в колонке x: окно 1×3 от верхней занятой клетки,
## останавливается на бомбе, кротёнке, тайнике и на клетках keep (порог норки, keep_cells).
static func dig_cells(board: Array, cols: int, rows: int, x: int, keep: Array = []) -> Array:
	var y0 := -1
	for y in rows:
		if board[y * cols + x] != -1:
			y0 = y
			break
	var out: Array = []
	if y0 < 0:
		return out
	for y in range(y0, mini(y0 + DIG_N, rows)):
		var v: int = board[y * cols + x]
		if v == -1:
			continue
		if v == Specials.BOMB or v == Specials.PET or v == Specials.CHEST or keep.has(y * cols + x):
			break
		out.append(y * cols + x)
	return out


static func spark_cells(board: Array) -> Array:
	var out: Array = []
	for i in board.size():
		if board[i] == Specials.STONE:
			out.append(i)
	return out


## Клетки, которые «Подкоп» не трогает сверх бомбы/кротёнка/тайника: порог норки — клетка под входом.
static func keep_cells(g) -> Array:
	if g.goal != Specials.GOAL_PET or int(g.pet_side) == 0 or int(g.pet_door) < 0 or int(g.pet_door) + 1 >= g.ROWS:
		return []
	return [(int(g.pet_door) + 1) * g.COLS + PetWalk.edge_x(int(g.pet_side), g.COLS)]


## Пустые клетки, куда кротёнок шагнёт следующим шагом (клетка шага и место после падения):
## «Волна» их не заливает.
static func pet_path(g) -> Array:
	if g.goal != Specials.GOAL_PET or g.pet_home:
		return []
	var pi := PetWalk.find(g.board)
	if pi < 0:
		return []
	var t := PetWalk.target(g.board, g.COLS, g.ROWS, g.EMPTY, pi, int(g.pet_dir), int(g.pet_side), int(g.pet_door))
	var out: Array = []
	for k in ["land", "to"]:
		if int(t[k]) >= 0 and not out.has(int(t[k])):
			out.append(int(t[k]))
	return out


func dig_for(g, x: int) -> Array:
	return dig_cells(g.board, g.COLS, g.ROWS, x, keep_cells(g))


func _busy(g) -> Array:
	var out: Array = []
	if g.has_piece:
		for c in g.piece_cells:
			var p: Vector2i = c + g.piece_pos
			if p.y >= 0:
				out.append(p.y * g.COLS + p.x)
	return out


## Допустимые цели приёма k сейчас.
func targets_for(g, k: String) -> Array:
	match k:
		"sight":
			return range(SIGHT_N)
		"wave":
			return wave_rows(g.board, g.COLS, g.ROWS, _busy(g) + pet_path(g))
		"dig":
			var out: Array = []
			var busy := _busy(g)
			for x in g.COLS:
				var cells := dig_for(g, x)
				if not cells.is_empty() and not _overlaps(cells, busy):
					out.append(x)
			return out
		"spark":
			return spark_cells(g.board)
	return []


static func _overlaps(a: Array, b: Array) -> bool:
	for v in a:
		if b.has(v):
			return true
	return false


## 3 следующие фигуры (Ночное зрение): «Далее», затем очередь; недостающие тянутся из генератора.
func sight_options(g) -> Array:
	var out: Array = [g.next_type]
	var q: Array = g.skill_queue
	while q.size() < SIGHT_N - 1:
		q.append(g._pick_type(q[-1] if not q.is_empty() else g.next_type))
	out.append_array(q.slice(0, SIGHT_N - 1))
	return out


# ---------- Прицел ----------

## Включить прицел (касание героя с полной шкалой). false — нельзя или некуда.
func start(g) -> bool:
	if not can_start(g):
		return false
	var k := hero_kind(g)
	var tg := targets_for(g, k)
	if tg.is_empty():
		g._popup(I18n.t("skill_none"), g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 6 * g.CELL), g.DIM, 34)
		return false
	_hint_done(g)
	kind = k
	targets = tg
	options = sight_options(g) if k == "sight" else []
	pick = null
	aiming = true
	aim_t = 0.0
	g.held.clear()
	g.repeat_left.clear()
	g.board_touch.clear()
	g.play("click", 1.3)
	return true


## Отмена прицела — шкала не тратится.
func cancel(g) -> void:
	if not aiming:
		return
	aiming = false
	pick = null
	g.play("click", 0.8)


## Выбрать цель; повторный выбор той же цели — приём.
func select(g, t) -> bool:
	if not aiming or not targets.has(t):
		return false
	if pick != null and pick == t:
		return confirm(g)
	pick = t
	g.play("move", 1.2, -4.0)
	return false


## Приём по выбранной цели. true — сработал (шкала потрачена).
func confirm(g) -> bool:
	if not aiming or pick == null or not targets.has(pick):
		return false
	var t = pick
	aiming = false
	pick = null
	g.skill_charge = 0
	used += 1
	Guardian.on_skill(g)  # 0.23: любой приём — урон стражу (Guardian.SKILL_DMG)
	match kind:
		"sight":
			_do_sight(g, int(t))
		"wave":
			_do_wave(g, int(t))
		"dig":
			_do_dig(g, int(t))
		"spark":
			_do_spark(g, int(t))
	g.juice.on_skill(I18n.t("skill_name_" + kind), COL[kind])
	g.play_hero.on_cascade(3)  # прыжок с искорками
	g.hero_says("skill")
	return true


func _do_sight(g, i: int) -> void:
	var opts := options.duplicate()
	var chosen: int = opts[i]
	opts.remove_at(i)
	var rest: Array = g.skill_queue.slice(SIGHT_N - 1)
	g.next_type = opts[0]
	g.skill_queue = opts.slice(1) + rest
	g.piece_type = chosen
	g._respawn_same()
	g.play("rotate", 1.2)
	if not g.fits(g.piece_cells, g.piece_pos):
		g._lose()


func _do_wave(g, y: int) -> void:
	g.next_piece_id += 1
	for i in wave_holes(g.board, g.COLS, y):
		g.board[i] = WATER
		g.piece_ids[i] = g.next_piece_id
		g._burst(g.board_pos + Vector2(i % g.COLS + 0.5, y + 0.5) * g.CELL, COL.wave, 10, 300.0)
	g.play("drop", 0.8)
	g.chain = 0
	g._check_lines()


func _do_dig(g, x: int) -> void:
	var cells := dig_for(g, x)
	var freed := 0
	var lowest := 0
	var last_at := Vector2.ZERO
	# 0.22: подкоп бьёт, как взрыв: цепь рвётся сразу, лёд трескается (клетка остаётся), лоза исчезает, светлячок пойман
	var ob: Dictionary = Obstacles.hit_cells(g.board, cells, g.COLS, g.ROWS)
	if ob.ff > 0:
		g.collect_ff(ob.ff)
	if ob.vine_cut:
		g.vine_cut = true
	g.ob3_hit(ob)  # 0.25: угли тушатся, гейзеры засыпаются
	g.ob4_hit(ob)  # 0.26: луны и метеориты разбиваются
	for i in cells:
		var at: Vector2 = g.board_pos + Vector2(i % g.COLS + 0.5, i / g.COLS + 0.5) * g.CELL
		if ob.keep.has(i):
			g.board[i] = ob.keep[i]
			g._burst(at, g._cell_color(g.board[i]), 10, 300.0)
			lowest = maxi(lowest, i / g.COLS)
			continue
		if g.board[i] == g.CRYSTAL or Obstacles.is_gem(g.board[i]):
			freed += 1
			last_at = at
			g._burst(at, g.CRYSTAL_COL, 16, 420.0)
			if g.goal == Specials.GOAL_CRYSTALS:
				g.juice.fly(at)
		else:
			g._burst(at, g._cell_color(g.board[i]), 8, 300.0)
		g.board[i] = g.EMPTY
		g.piece_ids[i] = 0
		lowest = maxi(lowest, i / g.COLS)
	if freed > 0:
		g.crystals_left -= freed
		g.score += 150 * freed
		g.play("crystal")
		g.play_hero.on_crystal()
		if g.crystals_left <= 0 and g.goal == Specials.GOAL_CRYSTALS:
			g.juice.on_last_crystal(last_at)
	g.play("drop", 0.7)
	g.shake = maxf(g.shake, 6.0)
	g.chain = 0
	var fall: PackedInt32Array = Gravity.settle(g.board, g.piece_ids, g.COLS, g.ROWS, g.EMPTY, Specials.LOOSE, -1 if g.FALL_ALL else lowest)
	var moved := false
	for i in fall.size():
		g.fall_dist[i] = fall[i]
		if fall[i] > 0:
			moved = true
	g._set_state(g.State.SETTLE)
	g.settle_timer = g.SETTLE_TIME if moved else 0.0


func _do_spark(g, i: int) -> void:
	g.board[i] = g.BOMB
	var at: Vector2 = g.board_pos + Vector2(i % g.COLS + 0.5, i / g.COLS + 0.5) * g.CELL
	g._burst(at, COL.spark, 18, 420.0)
	g._burst(at, Color("#FFE08A"), 10, 260.0)
	g.play("boom", 1.4, -6.0)


## После очистки и осыпания от приёма фигура всё ещё на поле (game.gd _after_chain):
## если что-то осыпалось на её место — поднять её; некуда — поражение.
func resume_piece(g) -> void:
	var guard := 0
	while not g.fits(g.piece_cells, g.piece_pos) and guard < 4:
		g.piece_pos.y -= 1
		guard += 1
	g._set_state(g.State.PLAYING)
	if not g.fits(g.piece_cells, g.piece_pos):
		g._lose()


# ---------- Касания ----------

func bar_rect(g) -> Rect2:
	var pw: float = g.W - g.panel_x - 20.0
	return Rect2(g.panel_x, g.board_pos.y + g.ROWS * g.CELL + 14.0, pw, 28.0)


func _hero_hit(g, pos: Vector2) -> bool:
	return g.play_hero.hit(pos) or bar_rect(g).grow(12).has_point(pos)


## Клетка поля под пальцем (или (-1, -1)).
func cell_at(g, pos: Vector2) -> Vector2i:
	var p: Vector2 = (pos - g.board_pos) / g.CELL
	if p.x < 0 or p.y < 0 or p.x >= g.COLS or p.y >= g.ROWS:
		return Vector2i(-1, -1)
	return Vector2i(int(p.x), int(p.y))


## Цель под пальцем (или null).
func target_at(g, pos: Vector2):
	if kind == "sight":
		for i in SIGHT_N:
			if rects.get("opt%d" % i, Rect2()).has_point(pos):
				return i
		return null
	var c := cell_at(g, pos)
	if c.x < 0:
		return null
	var t = {"wave": c.y, "dig": c.x, "spark": c.y * g.COLS + c.x}.get(kind)
	return t if targets.has(t) else null


## Касание в уровне (game.gd _touch_down). true — касание забрано.
func tap(g, pos: Vector2) -> bool:
	if g.state != g.State.PLAYING:
		return false
	if g.pause_rect.grow(12).has_point(pos):
		return false
	if aiming:
		if rects.get("cancel", Rect2()).has_point(pos) or _hero_hit(g, pos):
			cancel(g)
		elif rects.get("ok", Rect2()).has_point(pos):
			confirm(g)
		else:
			var t = target_at(g, pos)
			if t != null:
				select(g, t)
		return true
	if full(g) and _hero_hit(g, pos) and can_start(g):
		start(g)
		return true
	if hint_on:
		_hint_done(g)  # подсказка закрывается любым касанием
		return true
	return false


# ---------- Рисование ----------

## Свечение героя и шкала под ним (game.gd _draw_panel).
func draw_panel(g, hero: Rect2) -> void:
	var k := hero_kind(g)
	var col: Color = COL[k]
	var is_full := full(g)
	if is_full and hero.size.y > 120.0:
		var pulse := 0.5 + 0.5 * sin(g.t_total * 5.0)
		var c := Vector2(hero.get_center().x, hero.end.y - hero.size.y * 0.42)
		var r := minf(hero.size.x, hero.size.y) * 0.5
		var gold := Color("#FFB547")
		for i in 4:
			g.draw_circle(c, r * (1.15 - i * 0.18), Color(gold.lerp(col, 0.4), 0.10 + 0.08 * pulse), true, -1.0, true)
		# золотая рамка вокруг героя — «на него можно нажать»; вокруг кружат искорки
		var box := hero.grow(-2.0)
		g.draw_rect(box, Color(gold, 0.45 + 0.45 * pulse), false, 3.0)
		for i in 5:
			var a: float = g.t_total * 1.6 + i * TAU / 5.0
			var p := c + Vector2(cos(a) * r * 1.05, sin(a) * r * 0.9)
			var s := 7.0 + 3.0 * sin(g.t_total * 7.0 + i)
			g.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.3, -s * 0.3), p + Vector2(s, 0), p + Vector2(s * 0.3, s * 0.3),
				p + Vector2(0, s), p + Vector2(-s * 0.3, s * 0.3), p + Vector2(-s, 0), p + Vector2(-s * 0.3, -s * 0.3)]), Color(gold if i % 2 == 0 else Color.WHITE, 0.85))
	g.play_hero.draw_skill_bar(g, bar_rect(g), g.skill_charge, MAX, col, g.t_total, full_t)


## Прицел, кнопки «✓» / «✕», подсказка (поверх поля, game.gd _draw).
func draw(g) -> void:
	if hint_on and not aiming:
		_draw_hint(g)
	if not aiming:
		rects.erase("ok")
		rects.erase("cancel")
		return
	var C: float = g.CELL
	var bp: Vector2 = g.board_pos
	var bsize := Vector2(g.COLS, g.ROWS) * C
	var col: Color = COL[kind]
	var pulse := 0.5 + 0.5 * sin(aim_t * 6.0)
	var a := clampf(aim_t / 0.2, 0.0, 1.0)
	g.draw_rect(Rect2(bp, bsize), Color(0.03, 0.015, 0.07, 0.55 * a))
	match kind:
		"sight":
			_draw_sight(g, col, pulse)
		"wave":
			for y in targets:
				var r := Rect2(bp + Vector2(0, y * C), Vector2(bsize.x, C))
				_target_box(g, r, col, pulse, pick != null and pick == y)
			if pick != null:
				for i in wave_holes(g.board, g.COLS, int(pick)):
					g._draw_block(bp + Vector2(i % g.COLS, i / g.COLS) * C, C, WATER, true)
		"dig":
			for x in targets:
				var cells := dig_for(g, x)
				var y0: int = cells[0] / g.COLS
				var y1: int = cells[-1] / g.COLS
				var r := Rect2(bp + Vector2(x * C, y0 * C), Vector2(C, (y1 - y0 + 1) * C))
				_target_box(g, r, col, pulse, pick != null and pick == x)
				if pick != null and pick == x:
					for i in cells:
						_cross(g, bp + Vector2(i % g.COLS + 0.5, i / g.COLS + 0.5) * C, C * 0.3, Color(1, 1, 1, 0.9))
		"spark":
			for i in targets:
				var r := Rect2(bp + Vector2(i % g.COLS, i / g.COLS) * C, Vector2(C, C))
				_target_box(g, r.grow(-2), col, pulse, pick != null and pick == i)
			if pick != null:
				var pi := int(pick)
				g._draw_block(bp + Vector2(pi % g.COLS, pi / g.COLS) * C, C, g.BOMB)
	# что делать — над полем
	var title := I18n.t("skill_name_" + kind) + ": " + I18n.t("skill_aim_" + kind if pick == null else "skill_aim_again")
	var tr := Rect2(bp.x - 4, bp.y - 70, bsize.x + 8, 56)
	g._rbox(tr.grow(3), Color(col, 0.5), 20)
	g._rbox(tr, Color(0.12, 0.07, 0.24, 0.97), 18)
	var fs: int = g.assist_ui.fit(title, 28, tr.size.x - 24) if g.assist_ui else 26
	g.draw_string(g.font, Vector2(tr.position.x, tr.get_center().y + fs * 0.36), title, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, fs, g.TEXT)
	# кнопки вместо кнопок управления
	var b0: Rect2 = g.buttons.get("left", Rect2(16, g.H - 136, 120, 116))
	var y: float = b0.position.y
	var h: float = b0.size.y
	var w: float = (g.W - 32.0 - 16.0) / 2.0
	rects["cancel"] = Rect2(16, y, w, h)
	rects["ok"] = Rect2(16 + w + 16, y, w, h)
	g.draw_rect(Rect2(0, y - 10, g.W, h + 20), Color(g.BG_BOTTOM, 0.96))
	var ok_on: bool = pick != null
	g._rbox(rects.cancel, g.BTN, 22)
	g._rbox(rects.ok.grow(4), Color(g.ACCENT, (0.25 + 0.3 * pulse) if ok_on else 0.0), 26)
	g._rbox(rects.ok, g.ACCENT if ok_on else Color(g.BTN, 0.6), 22)
	var cc: Vector2 = rects.cancel.get_center() + Vector2(-70, 0)
	_cross(g, cc, 20.0, g.TEXT)
	g.draw_string(g.font, Vector2(cc.x + 34, cc.y + 12), I18n.t("skill_cancel"), HORIZONTAL_ALIGNMENT_LEFT, w - 120, 32, g.TEXT)
	var oc: Vector2 = rects.ok.get_center() + Vector2(-70, 0)
	var tick_col: Color = Color("#2A1A0A") if ok_on else Color(g.DIM, 0.6)
	g.draw_polyline(PackedVector2Array([oc + Vector2(-18, 0), oc + Vector2(-5, 14), oc + Vector2(20, -16)]), tick_col, 8.0, true)
	g.draw_string(g.font, Vector2(oc.x + 34, oc.y + 12), I18n.t("skill_ok"), HORIZONTAL_ALIGNMENT_LEFT, w - 120, 32, tick_col)


func _draw_sight(g, col: Color, pulse: float) -> void:
	var C: float = g.CELL
	var bp: Vector2 = g.board_pos
	var bw: float = g.COLS * C
	var s := 140.0
	var gap := (bw - SIGHT_N * s) / (SIGHT_N + 1)
	var y: float = bp.y + g.ROWS * C * 0.42
	for i in SIGHT_N:
		var r := Rect2(bp.x + gap + i * (s + gap), y, s, s)
		rects["opt%d" % i] = r
		var on: bool = pick != null and int(pick) == i
		g._rbox(r.grow(6), Color(col, (0.55 + 0.4 * pulse) if on else 0.3), 26)
		g._rbox(r, Color("#2A1A4F") if not on else Color("#46307A"), 22)
		var shape: Dictionary = g.SHAPES[options[i]]
		var mn := Vector2(99, 99)
		var mx := Vector2(-99, -99)
		for c in shape.cells:
			mn = mn.min(Vector2(c))
			mx = mx.max(Vector2(c))
		var cs := 32.0
		var origin := r.get_center() - (mx - mn + Vector2.ONE) * cs / 2.0 - mn * cs
		for c in shape.cells:
			g._draw_block(origin + Vector2(c) * cs, cs, options[i])
		var num := str(i + 1)
		g.draw_string(g.font, r.position + Vector2(10, 30), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(g.DIM, 0.8))


func _target_box(g, r: Rect2, col: Color, pulse: float, on: bool) -> void:
	if on:
		g.draw_rect(r, Color(col, 0.35 + 0.2 * pulse))
		g.draw_rect(r, Color(1, 1, 1, 0.95), false, 4.0)
	else:
		g.draw_rect(r, Color(col, 0.12 + 0.1 * pulse))
		g.draw_rect(r, Color(col, 0.55 + 0.35 * pulse), false, 3.0)


static func _cross(g, c: Vector2, s: float, col: Color) -> void:
	g.draw_line(c + Vector2(-s, -s), c + Vector2(s, s), col, 7.0, true)
	g.draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, 7.0, true)


func _draw_hint(g) -> void:
	var hero: Rect2 = g.play_hero.rect if g.play_hero.rect.size.x > 0 else bar_rect(g)
	var r := hero.merge(bar_rect(g)).grow(6)
	var a := clampf(hint_t / 0.25, 0.0, 1.0)
	Tutorial.dim(g, [r], 0.6 * a)
	g.draw_rect(r, Color(g.ACCENT, (0.5 + 0.4 * sin(hint_t * 5.0)) * a), false, 4.0)
	Tutorial.bubble(g, I18n.t("skill_hint"), Rect2(g.board_pos.x, r.position.y, g.COLS * g.CELL, r.size.y), I18n.t("tut_tap"), a)
	var k := fmod(hint_t, 1.1) / 1.1
	var press := clampf(1.0 - absf(k - 0.3) / 0.15, 0.0, 1.0)
	Tutorial.hand(g, r.get_center(), press, 0.0)
