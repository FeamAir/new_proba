extends RefCounted
## 0.21: экран «почти получилось» — вместо сухого «Поле заполнено».
## Крупно и тепло — сколько не хватило: «Осталось освободить 2 кристалла!», «Кротёнку оставалось 1 ряд»,
## «Тайнику не хватило 1 клетки»; полоска — сколько процентов цели сделано. Крупная кнопка «Ещё раз»
## сразу начинает новую попытку (game.gd start_level, без промежуточных экранов), «Домой» — мелко.
## Если не хватило совсем чуть-чуть (close: до 2 кристаллов, один шаг до цели или не больше 20% цели) —
## заголовок «Почти получилось!» и ободряющая фраза героя (say_<герой>_near_<n>, scripts/hero_say.gd).
## Экран с «Помощью кристалла» (scripts/assist_ui.gd) остаётся своим, в нём — та же строка «сколько не хватило».
## Рисует screens.gd draw_lose; касания — screens.gd tap_end (кнопки "retry" и "home").

const I18n := preload("res://scripts/i18n.gd")
const HeroSay := preload("res://scripts/hero_say.gd")
const Specials := preload("res://scripts/specials.gd")
const Guardian := preload("res://scripts/guardian.gd")  # 0.23: «Страж зала»

const CLOSE_CRYSTALS := 2   # не хватило не больше 2 кристаллов
const CLOSE_PART := 0.2     # ... или не больше 20% цели
const WARM := Color("#FFD27A")

var pet_start := 0          # рядов от кротёнка до дна на старте попытки
var shown := {}             # итог на момент поражения (measure)
var phrase := ""            # ободряющая фраза героя ("" — не нужна)


## Начало попытки (game.gd start_level).
func start(g) -> void:
	pet_start = maxi(g.pet_depth(), 0) if g.goal == Specials.GOAL_PET else 0
	shown = {}
	phrase = ""


## Сколько не хватило: {"goal", "left", "total", "done" (0..1), "close"}.
static func measure(goal: String, left: int, total: int) -> Dictionary:
	total = maxi(total, 1)
	left = clampi(left, 0, total)
	var part := float(left) / total
	var close := left > 0 and (left <= 1 or (goal == Specials.GOAL_CRYSTALS and left <= CLOSE_CRYSTALS) or part <= CLOSE_PART + 0.0001)
	return {"goal": goal, "left": left, "total": total, "done": 1.0 - part, "close": close}


func info(g) -> Dictionary:
	match g.goal:
		Specials.GOAL_PET:
			return measure(g.goal, maxi(g.pet_depth(), 0), maxi(pet_start, 1))
		Specials.GOAL_CHEST:
			return measure(g.goal, g.chest_left, g.chest_total)
		Specials.GOAL_FF:  # 0.22: светлячки
			return measure(g.goal, int(g.ff_need) - int(g.ff_got), int(g.ff_need))
		Guardian.GOAL:  # 0.23: здоровье стража
			return measure(g.goal, int(g.guard.get("hp", 0)), int(g.guard.get("max", 1)))
		Specials.GOAL_EMBERS:  # 0.25: угли (их бывает больше, чем на старте, — огонь перекидывается)
			var left := 0
			for v in g.board:
				if v == 20:  # Obstacles.EMBER
					left += 1
			return measure(g.goal, left, left + int(g.ob3.get("ember_out", 0)))  # всего = потушено + осталось
		Specials.GOAL_MOONS:  # 0.26: луны — всего = разбито + осталось
			var lm := 0
			for v in g.board:
				if v == 22 or v == 23:  # Obstacles.MOON, MOON_FULL
					lm += 1
			return measure(g.goal, lm, lm + int(g.ob4.get("moon_out", 0)))
	return measure(Specials.GOAL_CRYSTALS, g.crystals_left, g.crystals_total)


## Поражение (game.gd _lose): запомнить итог и выбрать фразу героя.
func on_lose(g) -> void:
	shown = info(g)
	phrase = ""
	if shown.close:
		var kind: String = g.meta.hero if g.meta.hero != "" else "owl"
		phrase = HeroSay.phrase(kind, g.meta.gender_of(kind), "near", randi() % HeroSay.COUNT)


## Главная строка: сколько не хватило.
static func headline(inf: Dictionary) -> String:
	var n: int = inf.left
	match inf.goal:
		Specials.GOAL_PET:
			return I18n.t("near_pet") % [n, I18n.forms("near_row_forms", n)]
		Specials.GOAL_CHEST:
			return I18n.t("near_chest") % [n, I18n.forms("near_cell_forms", n)]
		Specials.GOAL_FF:
			return I18n.t("near_ff") % [n, I18n.forms("near_ff_forms", n)]
		Guardian.GOAL:
			return I18n.t("near_guard") % [n, I18n.forms("near_hit_forms", n)]
		Specials.GOAL_EMBERS:
			return I18n.t("near_ember") % [n, I18n.forms("near_ember_forms", n)]
		Specials.GOAL_MOONS:
			return I18n.t("near_moon") % [n, I18n.forms("near_moon_forms", n)]
	return I18n.t("near_crystals") % [n, I18n.forms("near_crystal_forms", n)]


static func percent(inf: Dictionary) -> int:
	return int(floor(float(inf.done) * 100.0 + 0.0001))


func current(g) -> Dictionary:
	return shown if not shown.is_empty() else info(g)


## Экран поражения (из screens.gd draw_lose; sc — screens: кнопки и тексты).
func draw(g, sc) -> void:
	var inf := current(g)
	var H: float = g.H
	var st: float = g.state_time
	g.draw_rect(Rect2(0, 0, g.W, H), Color(0.05, 0.03, 0.1, 0.8))
	var y0 := H * 0.5 - 430.0
	var cx: float = g.W / 2.0
	var ax := cx - (150.0 if phrase != "" else 0.0)
	sc.avatar(Vector2(ax, y0 + 96), 70)
	if phrase != "":
		_bubble(g, sc, Vector2(ax + 92, y0 + 60), phrase, clampf(st / 0.25, 0.0, 1.0))
	var title := I18n.t("near_title") if inf.close else I18n.t("lose_title")
	sc._shadow_text(cx, y0 + 238, title, sc.fit_size(title, 640, 54), g.ACCENT if inf.close else g.TEXT)
	var head := headline(inf)
	sc._shadow_text(cx, y0 + 318, head, sc.fit_size(head, 650, 44), WARM)
	# полоска: сколько цели сделано (заполняется за полсекунды)
	var k := clampf((st + 0.2) / 0.6, 0.0, 1.0)
	var done: float = inf.done * (k * k * (3.0 - 2.0 * k))
	var bar := Rect2(90, y0 + 352, g.W - 180, 46)
	g._rbox(bar.grow(4), Color(1, 1, 1, 0.12), 26)
	g._rbox(bar, Color(0.12, 0.07, 0.24, 1.0), 23)
	if done > 0.01:
		var fr := Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * done), bar.size.y))
		g._rbox(fr, g.CRYSTAL_COL.lerp(WARM, done), 23)
		g._rbox(Rect2(fr.position + Vector2(6, 4), Vector2(fr.size.x - 12, fr.size.y * 0.35)), Color(1, 1, 1, 0.25), 12)
	var pct := I18n.t("near_done") % int(round(percent(inf) * k))
	sc._ctext(cx, bar.end.y + 44, pct, 30, g.TEXT)
	if st > 0.8:
		sc._button("retry", Rect2(80, y0 + 470, g.W - 160, 150), I18n.t("retry"), true, 58)
		sc._button("home", Rect2(cx - 110, y0 + 660, 220, 66), I18n.t("home"), false, 28)


## Облачко с фразой героя справа от аватара (хвостик — к герою).
func _bubble(g, sc, at: Vector2, text: String, a: float) -> void:
	var size: int = sc.fit_size(text, g.W - at.x - 70.0, 30)
	var tw: float = g.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var r := Rect2(at, Vector2(tw + 40.0, size + 30.0))
	var col := Color(1, 1, 1, 0.97 * a)
	g._rbox(Rect2(r.position + Vector2(0, 4), r.size), Color(0, 0, 0, 0.25 * a), 20)
	g._rbox(r, col, 20)
	var tip := Vector2(r.position.x, r.get_center().y + 6)
	g.draw_colored_polygon(PackedVector2Array([tip + Vector2(2, -12), tip + Vector2(2, 10), tip + Vector2(-18, 8)]), col)
	g.draw_string(g.font, Vector2(r.position.x, r.get_center().y + size * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, Color(0.16, 0.09, 0.3, a))
