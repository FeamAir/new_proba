extends RefCounted
## 0.21: «Фонарь Уха» — серия побед с первой попытки.
## Каждая победа с первой попытки (на этом уровне не было поражения с прошлой победы) разжигает фонарь
## на ступень, до MAX = 3. Поражение гасит его (мягкое сообщение). «Совиное время» и перезапуск уровня
## из паузы серию не ломают — гасит только поражение. Ступень хранится в meta.gd (lantern, lantern_fail).
## Бонусы — по ступени на старте уровня (game.gd lantern_lit):
##   1 — стартовая заливка шкалы умения героя SKILL_K (game.gd add_skill_charge);
##   2 — и одна бомба на поле в начале уровня;
##   3 — и BONUS_SHARDS осколков за победу.
## Экземпляр (game.gd lantern) хранит только анимацию (новая ступень, фонарь погас).
## Фонарь виден на главном экране (draw_home) и в окне победы (draw_win).

const I18n := preload("res://scripts/i18n.gd")
const Specials := preload("res://scripts/specials.gd")

const MAX := 3
const SKILL_K := 0.25
const BONUS_SHARDS := 6
const GLOW := Color("#FFC93C")
const FLAME := Color("#FF8A3D")
const UP_TIME := 2.2     # анимация новой ступени
const OUT_TIME := 3.5    # мягкое сообщение «фонарь погас»

var up_t := 99.0
var out_t := 99.0
var out_from := 0        # с какой ступени погас


func update(delta: float) -> void:
	up_t += delta
	out_t += delta


## Победа на уровне level. Возвращает новую ступень, если фонарь разгорелся, иначе 0.
static func on_win(meta, level: int) -> int:
	var first: bool = int(meta.lantern_fail) != level
	meta.lantern_fail = 0
	if not first or int(meta.lantern) >= MAX:
		return 0
	meta.lantern = int(meta.lantern) + 1
	return meta.lantern


## Поражение на уровне level. true — фонарь горел и погас.
static func on_lose(meta, level: int) -> bool:
	meta.lantern_fail = level
	if int(meta.lantern) <= 0:
		return false
	meta.lantern = 0
	return true


## Осколки за победу по ступени фонаря на старте уровня.
static func win_shards(stage: int) -> int:
	return BONUS_SHARDS if stage >= 3 else 0


## Бонусы на старте уровня (stage — ступень фонаря). Бомба — на простом камне рядов камня
## (по зерну уровня, всегда одна и та же клетка). Возвращает индекс бомбы или -1.
static func start_bonus(g, stage: int, seed_v: int, stone_rows: int) -> int:
	if stage >= 1:
		g.add_skill_charge(SKILL_K)
	if stage < 2:
		return -1
	var cand: Array = []
	for i in range((g.ROWS - clampi(stone_rows, 1, 7)) * g.COLS, g.ROWS * g.COLS):
		if g.board[i] == g.STONE:
			cand.append(i)
	if cand.is_empty():
		return -1
	var r := RandomNumberGenerator.new()
	r.seed = seed_v * 31 + 2100
	var i: int = cand[r.randi_range(0, cand.size() - 1)]
	g.board[i] = Specials.BOMB
	g.bombs_total += 1
	return i


func on_up() -> void:
	up_t = 0.0


func on_out(from: int) -> void:
	out_from = from
	out_t = 0.0


# ---------- Рисование ----------

## Фонарь: c — центр, s — высота, stage — ступень (0 — погас), flash — 0..1 вспышка новой ступени.
static func draw_icon(g, c: Vector2, s: float, stage: int, flash := 0.0) -> void:
	var k := s / 100.0
	var t: float = g.t_total
	var lit := stage > 0
	if lit:
		var pulse := 0.5 + 0.5 * sin(t * 2.5)
		g.draw_circle(c, s * (0.42 + 0.06 * stage + 0.04 * pulse + 0.3 * flash), Color(GLOW, 0.10 + 0.05 * stage + 0.3 * flash), true, -1.0, true)
	# дужка и крышка
	g.draw_arc(c + Vector2(0, -38) * k, 12 * k, PI, TAU, 12, Color("#C98A4B"), 4 * k, true)
	g._rbox(Rect2(c + Vector2(-20, -40) * k, Vector2(40, 10) * k), Color("#8A5A3C"), 4 * k)
	# стекло
	var glass := Rect2(c + Vector2(-17, -30) * k, Vector2(34, 46) * k)
	g._rbox(glass, Color(GLOW, 0.32) if lit else Color(0.4, 0.42, 0.55, 0.35), 8 * k)
	# огонёк: больше с каждой ступенью
	if lit:
		var fl := 0.85 + 0.15 * sin(t * 9.0)
		var h := (10.0 + 6.0 * stage) * fl * k * (1.0 + 0.4 * flash)
		var fc := c + Vector2(0, 8) * k
		g.draw_colored_polygon(PackedVector2Array([fc + Vector2(-7 * k, 0), fc + Vector2(0, -h), fc + Vector2(7 * k, 0), fc + Vector2(0, 5 * k)]), FLAME)
		g.draw_colored_polygon(PackedVector2Array([fc + Vector2(-3.5 * k, 0), fc + Vector2(0, -h * 0.6), fc + Vector2(3.5 * k, 0), fc + Vector2(0, 3 * k)]), Color("#FFF4C2"))
	else:
		g.draw_line(c + Vector2(0, 8) * k, c + Vector2(0, -2) * k, Color(0.3, 0.3, 0.35), 2.5 * k, true)
	# рамка и донце
	g.draw_line(glass.position, Vector2(glass.position.x, glass.end.y), Color("#8A5A3C"), 3 * k, true)
	g.draw_line(Vector2(glass.end.x, glass.position.y), glass.end, Color("#8A5A3C"), 3 * k, true)
	g._rbox(Rect2(c + Vector2(-20, 15) * k, Vector2(40, 9) * k), Color("#8A5A3C"), 4 * k)
	# три огонька ступеней под фонарём
	for i in MAX:
		var p := c + Vector2((i - 1) * 16, 36) * k
		g.draw_circle(p, 5.5 * k, Color(GLOW) if i < stage else Color(0.35, 0.3, 0.5, 0.8), true, -1.0, true)


## Подпись ступени: «Фонарь Уха · 2/3».
static func title(stage: int) -> String:
	return I18n.t("lantern_title") % [stage, MAX]


## Что даёт ступень (короткая строка).
static func perk(stage: int) -> String:
	var s := I18n.t("lantern_perk_%d" % clampi(stage, 0, MAX))
	return s % BONUS_SHARDS if stage >= MAX else s


## Главный экран: фонарь и «2/3» — плашка в верхней полосе, между кнопкой языка и звёздами.
func draw_home(g, box := Rect2(266, 42, 112, 62)) -> void:
	var stage: int = int(g.meta.lantern)
	g._rbox(box, Color(0.06, 0.035, 0.13, 0.78), 26)
	if stage > 0:
		g._rbox(box.grow(2), Color(GLOW, 0.10 + 0.05 * stage), 28)
	var fk := clampf(1.0 - up_t / UP_TIME, 0.0, 1.0)
	draw_icon(g, box.position + Vector2(32, 30), 56, stage, fk)
	var txt := "%d/%d" % [stage, MAX]
	g.draw_string(g.font, Vector2(box.position.x + 58, box.position.y + 41), txt, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 60, 26, GLOW if stage > 0 else g.DIM)


## Окно победы: фонарь справа от героя; новая ступень — вспышка, подпись и что даёт ступень.
func draw_win(g) -> void:
	var stage: int = int(g.meta.lantern)
	var y0: float = g.H * 0.5 - 520.0
	var at := Vector2(g.W / 2.0 + 190, y0 + 110)
	var fk := clampf(1.0 - up_t / UP_TIME, 0.0, 1.0)
	var pop := 1.0 + 0.35 * fk * absf(sin(up_t * 7.0))
	draw_icon(g, at, 96 * pop, stage, fk)
	if up_t < UP_TIME + 2.0 and stage > 0:
		var a := clampf((UP_TIME + 2.0 - up_t) / 0.5, 0.0, 1.0)
		var x0: float = g.W / 2.0 + 30.0  # подписи — справа от героя, в пределах экрана
		var w: float = g.W - 12.0 - x0
		var pk := perk(stage)
		var fs: int = g.assist_ui.fit(pk, 20, w) if g.assist_ui else 18
		g.draw_string(g.font, Vector2(x0, at.y + 78), title(stage), HORIZONTAL_ALIGNMENT_CENTER, w, 24, Color(GLOW, a))
		g.draw_string(g.font, Vector2(x0, at.y + 104), pk, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(g.TEXT, a * 0.9))


## Фонарь погас: мягкое сообщение вверху экрана (поверх окна поражения).
func draw_out(g) -> void:
	if out_t >= OUT_TIME:
		return
	var a := clampf(out_t / 0.3, 0.0, 1.0) * clampf((OUT_TIME - out_t) / 0.6, 0.0, 1.0)
	var r := Rect2(60, 22, g.W - 120, 92)
	g._rbox(r, Color(0.12, 0.07, 0.24, 0.94 * a), 24)
	draw_icon(g, Vector2(r.position.x + 50, r.get_center().y - 4), 62, 0)
	var txt := I18n.t("lantern_out")
	var fs: int = g.assist_ui.fit(txt, 26, r.size.x - 120) if g.assist_ui else 26
	g.draw_string(g.font, Vector2(r.position.x + 96, r.position.y + 42), txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 110, fs, Color(g.TEXT, a))
	g.draw_string(g.font, Vector2(r.position.x + 96, r.position.y + 74), I18n.t("lantern_out_sub"), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 110, 20, Color(g.DIM, a))
