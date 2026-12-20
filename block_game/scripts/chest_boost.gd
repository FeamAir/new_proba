extends RefCounted
## 0.21: «Тайник с бустером под таймером».
## Бонусный тайник (поле "chest": 1 строки уровня) хранит бустер — значок над сундуком показывает какой.
## Тайник надо открыть за TIMER фигур (счётчик на сундуке, янтарь мутнеет), иначе он «застывает»:
## остаётся камнем 2×2 и больше не открывается. Открыл — бустер применяется сразу (вспышка и надпись).
## Тайник-цель (goal "chest") после победы даёт выбрать 1 из 2 бустеров — он сработает в начале
## следующего уровня (Meta.boost_next), осколки тайника — как раньше.
##
## Бустеры:
##   bomb   — «бомба в руку»: следующая фигура при приземлении взрывается 3×3 (Specials.blast с центром);
##   sticks — «три палочки»: три следующие фигуры — прямые (палочка из трёх, SHAPES[1]);
##   skill  — «+50% шкалы умения» героя (game.gd add_skill_charge — шкалу делает scripts/hero_skill.gd);
##   calm   — «20 секунд без разгона»: время разгона стоит (game.gd _tick_speed).
## Все значения — простые переменные game.gd (chest_boost, chest_frozen, boost_bomb, boost_sticks,
## boost_calm): «Совиное время» снимает и возвращает их вместе с полем.

const Specials := preload("res://scripts/specials.gd")
const Gravity := preload("res://scripts/gravity.gd")
const I18n := preload("res://scripts/i18n.gd")
const Obstacles := preload("res://scripts/obstacles.gd")  # 0.22

const KINDS := ["bomb", "sticks", "skill", "calm"]
const TIMER := 8          # фигур на открытие бонусного тайника
const STICKS := 3         # «три палочки»
const STICK_TYPE := 1     # палочка из трёх клеток (game.gd SHAPES[1])
const SKILL_K := 0.5      # «+50% шкалы умения»
const CALM_SEC := 20.0    # «20 секунд без разгона»
const COLORS := {"bomb": Color("#FF7A2F"), "sticks": Color("#3FD0FF"), "skill": Color("#B46CFF"), "calm": Color("#3DDC97")}


static func kind_of(i: int) -> String:
	return KINDS[i] if i >= 0 and i < KINDS.size() else ""


## Сколько фигур осталось на открытие бонусного тайника (0 — застыл или его нет).
static func left(g) -> int:
	if g.chest_boost < 0 or g.chest_open or g.chest_frozen:
		return 0
	return maxi(0, TIMER - g.pieces_used)


## После каждой фигуры (после каскадов): время вышло — тайник застывает.
static func after_piece(g) -> void:
	if g.chest_boost < 0 or g.chest_open or g.chest_frozen or g.chest_left <= 0:
		return
	if g.pieces_used >= TIMER:
		g.chest_frozen = true
		g._popup(I18n.t("chest_frozen"), g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 4 * g.CELL), Color("#A79BC9"), 34)
		g.play("land", 0.6, -4.0)


## Применить бустер kind сейчас: вспышка, надпись. true — применён.
static func apply(g, kind: String, at := Vector2(-1, -1)) -> bool:
	match kind:
		"bomb":
			g.boost_bomb = true
		"sticks":
			g.boost_sticks = STICKS
			g.next_type = STICK_TYPE  # следующая фигура — уже палочка (видно в окошке «Далее»)
		"skill":
			g.add_skill_charge(SKILL_K)
		"calm":
			g.boost_calm = CALM_SEC
		_:
			return false
	if at.x < 0:
		at = g.board_pos + Vector2(g.COLS * g.CELL / 2.0, 6 * g.CELL)
	g.boom_fx.boost(at, kind)
	g._popup(I18n.t("boost_" + kind), at + Vector2(0, -140), COLORS[kind], 40)
	g.play("levelup", 1.5, -3.0)
	g.shake = maxf(g.shake, 6.0)
	return true


## Новая фигура: «три палочки» — следующая тоже палочка, пока не кончатся.
static func on_spawn(g) -> void:
	if g.boost_sticks <= 0:
		return
	if g.piece_type == STICK_TYPE:
		g.boost_sticks -= 1
	if g.boost_sticks > 0:
		g.next_type = STICK_TYPE


## «Бомба в руку»: фигура (её клетки cells) приземлилась — взрыв 3×3 вокруг её середины. Клетки
## исчезают (кристаллы засчитываются, кротёнок цел), сверху всё осыпается; дальше — как после очистки
## (game.gd SETTLE → линии → каскад). true — взрыв был.
static func hand_blast(g, cells: Array) -> bool:
	if not g.boost_bomb or cells.is_empty():
		return false
	g.boost_bomb = false
	var sum := Vector2.ZERO
	for c in cells:
		sum += Vector2(c)
	var c0 := Vector2i(roundi(sum.x / cells.size()), roundi(sum.y / cells.size()))
	c0 = Vector2i(clampi(c0.x, 0, g.COLS - 1), clampi(c0.y, 0, g.ROWS - 1))
	var bl: Dictionary = Specials.blast(g.board, [], g.COLS, g.ROWS, g.EMPTY, [c0])
	var t: Dictionary = Specials.tally(g.board, [], bl.cells, g.COLS)
	# 0.22: взрыв рвёт цепи, раскалывает лёд, срезает лозу, ловит светлячков (scripts/obstacles.gd)
	var ob: Dictionary = Obstacles.process(g.board, [], bl.cells, bl.bombs, false, g.COLS, g.ROWS)
	g.blast_bombs = bl.bombs
	g.crystals_left -= t.crystals + ob.gems
	if ob.ff > 0:
		g.collect_ff(ob.ff)
	if ob.vine_cut:
		g.vine_cut = true
	g.ob3_hit(ob)  # 0.25: угли тушатся, гейзеры засыпаются
	g.ob4_hit(ob)  # 0.26: луны и метеориты разбиваются
	for i in bl.cells:
		var v: int = g.board[i]
		if v == g.CRYSTAL:
			g._burst(g.board_pos + Vector2(i % g.COLS + 0.5, i / g.COLS + 0.5) * g.CELL, g.CRYSTAL_COL, 16, 420.0)
	g._on_boom()
	g.score += 100 * bl.bombs.size() + 150 * t.crystals
	if t.chest > 0 and g.chest_total > 0 and not g.chest_open:
		g.chest_left -= t.chest
		if g.chest_left <= 0 and not g.chest_frozen:
			g._on_chest_open()
	Specials.clear(g.board, g.piece_ids, [], bl.cells, g.COLS, g.EMPTY)
	Obstacles.restore(g.board, ob.keep)
	g.blast_bombs = []
	var fall := Gravity.settle(g.board, g.piece_ids, g.COLS, g.ROWS, g.EMPTY, Specials.LOOSE, int(t.low) if int(t.low) >= 0 else -1)
	for i in fall.size():
		g.fall_dist[i] = fall[i]
	g._set_state(g.State.SETTLE)
	g.settle_timer = g.SETTLE_TIME
	return true


## Тайник-цель открыт: два разных бустера на выбор (по зерну уровня — всегда одни и те же).
static func offer(seed_v: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v * 13 + 210021
	var a := r.randi_range(0, KINDS.size() - 1)
	var b := (a + 1 + r.randi_range(0, KINDS.size() - 2)) % KINDS.size()
	return [KINDS[a], KINDS[b]]


# ---------- Окно выбора бустера (тайник-цель, поверх окна победы) ----------

## Две карточки выбора. Rect2 карточек.
static func pick_rects(g) -> Array:
	var y: float = g.H * 0.5 - 150.0
	return [Rect2(70, y, 280, 330), Rect2(370, y, 280, 330)]


static func draw_pick(g) -> void:
	if g.boost_offer.is_empty():
		return
	var a := clampf((g.state_time - 0.8) / 0.3, 0.0, 1.0)
	if a <= 0.0:
		return
	g.draw_rect(Rect2(0, 0, g.W, g.H), Color(0.03, 0.02, 0.07, 0.8 * a))
	var y: float = g.H * 0.5 - 220.0
	g.draw_string(g.font, Vector2(0, y), I18n.t("boost_pick_title"), HORIZONTAL_ALIGNMENT_CENTER, g.W, 40, Color(g.TEXT, a))
	g.draw_string(g.font, Vector2(0, y + 40), I18n.t("boost_pick_sub"), HORIZONTAL_ALIGNMENT_CENTER, g.W, 24, Color(g.DIM, a))
	var rs := pick_rects(g)
	for i in 2:
		var k: String = g.boost_offer[i]
		var r: Rect2 = rs[i]
		var pulse := 0.5 + 0.5 * sin(g.t_total * 3.0 + i * 1.7)
		g._rbox(r.grow(4), Color(COLORS[k], (0.3 + 0.3 * pulse) * a), 30)
		g._rbox(r, Color(0.14, 0.08, 0.28, 0.97 * a), 26)
		const SD := preload("res://scripts/specials_draw.gd")
		SD.boost_icon(g, r.position + Vector2(r.size.x / 2.0, 110), 120, k, a)
		var txt := I18n.t("boost_" + k)
		var fs: int = g.assist_ui.fit(txt, 30, r.size.x - 24) if g.assist_ui else 30
		g.draw_string(g.font, Vector2(r.position.x, r.position.y + 232), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(COLORS[k].lightened(0.3), a))
		var d := I18n.t("boost_" + k + "_d")
		var fd: int = g.assist_ui.fit(d, 22, r.size.x - 24) if g.assist_ui else 22
		g.draw_string(g.font, Vector2(r.position.x, r.position.y + 280), d, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fd, Color(g.DIM, a))


## Касание окна выбора. true — касание забрано (окно открыто).
static func tap_pick(g, pos: Vector2) -> bool:
	if g.boost_offer.is_empty():
		return false
	if g.state_time < 1.1:
		return true
	var rs := pick_rects(g)
	for i in 2:
		if rs[i].has_point(pos):
			g.meta.boost_next = g.boost_offer[i]
			g.boost_offer = []
			g.play("click")
			g._save()
			g.state_time = 0.85
			return true
	return true


## Начало уровня: бустер, выбранный из тайника-цели, срабатывает (один раз).
static func on_level_start(g) -> void:
	var k: String = g.meta.boost_next
	if k == "" or not KINDS.has(k):
		return
	g.meta.boost_next = ""
	apply(g, k)
