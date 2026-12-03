extends RefCounted
## Cascado 0.23: КАРТОЧКИ-НАГРАДЫ «Подарок Уха» — после победы три карточки рубашкой вверх, игрок
## открывает одну: осколки, бустер, два бустера или (редко) вещь гардероба / украшение дома.
## Остальные две потом тоже переворачиваются — видно, что ещё могло выпасть.
##
## Когда (не после каждой победы — чтобы было праздником):
##   • засчитанная победа — первая победа на уровне или новый рекорд звёзд (повтор без улучшения не считается);
##   • каждая CARD_EVERY-я засчитанная победа (счётчик meta.card_wins) или первое прохождение последнего
##     уровня зала (финал зала) — сразу карточки;
##   • только с уровня Boosters.UNLOCK; в «Бесконечных глубинах» побед нет — карточек тоже.
## 3 звезды или финал зала — «щедрая» колода (больше бустеров и осколков, чаще вещь).
## Окно появляется на экране победы после подсчёта осколков, показа самоцвета и выбора бустера тайника.

const I18n := preload("res://scripts/i18n.gd")
const Boosters := preload("res://scripts/boosters.gd")
const SpecialsDraw := preload("res://scripts/specials_draw.gd")
const Meta := preload("res://scripts/meta.gd")
const Rarity := preload("res://scripts/rarity.gd")

const CARD_EVERY := 3
## Колоды: вес каждого вида карточки (сумма — 100)
const POOL := {"shards": 40, "shards_big": 14, "boost": 38, "boost2": 6, "item": 2}
const POOL_GREAT := {"shards": 22, "shards_big": 24, "boost": 36, "boost2": 12, "item": 6}
## Осколки: [от, до] для обычной и щедрой колоды
const SHARDS := {"shards": [8, 15], "shards_big": [25, 40]}
const SHARDS_GREAT := {"shards": [12, 20], "shards_big": [35, 50]}
## Какой бустер выпадает: дешёвые чаще
const BOOST_W := {"hint": 25, "calm": 22, "sticks": 20, "skill": 18, "bomb": 15}
## Вещь в подарок — только недорогая и уже открытая (не из кузницы)
const ITEM_MAX_PRICE := 85
const APPEAR := 2.0      # секунд экрана победы до карточек (осколки уже посчитаны)
const FLIP := 0.35       # переворот карточки
const OTHERS := 0.7      # через сколько после выбора открываются остальные

var g
var c
var offer: Array = []    # три карточки {"type", "n", "kind", "id"}
var great := false
var picked := -1
var t := 0.0             # секунд показа окна
var pick_t := 0.0        # секунд с выбора
var rects := {}
var rng := RandomNumberGenerator.new()


func _init(game, canvas) -> void:
	g = game
	c = canvas
	rng.randomize()


## Победа в уровне (до записи новых звёзд): счётчик и, если пора, три карточки.
func on_win(first: bool, old_stars: int) -> void:
	offer = []
	picked = -1
	t = 0.0
	pick_t = 0.0
	if g.mode != "" or g.level < Boosters.UNLOCK:
		return
	var finale: bool = first and g.level % 10 == 0
	if not (first or g.last_stars > old_stars):
		return
	g.meta.card_wins += 1
	if not finale and g.meta.card_wins < CARD_EVERY:
		return
	g.meta.card_wins = 0
	great = finale or g.last_stars >= 3
	offer = roll(rng, great, g.meta, g.total_stars(), g.max_level)


## Три карточки из колоды (great — щедрая). Вещь — только если есть подходящая.
static func roll(r: RandomNumberGenerator, is_great: bool, meta, total_stars: int, max_level: int) -> Array:
	var out: Array = []
	var pool: Dictionary = POOL_GREAT if is_great else POOL
	var amounts: Dictionary = SHARDS_GREAT if is_great else SHARDS
	var gifts := item_candidates(meta, total_stars, max_level)
	var item_used := false
	for i in 3:
		var tp := _weighted(r, pool)
		if tp == "item" and (gifts.is_empty() or item_used):
			tp = "shards_big"
		var cd := {"type": tp}
		match tp:
			"shards", "shards_big":
				var rg: Array = amounts[tp]
				cd.type = "shards"
				cd.n = r.randi_range(rg[0], rg[1])
				cd.big = tp == "shards_big"
			"boost":
				cd.kind = _weighted(r, BOOST_W)
				cd.n = 1
			"boost2":
				cd.type = "boost"
				cd.kind = _weighted(r, BOOST_W)
				cd.n = 2
			"item":
				cd.id = gifts[r.randi_range(0, gifts.size() - 1)]
				item_used = true
		out.append(cd)
	return out


static func _weighted(r: RandomNumberGenerator, w: Dictionary) -> String:
	var sum := 0
	for k in w:
		sum += int(w[k])
	var x := r.randi_range(0, sum - 1)
	for k in w:
		x -= int(w[k])
		if x < 0:
			return k
	return w.keys()[0]


## Вещи, которые можно подарить: гардероб текущего героя и украшения его дома — не купленные,
## открытые (зал, звёзды), не из кузницы, не дороже ITEM_MAX_PRICE.
static func item_candidates(meta, total_stars: int, max_level: int) -> Array:
	var kind: String = meta.hero if meta.hero != "" else "owl"
	var out: Array = []
	for it in Meta.ITEMS:
		if it.hero == kind and not it.get("forge", false) and int(it.get("price", 0)) <= ITEM_MAX_PRICE \
				and int(it.get("price", 0)) > 0 and not meta.owned.has(it.id) and Meta.lock_reason(it.id, total_stars, max_level) == "":
			out.append(it.id)
	for it in Meta.DECOR:
		if it.get("home", "") == kind and int(it.get("price", 0)) > 0 and int(it.price) <= ITEM_MAX_PRICE \
				and not meta.decor_owned.has(it.id) and Meta.lock_reason(it.id, total_stars, max_level) == "":
			out.append(it.id)
	return out


## Выдать карточку игроку.
static func give(meta, cd: Dictionary) -> void:
	match str(cd.get("type", "")):
		"shards":
			meta.shards += int(cd.n)
		"boost":
			Boosters.add(meta, cd.kind, int(cd.n))
		"item":
			var it := Meta.item(cd.id)
			if it.has("home"):
				if not meta.decor_owned.has(cd.id):
					meta.decor_owned.append(cd.id)
			elif not meta.owned.has(cd.id):
				meta.owned.append(cd.id)


## Выбрать карточку i (награда сразу записывается).
func pick(i: int) -> void:
	if picked >= 0 or i < 0 or i >= offer.size():
		return
	picked = i
	pick_t = 0.0
	give(g.meta, offer[i])
	g.play("levelup", 1.2, -2.0)
	g._save()


func close() -> void:
	offer = []
	picked = -1
	g.play("click")


## Окно видно: экран победы, осколки посчитаны, нет показа самоцвета и выбора бустера тайника.
func visible() -> bool:
	if offer.is_empty() or g.state != g.State.WIN or g.state_time < APPEAR:
		return false
	if g.trophy_ui and g.trophy_ui.ceremony():
		return false
	return g.boost_offer.is_empty()


func blocking() -> bool:
	return visible()


func update(delta: float) -> void:
	if offer.is_empty():
		return
	if g.state != g.State.WIN:
		offer = []  # ушли с экрана победы, не выбрав (например, «Назад»): карточки сгорают
		return
	if visible():
		t += delta
		if picked >= 0:
			pick_t += delta


func back() -> void:
	if picked < 0:
		pick(rng.randi_range(0, offer.size() - 1))  # «Назад» до выбора — случайная карточка, награда не теряется
	else:
		close()


func tap(pos: Vector2) -> void:
	if t < 0.5:
		return
	if picked < 0:
		for i in offer.size():
			if rects.get("card_%d" % i, Rect2()).has_point(pos):
				pick(i)
				return
		return
	if pick_t > OTHERS + FLIP:
		close()


# ---------- Рисование ----------

func card_rects() -> Array:
	var y: float = g.H * 0.5 - 170.0
	return [Rect2(32, y, 206, 300), Rect2(257, y, 206, 300), Rect2(482, y, 206, 300)]


func draw() -> void:
	rects.clear()
	var a := clampf(t / 0.3, 0.0, 1.0)
	c.draw_rect(Rect2(0, 0, c.W, g.H), Color(0.03, 0.02, 0.07, 0.84 * a))
	var cx: float = c.W / 2.0
	var y0: float = g.H * 0.5 - 330.0
	var title := I18n.t("cards_title_great") if great else I18n.t("cards_title")
	c.shadow_text(cx, y0, title, c.fit(title, 640, 50), Color(c.ACCENT, a))
	var sub := I18n.t("cards_sub") if picked < 0 else _reward_text(offer[picked])
	c.ftext(cx, y0 + 52, sub, 28, Color(c.TEXT, a), 640)
	var rs := card_rects()
	for i in rs.size():
		var r: Rect2 = rs[i]
		rects["card_%d" % i] = r
		var pop := clampf((t - 0.1 * i) / 0.3, 0.0, 1.0)
		if pop <= 0.0:
			continue
		var face := 0.0  # 0 — рубашка, 1 — лицо
		if picked >= 0:
			var start := 0.0 if i == picked else OTHERS
			face = clampf((pick_t - start) / FLIP, 0.0, 1.0)
		# переворот: ширина 1 → 0 → 1
		var sx := absf(cos(face * PI))
		var showing_face := face >= 0.5
		var rr := Rect2(r.get_center().x - r.size.x * sx * pop / 2.0, r.get_center().y - r.size.y * pop / 2.0, r.size.x * sx * pop, r.size.y * pop)
		if rr.size.x < 2.0:
			continue
		if showing_face:
			_face(rr, offer[i], i == picked, sx)
		else:
			_back(rr, i)
	if picked >= 0 and pick_t > OTHERS + FLIP:
		var ha := clampf((pick_t - OTHERS - FLIP) / 0.3, 0.0, 1.0)
		c.ftext(cx, rs[0].end.y + 80, I18n.t("cards_tap"), 28, Color(c.DIM, ha), 600)


func _back(r: Rect2, i: int) -> void:
	var pulse := 0.5 + 0.5 * sin(g.t_total * 3.0 + i * 1.3)
	var glow: Color = Color("#FFD36B") if great else Color("#B46CFF")
	c._rbox(r.grow(5), Color(glow, 0.25 + 0.25 * pulse), 26)
	c._rbox(r, Color("#3A2470"), 22)
	c._rbox(r.grow(-10), Color("#2A1A55"), 16)
	if r.size.x < 60:
		return
	# узор: перо Уха и «?»
	var ct := r.get_center()
	var k := r.size.x / 206.0
	c.draw_circle(ct, 58 * k, Color(glow, 0.18), true, -1.0, true)
	c.draw_arc(ct, 58 * k, 0, TAU, 40, Color(glow, 0.6), 3.0, true)
	c.star(ct + Vector2(0, -74 * k), 12 * k, Color(glow, 0.8))
	c.star(ct + Vector2(0, 74 * k), 12 * k, Color(glow, 0.8))
	c.text(Vector2(ct.x - 50 * k, ct.y + 26 * k), "?", int(maxf(10.0, 76 * k)), Color(c.TEXT, 0.95), 100 * k, HORIZONTAL_ALIGNMENT_CENTER)


func _face(r: Rect2, cd: Dictionary, chosen: bool, sx: float) -> void:
	var col := card_color(cd)
	var a := 1.0 if chosen else 0.55
	if chosen:
		c._rbox(r.grow(6), Color(col, 0.55), 28)
	c._rbox(r, Color(0.95, 0.92, 1.0, a) if chosen else Color(0.45, 0.4, 0.6, 0.9), 22)
	c._rbox(r.grow(-8), Color(0.16, 0.1, 0.32, 1.0), 16)
	if sx < 0.3:
		return
	var ct := r.position + Vector2(r.size.x / 2.0, 120)
	match str(cd.type):
		"shards":
			c.shard_icon(ct, 40.0 if cd.get("big", false) else 32.0, a)
			if cd.get("big", false):
				c.shard_icon(ct + Vector2(-34, 26), 22, a)
				c.shard_icon(ct + Vector2(36, 22), 20, a)
		"boost":
			SpecialsDraw.boost_icon(c, ct, 110, cd.kind, a)
			if int(cd.n) > 1:
				c.pill(Rect2(ct + Vector2(22, -64), Vector2(58, 34)), Color(col.darkened(0.2), a))
				c.text(ct + Vector2(22, -39), "×%d" % cd.n, 22, Color(1, 1, 1, a), 58, HORIZONTAL_ALIGNMENT_CENTER)
		"item":
			_gift_icon(ct, 46, col, a)
	var lines := card_lines(cd)
	c.ftext(r.get_center().x, r.position.y + 222, lines[0], 30, Color(col.lightened(0.3), a), r.size.x - 20)
	c.ftext(r.get_center().x, r.position.y + 258, lines[1], 20, Color(c.TEXT, a * 0.9), r.size.x - 20)


func _gift_icon(ct: Vector2, s: float, col: Color, a: float) -> void:
	c._rbox(Rect2(ct + Vector2(-s, -s * 0.4), Vector2(s * 2, s * 1.4)), Color(col, a), 8)
	c._rbox(Rect2(ct + Vector2(-s * 1.1, -s * 0.75), Vector2(s * 2.2, s * 0.45)), Color(col.lightened(0.2), a), 8)
	c.draw_rect(Rect2(ct + Vector2(-s * 0.15, -s * 0.75), Vector2(s * 0.3, s * 1.75)), Color(1, 0.9, 0.5, a))
	c.draw_circle(ct + Vector2(-s * 0.3, -s * 0.9), s * 0.28, Color(1, 0.9, 0.5, a), true, -1.0, true)
	c.draw_circle(ct + Vector2(s * 0.3, -s * 0.9), s * 0.28, Color(1, 0.9, 0.5, a), true, -1.0, true)


static func card_color(cd: Dictionary) -> Color:
	match str(cd.get("type", "")):
		"boost":
			return Boosters.COLORS.get(cd.kind, Color.WHITE)
		"item":
			var it := Meta.item(cd.id)
			return Rarity.col(Meta.rarity(cd.id)) if not it.has("home") else Color("#FF9FC0")
	return Color("#9FF6FF")


## Две строки карточки: крупно (что) и мелко (пояснение).
static func card_lines(cd: Dictionary) -> Array:
	match str(cd.get("type", "")):
		"shards":
			return ["+%d" % int(cd.n), I18n.forms("shards_forms", int(cd.n))]
		"boost":
			return ["×%d" % int(cd.n) if int(cd.n) > 1 else "+1", I18n.t("bst_" + str(cd.kind) + "_s")]
		"item":
			return [I18n.t("cards_item"), Meta.item_name(cd.id)]
	return ["", ""]


static func _reward_text(cd: Dictionary) -> String:
	match str(cd.get("type", "")):
		"shards":
			return I18n.t("cards_got_shards") % [int(cd.n), I18n.forms("shards_forms", int(cd.n))]
		"boost":
			return I18n.t("cards_got_boost") % [Boosters.name_of(cd.kind), int(cd.n)]
		"item":
			return I18n.t("cards_got_item") % Meta.item_name(cd.id)
	return ""
